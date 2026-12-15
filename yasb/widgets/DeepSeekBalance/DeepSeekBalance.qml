pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

Item {
    id: root

    required property BarBase bar
    readonly property string edge: bar.edge
    readonly property Theme theme: bar.theme

    component Settings: QtObject {
        property string apiKey: Environment.value("DEEPSEEK_API_KEY")
        // 0 means manual refresh only; otherwise minutes between automatic refreshes.
        property int refreshMinutes: 15
    }

    readonly property Settings settings: Settings {}
    readonly property string envFile: FileStore.resolve(".env") || "%USERPROFILE%\\.config\\yasb\\.env"
    readonly property string settingsFile: dataFolder.file("settings.json")
    // .env is read once at startup; later saves update this cache, never re-read the file.
    property string envCache: ""

    DataFolder {
        id: dataFolder
    }

    property var fieldOptions: [
        { key: "total", label: "总余额" }, { key: "granted", label: "赠送余额" },
        { key: "topped", label: "充值余额" }, { key: "currency", label: "币种" },
        { key: "available", label: "账户可用状态" }
    ]
    property string fieldsCsv: ""
    property var fields: parseFields(fieldsCsv)
    property var selectedFields: []
    property int selectedMinutes: 15
    property bool refreshing: false

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    function parseFields(csv: string): var {
        const allowed = fieldOptions.map(option => option.key)
        const result = String(csv || "").split(",").map(s => s.trim()).filter(s => allowed.indexOf(s) >= 0)
        return result.length > 0 ? result : ["total"]
    }

    function loadSettings() {
        if (!FileStore.exists(settingsFile)) return
        try {
            const data = JSON.parse(FileStore.read(settingsFile) || "{}") || ({})
            fieldsCsv = String(data.fields || "")
            fields = parseFields(fieldsCsv)
            const minutes = Number(data.refreshMinutes)
            settings.refreshMinutes = Number.isFinite(minutes) && minutes >= 0 && minutes <= 1440 ? minutes : 15
        } catch (error) {
            console.warn("DeepSeekBalance: cannot read settings", error)
        }
    }

    function saveFields(csv: string, minutes: int): bool {
        return FileStore.write(settingsFile, JSON.stringify({
            fields: csv,
            refreshMinutes: minutes
        }, null, 2) + "\n")
    }

    function balanceText(): string {
        const data = balance.data
        if (!data) return "🐋 --"
        const info = data.balance_infos?.[0] || null
        const symbol = info?.currency === "USD" ? "$" : "¥"
        const values = {
            total: info ? symbol + (info.total_balance || "--") : null,
            granted: info ? "赠 " + symbol + (info.granted_balance || "--") : null,
            topped: info ? "充 " + symbol + (info.topped_up_balance || "--") : null,
            currency: info?.currency || "--",
            available: data.is_available ? "可用" : "不可用"
        }
        const parts = fields.map(key => values[key]).filter(Boolean)
        return "🐋 " + (parts.length > 0 ? parts.join(" · ") : "--")
    }

    function placePopup() {
        const start = root.mapToGlobal(0, 0)
        let px = edge === "left" ? start.x + root.width + 8
            : edge === "right" ? start.x - settingsPopup.width - 8
            : start.x + (root.width - settingsPopup.width) / 2
        let py = edge === "top" ? start.y + root.height + 8
            : edge === "bottom" ? start.y - settingsPopup.height - 8
            : start.y + (root.height - settingsPopup.height) / 2
        const screen = root.Screen
        if (screen) {
            px = Math.max(screen.virtualX + 8, Math.min(px, screen.virtualX + screen.width - settingsPopup.width - 8))
            py = Math.max(screen.virtualY + 8, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - settingsPopup.height - 8))
        }
        settingsPopup.x = Math.round(px)
        settingsPopup.y = Math.round(py)
    }

    function togglePopup() {
        if (settingsPopup.visible) {
            settingsPopup.close()
            return
        }
        keyField.text = root.settings.apiKey
        selectedFields = root.fields.slice()
        selectedMinutes = root.settings.refreshMinutes
        errorText.text = ""
        placePopup()
        settingsPopup.open()
    }

    function toggleField(key: string) {
        const next = selectedFields.slice()
        const index = next.indexOf(key)
        if (index >= 0)
            next.splice(index, 1)
        else
            next.push(key)
        selectedFields = next
    }

    function saveEnv(name: string, value: string): bool {
        const line = name + "=" + value
        const pattern = new RegExp("^\\s*" + name + "\\s*=.*$", "m")
        const updated = pattern.test(envCache)
            ? envCache.replace(pattern, line)
            : envCache.replace(/\s*$/, "") + "\n" + line
        const raw = updated.trimEnd() + "\n"
        if (!FileStore.write(root.envFile, raw)) return false
        envCache = raw
        return true
    }

    function refreshNow() {
        if (refreshing) return
        if (root.settings.apiKey === "") return
        errorText.text = ""
        refreshing = true
        refreshGuard.start()
        balance.run()
    }

    function saveSettings() {
        const key = keyField.text.trim()
        if (key === "") {
            errorText.text = "请输入 API Key"
            return
        }
        const csv = fieldOptions.filter(option => selectedFields.indexOf(option.key) >= 0)
            .map(option => option.key).join(",")
        if (!saveEnv("DEEPSEEK_API_KEY", key) || !saveFields(csv, selectedMinutes)) {
            errorText.text = "保存失败，请检查文件权限"
            return
        }
        root.settings.apiKey = key
        root.settings.refreshMinutes = selectedMinutes
        root.fieldsCsv = csv
        root.fields = parseFields(csv)
        settingsPopup.close()
        refreshNow()
    }

    Component.onCompleted: {
        envCache = FileStore.read(root.envFile) || ""
        loadSettings()
    }

    Component.onDestruction: settingsPopup.hide()

    Connections {
        target: balance
        function onFinished(code) {
            refreshGuard.stop()
            refreshing = false
        }
        function onFailed(message) {
            refreshGuard.stop()
            refreshing = false
            errorText.text = "刷新失败：" + message
        }
    }

    // Safety net in case a process start/finish signal is never delivered.
    Timer {
        id: refreshGuard
        interval: 12000
        repeat: false
        onTriggered: {
            if (root.refreshing) {
                root.refreshing = false
                errorText.text = "刷新超时，已停止等待"
            }
        }
    }

    Process {
        id: balance
        command: [
            "curl.exe",
            "-s",
            "--connect-timeout",
            "5",
            "--max-time",
            "10",
            "-H",
            `Authorization: Bearer ${root.settings.apiKey}`,
            "https://api.deepseek.com/user/balance"
        ]
        format: "json"
        // Manual-only mode uses a very long interval; run() still works on demand.
        interval: root.settings.refreshMinutes > 0 ? root.settings.refreshMinutes * 60000 : 86400000
        timeout: 10000
        active: root.visible && root.settings.apiKey !== ""
    }

    Label {
        id: label
        anchors.verticalCenter: parent.verticalCenter
        color: root.theme.colors.text
        text: root.balanceText()
    }

    MouseArea {
        id: labelArea
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    BackdropPopup {
        id: settingsPopup
        property real reveal: 0
        property bool popupReady: false

        anchor: root
        theme: root.theme
        pinned: false
        width: 360
        height: 430
        font.pixelSize: 13
        backdropItem: surface
        enter: NumberAnimation {
            target: settingsPopup
            property: "reveal"
            to: 1
            duration: root.theme.popup.openDuration
            easing.type: Easing.OutCubic
        }
        exit: NumberAnimation {
            target: settingsPopup
            property: "reveal"
            to: 0
            duration: root.theme.popup.closeDuration
            easing.type: Easing.InCubic
        }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                popupReady = false
            }
        }
        onHeightChanged: { if (visible) root.placePopup() }

        Timer {
            interval: 300
            repeat: false
            running: settingsPopup.visible
            onTriggered: settingsPopup.popupReady = true
        }

        Connections {
            target: settingsPopup.window
            enabled: settingsPopup.visible
            function onActiveChanged() {
                if (!settingsPopup.window.active && settingsPopup.visible && settingsPopup.popupReady)
                    settingsPopup.hide()
            }
        }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: root.theme.popup.radius
            color: root.theme.popup.background
            border.width: 1
            border.color: root.theme.popup.border
            opacity: settingsPopup.reveal
            scale: 0.85 + settingsPopup.reveal * 0.15
            transformOrigin: root.edge === "bottom" ? Item.Bottom : Item.Top

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        text: "DeepSeek API Key"
                        color: root.theme.colors.text
                        font.family: root.theme.popup.font.family
                        font.pixelSize: 16
                        font.bold: true
                    }

                    Text {
                        text: "\ue711"
                        color: root.theme.colors.textSecondary
                        font.family: root.theme.popup.iconFont.family
                        font.pixelSize: 14

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: settingsPopup.close()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: root.theme.colors.divider
                }

                TextField {
                    id: keyField
                    Layout.fillWidth: true
                    placeholderText: "sk-..."
                    echoMode: TextInput.Password
                    color: root.theme.colors.text
                    placeholderTextColor: root.theme.colors.textSecondary
                    selectedTextColor: root.theme.colors.textOnAccent
                    selectionColor: root.theme.colors.accent
                    font.family: root.theme.popup.font.family
                    font.pixelSize: 13
                    onAccepted: root.saveSettings()
                    background: Rectangle {
                        radius: 5
                        color: root.theme.colors.control
                        border.width: 1
                        border.color: root.theme.colors.controlBorder
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "刷新间隔"
                    color: root.theme.colors.textSecondary
                    font.family: root.theme.popup.font.family
                    font.pixelSize: 11
                }

                ComboBox {
                    id: intervalBox
                    Layout.fillWidth: true
                    model: [
                        { value: 0, label: "仅手动刷新（最省电）" },
                        { value: 5, label: "5 分钟" },
                        { value: 15, label: "15 分钟" },
                        { value: 30, label: "30 分钟" },
                        { value: 60, label: "60 分钟" }
                    ]
                    textRole: "label"
                    currentIndex: {
                        const values = [0, 5, 15, 30, 60]
                        const index = values.indexOf(root.selectedMinutes)
                        return index >= 0 ? index : 2
                    }
                    onActivated: index => root.selectedMinutes = [0, 5, 15, 30, 60][index]
                    contentItem: Text {
                        text: intervalBox.displayText
                        color: root.theme.colors.text
                        font.family: root.theme.popup.font.family
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                        leftPadding: 10
                        elide: Text.ElideRight
                    }
                    background: Rectangle {
                        radius: 5
                        color: root.theme.colors.control
                        border.width: 1
                        border.color: root.theme.colors.controlBorder
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "显示内容"
                    color: root.theme.colors.textSecondary
                    font.family: root.theme.popup.font.family
                    font.pixelSize: 11
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Repeater {
                        model: root.fieldOptions

                        delegate: CheckBox {
                            required property var modelData

                            text: modelData.label
                            checked: root.selectedFields.indexOf(modelData.key) >= 0
                            onToggled: root.toggleField(modelData.key)
                            font.family: root.theme.popup.font.family
                            font.pixelSize: 13
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "保存后当前会话立即生效"
                    color: root.theme.colors.textSecondary
                    font.family: root.theme.popup.font.family
                    font.pixelSize: 11
                }

                Text {
                    id: errorText
                    Layout.fillWidth: true
                    visible: text !== ""
                    color: root.theme.colors.critical
                    font.family: root.theme.popup.font.family
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Button {
                        id: refreshButton
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 28
                        enabled: !root.refreshing
                        opacity: root.refreshing ? 0.5 : 1
                        onClicked: root.refreshNow()
                        contentItem: Text {
                            text: "\ue777"
                            color: root.theme.colors.text
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.family: root.theme.popup.iconFont.family
                            font.pixelSize: 15
                        }
                        background: Rectangle {
                            radius: 5
                            color: refreshButton.down ? root.theme.colors.controlPressed : root.theme.colors.control
                            border.width: 1
                            border.color: root.theme.colors.controlBorder
                        }
                        ToolTip {
                            visible: refreshButton.hovered
                            text: "立即刷新"
                            delay: 500
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Button {
                        id: cancelButton
                        Layout.preferredHeight: 28
                        text: "取消"
                        onClicked: settingsPopup.close()
                        contentItem: Text {
                            text: cancelButton.text
                            color: root.theme.colors.text
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.family: root.theme.popup.font.family
                            font.pixelSize: 13
                        }
                        background: Rectangle {
                            radius: 5
                            color: root.theme.colors.control
                            border.width: 1
                            border.color: root.theme.colors.controlBorder
                        }
                    }

                    Button {
                        id: saveButton
                        Layout.preferredHeight: 28
                        text: "保存"
                        onClicked: root.saveSettings()
                        contentItem: Text {
                            text: saveButton.text
                            color: root.theme.colors.textOnAccent
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font.family: root.theme.popup.font.family
                            font.pixelSize: 13
                        }
                        background: Rectangle {
                            radius: 5
                            color: saveButton.down ? Qt.darker(root.theme.colors.accent, 1.2) : root.theme.colors.accent
                        }
                    }
                }
            }
        }
    }
}
