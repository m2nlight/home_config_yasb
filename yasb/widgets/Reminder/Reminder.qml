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
        property int checkInterval: 1000
        property int snoozeMinutes: 5
        property bool playSound: false
        property int autoCloseSeconds: 0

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
    property var fired: ({})
    property var snoozes: []
    property var pending: []
    property var alertItems: []
    property string seenBatch: ""
    property string seenAction: ""
    property var draft: ({})
    property int editingIndex: -1
    property bool formVisible: false
    property string formError: ""

    readonly property string storeFile: dataFolder.file("reminder.json")
    readonly property string syncFile: dataFolder.file("sync.json")
    readonly property int enabledCount: reminders.filter(r => r.enabled).length
    readonly property int dueCount: pending.length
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

    function loadStore() {
        let data = ({})
        const exists = FileStore.exists(storeFile)
        if (exists) {
            const raw = FileStore.read(storeFile)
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
        fired = (data.fired && typeof data.fired === "object" && !Array.isArray(data.fired)) ? data.fired : ({})
        snoozes = Array.isArray(data.snoozes) ? data.snoozes.filter(s => s && s.text && s.at) : []
        pending = Array.isArray(data.pending) ? data.pending : []
        if (!exists)
            saveStore()
    }

    function saveStore() {
        if (!FileStore.write(storeFile, JSON.stringify({
            reminders: reminders,
            fired: fired,
            snoozes: snoozes,
            pending: pending
        }, null, 2)))
            console.warn("Reminder: cannot write", storeFile)
    }

    // Shared state across the widget instances on every screen.
    function refreshShared() {
        if (!FileStore.exists(storeFile)) return
        try {
            const data = JSON.parse(FileStore.read(storeFile) || "{}") || ({})
            if (data.fired && typeof data.fired === "object" && !Array.isArray(data.fired))
                fired = data.fired
            if (Array.isArray(data.snoozes))
                snoozes = data.snoozes
            if (Array.isArray(data.pending))
                pending = data.pending
        } catch (error) {
            console.warn("Reminder: cannot refresh shared state", error)
        }
    }

    function readSync(): var {
        if (!FileStore.exists(syncFile)) return null
        try {
            return JSON.parse(FileStore.read(syncFile) || "null")
        } catch (error) {
            console.warn("Reminder: cannot read sync", error)
            return null
        }
    }

    function writeSync(batch: string, items: var, action: string) {
        if (!FileStore.write(syncFile, JSON.stringify({
            batch: batch,
            items: items,
            action: action,
            ts: Date.now()
        }))) {
            console.warn("Reminder: cannot write sync", syncFile)
        }
    }

    function showAlert() {
        if (alertItems.length === 0) return
        placeAlert()
        alertWindow.show()
        alertWindow.requestActivate()
        if (settings.playSound)
            Notifier.playSound()
        if (settings.autoCloseSeconds > 0)
            autoClose.start()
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

    function check() {
        refreshShared()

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

        const now = new Date()
        const current = hhmm(now)
        const dayKey = ymd(now)
        const due = []
        let changed = false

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
            changed = true
        }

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
                changed = true
            } else {
                remaining.push(item)
            }
        }
        snoozes = remaining

        if (changed) {
            reminders = reminders.slice()
            saveStore()
        }
        if (due.length > 0) {
            for (const item of due) {
                if (!pending.some(p => p.key === item.key))
                    pending.push(item)
            }
            saveStore()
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

    // Close the popup without acknowledging: the pending count stays.
    function hidePopup(broadcast: bool) {
        if (broadcast && seenBatch !== "" && alertItems.length > 0) {
            writeSync(seenBatch, alertItems, "hide")
            seenAction = "hide"
        }
        hideAlert()
    }

    // Only an explicit acknowledgement removes entries from the pending count.
    function acknowledgeAlerts(broadcast: bool) {
        if (alertItems.length === 0) {
            hideAlert()
            return
        }
        const keys = alertItems.map(item => item.key).filter(k => k)
        if (keys.length > 0) {
            pending = pending.filter(p => keys.indexOf(p.key) < 0)
            saveStore()
        }
        if (broadcast && seenBatch !== "") {
            writeSync(seenBatch, alertItems, "ack")
            seenAction = "ack"
        }
        hideAlert()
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
        saveStore()
        formVisible = false
        formError = ""
    }

    function removeAt(index: int) {
        if (index < 0 || index >= reminders.length) return
        reminders.splice(index, 1)
        reminders = reminders.slice()
        saveStore()
        if (editingIndex === index) {
            editingIndex = -1
            formVisible = false
        }
    }

    function toggleAt(index: int) {
        if (index < 0 || index >= reminders.length) return
        const entry = Object.assign({}, reminders[index])
        entry.enabled = !entry.enabled
        reminders[index] = entry
        reminders = reminders.slice()
        const cleared = pending.filter(p => p.source === entry.id)
        if (cleared.length > 0) {
            pending = pending.filter(p => p.source !== entry.id)
            saveStore()
            writeSync(seenBatch, cleared, "ack")
            seenAction = "ack"
        } else {
            saveStore()
        }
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
        interval: reminder.settings.checkInterval
        repeat: true
        running: true
        onTriggered: reminder.check()
    }

    Timer {
        id: autoClose
        interval: reminder.settings.autoCloseSeconds * 1000
        onTriggered: reminder.hidePopup(true)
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

                        Button {
                            id: cancelButton
                            Layout.preferredHeight: 28
                            text: "取消"
                            onClicked: {
                                reminder.formVisible = false
                                reminder.formError = ""
                            }
                            contentItem: Text {
                                text: cancelButton.text
                                color: reminder.settings.popupTextColor
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font: reminder.settings.popupFont
                            }
                            background: Rectangle {
                                radius: 5
                                color: reminder.settings.popupControlColor
                                border.width: 1
                                border.color: reminder.settings.popupBorderColor
                            }
                        }

                        Button {
                            id: saveButton
                            Layout.preferredHeight: 28
                            text: "保存"
                            onClicked: reminder.saveDraft()
                            contentItem: Text {
                                text: saveButton.text
                                color: reminder.settings.textOnAccent
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font: reminder.settings.popupFont
                            }
                            background: Rectangle {
                                radius: 5
                                color: saveButton.down ? Qt.darker(reminder.settings.accentColor, 1.2) : reminder.settings.accentColor
                            }
                        }
                    }
                }

                Flickable {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentHeight: listColumn.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    Column {
                        id: listColumn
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
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Button {
                        id: addButton
                        Layout.preferredHeight: 28
                        text: reminder.formVisible ? "返回列表" : "+ 添加提醒"
                        onClicked: {
                            if (reminder.formVisible) {
                                reminder.formVisible = false
                                reminder.formError = ""
                            } else {
                                reminder.beginAdd()
                            }
                        }
                        contentItem: Text {
                            text: addButton.text
                            color: reminder.settings.textOnAccent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font: reminder.settings.popupFont
                        }
                        background: Rectangle {
                            radius: 5
                            color: addButton.down ? Qt.darker(reminder.settings.accentColor, 1.2) : reminder.settings.accentColor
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

                    Button {
                        id: snoozeButton
                        Layout.preferredHeight: 28
                        text: "稍后 " + reminder.settings.snoozeMinutes + " 分钟"
                        onClicked: reminder.snoozeAlerts(true)
                        contentItem: Text {
                            text: snoozeButton.text
                            color: reminder.settings.popupTextColor
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font: reminder.settings.popupFont
                        }
                        background: Rectangle {
                            radius: 5
                            color: reminder.settings.popupControlColor
                            border.width: 1
                            border.color: reminder.settings.popupBorderColor
                        }
                    }

                    Button {
                        id: okButton
                        Layout.preferredHeight: 28
                        text: "知道了"
                        onClicked: reminder.acknowledgeAlerts(true)
                        contentItem: Text {
                            text: okButton.text
                            color: reminder.settings.textOnAccent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font: reminder.settings.popupFont
                        }
                        background: Rectangle {
                            radius: 5
                            color: okButton.down ? Qt.darker(reminder.settings.accentColor, 1.2) : reminder.settings.accentColor
                        }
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
