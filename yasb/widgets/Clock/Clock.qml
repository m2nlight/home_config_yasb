pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

Label {
    id: clock

    component Settings: QtObject {
        required property Theme theme

        property string format: "yyyy-M-d HH:mm  ddd"
        property string alternateFormat: "yyyy'年'M'月'd'日' HH:mm:ss dddd"
        property string locale: "zh_CN"
        property bool showLunar: true
        property var timeZones: []
        property bool showWeekNumbers: false
        // The clock's text takes the bar's font, each part unless set here
        property font font
        property color accentColor: theme.colors.accent
        // Today's number in the calendar, on the accent colour
        property color todayTextColor: theme.colors.textOnAccent
        // The popup: the theme's, unless set here
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        // Text in the popup: the theme's font family, in this widget's sizes
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property font popupSmallFont
        popupSmallFont.family: theme.popup.font.family
        popupSmallFont.pixelSize: 12
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600
        // The arrows that change the month, the weekday names and the week numbers
        property font arrowFont
        arrowFont.family: theme.popup.font.family
        arrowFont.pixelSize: 18
        property font weekdayFont
        weekdayFont.family: theme.popup.font.family
        weekdayFont.pixelSize: 11
        property font weekNumberFont
        weekNumberFont.family: theme.popup.font.family
        weekNumberFont.pixelSize: 11
        property color popupDividerColor: theme.colors.divider
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: clock.theme
        onLocaleChanged: clock.refresh()
        onShowLunarChanged: clock.refresh()
    }

    property bool showAlternate: false
    property int timeZoneIndex: 0

    readonly property string activeFormat: showAlternate ? settings.alternateFormat : settings.format
    readonly property string timeZone: settings.timeZones.length > 0
        ? settings.timeZones[timeZoneIndex % settings.timeZones.length] : ""
    readonly property bool dark: theme.dark
    readonly property string edge: bar.edge

    readonly property var lunarInfo: [
        0x04bd8, 0x04ae0, 0x0a570, 0x054d5, 0x0d260, 0x0d950, 0x16554, 0x056a0, 0x09ad0, 0x055d2,
        0x04ae0, 0x0a5b6, 0x0a4d0, 0x0d250, 0x1d255, 0x0b540, 0x0d6a0, 0x0ada2, 0x095b0, 0x14977,
        0x04970, 0x0a4b0, 0x0b4b5, 0x06a50, 0x06d40, 0x1ab54, 0x02b60, 0x09570, 0x052f2, 0x04970,
        0x06566, 0x0d4a0, 0x0ea50, 0x06e95, 0x05ad0, 0x02b60, 0x186e3, 0x092e0, 0x1c8d7, 0x0c950,
        0x0d4a0, 0x1d8a6, 0x0b550, 0x056a0, 0x1a5b4, 0x025d0, 0x092d0, 0x0d2b2, 0x0a950, 0x0b557,
        0x06ca0, 0x0b550, 0x15355, 0x04da0, 0x0a5b0, 0x14573, 0x052b0, 0x0a9a8, 0x0e950, 0x06aa0,
        0x0aea6, 0x0ab50, 0x04b60, 0x0aae4, 0x0a570, 0x05260, 0x0f263, 0x0d950, 0x05b57, 0x056a0,
        0x096d0, 0x04dd5, 0x04ad0, 0x0a4d0, 0x0d4d4, 0x0d250, 0x0d558, 0x0b540, 0x0b6a0, 0x195a6,
        0x095b0, 0x049b0, 0x0a974, 0x0a4b0, 0x0b27a, 0x06a50, 0x06d40, 0x0af46, 0x0ab60, 0x09570,
        0x04af5, 0x04970, 0x064b0, 0x074a3, 0x0ea50, 0x06b58, 0x055c0, 0x0ab60, 0x096d5, 0x092e0,
        0x0c960, 0x0d954, 0x0d4a0, 0x0da50, 0x07552, 0x056a0, 0x0abb7, 0x025d0, 0x092d0, 0x0cab5,
        0x0a950, 0x0b4a0, 0x0baa4, 0x0ad50, 0x055d9, 0x04ba0, 0x0a5b0, 0x15176, 0x052b0, 0x0a930,
        0x07954, 0x06aa0, 0x0ad50, 0x05b52, 0x04b60, 0x0a6e6, 0x0a4e0, 0x0d260, 0x0ea65, 0x0d530,
        0x05aa0, 0x076a3, 0x096d0, 0x04afb, 0x04ad0, 0x0a4d0, 0x1d0b6, 0x0d250, 0x0d520, 0x0dd45,
        0x0b5a0, 0x056d0, 0x055b2, 0x049b0, 0x0a577, 0x0a4b0, 0x0aa50, 0x1b255, 0x06d20, 0x0ada0,
        0x14b63, 0x09370, 0x049f8, 0x04970, 0x064b0, 0x168a6, 0x0ea50, 0x06b20, 0x1a6c4, 0x0aae0,
        0x0a2e0, 0x0d2e3, 0x0c960, 0x0d557, 0x0d4a0, 0x0da50, 0x05d55, 0x056a0, 0x0a6d0, 0x055d4,
        0x052d0, 0x0a9b8, 0x0a950, 0x0b4a0, 0x0b6a6, 0x0ad50, 0x055a0, 0x0aba4, 0x0a5b0, 0x052b0,
        0x0b273, 0x06930, 0x07337, 0x06aa0, 0x0ad50, 0x14b55, 0x04b60, 0x0a570, 0x054e4, 0x0d160,
        0x0e968, 0x0d520, 0x0daa0, 0x16aa6, 0x056d0, 0x04ae0, 0x0a9d4, 0x0a2d0, 0x0d150, 0x0f252,
        0x0d520
    ]
    readonly property var lunarDayNames: ["日", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
    readonly property var lunarDayPrefixes: ["初", "十", "廿", "卅"]
    readonly property var lunarMonthNames: ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"]

    function lunarLeapMonth(year: int): int {
        return lunarInfo[year - 1900] & 0xf
    }

    function lunarLeapDays(year: int): int {
        return lunarLeapMonth(year) ? ((lunarInfo[year - 1900] & 0x10000) ? 30 : 29) : 0
    }

    function lunarMonthDays(year: int, month: int): int {
        if (month < 1 || month > 12)
            return -1
        return (lunarInfo[year - 1900] & (0x10000 >> month)) ? 30 : 29
    }

    function lunarYearDays(year: int): int {
        let sum = 348
        for (let bit = 0x8000; bit > 0x8; bit >>= 1)
            sum += (lunarInfo[year - 1900] & bit) ? 1 : 0
        return sum + lunarLeapDays(year)
    }

    function lunarChinaDay(day: int): string {
        if (day === 10) return "初十"
        if (day === 20) return "二十"
        if (day === 30) return "三十"
        return lunarDayPrefixes[Math.floor(day / 10)] + lunarDayNames[day % 10]
    }

    property string lunarCacheDate: ""
    property string lunarCacheText: ""

    function lunarText(): string {
        if (!settings.showLunar) return ""
        const key = zones.format(timeZone, "yyyy-M-d", "C")
        if (lunarCacheDate === key) return lunarCacheText
        lunarCacheDate = key
        lunarCacheText = ""
        const parts = key.split("-").map(Number)
        const year = parts[0]
        if (year < 1900 || year > 2100) return ""
        let offset = (Date.UTC(year, parts[1] - 1, parts[2]) - Date.UTC(1900, 0, 31)) / 86400000
        if (offset < 0) return ""

        let i = 1900
        let temp = 0
        for (; i < 2101 && offset > 0; i++) {
            temp = lunarYearDays(i)
            offset -= temp
        }
        if (offset < 0) {
            offset += temp
            i--
        }

        const lunarYear = i
        const leap = lunarLeapMonth(lunarYear)
        let isLeap = false
        i = 1
        for (; i < 13 && offset > 0; i++) {
            if (leap > 0 && i === leap + 1 && !isLeap) {
                --i
                isLeap = true
                temp = lunarLeapDays(lunarYear)
            } else {
                temp = lunarMonthDays(lunarYear, i)
            }
            if (isLeap && i === leap + 1)
                isLeap = false
            offset -= temp
        }
        if (offset === 0 && leap > 0 && i === leap + 1) {
            if (isLeap)
                isLeap = false
            else {
                isLeap = true
                --i
            }
        }
        if (offset < 0) {
            offset += temp
            --i
        }

        const month = i
        const day = offset + 1
        lunarCacheText = (isLeap ? "闰" : "") + lunarMonthNames[month - 1] + "月" + lunarChinaDay(day)
        return lunarCacheText
    }

    function refresh() {
        const formatted = zones.format(timeZone, activeFormat, settings.locale)
        const lunar = lunarText()
        text = lunar ? lunar + "  " + formatted : formatted
        const time = new Date()
        tick.interval = activeFormat.includes("s")
            ? 1000 - time.getMilliseconds()
            : 60000 - time.getSeconds() * 1000 - time.getMilliseconds()
        tick.restart()
    }

    function toggleFormat() {
        showAlternate = !showAlternate
    }

    function nextTimeZone() {
        if (settings.timeZones.length > 1)
            timeZoneIndex = (timeZoneIndex + 1) % settings.timeZones.length
    }

    function toggleCalendar() {
        if (calendar.visible) {
            calendar.close()
            return
        }
        const [year, month, day] = zones.format(timeZone, "yyyy-M-d", "C").split("-").map(Number)
        calendar.today = new Date(year, month - 1, day)
        calendar.month = calendar.today.getMonth()
        calendar.year = calendar.today.getFullYear()
        placePopup()
        calendar.open()
    }

    function placePopup() {
        const start = mapToGlobal(0, 0)
        let px = edge === "left" ? start.x + width + settings.popupGap
            : edge === "right" ? start.x - calendar.width - settings.popupGap : start.x + (width - calendar.width) / 2
        let py = edge === "top" ? start.y + height + settings.popupGap
            : edge === "bottom" ? start.y - calendar.height - settings.popupGap : start.y + (height - calendar.height) / 2
        const screen = clock.Screen
        px = Math.max(screen.virtualX + 8, Math.min(px, screen.virtualX + screen.width - calendar.width - 8))
        py = Math.max(screen.virtualY + 8, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - calendar.height - 8))
        calendar.x = Math.round(px)
        calendar.y = Math.round(py)
    }

    // The theme's text colour, and the bar's font with the parts settings.font sets
    color: clock.settings.popupTextColor
    font: clock.settings.font
    verticalAlignment: Text.AlignVCenter

    Component.onCompleted: refresh()
    onActiveFormatChanged: refresh()
    onTimeZoneChanged: refresh()
    Component.onDestruction: calendar.hide()

    TimeZones {
        id: zones
    }

    Timer {
        id: tick

        onTriggered: clock.refresh()
    }

    Connections {
        target: clock.Window.window
        function onVisibleChanged() {
            if (!clock.Window.window?.visible)
                calendar.hide()
        }
        function onXChanged() { if (calendar.visible) clock.placePopup() }
        function onYChanged() { if (calendar.visible) clock.placePopup() }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton)
                clock.toggleCalendar()
            else if (mouse.button === Qt.MiddleButton)
                clock.nextTimeZone()
            else
                clock.toggleFormat()
        }
    }

    BackdropPopup {
        id: calendar
        property real reveal: 0
        property date today: new Date()
        property int month: today.getMonth()
        property int year: today.getFullYear()

        readonly property var locale: clock.settings.locale ? Qt.locale(clock.settings.locale) : Qt.locale()

        function showMonth(offset: int) {
            const shown = new Date(year, month + offset, 1)
            month = shown.getMonth()
            year = shown.getFullYear()
        }

        function isToday(date: date): bool {
            return date.getFullYear() === today.getFullYear()
                && date.getMonth() === today.getMonth()
                && date.getDate() === today.getDate()
        }

        objectName: "calendar"
        title: "Calendar"
        width: popupContent.implicitWidth + 32
        height: popupContent.implicitHeight + 24
        anchor: clock
        font: clock.settings.popupFont
        theme: clock.theme
        backdropItem: surface
        enter: NumberAnimation { target: calendar; property: "reveal"; to: 1; duration: clock.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: calendar; property: "reveal"; to: 0; duration: clock.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: { if (!visible) reveal = 0 }

        Rectangle {
            id: surface
            anchors.fill: parent
            radius: clock.settings.popupRadius
            color: clock.settings.popupColor
            border.width: 1
            border.color: clock.settings.popupBorderColor
            opacity: calendar.reveal
            scale: 0.85 + calendar.reveal * 0.15
            transformOrigin: clock.edge === "bottom" ? Item.Bottom : Item.Top

            ColumnLayout {
                id: popupContent
                x: 16
                y: 12
                spacing: 8

                RowLayout {
                    Text {
                        objectName: "title"
                        Layout.fillWidth: true
                        text: `${calendar.locale.standaloneMonthName(calendar.month)} ${calendar.year}`
                        font: clock.settings.popupTitleFont
                        color: clock.settings.popupTextColor
                    }

                    Repeater {
                        model: [{ label: "<", offset: -1 }, { label: ">", offset: 1 }]

                        delegate: Text {
                            required property var modelData

                            text: modelData.label
                            color: clock.settings.popupTextColor
                            font: clock.settings.arrowFont
                            leftPadding: 8
                            rightPadding: 8

                            MouseArea {
                                anchors.fill: parent
                                onClicked: calendar.showMonth(parent.modelData.offset)
                            }
                        }
                    }
                }

                // The header's bottom line, across the whole calendar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: -16
                    Layout.rightMargin: -16
                    Layout.topMargin: 2
                    implicitHeight: 1
                    color: clock.settings.popupDividerColor
                }

                GridLayout {
                    columns: clock.settings.showWeekNumbers ? 2 : 1
                    columnSpacing: 4
                    rowSpacing: 4

                    Item {
                        visible: clock.settings.showWeekNumbers
                    }

                    DayOfWeekRow {
                        Layout.fillWidth: true
                        locale: calendar.locale

                        delegate: Text {
                            required property string shortName

                            text: shortName
                            color: clock.settings.popupTextColor
                            opacity: 0.6
                            font: clock.settings.weekdayFont
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }

                    WeekNumberColumn {
                        visible: clock.settings.showWeekNumbers
                        Layout.fillHeight: true
                        month: calendar.month
                        year: calendar.year
                        locale: calendar.locale

                        delegate: Text {
                            required property int weekNumber

                            text: weekNumber
                            color: clock.settings.popupTextColor
                            opacity: 0.5
                            font: clock.settings.weekNumberFont
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    MonthGrid {
                        id: grid

                        Layout.preferredWidth: 7 * 34
                        Layout.preferredHeight: 6 * 30
                        month: calendar.month
                        year: calendar.year
                        locale: calendar.locale

                        delegate: Text {
                            id: day

                            required property var model
                            readonly property bool today: calendar.isToday(model.date)

                            text: model.day
                            color: today ? clock.settings.todayTextColor : clock.settings.popupTextColor
                            opacity: model.month === grid.month ? 1 : 0.35
                            font: clock.settings.popupSmallFont
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter

                            Rectangle {
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                radius: 13
                                color: clock.settings.accentColor
                                visible: day.today
                                z: -1
                            }
                        }
                    }
                }
            }
        }
    }
}
