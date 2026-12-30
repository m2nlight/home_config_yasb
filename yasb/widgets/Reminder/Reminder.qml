pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "bus" as Bus

// YASB v3 widget: Reminder
// Click the bell on the bar to add/edit/delete reminders. They are saved to
// %LOCALAPPDATA%\YASB\data\Reminder\reminder.json via FileStore.
Item {
    id: reminder

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property string edge: bar.edge

    component Settings: QtObject {
        required property Theme theme

        // Bell on the bar
        property string icon: "\uea8f"
        property int iconSize: theme.bar.iconFont.pixelSize
        property color textColor: theme.colors.text
        property color badgeColor: theme.colors.critical
        property real popupGap: theme.popup.gap

        // Behaviour
        // Upper bound on idle wake-ups; normally the timer sleeps until the next
        // reminder, snooze or midnight, so 5s/1s polling is no longer needed.
        property int checkInterval: 300000
        property int snoozeMinutes: 5
        // Like Clock's alarm: repeat the sound every soundInterval ms for
        // soundSeconds. Empty soundFile uses the built-in notification sound.
        property bool sound: true
        property url soundFile
        property int soundSeconds: 60
        property int soundInterval: 3000
        // Hide the popup after 10 minutes when it is left unattended.
        property int autoCloseSeconds: 600
        // Deleted reminders stay in the trash for 30 days before being purged.
        property int trashDays: 30

        // Popup / alert look
        property int popupWidth: 420
        property int popupHeight: 540
        property int alertWidth: 380
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupCardColor: theme.colors.card
        property color popupCardBorderColor: theme.colors.cardBorder
        property color popupControlColor: theme.colors.control
        property color accentColor: theme.colors.accent
        property color textOnAccent: theme.colors.textOnAccent
        property color dividerColor: theme.colors.divider
        property real popupRadius: theme.popup.radius
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration

        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes

        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13

        property font popupSmallFont
        popupSmallFont.family: theme.popup.font.family
        popupSmallFont.pixelSize: 11

        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600

        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family

        // Optional declarative seed, used only when no saved store exists yet.
        // Each entry: { text, time: "HH:mm", repeat: "once|daily|weekdays|weekends|custom", days: [1,3,5] }
        // Example: [{ text: "喝水", time: "10:00", repeat: "daily" },
        //           { text: "站会", time: "09:30", repeat: "weekdays" }]
        property var reminders: []
    }

    readonly property Settings settings: Settings {
        theme: reminder.theme
    }

    implicitWidth: row.implicitWidth
    implicitHeight: settings.iconSize + 8

    // Mirrors of the shared state owned by ReminderBus; never assign directly.
    readonly property var reminders: Bus.ReminderBus.reminders
    readonly property var trash: Bus.ReminderBus.trash
    readonly property var fired: Bus.ReminderBus.fired
    readonly property var snoozes: Bus.ReminderBus.snoozes
    // One boolean per reminder: true while it has an unhandled alert.
    readonly property var unhandled: Bus.ReminderBus.unhandled
    readonly property var alertItems: Bus.ReminderBus.alertItems
    readonly property int alertSeq: Bus.ReminderBus.alertSeq
    onAlertSeqChanged: showAlert()
    onAlertItemsChanged: if (alertItems.length === 0) hideAlert()
    property bool trashVisible: false
    property var draft: ({})
    property int editingIndex: -1
    property bool formVisible: false
    property string formError: ""
    readonly property bool muted: Bus.ReminderBus.muted

    // Identifies this instance for leader election.
    readonly property string instanceId: makeId()
    property bool initialized: false
    readonly property bool isLeader: Bus.ReminderBus.leaderId === instanceId

    // Cache avoids re-parsing/reassigning state on every timer tick.
    property string lastMinute: ""
    property string lastDay: ""
    property int pollInterval: 300000
    property real soundUntil: 0

    readonly property string storeFile: dataFolder.file("reminder.json")
    readonly property int enabledCount: reminders.filter(r => r.enabled).length
    // One dot per user-defined reminder, no matter how many times it fired or was snoozed.
    readonly property int dueCount: Object.keys(reminder.unhandled || ({})).length
    readonly property int trashCount: trash.length
    readonly property string nextTime: {
        let best = ""
        for (const r of reminders) {
            if (!r.enabled || !r.time) continue
            if (best === "" || r.time < best) best = r.time
        }
        return best
    }

    DataFolder {
        id: dataFolder
    }

    function makeId(): string {
        return Date.now().toString(36) + "-" + Math.floor(Math.random() * 1e6).toString(36)
    }

    function ymd(date: date): string {
        return date.getFullYear() + "-" + String(date.getMonth() + 1).padStart(2, "0") + "-"
            + String(date.getDate()).padStart(2, "0")
    }

    function hhmm(date: date): string {
        return String(date.getHours()).padStart(2, "0") + ":" + String(date.getMinutes()).padStart(2, "0")
    }

    function normalize(source: var): var {
        const repeat = ["once", "daily", "weekdays", "weekends", "custom"].indexOf(source.repeat) >= 0
            ? source.repeat : "daily"
        const days = Array.isArray(source.days) ? source.days.map(Number).filter(d => d >= 0 && d <= 6) : []
        return {
            id: String(source.id || makeId()),
            text: String(source.text || ""),
            time: /^([01]\d|2[0-3]):[0-5]\d$/.test(source.time || "") ? source.time : "09:00",
            repeat: repeat,
            days: days,
            date: String(source.date || ymd(new Date())),
            enabled: source.enabled !== false,
            sound: source.sound !== false
        }
    }

    function normalizeTrashed(source: var): var {
        const entry = normalize(source)
        entry.deletedAt = Number(source.deletedAt) || Date.now()
        return entry
    }

    function trashDate(ms: var): string {
        return ymd(new Date(Number(ms) || Date.now()))
    }

    // Accepts the new flag map, or the legacy pending array from older stores.
    function normalizeUnhandled(source: var): var {
        const result = ({})
        if (Array.isArray(source)) {
            for (const item of source) {
                const id = item && (item.source || item.id || item.key)
                if (id) result[id] = true
            }
        } else if (source && typeof source === "object") {
            for (const id of Object.keys(source)) {
                if (source[id]) result[id] = true
            }
        }
        return result
    }

    function setUnhandled(store: var, ids: var, add: bool): bool {
        const next = Object.assign({}, store.unhandled)
        let changed = false
        for (const id of ids) {
            if (!id) continue
            if (add) {
                if (!next[id]) {
                    next[id] = true
                    changed = true
                }
            } else if (next[id]) {
                delete next[id]
                changed = true
            }
        }
        if (changed) store.unhandled = next
        return changed
    }

    function applyStoreData(data: var) {
        const seed = Array.isArray(settings.reminders) ? settings.reminders : []
        const source = Array.isArray(data.reminders) ? data.reminders : seed
        Bus.ReminderBus.update(function(store) {
            store.reminders = source.map(normalize)
            store.trash = (Array.isArray(data.trash) ? data.trash : []).map(normalizeTrashed)
            store.fired = (data.fired && typeof data.fired === "object" && !Array.isArray(data.fired)) ? data.fired : ({})
            store.snoozes = Array.isArray(data.snoozes) ? data.snoozes.filter(s => s && s.text && s.at) : []
            store.unhandled = normalizeUnhandled(data.unhandled !== undefined ? data.unhandled : data.pending)
            store.muted = data.muted === true
            return false
        })
        // Force the next check() to re-evaluate even within the current minute.
        lastMinute = ""
        lastDay = ""
    }

    function loadStore() {
        const info = Bus.ReminderBus.loadRaw(storeFile)
        if (info !== null) {
            let data = ({})
            if (info.raw) {
                try {
                    data = JSON.parse(info.raw) || ({})
                } catch (error) {
                    console.warn("Reminder: cannot parse store, using defaults", error)
                }
            }
            const needsMigration = data.unhandled === undefined && Array.isArray(data.pending)
            applyStoreData(data)
            if (!info.exists || needsMigration)
                Bus.ReminderBus.requestSave()
        }
        if (muted) stopSound()
        schedule()
    }

    function toggleMuted() {
        Bus.ReminderBus.update(function(store) {
            store.muted = !store.muted
        })
        if (muted) stopSound()
    }

    function playSoundOnce() {
        const file = String(reminder.settings.soundFile || "")
        if (file !== "")
            Notifier.playSound(file)
        else
            Notifier.playSound()
    }

    function stopSound() {
        soundTick.stop()
        Notifier.stopSound()
    }

    function startSound() {
        stopSound()
        if (!reminder.isLeader || reminder.muted || !settings.sound || settings.soundSeconds <= 0)
            return
        if (!alertItems.some(item => item.sound !== false))
            return
        soundUntil = Date.now() + settings.soundSeconds * 1000
        playSoundOnce()
        soundTick.start()
    }

    function showAlert() {
        if (alertItems.length === 0) return
        alertWindow.appear()
        // Only the leader rings, so multiple bars never stack the sound.
        startSound()
        if (settings.autoCloseSeconds > 0)
            autoClose.restart()
    }

    function matches(entry: var, now: date): bool {
        const day = now.getDay()
        switch (entry.repeat) {
        case "once":
            return entry.date === ymd(now)
        case "daily":
            return true
        case "weekdays":
            return day >= 1 && day <= 5
        case "weekends":
            return day === 0 || day === 6
        case "custom":
            return entry.days.indexOf(day) >= 0
        default:
            return false
        }
    }

    // Called once per day: past fire keys and expired trash can never be useful again.
    function pruneOldState(dayKey: string) {
        Bus.ReminderBus.update(function(store) {
            let changed = false
            const nextFired = Object.assign({}, store.fired)
            for (const key of Object.keys(nextFired)) {
                let date = ""
                for (const part of key.split("|")) {
                    if (/^\d{4}-\d{2}-\d{2}$/.test(part)) {
                        date = part
                        break
                    }
                }
                if (date !== "" && date < dayKey) {
                    delete nextFired[key]
                    changed = true
                }
            }
            const kept = store.trash.filter(item => item.deletedAt > Date.now() - reminder.settings.trashDays * 86400000)
            if (kept.length !== store.trash.length) {
                store.trash = kept
                changed = true
            }
            if (changed) store.fired = nextFired
            return changed
        })
    }

    // Milliseconds until the next snooze, reminder or midnight boundary.
    // The 50ms margin ensures the timer fires after (not just before) the due minute.
    function nextCheckDelay(now: date): int {
        const ms = now.getTime()
        let best = Number.MAX_SAFE_INTEGER
        for (const item of snoozes) {
            const delta = Number(item.at) - ms
            if (delta <= 0) return 250
            if (delta < best) best = delta
        }
        const dayKey = ymd(now)
        for (const entry of reminders) {
            if (!entry.enabled || !matches(entry, now)) continue
            if (fired[entry.id + "|" + dayKey + "|" + entry.time]) continue
            const parts = entry.time.split(":")
            const at = new Date(now.getFullYear(), now.getMonth(), now.getDate(),
                                Number(parts[0]), Number(parts[1]), 0, 0).getTime()
            const delta = at - ms
            if (delta <= 0) return 250
            if (delta < best) best = delta
        }
        const tomorrow = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1, 0, 0, 1, 0).getTime()
        best = Math.min(best, tomorrow - ms)
        return Math.max(250, Math.min(best + 50, Math.max(1000, settings.checkInterval)))
    }

    function schedule(now: date) {
        pollInterval = nextCheckDelay(now || new Date())
        tick.restart()
    }

    function check() {
        const now = new Date()
        const dayKey = ymd(now)
        if (dayKey !== lastDay) {
            lastDay = dayKey
            pruneOldState(dayKey)
        }

        const current = hhmm(now)
        const minuteChanged = current !== lastMinute
        lastMinute = current
        const due = []

        // Reminder times only need re-evaluation when the minute changes.
        Bus.ReminderBus.update(function(store) {
            let changed = false
            const nextFired = Object.assign({}, store.fired)
            const nextReminders = store.reminders.slice()
            if (minuteChanged) {
                for (let i = 0; i < nextReminders.length; i++) {
                    const entry = nextReminders[i]
                    if (!entry.enabled || entry.time !== current || !matches(entry, now))
                        continue
                    const key = entry.id + "|" + dayKey + "|" + current
                    if (nextFired[key])
                        continue
                    nextFired[key] = true
                    if (entry.repeat === "once")
                        nextReminders[i] = Object.assign({}, entry, { enabled: false })
                    due.push({ key: key, text: entry.text, time: current, source: entry.id, id: entry.id,
                               sound: entry.sound !== false })
                    changed = true
                }
            }

            const remaining = []
            for (const item of store.snoozes) {
                if (item.at <= now.getTime()) {
                    due.push({
                        key: "snooze-" + item.id,
                        text: item.text,
                        time: hhmm(new Date(item.at)),
                        source: item.source || "",
                        id: item.source || "",
                        sound: item.sound !== false
                    })
                    changed = true
                } else {
                    remaining.push(item)
                }
            }
            if (!changed) return false
            store.fired = nextFired
            store.reminders = nextReminders
            if (remaining.length !== store.snoozes.length)
                store.snoozes = remaining
            if (due.length > 0) {
                setUnhandled(store, due.map(item => item.source || item.id || item.key), true)
                store.alertItems = due
                store.alertSeq += 1
            }
            return true
        })

        schedule(now)
    }

    // Hides only this screen's alert window; the shared alert list is untouched.
    function hideAlert() {
        autoClose.stop()
        stopSound()
        if (alertWindow.visible)
            alertWindow.leave()
        else
            alertWindow.hide()
    }

    // Close the popup without acknowledging: the flag stays.
    function hidePopup(broadcast: bool) {
        if (broadcast && alertItems.length > 0)
            Bus.ReminderBus.alertItems = []
        hideAlert()
    }

    // Only an explicit acknowledgement clears the flags.
    function acknowledgeAlerts() {
        if (alertItems.length === 0) {
            hideAlert()
            return
        }
        const sources = alertItems.map(item => item.source || item.id).filter(s => s)
        Bus.ReminderBus.update(function(store) {
            const changed = setUnhandled(store, sources, false)
            store.alertItems = []
            return changed
        })
        hideAlert()
    }

    // The check button also acknowledges the popup and other screens.
    function acknowledgeEntry(id: string) {
        Bus.ReminderBus.update(function(store) {
            const next = store.alertItems.filter(item => (item.source || item.id) !== id)
            const removed = next.length !== store.alertItems.length
            const cleared = setUnhandled(store, [id], false)
            if (removed) store.alertItems = next
            return cleared
        })
    }

    function snoozeAlerts() {
        if (alertItems.length === 0) return
        const added = alertItems.map(item => ({
            id: makeId(),
            text: item.text,
            at: Date.now() + settings.snoozeMinutes * 60000,
            source: item.source || "",
            sound: item.sound !== false
        }))
        Bus.ReminderBus.update(function(store) {
            store.snoozes = store.snoozes.concat(added)
            store.alertItems = []
        })
        schedule()
        hideAlert()
    }

    function placeAlert() {
        let screen = null
        for (const candidate of Qt.application.screens) {
            if (candidate.name === bar.screenName) {
                screen = candidate
                break
            }
        }
        if (!screen) screen = reminder.Screen
        if (!screen) return
        alertWindow.x = Math.round(screen.virtualX + (screen.width - alertWindow.width) / 2)
        alertWindow.y = Math.round(screen.virtualY + 80)
    }

    function placeManager() {
        const start = reminder.mapToGlobal(0, 0)
        let px = edge === "left" ? start.x + reminder.width + settings.popupGap
            : edge === "right" ? start.x - manager.width - settings.popupGap
            : start.x + (reminder.width - manager.width) / 2
        let py = edge === "top" ? start.y + reminder.height + settings.popupGap
            : edge === "bottom" ? start.y - manager.height - settings.popupGap
            : start.y + (reminder.height - manager.height) / 2
        const screen = reminder.Screen
        if (screen) {
            px = Math.max(screen.virtualX + 8, Math.min(px, screen.virtualX + screen.width - manager.width - 8))
            py = Math.max(screen.virtualY + 8, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - manager.height - 8))
        }
        manager.x = Math.round(px)
        manager.y = Math.round(py)
    }

    function toggleManager() {
        if (manager.visible) {
            manager.close()
            return
        }
        formVisible = false
        formError = ""
        editingIndex = -1
        trashVisible = false
        draft = newDraft()
        placeManager()
        manager.open()
    }

    function repeatName(value: string): string {
        switch (value) {
        case "once": return "仅一次"
        case "daily": return "每天"
        case "weekdays": return "工作日"
        case "weekends": return "周末"
        case "custom": return "自定义"
        default: return "每天"
        }
    }

    function daysName(entry: var): string {
        const names = ["日", "一", "二", "三", "四", "五", "六"]
        return entry.days.slice().sort().map(d => "周" + names[d]).join(" ")
    }

    function newDraft(): var {
        return {
            id: "",
            text: "",
            time: hhmm(new Date(Date.now() + 60000)),
            repeat: "daily",
            days: [1, 2, 3, 4, 5],
            date: ymd(new Date()),
            enabled: true,
            sound: true
        }
    }

    function setDraft(key: string, value: var) {
        const next = Object.assign({}, draft)
        next[key] = value
        draft = next
        formError = ""
    }

    function beginAdd() {
        editingIndex = -1
        trashVisible = false
        draft = newDraft()
        formError = ""
        formVisible = true
    }

    function beginEdit(index: int) {
        if (index < 0 || index >= reminders.length) return
        const entry = reminders[index]
        editingIndex = index
        draft = {
            id: entry.id,
            text: entry.text,
            time: entry.time,
            repeat: entry.repeat,
            days: entry.days.slice(),
            date: entry.date,
            enabled: entry.enabled,
            sound: entry.sound !== false
        }
        formError = ""
        formVisible = true
    }

    function saveDraft() {
        const text = String(draft.text || "").trim()
        const time = String(draft.time || "").trim()
        const repeat = String(draft.repeat || "daily")
        if (text === "") {
            formError = "请输入提醒文字"
            return
        }
        if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(time)) {
            formError = "时间格式应为 HH:mm，例如 09:30"
            return
        }
        if (repeat === "custom" && (!draft.days || draft.days.length === 0)) {
            formError = "请至少选择一天"
            return
        }
        const entry = {
            id: draft.id || makeId(),
            text: text,
            time: time,
            repeat: repeat,
            days: repeat === "custom" ? draft.days.slice().sort() : [],
            date: draft.date || ymd(new Date()),
            enabled: draft.enabled !== false,
            sound: draft.sound !== false
        }
        Bus.ReminderBus.update(function(store) {
            const next = store.reminders.slice()
            if (editingIndex >= 0 && editingIndex < next.length)
                next[editingIndex] = entry
            else
                next.push(entry)
            store.reminders = next
            setUnhandled(store, [entry.id], false)
        })
        lastMinute = ""
        schedule()
        formVisible = false
        formError = ""
    }

    // X moves the reminder to the trash instead of deleting it permanently.
    function removeAt(index: int) {
        if (index < 0 || index >= reminders.length) return
        const entry = Object.assign({}, reminders[index], { deletedAt: Date.now() })
        Bus.ReminderBus.update(function(store) {
            store.trash = store.trash.concat([entry])
            store.reminders = store.reminders.filter((_, i) => i !== index)
            setUnhandled(store, [entry.id], false)
        })
        schedule()
        if (editingIndex === index) {
            editingIndex = -1
            formVisible = false
        }
    }

    function restoreTrashAt(index: int) {
        if (index < 0 || index >= trash.length) return
        const entry = normalize(trash[index])
        Bus.ReminderBus.update(function(store) {
            store.reminders = store.reminders.concat([entry])
            store.trash = store.trash.filter((_, i) => i !== index)
            setUnhandled(store, [entry.id], false)
        })
        lastMinute = ""
        schedule()
    }

    function purgeTrashAt(index: int) {
        if (index < 0 || index >= trash.length) return
        const entry = trash[index]
        Bus.ReminderBus.update(function(store) {
            store.trash = store.trash.filter((_, i) => i !== index)
            setUnhandled(store, [entry.id], false)
        })
    }

    function toggleAt(index: int) {
        if (index < 0 || index >= reminders.length) return
        Bus.ReminderBus.update(function(store) {
            const next = store.reminders.slice()
            const entry = Object.assign({}, next[index], { enabled: !next[index].enabled })
            next[index] = entry
            store.reminders = next
            setUnhandled(store, [entry.id], false)
        })
        lastMinute = ""
        schedule()
    }

    function toggleSoundAt(index: int) {
        if (index < 0 || index >= reminders.length) return
        Bus.ReminderBus.update(function(store) {
            const next = store.reminders.slice()
            const entry = Object.assign({}, next[index])
            entry.sound = entry.sound === false
            next[index] = entry
            store.reminders = next
        })
    }

    Connections {
        target: Bus.ReminderBus

        function onLeaderIdChanged() {
            if (!reminder.initialized) return
            tick.running = reminder.isLeader
            if (reminder.isLeader) reminder.check()
        }
    }

    Component.onCompleted: {
        // Always point the singleton's IO at a live instance context.
        Bus.ReminderBus.io = {
            exists: function(file) { return FileStore.exists(file) },
            read: function(file) { return FileStore.read(file) },
            write: function(file, raw) { return FileStore.write(file, raw) }
        }
        Bus.ReminderBus.join(instanceId)
        loadStore()
        initialized = true
        tick.running = isLeader
        if (isLeader) check()
    }

    Component.onDestruction: {
        Bus.ReminderBus.flush()
        Bus.ReminderBus.leave(instanceId)
        autoClose.stop()
        stopSound()
        alertWindow.hide()
        manager.hide()
    }

    // Only the leader polls; peers are driven by ReminderBus signals.
    Timer {
        id: tick
        interval: reminder.pollInterval
        repeat: true
        running: false
        onTriggered: reminder.check()
    }

    Timer {
        id: soundTick
        interval: Math.max(100, reminder.settings.soundInterval)
        repeat: true
        running: false
        onTriggered: {
            if (Date.now() >= reminder.soundUntil) {
                reminder.stopSound()
                return
            }
            reminder.playSoundOnce()
        }
    }

    Timer {
        id: autoClose
        interval: reminder.settings.autoCloseSeconds * 1000
        // Each instance has its own identical timer; no need to notify peers.
        onTriggered: reminder.hidePopup(false)
    }

    component PopupButton: Button {
        id: popupButton
        property string label: ""
        property bool accent: false
        signal triggered()

        Layout.preferredHeight: 28
        onClicked: popupButton.triggered()

        contentItem: Text {
            text: popupButton.label
            color: popupButton.accent ? reminder.settings.textOnAccent : reminder.settings.popupTextColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font: reminder.settings.popupFont
        }

        background: Rectangle {
            radius: 5
            color: popupButton.accent
                ? (popupButton.down ? Qt.darker(reminder.settings.accentColor, 1.2) : reminder.settings.accentColor)
                : reminder.settings.popupControlColor
            border.width: popupButton.accent ? 0 : 1
            border.color: reminder.settings.popupBorderColor
        }
    }

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4

        Item {
            id: iconBox
            width: reminder.settings.iconSize + 8
            height: reminder.settings.iconSize + 8

            Text {
                anchors.centerIn: parent
                text: reminder.settings.icon
                color: reminder.settings.textColor
                font: reminder.settings.iconFont
            }

            Rectangle {
                anchors.right: parent.right
                anchors.top: parent.top
                width: 14
                height: 14
                radius: 7
                visible: reminder.dueCount > 0
                color: reminder.settings.badgeColor

                Text {
                    anchors.centerIn: parent
                    text: reminder.dueCount > 9 ? "9+" : reminder.dueCount
                    color: reminder.settings.textOnAccent
                    font.pixelSize: 9
                    font.bold: true
                }
            }
        }
    }

    MouseArea {
        id: barArea
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: reminder.toggleManager()
    }

    ToolTip {
        visible: barArea.containsMouse
        text: reminder.enabledCount > 0
            ? `${reminder.enabledCount} 个提醒 · 下一个 ${reminder.nextTime}` : "提醒 · 点击设置"
        delay: 600
    }

    BackdropPopup {
        id: manager
        property real reveal: 0
        property bool popupReady: false

        anchor: reminder
        theme: reminder.theme
        pinned: false
        width: reminder.settings.popupWidth
        height: reminder.settings.popupHeight
        font: reminder.settings.popupFont
        backdropItem: surface
        enter: NumberAnimation {
            target: manager
            property: "reveal"
            to: 1
            duration: reminder.settings.popupOpenDuration
            easing.type: Easing.OutCubic
        }
        exit: NumberAnimation {
            target: manager
            property: "reveal"
            to: 0
            duration: reminder.settings.popupCloseDuration
            easing.type: Easing.InCubic
        }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                popupReady = false
            }
        }
        onHeightChanged: { if (visible) reminder.placeManager() }

        Timer {
            interval: 300
            repeat: false
            running: manager.visible
            onTriggered: manager.popupReady = true
        }

        Connections {
            target: manager.window
            function onActiveChanged() {
                if (!manager.window.active && manager.visible && manager.popupReady)
                    manager.hide()
            }
        }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: reminder.settings.popupRadius
            color: reminder.settings.popupColor
            border.width: 1
            border.color: reminder.settings.popupBorderColor
            opacity: manager.reveal
            scale: 0.85 + manager.reveal * 0.15
            transformOrigin: reminder.edge === "bottom" ? Item.Bottom : Item.Top

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: "提醒"
                        color: reminder.settings.popupTextColor
                        font: reminder.settings.popupTitleFont
                    }

                    Text {
                        text: "\ue711"
                        color: reminder.settings.popupSecondaryTextColor
                        font.family: reminder.settings.popupIconFont.family
                        font.pixelSize: 14

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: manager.close()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: reminder.settings.dividerColor
                }

                // Add / edit form
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: reminder.formVisible
                    spacing: 6

                    Text {
                        text: reminder.editingIndex >= 0 ? "编辑提醒" : "添加提醒"
                        color: reminder.settings.popupTextColor
                        font: reminder.settings.popupFont
                    }

                    TextField {
                        id: textField
                        Layout.fillWidth: true
                        placeholderText: "提醒文字"
                        text: reminder.draft.text || ""
                        color: reminder.settings.popupTextColor
                        placeholderTextColor: reminder.settings.popupSecondaryTextColor
                        selectedTextColor: reminder.settings.textOnAccent
                        selectionColor: reminder.settings.accentColor
                        onTextChanged: {
                            if (reminder.draft.text !== text)
                                reminder.setDraft("text", text)
                        }
                        background: Rectangle {
                            radius: 5
                            color: reminder.settings.popupControlColor
                            border.width: 1
                            border.color: reminder.settings.popupBorderColor
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        TextField {
                            id: timeField
                            Layout.preferredWidth: 92
                            placeholderText: "HH:mm"
                            maximumLength: 5
                            text: reminder.draft.time || ""
                            color: reminder.settings.popupTextColor
                            placeholderTextColor: reminder.settings.popupSecondaryTextColor
                            selectedTextColor: reminder.settings.textOnAccent
                            selectionColor: reminder.settings.accentColor
                            onTextChanged: {
                                if (reminder.draft.time !== text)
                                    reminder.setDraft("time", text)
                            }
                            background: Rectangle {
                                radius: 5
                                color: reminder.settings.popupControlColor
                                border.width: 1
                                border.color: reminder.settings.popupBorderColor
                            }
                        }

                        ComboBox {
                            id: repeatBox
                            Layout.fillWidth: true
                            model: [
                                { value: "once", label: "仅一次" },
                                { value: "daily", label: "每天" },
                                { value: "weekdays", label: "工作日" },
                                { value: "weekends", label: "周末" },
                                { value: "custom", label: "自定义" }
                            ]
                            textRole: "label"
                            currentIndex: {
                                const values = ["once", "daily", "weekdays", "weekends", "custom"]
                                const index = values.indexOf(reminder.draft.repeat)
                                return index >= 0 ? index : 1
                            }
                            onActivated: index => {
                                const values = ["once", "daily", "weekdays", "weekends", "custom"]
                                reminder.setDraft("repeat", values[index])
                            }
                            contentItem: Text {
                                text: repeatBox.displayText
                                color: reminder.settings.popupTextColor
                                font: reminder.settings.popupFont
                                verticalAlignment: Text.AlignVCenter
                                leftPadding: 10
                                elide: Text.ElideRight
                            }
                            background: Rectangle {
                                radius: 5
                                color: reminder.settings.popupControlColor
                                border.width: 1
                                border.color: reminder.settings.popupBorderColor
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 26
                        visible: reminder.draft.repeat === "custom"
                        spacing: 4

                        Repeater {
                            model: ["日", "一", "二", "三", "四", "五", "六"]

                            delegate: Button {
                                id: dayButton
                                required property int index
                                required property string modelData

                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 26
                                checkable: true
                                checked: (reminder.draft.days || []).indexOf(index) >= 0
                                onToggled: {
                                    const days = (reminder.draft.days || []).slice()
                                    const position = days.indexOf(index)
                                    if (checked === (position >= 0))
                                        return
                                    if (checked)
                                        days.push(index)
                                    else
                                        days.splice(position, 1)
                                    reminder.setDraft("days", days)
                                }
                                contentItem: Text {
                                    text: dayButton.modelData
                                    color: dayButton.checked ? reminder.settings.textOnAccent : reminder.settings.popupTextColor
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    font: reminder.settings.popupFont
                                }
                                background: Rectangle {
                                    radius: 5
                                    color: dayButton.checked ? reminder.settings.accentColor : reminder.settings.popupControlColor
                                    border.width: 1
                                    border.color: dayButton.checked ? reminder.settings.accentColor : reminder.settings.popupBorderColor
                                }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                        }
                    }

                    CheckBox {
                        Layout.fillWidth: true
                        text: "响铃"
                        checked: reminder.draft.sound !== false
                        onToggled: reminder.setDraft("sound", checked)
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: reminder.formError !== ""
                        text: reminder.formError
                        color: reminder.theme.colors.critical
                        font: reminder.settings.popupSmallFont
                        wrapMode: Text.Wrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Item {
                            Layout.fillWidth: true
                        }

                        PopupButton {
                            label: "取消"
                            onTriggered: {
                                reminder.formVisible = false
                                reminder.formError = ""
                            }
                        }

                        PopupButton {
                            label: "保存"
                            accent: true
                            onTriggered: reminder.saveDraft()
                        }
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentHeight: reminder.trashVisible ? trashColumn.implicitHeight : listColumn.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    Column {
                        id: listColumn
                        visible: !reminder.trashVisible
                        width: parent.width
                        spacing: 6

                        Text {
                            visible: reminder.reminders.length === 0 && !reminder.formVisible
                            width: listColumn.width
                            text: "还没有提醒，点击“添加提醒”创建。"
                            color: reminder.settings.popupSecondaryTextColor
                            font: reminder.settings.popupFont
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Repeater {
                            model: reminder.reminders

                            delegate: Rectangle {
                                required property var modelData
                                required property int index

                                width: listColumn.width
                                height: itemRow.implicitHeight + 12
                                radius: 6
                                color: reminder.settings.popupCardColor
                                border.width: 1
                                border.color: reminder.settings.popupCardBorderColor
                                opacity: modelData.enabled ? 1 : 0.5

                                RowLayout {
                                    id: itemRow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    CheckBox {
                                        checked: modelData.enabled
                                        onToggled: reminder.toggleAt(index)
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.text
                                            color: reminder.settings.popupTextColor
                                            font: reminder.settings.popupFont
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.time + "  ·  " + reminder.repeatName(modelData.repeat)
                                                + (modelData.repeat === "custom" ? " " + reminder.daysName(modelData) : "")
                                            color: reminder.settings.popupSecondaryTextColor
                                            font: reminder.settings.popupSmallFont
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Text {
                                        text: "\uea8f"
                                        color: modelData.sound !== false
                                            ? reminder.settings.accentColor : reminder.settings.popupSecondaryTextColor
                                        opacity: modelData.sound !== false ? 1 : 0.35
                                        font.family: reminder.settings.popupIconFont.family
                                        font.pixelSize: 13

                                        ToolTip.text: modelData.sound !== false ? "触发时响铃（点击静音）" : "触发时不响铃（点击开启）"
                                        ToolTip.visible: soundHintMouse.containsMouse
                                        ToolTip.delay: 400

                                        MouseArea {
                                            id: soundHintMouse
                                            anchors.fill: parent
                                            anchors.margins: -5
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: reminder.toggleSoundAt(index)
                                        }
                                    }

                                    Text {
                                        id: checkButton
                                        Layout.leftMargin: 3
                                        visible: !!(reminder.unhandled && reminder.unhandled[modelData.id])
                                        text: "\ue930"
                                        color: reminder.settings.accentColor
                                        font.family: reminder.settings.popupIconFont.family
                                        font.pixelSize: 14

                                        ToolTip.text: "消除提醒"
                                        ToolTip.visible: checkMouse.containsMouse
                                        ToolTip.delay: 400

                                        MouseArea {
                                            id: checkMouse
                                            anchors.fill: parent
                                            anchors.margins: -5
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: reminder.acknowledgeEntry(modelData.id)
                                        }
                                    }

                                    Text {
                                        Layout.leftMargin: 3
                                        text: "\ue70f"
                                        color: reminder.settings.popupSecondaryTextColor
                                        font.family: reminder.settings.popupIconFont.family
                                        font.pixelSize: 13

                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -5
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: reminder.beginEdit(index)
                                        }
                                    }

                                    Text {
                                        Layout.leftMargin: 3
                                        text: "\ue711"
                                        color: reminder.settings.popupSecondaryTextColor
                                        font.family: reminder.settings.popupIconFont.family
                                        font.pixelSize: 13

                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -5
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: reminder.removeAt(index)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        id: trashColumn
                        visible: reminder.trashVisible
                        width: parent.width
                        spacing: 6

                        Text {
                            visible: reminder.trash.length === 0
                            width: trashColumn.width
                            text: "回收站是空的。"
                            color: reminder.settings.popupSecondaryTextColor
                            font: reminder.settings.popupFont
                            wrapMode: Text.Wrap
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Repeater {
                            model: reminder.trash

                            delegate: Rectangle {
                                required property var modelData
                                required property int index

                                width: trashColumn.width
                                height: trashRow.implicitHeight + 12
                                radius: 6
                                color: reminder.settings.popupCardColor
                                border.width: 1
                                border.color: reminder.settings.popupCardBorderColor

                                RowLayout {
                                    id: trashRow
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 4

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.text
                                            color: reminder.settings.popupTextColor
                                            font: reminder.settings.popupFont
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.time + "  ·  " + reminder.repeatName(modelData.repeat)
                                                + "  ·  删除于 " + reminder.trashDate(modelData.deletedAt)
                                            color: reminder.settings.popupSecondaryTextColor
                                            font: reminder.settings.popupSmallFont
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Item {
                                        Layout.preferredWidth: 44
                                        Layout.preferredHeight: 26

                                        Text {
                                            anchors.centerIn: parent
                                            text: "恢复"
                                            color: reminder.settings.accentColor
                                            font: reminder.settings.popupSmallFont
                                        }

                                        MouseArea {
                                            id: restoreMouse
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: reminder.restoreTrashAt(index)
                                        }

                                        ToolTip.text: "恢复提醒"
                                        ToolTip.visible: restoreMouse.containsMouse
                                        ToolTip.delay: 400
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 14
                                        color: reminder.settings.dividerColor
                                    }

                                    Item {
                                        Layout.preferredWidth: 26
                                        Layout.preferredHeight: 26

                                        Text {
                                            anchors.centerIn: parent
                                            text: "\ue711"
                                            color: reminder.settings.badgeColor
                                            font.family: reminder.settings.popupIconFont.family
                                            font.pixelSize: 13
                                        }

                                        MouseArea {
                                            id: purgeMouse
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: reminder.purgeTrashAt(index)
                                        }

                                        ToolTip.text: "彻底删除"
                                        ToolTip.visible: purgeMouse.containsMouse
                                        ToolTip.delay: 400
                                    }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    PopupButton {
                        label: reminder.formVisible ? "返回列表" : "+ 添加提醒"
                        accent: true
                        onTriggered: {
                            reminder.trashVisible = false
                            if (reminder.formVisible) {
                                reminder.formVisible = false
                                reminder.formError = ""
                            } else {
                                reminder.beginAdd()
                            }
                        }
                    }

                    PopupButton {
                        label: reminder.trashVisible ? "返回列表" : "回收站 (" + reminder.trashCount + ")"
                        onTriggered: {
                            reminder.formVisible = false
                            reminder.formError = ""
                            reminder.trashVisible = !reminder.trashVisible
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Item {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28

                        Rectangle {
                            anchors.fill: parent
                            radius: 5
                            color: muteArea.containsMouse ? reminder.settings.popupControlColor : "transparent"
                            border.width: muteArea.containsMouse ? 1 : 0
                            border.color: reminder.settings.popupBorderColor
                        }

                        Text {
                            anchors.centerIn: parent
                            text: reminder.muted ? "\ue74f" : "\ue767"
                            color: reminder.muted ? reminder.settings.badgeColor : reminder.settings.popupTextColor
                            font.family: reminder.settings.popupIconFont.family
                            font.pixelSize: 14
                        }

                        ToolTip.text: reminder.muted ? "取消全局静音" : "全局静音"
                        ToolTip.visible: muteArea.containsMouse
                        ToolTip.delay: 400

                        MouseArea {
                            id: muteArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: reminder.toggleMuted()
                        }
                    }
                }
            }
        }
    }

    Window {
        id: alertWindow
        property real reveal: 0

        function appear() {
            reveal = 0
            reminder.placeAlert()
            show()
            fade.to = 1
            fade.restart()
        }

        function leave() {
            fade.to = 0
            fade.restart()
        }

        transientParent: null
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
            | Qt.WindowDoesNotAcceptFocus
        color: "transparent"
        width: reminder.settings.alertWidth
        height: alertColumn.implicitHeight + 32

        onClosing: event => {
            event.accepted = false
            reminder.hidePopup(true)
        }
        onVisibleChanged: {
            if (!visible) {
                autoClose.stop()
                reveal = 0
            }
        }

        NumberAnimation {
            id: fade
            target: alertWindow
            property: "reveal"
            duration: to === 1 ? reminder.settings.popupOpenDuration : reminder.settings.popupCloseDuration
            easing.type: to === 1 ? Easing.OutCubic : Easing.InCubic
            onFinished: { if (to === 0) alertWindow.hide() }
        }

        Rectangle {
            anchors.fill: parent
            radius: reminder.settings.popupRadius
            color: reminder.settings.popupColor
            border.width: 1
            border.color: reminder.settings.popupBorderColor
            opacity: alertWindow.reveal
            scale: 0.85 + alertWindow.reveal * 0.15
            transformOrigin: reminder.edge === "bottom" ? Item.Bottom : Item.Top

            ColumnLayout {
                id: alertColumn
                x: 16
                y: 16
                width: alertWindow.width - 32
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "\uea8f"
                        color: reminder.settings.accentColor
                        font.family: reminder.settings.popupIconFont.family
                        font.pixelSize: 20
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "提醒"
                        color: reminder.settings.popupTextColor
                        font: reminder.settings.popupTitleFont
                    }

                    Text {
                        text: "\ue711"
                        color: reminder.settings.popupSecondaryTextColor
                        font.family: reminder.settings.popupIconFont.family
                        font.pixelSize: 14

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: reminder.hidePopup(true)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: reminder.settings.dividerColor
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(200, alertList.implicitHeight)
                    clip: true
                    contentHeight: alertList.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    Column {
                        id: alertList
                        width: parent.width
                        spacing: 8

                        Repeater {
                            model: reminder.alertItems

                            delegate: Rectangle {
                                required property var modelData

                                width: alertList.width
                                height: alertBody.implicitHeight + 16
                                radius: 6
                                color: reminder.settings.popupCardColor
                                border.width: 1
                                border.color: reminder.settings.popupCardBorderColor

                                Text {
                                    id: alertBody
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 8
                                    text: modelData.text
                                    color: reminder.settings.popupTextColor
                                    font: reminder.settings.popupFont
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Item {
                        Layout.fillWidth: true
                    }

                    PopupButton {
                        label: "稍后 " + reminder.settings.snoozeMinutes + " 分钟"
                        onTriggered: reminder.snoozeAlerts()
                    }

                    PopupButton {
                        label: "知道了"
                        accent: true
                        onTriggered: reminder.acknowledgeAlerts()
                    }
                }
            }
        }

        Shortcut {
            sequence: "Escape"
            enabled: alertWindow.visible
            onActivated: reminder.hidePopup(true)
        }
    }
}
