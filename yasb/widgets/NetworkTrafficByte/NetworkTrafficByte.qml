pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

Item {
    id: networkTrafficByte

    component PopupIcons: QtObject {
        property string refresh
        property string pin
        property string unpin
        property string wifi
        property string ethernet
    }

    component Settings: QtObject {
        required property Theme theme

        // Label placeholders: {download_speed} {upload_speed}, 0 below minimumDownloadRate and minimumUploadRate;
        // {session_downloaded} {session_uploaded} {session_time} while YASB runs; {today_downloaded} {today_uploaded},
        // {week_downloaded} {week_uploaded} and {month_downloaded} {month_uploaded} for the last 7 and 30 days, from
        // Windows' usage estimates; {network} {adapter} {ip}. Such as "↑ {upload_speed}  ↓ {download_speed}".
        // Right-click shows the alternate label.
        property string label: "↓ {download_speed}"
        property string alternateLabel: "↑ {upload_speed}  ↓ {download_speed}"
        // "auto" follows the adapter Windows uses for internet; an adapter name, such as "Ethernet" or "Wi-Fi", watches that
        // adapter alone, even when another one carries the internet
        property string interfaceName: "auto"
        property int updateInterval: 2000
        // "bytes" shows IEC binary bytes/s (KiB/s, base 1024); "bits" shows decimal bits/s (kb/s, base 1000)
        property string speedUnit: "bytes"
        property int decimals: 1
        // Bar-label thresholds in bytes per second; the popup always shows the measured rates
        property real minimumUploadRate: 1000
        property real minimumDownloadRate: 1000
        property bool hideWhenOffline: false
        property bool showInterfaceName: true
        property bool showInternetInfo: true
        property bool tooltip: true
        property string icon: "\ueda3"
        property int iconSize: theme.bar.iconFont.pixelSize
        property string hotkey: ""
        property string alternateHotkey: ""
        property string resetHotkey: ""
        property real labelWidth: 0
        property int labelAlignment: Qt.AlignLeft
        property int popupWidth: 404
        // Where the popup lines up with the widget: left, center or right; top, center or bottom on a vertical bar
        property string popupAlignment: "center"
        // Text on the bar takes the theme's colour, and labels the bar's font; parts set in font replace the bar's
        property color textColor: theme.colors.text
        property font font
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        // The download and upload graphs, and the internet status while there is internet
        property color downColor: theme.dark ? "#62a8ff" : "#1269d8"
        property color upColor: theme.dark ? "#b39aff" : "#8457ce"
        property color internetColor: theme.dark ? "#8fd5a4" : "#237b45"
        // The chosen period's tab, and the card with the numbers of the pointed sample
        // The tab takes the selected fill over a card: a card alone is fainter in dark mode than a tab under the pointer
        property color tabColor: Qt.tint(theme.colors.card, theme.colors.selected)
        property color tabBorderColor: theme.colors.cardBorder
        // The numbers card floats over the graph, so it takes the menu's colours, which hide what is behind it
        property color detailColor: theme.menu.background
        property color detailBorderColor: theme.menu.border
        // The popup: the theme's, unless set here
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        // Text in the popup: the theme's font family, in this widget's sizes
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property color popupSecondaryBackgroundColor: theme.colors.backgroundSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupTertiaryTextColor: theme.colors.textTertiary
        property color popupHoverColor: theme.colors.hover
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600
        property font popupSmallFont
        popupSmallFont.family: theme.popup.font.family
        popupSmallFont.pixelSize: 12
        // The connection's name and the history's heading, the date of the pointed day, each live rate, and the
        // total over the period
        property font popupStrongFont
        popupStrongFont.family: theme.popup.font.family
        popupStrongFont.pixelSize: 14
        popupStrongFont.weight: 600
        property font detailTitleFont
        detailTitleFont.family: theme.popup.font.family
        detailTitleFont.pixelSize: 13
        detailTitleFont.weight: 600
        property font rateFont
        rateFont.family: theme.popup.font.family
        rateFont.pixelSize: 20
        rateFont.weight: 600
        property font totalFont
        totalFont.family: theme.popup.font.family
        totalFont.pixelSize: 25
        totalFont.weight: 600
        readonly property PopupIcons popupIcons: PopupIcons {
            refresh: "\ue72c"
            pin: "\ue840"
            unpin: "\ue77a"
            wifi: "\ue701"
            ethernet: "\ue839"
        }
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
        // The glyphs of the history's buttons, and of the connection
        property int popupIconSize: 14
        property int connectionIconSize: 19
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: networkTrafficByte.theme
    }

    property bool showAlternate: false
    // Data amounts always use IEC binary bytes; the popup toggles speedUnit between KiB/s and kb/s
    readonly property int byteBase: 1024
    readonly property var byteUnits: ["B", "KiB", "MiB", "GiB", "TiB", "PiB"]
    readonly property string settingsFile: dataFolder.file("units.json")
    readonly property string text: format(showAlternate ? settings.alternateLabel : settings.label)
    readonly property var stats: monitor.data
    readonly property var history: monitor.history
    readonly property bool loading: monitor.loading
    readonly property string error: monitor.error

    readonly property bool dark: theme.dark
    readonly property string edge: bar.edge
    readonly property bool shown: !settings.hideWhenOffline || monitor.data.connected

    DataFolder {
        id: dataFolder
    }

    Component.onCompleted: {
        if (!FileStore.exists(settingsFile)) return
        try {
            const saved = JSON.parse(FileStore.read(settingsFile) || "{}")
            if (saved && (saved.speedUnit === "bytes" || saved.speedUnit === "bits"))
                settings.speedUnit = saved.speedUnit
        } catch (error) {
            console.warn("NetworkTrafficByte: cannot read unit settings", error)
        }
    }

    function toggleUnits() {
        settings.speedUnit = settings.speedUnit === "bytes" ? "bits" : "bytes"
        if (!FileStore.write(settingsFile, JSON.stringify({ speedUnit: settings.speedUnit })))
            console.warn("NetworkTrafficByte: cannot write unit settings", settingsFile)
    }

    function speed(bytesPerSecond: real, threshold: real): string {
        const bits = settings.speedUnit !== "bytes"
        const base = bits ? 1000 : networkTrafficByte.byteBase
        const units = bits ? ["bit/s", "kb/s", "Mb/s", "Gb/s", "Tb/s"]
            : networkTrafficByte.byteUnits.map(unit => unit + "/s")
        let value = bytesPerSecond < threshold ? 0 : Math.max(0, bytesPerSecond) * (bits ? 8 : 1)
        let unit = 0
        while (value >= base && unit < units.length - 1) {
            value /= base
            ++unit
        }
        return `${value === 0 ? "0" : value.toFixed(Math.max(0, Math.min(settings.decimals, 3)))} ${units[unit]}`
    }

    function dataSize(bytes: real): string {
        const base = networkTrafficByte.byteBase
        const units = networkTrafficByte.byteUnits
        let value = Math.max(0, bytes)
        let unit = 0
        while (value >= base && unit < units.length - 1) {
            value /= base
            ++unit
        }
        return `${unit === 0 ? Math.floor(value) : value.toFixed(1)} ${units[unit]}`
    }

    // Today included, as the popup's 7 and 30 days tabs count them
    function usage(days: int, key: string): real {
        const daily = Array.isArray(monitor.history.daily) ? monitor.history.daily : []
        const start = new Date()
        start.setHours(0, 0, 0, 0)
        start.setDate(start.getDate() - (days - 1))
        return daily.filter(point => point.stamp >= start.getTime()).reduce((sum, point) => sum + point[key], 0)
    }

    function format(template: string): string {
        const data = monitor.data
        const hourly = Array.isArray(monitor.history.hourly) ? monitor.history.hourly : []
        // Resolve only placeholders the label actually uses: history scans are expensive.
        const values = {
            download_speed: () => speed(data.downloadRate, settings.minimumDownloadRate),
            upload_speed: () => speed(data.uploadRate, settings.minimumUploadRate),
            session_downloaded: () => dataSize(data.sessionDownloaded),
            session_uploaded: () => dataSize(data.sessionUploaded),
            session_time: () => duration(data.sessionSeconds),
            today_downloaded: () => dataSize(hourly.reduce((sum, point) => sum + point.downloaded, 0)),
            today_uploaded: () => dataSize(hourly.reduce((sum, point) => sum + point.uploaded, 0)),
            week_downloaded: () => dataSize(usage(7, "downloaded")),
            week_uploaded: () => dataSize(usage(7, "uploaded")),
            month_downloaded: () => dataSize(usage(30, "downloaded")),
            month_uploaded: () => dataSize(usage(30, "uploaded")),
            network: () => data.profileName,
            adapter: () => data.adapterName,
            ip: () => data.ipAddress
        }
        return template.replace(/\{(\w+)\}/g,
            (match, name) => values[name] ? values[name]() : match)
    }

    function duration(seconds: real): string {
        const value = Math.max(0, Math.floor(seconds))
        const days = Math.floor(value / 86400)
        const hours = Math.floor(value / 3600) % 24
        const minutes = Math.floor(value / 60) % 60
        if (days > 0)
            return `${days}d ${hours}h`
        if (value >= 3600)
            return `${Math.floor(value / 3600)}h ${minutes}m`
        return value >= 60 ? `${Math.floor(value / 60)}m` : `${value}s`
    }

    function placePopup() {
        popup.place(networkTrafficByte, edge, settings.popupGap, settings.popupAlignment)
    }

    function togglePopup() {
        if (popup.visible)
            popup.close()
        else {
            placePopup()
            popup.open()
        }
    }

    function resetUsage() { monitor.reset() }
    function refresh() { monitor.refresh() }

    implicitWidth: shown ? row.implicitWidth : 0
    implicitHeight: shown ? row.implicitHeight : 0
    visible: shown
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Network traffic: %1").arg(labelText.text)
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Component.onDestruction: popup.hide()

    NetworkTrafficMonitor {
        id: monitor
        objectName: "monitor"
        interfaceName: networkTrafficByte.settings.interfaceName
        updateInterval: networkTrafficByte.settings.updateInterval
    }

    Hotkey { keys: networkTrafficByte.settings.hotkey; onActivated: networkTrafficByte.togglePopup() }
    Hotkey { keys: networkTrafficByte.settings.alternateHotkey; onActivated: networkTrafficByte.showAlternate = !networkTrafficByte.showAlternate }
    Hotkey { keys: networkTrafficByte.settings.resetHotkey; onActivated: monitor.reset() }

    Connections {
        target: networkTrafficByte.Window.window
        function onVisibleChanged() {
            if (!networkTrafficByte.Window.window?.visible)
                popup.hide()
        }
        function onXChanged() { if (popup.visible && !popup.pinned) networkTrafficByte.placePopup() }
        function onYChanged() { if (popup.visible && !popup.pinned) networkTrafficByte.placePopup() }
    }

    Row {
        id: row
        x: Math.max(0, Math.round((parent.width - width) / 2))
        height: parent.height
        spacing: 4

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: networkTrafficByte.settings.icon !== ""
            text: networkTrafficByte.settings.icon
            color: networkTrafficByte.settings.textColor
            font.family: networkTrafficByte.settings.iconFont.family
            font.weight: networkTrafficByte.settings.iconFont.weight
            font.variableAxes: networkTrafficByte.settings.iconFont.variableAxes
            font.pixelSize: networkTrafficByte.settings.iconSize
        }
        Label {
            id: labelText
            objectName: "label"
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== "" && (!networkTrafficByte.bar.vertical || networkTrafficByte.settings.icon === "")
            width: networkTrafficByte.settings.labelWidth > 0 ? networkTrafficByte.settings.labelWidth : implicitWidth
            text: networkTrafficByte.text
            textFormat: Text.PlainText
            horizontalAlignment: networkTrafficByte.settings.labelAlignment
            elide: Text.ElideRight
            color: networkTrafficByte.settings.textColor
            font: networkTrafficByte.settings.font
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: event => {
            if (event.button === Qt.LeftButton)
                networkTrafficByte.togglePopup()
            else
                networkTrafficByte.showAlternate = !networkTrafficByte.showAlternate
        }
    }

    ToolTip {
        objectName: "tooltip"
        popupType: Popup.Window
        visible: networkTrafficByte.settings.tooltip && mouse.containsMouse && !popup.visible
        delay: 400
        text: monitor.error || qsTr("Upload: %1\nDownload: %2")
            .arg(networkTrafficByte.speed(monitor.data.uploadRate, 0)).arg(networkTrafficByte.speed(monitor.data.downloadRate, 0))
        x: networkTrafficByte.edge === "left" ? networkTrafficByte.width + 6 : networkTrafficByte.edge === "right" ? -implicitWidth - 6 : (networkTrafficByte.width - implicitWidth) / 2
        y: networkTrafficByte.bar.vertical ? (networkTrafficByte.height - implicitHeight) / 2 : networkTrafficByte.edge === "bottom" ? -implicitHeight - 6 : networkTrafficByte.height + 6
    }

    BackdropPopup {
        id: popup
        objectName: "menu"
        property real reveal: 0
        title: qsTr("Network Traffic")
        width: Math.max(324, networkTrafficByte.settings.popupWidth)
        height: panel.implicitHeight
        anchor: networkTrafficByte
        font: networkTrafficByte.settings.popupFont
        theme: networkTrafficByte.theme
        backdropItem: panel
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: networkTrafficByte.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: networkTrafficByte.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                pinned = false
            }
        }

        Rectangle {
            id: panel
            objectName: "trafficContent"

            anchors.fill: parent
            opacity: popup.reveal
            scale: 0.85 + popup.reveal * 0.15
            transformOrigin: networkTrafficByte.edge === "bottom" ? Item.Bottom : networkTrafficByte.edge === "left" ? Item.Left
                : networkTrafficByte.edge === "right" ? Item.Right : Item.Top

            property int period: 1
            property int hoveredIndex: -1
            readonly property string downloadText: networkTrafficByte.speed(monitor.data.downloadRate, 0)
            readonly property string uploadText: networkTrafficByte.speed(monitor.data.uploadRate, 0)

            readonly property bool hasHistory: monitor.data.connected && !monitor.history?.loading && points.length > 0
            readonly property var points: {
                // Skip filtering a 30-day history while the popup is closed.
                if (!popup.visible && popup.reveal <= 0) return []
                if (period === 0)
                    return Array.isArray(monitor.history.hourly) ? monitor.history.hourly : []
                const daily = Array.isArray(monitor.history.daily) ? monitor.history.daily : []
                const start = new Date()
                start.setHours(0, 0, 0, 0)
                start.setDate(start.getDate() - (period === 1 ? 6 : 29))
                return daily.filter(point => point.stamp >= start.getTime())
            }
            readonly property real totalDown: points.reduce((sum, point) => sum + point.downloaded, 0)
            readonly property real totalUp: points.reduce((sum, point) => sum + point.uploaded, 0)
            readonly property real maximum: {
                const value = Math.max(1, ...points.map(point => point.downloaded + point.uploaded))
                const unit = value >= 1e9 ? 1e9 : 1e6
                return Math.ceil(value / unit) * unit
            }

            implicitHeight: body.y + body.implicitHeight + 12 + footer.height + 1
            color: networkTrafficByte.settings.popupColor
            radius: networkTrafficByte.settings.popupRadius
            border.width: 1
            border.color: networkTrafficByte.settings.popupBorderColor

            function size(bytes: real): string {
                const base = networkTrafficByte.byteBase
                const units = networkTrafficByte.byteUnits
                let amount = Math.max(0, bytes)
                let index = 0
                while (amount >= base && index < units.length - 1) {
                    amount /= base
                    ++index
                }
                return `${index === 0 ? Math.floor(amount) : amount.toFixed(amount < 10 ? 2 : 1)} ${units[index]}`
            }

            onPeriodChanged: hoveredIndex = -1

            component IconButton: ToolButton {
                id: action
                required property string glyph
                required property string description
                implicitWidth: 28
                implicitHeight: 28
                hoverEnabled: true
                Accessible.name: description
                ToolTip.visible: hovered
                ToolTip.text: description
                ToolTip.delay: 400
                contentItem: Text {
                    text: action.glyph
                    color: networkTrafficByte.settings.popupTextColor
                    opacity: action.checked ? 1 : 0.6
                    font.family: networkTrafficByte.settings.popupIconFont.family
                    font.weight: networkTrafficByte.settings.popupIconFont.weight
                    font.variableAxes: networkTrafficByte.settings.popupIconFont.variableAxes
                    font.pixelSize: networkTrafficByte.settings.popupIconSize
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    color: action.hovered ? networkTrafficByte.settings.popupHoverColor : "transparent"
                    radius: 4
                }
            }

            ColumnLayout {
                id: body
                x: 16; y: 14
                width: parent.width - 32
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        Layout.fillWidth: true
                        text: "Network traffic"
                        font: networkTrafficByte.settings.popupTitleFont
                        color: networkTrafficByte.settings.popupTextColor
                        MouseArea {
                            property point grab
                            anchors.fill: parent
                            enabled: popup.pinned
                            cursorShape: popup.pinned ? Qt.SizeAllCursor : Qt.ArrowCursor
                            onPressed: event => {
                                const point = mapToGlobal(event.x, event.y)
                                grab = Qt.point(popup.x - point.x, popup.y - point.y)
                            }
                            onPositionChanged: event => {
                                const point = mapToGlobal(event.x, event.y)
                                popup.x = point.x + grab.x
                                popup.y = point.y + grab.y
                            }
                        }
                    }
                    ToolButton {
                        id: unitToggle
                        implicitWidth: 36
                        implicitHeight: 28
                        hoverEnabled: true
                        Accessible.name: networkTrafficByte.settings.speedUnit === "bytes" ? "KiB/s units" : "kb/s units"
                        ToolTip.visible: hovered
                        ToolTip.delay: 400
                        ToolTip.text: networkTrafficByte.settings.speedUnit === "bytes"
                            ? "Switch to kb/s (bits, 1000)" : "Switch to KiB/s (bytes, 1024)"
                        contentItem: Text {
                            text: networkTrafficByte.settings.speedUnit === "bytes" ? "KiB" : "kb"
                            color: networkTrafficByte.settings.popupTextColor
                            opacity: 0.6
                            font: networkTrafficByte.settings.popupSmallFont
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            color: unitToggle.hovered ? networkTrafficByte.settings.popupHoverColor : "transparent"
                            radius: 4
                        }
                        onClicked: networkTrafficByte.toggleUnits()
                    }
                    IconButton {
                        glyph: networkTrafficByte.settings.popupIcons.refresh
                        description: "Refresh usage history"
                        onClicked: monitor.refresh()
                    }
                    IconButton {
                        glyph: popup.pinned ? networkTrafficByte.settings.popupIcons.unpin : networkTrafficByte.settings.popupIcons.pin
                        description: popup.pinned ? "Unpin popup" : "Pin popup"
                        checkable: true
                        checked: popup.pinned
                        onClicked: popup.pinned = !popup.pinned
                    }
                }
                // The header's bottom line, across the whole popup
                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: -16
                    Layout.rightMargin: -16
                    Layout.topMargin: 10
                    implicitHeight: 1
                    color: networkTrafficByte.settings.popupDividerColor
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    visible: networkTrafficByte.settings.showInterfaceName || networkTrafficByte.settings.showInternetInfo
                    spacing: 10
                    Rectangle {
                        implicitWidth: 36; implicitHeight: 36
                        radius: 7
                        color: Qt.alpha(networkTrafficByte.settings.popupTextColor, 0.045)
                        Text {
                            anchors.centerIn: parent
                            text: monitor.data.isWifi ? networkTrafficByte.settings.popupIcons.wifi : networkTrafficByte.settings.popupIcons.ethernet
                            color: networkTrafficByte.settings.popupTextColor
                            opacity: monitor.data.connected ? 0.85 : 0.4
                            font.family: networkTrafficByte.settings.popupIconFont.family
                            font.weight: networkTrafficByte.settings.popupIconFont.weight
                            font.variableAxes: networkTrafficByte.settings.popupIconFont.variableAxes
                            font.pixelSize: networkTrafficByte.settings.connectionIconSize
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            visible: networkTrafficByte.settings.showInterfaceName
                            text: monitor.data.connected ? monitor.data.profileName : monitor.loading ? qsTr("Connecting...") : qsTr("Not connected")
                            color: networkTrafficByte.settings.popupTextColor
                            elide: Text.ElideRight
                            font: networkTrafficByte.settings.popupStrongFont
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            visible: networkTrafficByte.settings.showInternetInfo
                            spacing: 4

                            Text {
                                objectName: "connection"
                                Layout.fillWidth: true
                                Layout.maximumWidth: implicitWidth
                                Layout.alignment: Qt.AlignBaseline
                                elide: Text.ElideRight
                                text: monitor.error || (monitor.data.connected
                                    ? [monitor.data.adapterName, monitor.data.ipAddress].filter(Boolean).join(" · ") + " ·"
                                    : monitor.loading ? qsTr("Reading network status...") : qsTr("No active network profile"))
                                color: networkTrafficByte.settings.popupSecondaryTextColor
                                font: networkTrafficByte.settings.popupFont
                            }

                            Text {
                                Layout.alignment: Qt.AlignBaseline
                                visible: monitor.data.connected && !monitor.error
                                text: monitor.data.internetAvailable === true
                                    ? qsTr("Internet") : monitor.data.internetAvailable === false ? qsTr("No internet") : qsTr("Unknown")
                                color: monitor.data.internetAvailable === true ? networkTrafficByte.settings.internetColor : networkTrafficByte.settings.popupSecondaryTextColor
                                font: networkTrafficByte.settings.popupFont
                            }

                            Item { Layout.fillWidth: true }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 16
                    spacing: 10
                    Repeater {
                        model: [
                            {title: qsTr("Upload"), value: panel.uploadText},
                            {title: qsTr("Download"), value: panel.downloadText}
                        ]
                        delegate: Rectangle {
                            id: rate
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 70
                            radius: 6
                            color: Qt.alpha(networkTrafficByte.settings.popupTextColor, 0.035)
                            Column {
                                anchors.fill: parent; anchors.margins: 12
                                spacing: 7
                                Text {
                                    text: rate.modelData.title
                                    color: networkTrafficByte.settings.popupTertiaryTextColor
                                    font: networkTrafficByte.settings.popupFont
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: monitor.data.connected ? rate.modelData.value : "—"
                                    color: networkTrafficByte.settings.popupTextColor
                                    font: networkTrafficByte.settings.rateFont
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    spacing: 6
                    Text {
                        Layout.fillWidth: true
                        text: "This session"
                        color: networkTrafficByte.settings.popupSecondaryTextColor
                        font: networkTrafficByte.settings.popupFont
                        ToolTip.visible: sessionHover.hovered
                        ToolTip.text: "Traffic measured while YASB is running"
                        HoverHandler { id: sessionHover }
                    }
                    Text {
                        text: monitor.data.connected ? `↑ ${panel.size(monitor.data.sessionUploaded)}` : "—"
                        color: networkTrafficByte.settings.popupTextColor
                        font: networkTrafficByte.settings.popupFont
                    }
                    Text {
                        Layout.leftMargin: 4
                        text: monitor.data.connected ? `↓ ${panel.size(monitor.data.sessionDownloaded)}` : "—"
                        color: networkTrafficByte.settings.popupTextColor
                        font: networkTrafficByte.settings.popupFont
                    }
                    Text {
                        Layout.leftMargin: 4
                        text: monitor.data.connected ? networkTrafficByte.duration(monitor.data.sessionSeconds) : "—"
                        color: networkTrafficByte.settings.popupSecondaryTextColor
                        font: networkTrafficByte.settings.popupSmallFont
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 17
                    Layout.bottomMargin: 15
                    implicitHeight: 1
                    color: networkTrafficByte.settings.popupDividerColor
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: "Usage history"
                        color: networkTrafficByte.settings.popupTextColor
                        font: networkTrafficByte.settings.popupStrongFont
                    }
                    Rectangle {
                        implicitWidth: tabs.implicitWidth + 4
                        implicitHeight: 28
                        radius: 5
                        color: Qt.alpha(networkTrafficByte.settings.popupTextColor, 0.04)
                        Row {
                            id: tabs
                            x: 2; y: 2
                            Repeater {
                                model: ["Today", "7 days", "30 days"]
                                delegate: ToolButton {
                                    id: tab
                                    required property int index
                                    required property string modelData
                                    height: 24
                                    width: 58
                                    hoverEnabled: true
                                    Accessible.name: modelData
                                    checkable: true
                                    checked: panel.period === index
                                    onClicked: panel.period = index
                                    background: Rectangle {
                                        radius: 4
                                        color: tab.checked ? networkTrafficByte.settings.tabColor
                                            : tab.hovered ? networkTrafficByte.settings.popupHoverColor : "transparent"
                                        border.width: tab.checked && !networkTrafficByte.dark ? 1 : 0
                                        border.color: networkTrafficByte.settings.tabBorderColor
                                    }
                                    contentItem: Text {
                                        text: tab.modelData
                                        color: tab.checked ? networkTrafficByte.settings.popupTextColor : networkTrafficByte.settings.popupSecondaryTextColor
                                        font: networkTrafficByte.settings.popupSmallFont
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 16
                    spacing: 8
                    Column {
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: panel.hasHistory ? panel.size(panel.totalDown + panel.totalUp) : "—"
                            color: networkTrafficByte.settings.popupTextColor
                            font: networkTrafficByte.settings.totalFont
                        }
                        Text {
                            text: panel.period === 0 ? "Total today" : `Total over ${panel.period === 1 ? 7 : 30} days`
                            color: networkTrafficByte.settings.popupSecondaryTextColor
                            font: networkTrafficByte.settings.popupSmallFont
                        }
                    }
                    Column {
                        spacing: 6
                        Repeater {
                            model: [
                                {label:"Upload", value:panel.totalUp, color:networkTrafficByte.settings.upColor},
                                {label:"Download", value:panel.totalDown, color:networkTrafficByte.settings.downColor}
                            ]
                            delegate: Row {
                                id: legend
                                required property var modelData
                                spacing: 6
                                Rectangle {
                                    width: 6; height: 6; radius: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: legend.modelData.color
                                }
                                Text {
                                    width: 61
                                    text: legend.modelData.label
                                    color: networkTrafficByte.settings.popupSecondaryTextColor
                                    font: networkTrafficByte.settings.popupSmallFont
                                }
                                Text {
                                    width: 72
                                    horizontalAlignment: Text.AlignRight
                                    text: panel.hasHistory ? panel.size(legend.modelData.value) : "—"
                                    color: networkTrafficByte.settings.popupTextColor
                                    font: networkTrafficByte.settings.popupFont
                                }
                            }
                        }
                    }
                }

                Item {
                    id: chart
                    objectName: "usageChart"
                    Layout.fillWidth: true
                    Layout.topMargin: 18
                    implicitHeight: 166

                    Item {
                        id: axis
                        visible: panel.hasHistory
                        width: Math.max(topTick.implicitWidth, middleTick.implicitWidth) + 8
                        height: 138
                        Text {
                            id: topTick
                            text: panel.size(panel.maximum)
                            color: networkTrafficByte.settings.popupSecondaryTextColor
                            font: networkTrafficByte.settings.popupSmallFont
                            y: -height / 2
                        }
                        Text {
                            id: middleTick
                            text: panel.size(panel.maximum / 2)
                            color: networkTrafficByte.settings.popupSecondaryTextColor
                            font: networkTrafficByte.settings.popupSmallFont
                            y: (parent.height - height) / 2
                        }
                        Text {
                            text: "0"
                            color: networkTrafficByte.settings.popupSecondaryTextColor
                            font: networkTrafficByte.settings.popupSmallFont
                            y: parent.height - height / 2
                        }
                    }

                    Item {
                        id: plot
                        x: axis.width; width: parent.width - axis.width
                        height: 138
                        visible: panel.hasHistory
                        Repeater {
                            model: 3
                            delegate: Rectangle {
                                required property int index
                                width: plot.width
                                height: 1
                                y: index * (plot.height - 1) / 2
                                color: Qt.alpha(networkTrafficByte.settings.popupTextColor, 0.075)
                            }
                        }
                        Row {
                            anchors.fill: parent
                            Repeater {
                                model: panel.points
                                delegate: Item {
                                    id: bar
                                    required property var modelData
                                    required property int index
                                    readonly property real barWidth: Math.min(panel.period === 1 ? 25 : 8, width - 3)
                                    readonly property real downHeight: plot.height * modelData.downloaded / panel.maximum
                                    readonly property real upHeight: plot.height * modelData.uploaded / panel.maximum
                                    width: plot.width / panel.points.length
                                    height: plot.height
                                    Accessible.role: Accessible.StaticText
                                    Accessible.name: `${Qt.formatDateTime(new Date(modelData.stamp), panel.period === 0 ? "hh:mm" : "ddd, d MMM")}, uploaded ${panel.size(modelData.uploaded)}, downloaded ${panel.size(modelData.downloaded)}`
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.leftMargin: 1
                                        anchors.rightMargin: 1
                                        radius: 3
                                        color: Qt.alpha(networkTrafficByte.settings.popupTextColor, 0.045)
                                        visible: panel.hoveredIndex === bar.index
                                    }
                                    Rectangle {
                                        width: bar.barWidth
                                        height: bar.downHeight
                                        x: Math.round((parent.width - width) / 2)
                                        y: parent.height - height
                                        radius: 2
                                        color: networkTrafficByte.settings.downColor
                                        opacity: panel.hoveredIndex < 0 || panel.hoveredIndex === bar.index ? 0.92 : 0.5
                                    }
                                    Rectangle {
                                        width: bar.barWidth
                                        height: bar.upHeight
                                        x: Math.round((parent.width - width) / 2)
                                        y: parent.height - height - bar.downHeight - 1
                                        radius: 2
                                        color: networkTrafficByte.settings.upColor
                                        opacity: panel.hoveredIndex < 0 || panel.hoveredIndex === bar.index ? 0.92 : 0.5
                                    }
                                    Text {
                                        x: Math.max(-bar.x, Math.min((bar.width - width) / 2, plot.width - bar.x - width))
                                        y: plot.height + 8
                                        text: panel.period === 0 ? Qt.formatTime(new Date(bar.modelData.stamp), "hh")
                                            : panel.period === 1 ? Qt.formatDate(new Date(bar.modelData.stamp), "ddd")
                                            : Qt.formatDate(new Date(bar.modelData.stamp), "d MMM")
                                        visible: panel.period === 1 || (panel.period === 0 ? bar.index % 6 === 0
                                            : bar.index === 0 || bar.index === 14 || bar.index === panel.points.length - 1)
                                        color: networkTrafficByte.settings.popupSecondaryTextColor
                                        font: networkTrafficByte.settings.popupSmallFont
                                    }
                                    HoverHandler {
                                        onHoveredChanged: {
                                            if (hovered)
                                                panel.hoveredIndex = bar.index
                                            else if (panel.hoveredIndex === bar.index)
                                                panel.hoveredIndex = -1
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            id: detail
                            readonly property var point: panel.hoveredIndex >= 0 ? (panel.points[panel.hoveredIndex] ?? null) : null
                            visible: point !== null
                            z: 2
                            width: 190; height: 64
                            x: Math.max(0, Math.min(plot.width - width, (panel.hoveredIndex + 0.5) * plot.width / panel.points.length - width / 2))
                            y: 3
                            radius: 5
                            color: networkTrafficByte.settings.detailColor
                            border.width: 1
                            border.color: networkTrafficByte.settings.detailBorderColor
                            Column {
                                anchors.fill: parent; anchors.margins: 9
                                spacing: 4
                                Text {
                                    text: detail.point ? Qt.formatDateTime(new Date(detail.point.stamp), panel.period === 0 ? "ddd, d MMM · hh:mm" : "ddd, d MMM") : ""
                                    color: networkTrafficByte.settings.popupTextColor
                                    font: networkTrafficByte.settings.detailTitleFont
                                }
                                Text {
                                    text: detail.point ? `↑ ${panel.size(detail.point.uploaded)}   ↓ ${panel.size(detail.point.downloaded)}` : ""
                                    color: networkTrafficByte.settings.popupSecondaryTextColor
                                    font: networkTrafficByte.settings.popupSmallFont
                                }
                            }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 9
                        visible: !panel.hasHistory
                        BusyIndicator {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 24; height: 24
                            visible: monitor.data.connected && monitor.history.loading
                            running: visible
                            palette.dark: networkTrafficByte.settings.popupSecondaryTextColor
                        }
                        Text {
                            width: parent.width
                            text: !monitor.data.connected ? "Connect to a network to view usage"
                                : monitor.history.loading ? "Loading usage history..." : "Usage history is unavailable"
                            color: networkTrafficByte.settings.popupSecondaryTextColor
                            horizontalAlignment: Text.AlignHCenter
                            font: networkTrafficByte.settings.popupFont
                        }
                        Text {
                            width: parent.width
                            visible: monitor.data.connected && !monitor.history.loading
                            text: "Live speeds and session usage are still available."
                            color: networkTrafficByte.settings.popupSecondaryTextColor
                            horizontalAlignment: Text.AlignHCenter
                            font: networkTrafficByte.settings.popupSmallFont
                        }
                    }
                }

            }

            Rectangle {
                id: footer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 1
                height: 40
                bottomLeftRadius: networkTrafficByte.settings.popupRadius - 1
                bottomRightRadius: networkTrafficByte.settings.popupRadius - 1
                color: networkTrafficByte.settings.popupSecondaryBackgroundColor

                Rectangle {
                    width: parent.width
                    height: 1
                    color: networkTrafficByte.settings.popupDividerColor
                }

                Text {
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Windows usage estimates")
                    color: networkTrafficByte.settings.popupSecondaryTextColor
                    font: networkTrafficByte.settings.popupSmallFont
                    HoverHandler { id: infoHover }
                    ToolTip.visible: infoHover.hovered
                    ToolTip.delay: 500
                    ToolTip.text: qsTr("Windows records usage periodically. Recent traffic may appear after a delay.")
                }

                Text {
                    objectName: "updated"
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    visible: panel.hasHistory && text !== ""
                    text: monitor.history.updatedAt > 0
                        ? qsTr("Updated %1").arg(Qt.formatTime(new Date(monitor.history.updatedAt), "hh:mm")) : ""
                    color: networkTrafficByte.settings.popupTertiaryTextColor
                    font: networkTrafficByte.settings.popupSmallFont
                }
            }
        }
    }
}
