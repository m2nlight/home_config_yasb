pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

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
        // Idle poll rate; check() drops to 1s while a reminder/snooze is near.
        property int checkInterval: 5000
        property int snoozeMinutes: 5
        property bool playSound: false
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

    property var reminders: []
    property var trash: []
    property var fired: ({})
    property var snoozes: []
    // One boolean per reminder: true while it has an unhandled alert.
    property var unhandled: ({})
    property var alertItems: []
    property bool trashVisible: false
    property string seenBatch: ""
    property string seenAction: ""
    property var draft: ({})
    property int editingIndex: -1
    property bool formVisible: false
    property string formError: ""

    // Caches avoid re-parsing/reassigning state on every timer tick.
    property string storeRawCache: ""
    property string syncRawCache: ""
    property var syncCache: null
    property string lastMinute: ""
    property string lastDay: ""
    property int pollInterval: 5000

    readonly property string storeFile: dataFolder.file("reminder.json")
    readonly property string syncFile: dataFolder.file("sync.json")
    // One bar per screen, so a single screen means no other instance to sync with.
    readonly property bool soloInstance: Qt.application.screens.length <= 1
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
            enabled: source.enabled !== false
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

    function addUnhandled(ids: var) {
        const next = Object.assign({}, unhandled)
        for (const id of ids) {
            if (id) next[id] = true
        }
        unhandled = next
    }

    function dropUnhandled(ids: var) {
        const next = Object.assign({}, unhandled)
        for (const id of ids) {
            if (id) delete next[id]
        }
        unhandled = next
    }

    function loadStore() {
        let data = ({})
        const exists = FileStore.exists(storeFile)
        if (exists) {
            const raw = FileStore.read(storeFile) || ""
            storeRawCache = raw
            if (raw) {
                try {
                    data = JSON.parse(raw) || ({})
                } catch (error) {
                    console.warn("Reminder: cannot parse store, using defaults", error)
                }
            }
        }
        const seed = Array.isArray(settings.reminders) ? settings.reminders : []
        const source = Array.isArray(data.reminders) ? data.reminders : seed
        reminders = source.map(normalize)
        trash = (Array.isArray(data.trash) ? data.trash : []).map(normalizeTrashed)
        fired = (data.fired && typeof data.fired === "object" && !Array.isArray(data.fired)) ? data.fired : ({})
        snoozes = Array.isArray(data.snoozes) ? data.snoozes.filter(s => s && s.text && s.at) : []
        const needsMigration = data.unhandled === undefined && Array.isArray(data.pending)
        unhandled = normalizeUnhandled(data.unhandled !== undefined ? data.unhandled : data.pending)
        lastMinute = ""
        lastDay = ""
        if (!exists || needsMigration)
            saveStore()
    }

    function saveStore() {
        const raw = JSON.stringify({
            reminders: reminders,
            trash: trash,
            fired: fired,
            snoozes: snoozes,
            unhandled: unhandled
        }, null, 2)
        if (!FileStore.write(storeFile, raw)) {
            console.warn("Reminder: cannot write", storeFile)
            return
        }
        storeRawCache = raw
    }

    // Shared state across widget instances; skip parse and reassignment when unchanged.
    function refreshShared() {
        if (!FileStore.exists(storeFile)) return
        const raw = FileStore.read(storeFile) || ""
        if (raw === storeRawCache) return
        storeRawCache = raw
        let data
        try {
            data = JSON.parse(raw) || ({})
        } catch (error) {
            console.warn("Reminder: cannot refresh shared state", error)
            return
        }
        if (data.fired && typeof data.fired === "object" && !Array.isArray(data.fired))
            fired = data.fired
        if (Array.isArray(data.snoozes))
            snoozes = data.snoozes
        if (data.unhandled !== undefined || Array.isArray(data.pending))
            unhandled = normalizeUnhandled(data.unhandled !== undefined ? data.unhandled : data.pending)
    }

    function readSync(): var {
        if (!FileStore.exists(syncFile)) return null
        const raw = FileStore.read(syncFile) || ""
        if (raw === syncRawCache) return syncCache
        syncRawCache = raw
        try {
            syncCache = JSON.parse(raw) || null
        } catch (error) {
            console.warn("Reminder: cannot read sync", error)
            syncCache = null
        }
        return syncCache
    }

    function writeSync(batch: string, items: var, action: string) {
        const payload = { batch: batch, items: items, action: action, ts: Date.now() }
        const raw = JSON.stringify(payload)
        if (!FileStore.write(syncFile, raw)) {
            console.warn("Reminder: cannot write sync", syncFile)
            return
        }
        syncRawCache = raw
        syncCache = payload
    }

    function showAlert() {
        if (alertItems.length === 0) return
        placeAlert()
        alertWindow.show()
        alertWindow.requestActivate()
        if (settings.playSound)
            Notifier.playSound()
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
        let changed = false
        for (const key of Object.keys(fired)) {
            let date = ""
            for (const part of key.split("|")) {
                if (/^\d{4}-\d{2}-\d{2}$/.test(part)) {
                    date = part
                    break
                }
            }
            if (date !== "" && date < dayKey) {
                delete fired[key]
                changed = true
            }
        }
        const kept = trash.filter(item => item.deletedAt > Date.now() - reminder.settings.trashDays * 86400000)
        if (kept.length !== trash.length) {
            trash = kept
            changed = true
        }
        if (changed) saveStore()
    }

    // True while a reminder or snooze is due within the next minute.
    function isNearEvent(now: date): bool {
        const ms = now.getTime()
        for (const item of snoozes) {
            if (item.at >= ms && item.at - ms <= 60000) return true
        }
        const current = hhmm(now)
        const nextMinute = hhmm(new Date(ms + 60000))
        const dayKey = ymd(now)
        for (const entry of reminders) {
            if (!entry.enabled || !matches(entry, now)) continue
            if (fired[entry.id + "|" + dayKey + "|" + entry.time]) continue
            if (entry.time === current || entry.time === nextMinute) return true
        }
        return false
    }

    function check() {
        // With one screen there is no peer instance, so shared files never change.
        if (!soloInstance) refreshShared()

        const now = new Date()
        pollInterval = isNearEvent(now) ? 1000 : settings.checkInterval
        const dayKey = ymd(now)
        if (dayKey !== lastDay) {
            lastDay = dayKey
            pruneOldState(dayKey)
        }

        if (!soloInstance) {
            const sync = readSync()
            if (sync) {
                if (sync.batch && sync.batch !== seenBatch && !sync.action) {
                    seenBatch = sync.batch
                    seenAction = ""
                    alertItems = Array.isArray(sync.items) ? sync.items : []
                    showAlert()
                }
                if (sync.action && sync.action !== seenAction) {
                    seenAction = sync.action
                    hideAlert()
                }
            }
        }

        const current = hhmm(now)
        const minuteChanged = current !== lastMinute
        lastMinute = current
        const due = []
        let remindersChanged = false

        // Reminder times only need re-evaluation when the minute changes.
        if (minuteChanged) {
            for (const entry of reminders) {
                if (!entry.enabled || entry.time !== current || !matches(entry, now))
                    continue
                const key = entry.id + "|" + dayKey + "|" + current
                if (fired[key])
                    continue
                fired[key] = true
                if (entry.repeat === "once")
                    entry.enabled = false
                due.push({ key: key, text: entry.text, time: current, source: entry.id, id: entry.id })
                remindersChanged = true
            }
        }

        let snoozesChanged = false
        if (snoozes.length > 0) {
            const remaining = []
            for (const item of snoozes) {
                if (item.at <= now.getTime()) {
                    due.push({
                        key: "snooze-" + item.id,
                        text: item.text,
                        time: hhmm(new Date(item.at)),
                        source: item.source || "",
                        id: item.source || ""
                    })
                    snoozesChanged = true
                } else {
                    remaining.push(item)
                }
            }
            if (snoozesChanged) snoozes = remaining
        }

        if (due.length > 0)
            addUnhandled(due.map(item => item.source || item.id || item.key))
        if (remindersChanged || snoozesChanged || due.length > 0) {
            if (remindersChanged) reminders = reminders.slice()
            saveStore()
        }
        if (due.length > 0) {
            const batch = makeId()
            writeSync(batch, due, "")
            seenBatch = batch
            seenAction = ""
            alertItems = due
            showAlert()
        }
    }

    function hideAlert() {
        autoClose.stop()
        alertWindow.hide()
        alertItems = []
    }

    // Close the popup without acknowledging: the flag stays.
    function hidePopup(broadcast: bool) {
        if (broadcast && seenBatch !== "" && alertItems.length > 0) {
            writeSync(seenBatch, alertItems, "hide")
            seenAction = "hide"
        }
        hideAlert()
    }

    // Only an explicit acknowledgement clears the flags.
    function acknowledgeAlerts(broadcast: bool) {
        if (alertItems.length === 0) {
            hideAlert()
            return
        }
        const sources = alertItems.map(item => item.source || item.id).filter(s => s)
        if (sources.length > 0) {
            dropUnhandled(sources)
            saveStore()
        }
        if (broadcast && seenBatch !== "") {
            writeSync(seenBatch, alertItems, "ack")
            seenAction = "ack"
        }
        hideAlert()
    }

    // Drop only this reminder's count flag; popup and sync state are untouched.
    function clearRecord(id: string) {
        if (unhandled[id]) dropUnhandled([id])
    }

    // The check button also acknowledges the popup and other screens.
    function acknowledgeEntry(id: string) {
        clearRecord(id)
        const cleared = alertItems.filter(item => item.source === id)
        alertItems = alertItems.filter(item => item.source !== id)
        saveStore()
        if (cleared.length > 0) {
            writeSync(seenBatch, cleared, "ack")
            seenAction = "ack"
        }
        if (alertItems.length === 0) hideAlert()
    }

    function snoozeAlerts(broadcast: bool) {
        if (alertItems.length === 0) return
        for (const item of alertItems) {
            snoozes.push({
                id: makeId(),
                text: item.text,
                at: Date.now() + settings.snoozeMinutes * 60000,
                source: item.source || ""
            })
        }
        saveStore()
        if (broadcast && seenBatch !== "") {
            writeSync(seenBatch, alertItems, "hide")
            seenAction = "hide"
        }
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
            enabled: true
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
            enabled: entry.enabled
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
            enabled: draft.enabled !== false
        }
        if (editingIndex >= 0 && editingIndex < reminders.length)
            reminders[editingIndex] = entry
        else
            reminders.push(entry)
        reminders = reminders.slice()
        lastMinute = ""
        clearRecord(entry.id)
        saveStore()
        formVisible = false
        formError = ""
    }

    // X moves the reminder to the trash instead of deleting it permanently.
    function removeAt(index: int) {
        if (index < 0 || index >= reminders.length) return
        const entry = Object.assign({}, reminders[index], { deletedAt: Date.now() })
        trash.push(entry)
        reminders.splice(index, 1)
        reminders = reminders.slice()
        trash = trash.slice()
        clearRecord(entry.id)
        saveStore()
        if (editingIndex === index) {
            editingIndex = -1
            formVisible = false
        }
    }

    function restoreTrashAt(index: int) {
        if (index < 0 || index >= trash.length) return
        const entry = normalize(trash[index])
        reminders.push(entry)
        trash.splice(index, 1)
        reminders = reminders.slice()
        trash = trash.slice()
        lastMinute = ""
        clearRecord(entry.id)
        saveStore()
    }

    function purgeTrashAt(index: int) {
        if (index < 0 || index >= trash.length) return
        const entry = trash[index]
        trash.splice(index, 1)
        trash = trash.slice()
        clearRecord(entry.id)
        saveStore()
    }

    function toggleAt(index: int) {
        if (index < 0 || index >= reminders.length) return
        const entry = Object.assign({}, reminders[index])
        entry.enabled = !entry.enabled
        reminders[index] = entry
        reminders = reminders.slice()
        lastMinute = ""
        clearRecord(entry.id)
        saveStore()
    }

    Component.onCompleted: {
        loadStore()
        const sync = readSync()
        if (sync) {
            seenAction = sync.action || ""
            seenBatch = seenAction === "" ? "" : (sync.batch || "")
        }
        check()
    }

    Component.onDestruction: {
        autoClose.stop()
        alertWindow.hide()
        manager.hide()
    }

    Timer {
        id: tick
        interval: reminder.pollInterval
        repeat: true
        running: true
        onTriggered: reminder.check()
    }

    Timer {
        id: autoClose
        interval: reminder.settings.autoCloseSeconds * 1000
        onTriggered: reminder.hidePopup(true)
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
                                        id: checkButton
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
                }
            }
        }
    }

    Window {
        id: alertWindow
        transientParent: null
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
        color: "transparent"
        width: reminder.settings.alertWidth
        height: alertColumn.implicitHeight + 32

        onClosing: event => {
            event.accepted = false
            reminder.hidePopup(true)
        }
        onVisibleChanged: { if (!visible) autoClose.stop() }

        Rectangle {
            anchors.fill: parent
            radius: reminder.settings.popupRadius
            color: reminder.settings.popupColor
            border.width: 1
            border.color: reminder.settings.popupBorderColor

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
                        onTriggered: reminder.snoozeAlerts(true)
                    }

                    PopupButton {
                        label: "知道了"
                        accent: true
                        onTriggered: reminder.acknowledgeAlerts(true)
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
