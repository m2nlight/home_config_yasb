pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

Label {
    id: chineseClock

    // All user-visible text in one place
    component Strings: QtObject {
        readonly property var dayNames: ["一", "二", "三", "四", "五", "六", "日"]
        readonly property var dayFullNames: ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
        readonly property string everyDay: "每天"
        readonly property string weekdays: "周一至周五"
        readonly property string weekend: "周六、周日"
        readonly property string everyPrefix: "每"
        readonly property string today: "今天"
        readonly property string tomorrow: "明天"
        readonly property string yesterday: "昨天"
        readonly property string localTime: "本地时间"
        readonly property string sameTime: "时间相同"
        readonly property string ahead: "快"
        readonly property string behind: "慢"
        readonly property string cities: "世界时钟"
        readonly property string showCityOnBar: "在栏上显示"
        readonly property string addCity: "添加城市"
        readonly property string searchCity: "搜索城市"
        readonly property string noCityFound: "未找到城市"
        readonly property string deleteCity: "删除城市"
        readonly property string once: "仅一次"
        readonly property string snoozedUntil: "已延后至"
        readonly property string timerRingsAt: "响铃"
        readonly property string timerPaused: "已暂停"
        readonly property string timerDone: "计时结束"
        readonly property string hours: "小时"
        readonly property string minutes: "分钟"
        readonly property string seconds: "秒"
        readonly property string am: "上午"
        readonly property string pm: "下午"
        readonly property string calendar: "日历"
        readonly property string alarms: "闹钟"
        readonly property string timer: "计时器"
        readonly property string timerWindow: "计时器"
        readonly property string alarmWindow: "闹钟"
        readonly property string stop: "停止"
        readonly property string snooze: "稍后"
        readonly property string snoozeUnit: "分钟"
        readonly property string previousMonth: "上个月"
        readonly property string nextMonth: "下个月"
        readonly property string noAlarms: "暂无闹钟"
        readonly property string noTimers: "暂无计时器"
        readonly property string addAlarm: "添加闹钟"
        readonly property string addTimer: "添加计时器"
        readonly property string save: "保存"
        readonly property string cancel: "取消"
        readonly property string start: "开始"
        readonly property string name: "名称"
        readonly property string pause: "暂停"
        readonly property string resume: "继续"
        readonly property string remove: "取消"
        readonly property string deleteAlarm: "删除闹钟"
        readonly property string editAlarm: "修改"
        readonly property string weekdayPrefix: "星期"
        readonly property string quickTimerUnit: "分钟"
    }

    // Chinese lunar calendar (1900-2100), with per-date result caching
    component LunarCalendar: QtObject {
        readonly property list<int> yearInfo: [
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
        readonly property list<string> dayNames: ["日", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
        readonly property list<string> dayPrefixes: ["初", "十", "廿", "卅"]
        readonly property list<string> monthNames: ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "十一", "十二"]
        readonly property list<string> stems: ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
        readonly property list<string> branches: ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
        readonly property string leapPrefix: "闰"
        readonly property string monthSuffix: "月"

        // Mutated in place so date() stays free of QML property writes (no binding loops)
        readonly property var cache: ({})

        function leapMonth(year: int): int {
            return year >= 1900 && year <= 2100 ? yearInfo[year - 1900] & 0xf : 0
        }

        function leapDays(year: int): int {
            return leapMonth(year) ? ((yearInfo[year - 1900] & 0x10000) ? 30 : 29) : 0
        }

        function monthDays(year: int, month: int): int {
            if (year < 1900 || year > 2100 || month < 1 || month > 12)
                return 0
            return (yearInfo[year - 1900] & (0x10000 >> month)) ? 30 : 29
        }

        function yearDays(year: int): int {
            let sum = 348
            for (let bit = 0x8000; bit > 0x8; bit >>= 1)
                sum += (yearInfo[year - 1900] & bit) ? 1 : 0
            return sum + leapDays(year)
        }

        function chinaDay(day: int): string {
            if (day === 10) return "初十"
            if (day === 20) return "二十"
            if (day === 30) return "三十"
            return dayPrefixes[Math.floor(day / 10)] + dayNames[day % 10]
        }

        // Returns {text, short, year, ganZhi, monthPrefix}; empty fields outside 1900-2100
        function date(year: int, month: int, day: int): var {
            const empty = { text: "", short: "", year: 0, ganZhi: "", monthPrefix: "" }
            if (year < 1900 || year > 2100 || month < 1 || month > 12 || day < 1 || day > 31)
                return empty

            const key = year * 10000 + month * 100 + day
            const cached = cache[key]
            if (cached !== undefined)
                return cached

            let offset = (Date.UTC(year, month - 1, day) - Date.UTC(1900, 0, 31)) / 86400000
            if (offset < 0)
                return empty

            let i = 1900
            let temp = 0
            for (; i < 2101 && offset > 0; i++) {
                temp = yearDays(i)
                offset -= temp
            }
            if (offset < 0) {
                offset += temp
                i--
            }

            const lunarYear = i
            const leap = leapMonth(lunarYear)
            let isLeap = false
            i = 1
            for (; i < 13 && offset > 0; i++) {
                if (leap > 0 && i === leap + 1 && !isLeap) {
                    --i
                    isLeap = true
                    temp = leapDays(lunarYear)
                } else {
                    temp = monthDays(lunarYear, i)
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

            const lunarMonth = i
            const lunarDay = offset + 1
            const monthPrefix = (isLeap ? leapPrefix : "") + monthNames[lunarMonth - 1] + monthSuffix
            const dayText = chinaDay(lunarDay)
            const ganZhi = stems[(lunarYear - 4) % 10] + branches[(lunarYear - 4) % 12]
            const result = {
                text: monthPrefix + dayText,
                short: lunarDay === 1 ? monthPrefix : dayText,
                year: lunarYear,
                ganZhi: ganZhi,
                monthPrefix: monthPrefix
            }

            if (Object.keys(cache).length > 512)
                for (const old in cache)
                    delete cache[old]
            cache[key] = result
            return result
        }
    }

    component Icons: QtObject {
        property string timer
        property string alarm
        property string pause
        property string resume
        property string cancel
        property string previous
        property string next
        property string remove
    }

    component Settings: QtObject {
        required property Theme theme

        property string format: "yyyy-M-d HH:mm  ddd"
        property string alternateFormat: "yyyy'年'M'月'd'日' HH:mm:ss dddd"
        property string locale: "zh_CN"
        property bool showLunar: true
        // City display: "both" = 中文 (English), "zh" = 中文, "en" = English
        property string cityNameMode: "both"
        // The first one shows on the bar until you pick another in the popup; empty for local time
        property var timeZones: []
        // Names the city on the bar
        property bool tooltip: true
        property bool showWeekNumbers: false
        // false leaves only the calendar
        property bool showAlarms: true
        // "h:mm AP" for a 12-hour clock
        property string alarmFormat: "HH:mm"
        // Beside the clock, for the next timer
        property bool showTimeLeft: true
        // The quick start buttons
        property list<int> timerMinutes: [5, 10, 15, 30]
        property int snoozeMinutes: 5
        // Repeats every soundInterval milliseconds, for soundSeconds
        property bool sound: true
        property int soundSeconds: 60
        property int soundInterval: 3000
        // Your own WAV, such as Qt.resolvedUrl("ding.wav")
        property url soundFile
        // The clock's text takes the bar's font, each part unless set here
        property font font
        // The timer icon on the bar
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        property int iconSize: theme.bar.iconFont.pixelSize
        readonly property Icons icons: Icons {
            timer: "\ue916"
            alarm: "\uea8f"
            pause: "\ue769"
            resume: "\ue768"
            cancel: "\ue711"
            previous: "\ue70e"
            next: "\ue70d"
            remove: "\ue74d"
        }
        property color accentColor: theme.colors.accent
        // Today in the calendar and the chosen days of an alarm
        property color todayTextColor: theme.colors.textOnAccent
        property int popupWidth: 300
        property int popupHeight: 350
        // The popup: the theme's, unless set here
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        // Other months, turned off alarms and paused timers
        property color popupOffTextColor: theme.colors.textTertiary
        property color popupHoverColor: theme.colors.hover
        // Days an alarm doesn't ring
        property color popupControlColor: theme.colors.control
        property color popupCardColor: theme.colors.card
        property color popupCardBorderColor: theme.colors.cardBorder
        // Behind the chosen time
        property color popupChosenColor: theme.colors.selected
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
        popupTitleFont.pixelSize: 12
        popupTitleFont.weight: 600
        property font popupTabFont
        popupTabFont.family: theme.popup.font.family
        popupTabFont.pixelSize: 12
        popupTabFont.weight: 600
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
        property int popupIconSize: 12
        // Times on the cards, and the chosen one in the picker
        property font timeFont
        timeFont.family: theme.popup.font.family
        timeFont.pixelSize: 20
        timeFont.weight: 600
        timeFont.features: { "tnum": 1 }
        // The other times in the picker
        property font pickerFont
        pickerFont.family: theme.popup.font.family
        pickerFont.pixelSize: 15
        property font weekdayFont
        weekdayFont.family: theme.popup.font.family
        weekdayFont.pixelSize: 11
        property font weekNumberFont
        weekNumberFont.family: theme.popup.font.family
        weekNumberFont.pixelSize: 11
        property color popupDividerColor: theme.colors.divider
    }

    component Glyph: Text {
        textFormat: Text.PlainText
        color: chineseClock.settings.popupSecondaryTextColor
        font.family: chineseClock.settings.popupIconFont.family
        font.weight: chineseClock.settings.popupIconFont.weight
        font.variableAxes: chineseClock.settings.popupIconFont.variableAxes
        font.pixelSize: chineseClock.settings.popupIconSize
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    component IconButton: AbstractButton {
        id: iconButton

        property int size: chineseClock.settings.popupIconSize

        implicitWidth: 28
        implicitHeight: 28
        hoverEnabled: true
        contentItem: Glyph {
            text: iconButton.text
            font.pixelSize: iconButton.size
        }
        background: Rectangle {
            radius: 4
            color: iconButton.hovered || iconButton.visualFocus ? chineseClock.settings.popupHoverColor : "transparent"
        }
    }

    component PickerRow: Text {
        id: pickerRow

        property bool chosen
        signal clicked()

        height: 40
        textFormat: Text.PlainText
        font: chosen ? chineseClock.settings.timeFont : chineseClock.settings.pickerFont
        color: chosen ? chineseClock.settings.popupTextColor : chineseClock.settings.popupOffTextColor
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter

        TapHandler {
            onTapped: pickerRow.clicked()
        }
    }

    // One column of the time picker
    component Loop: PathView {
        id: loop

        property string name
        // 1 on a 12-hour clock
        property int first: 0
        readonly property int value: currentIndex + first
        property string typed: ""
        property real scrolled: 0
        signal accepted()

        function show(number: int) {
            highlightMoveDuration = 0
            currentIndex = number - first
            highlightMoveDuration = 150
        }

        function type(digit: string) {
            let text = typed + digit
            if (text.length > 2 || Number(text) >= count + first)
                text = digit
            typed = text
            typing.restart()
            if (Number(text) >= first)
                currentIndex = Number(text) - first
        }

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 120
        clip: true
        activeFocusOnTab: true
        pathItemCount: 5
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        snapMode: PathView.SnapToItem
        highlightMoveDuration: 150
        Accessible.role: Accessible.SpinBox
        Accessible.name: `${name} ${value}`
        Keys.onUpPressed: decrementCurrentIndex()
        Keys.onDownPressed: incrementCurrentIndex()
        Keys.onReturnPressed: accepted()
        Keys.onPressed: event => {
            if (event.text >= "0" && event.text <= "9") {
                type(event.text)
                event.accepted = true
            }
        }
        onActiveFocusChanged: typed = ""

        path: Path {
            startX: loop.width / 2
            startY: -40

            PathLine {
                x: loop.width / 2
                y: 160
            }
        }

        delegate: PickerRow {
            required property int index

            width: PathView.view?.width ?? 0
            text: String(index + loop.first).padStart(2, "0")
            chosen: PathView.isCurrentItem
            onClicked: {
                loop.forceActiveFocus()
                loop.currentIndex = index
            }
        }

        Timer {
            id: typing

            interval: 1500
            onTriggered: loop.typed = ""
        }

        WheelHandler {
            onWheel: event => {
                loop.scrolled += event.angleDelta.y
                if (Math.abs(loop.scrolled) < 120)
                    return
                if (loop.scrolled > 0)
                    loop.decrementCurrentIndex()
                else
                    loop.incrementCurrentIndex()
                loop.scrolled = 0
            }
        }
    }

    component PickerLine: Rectangle {
        Layout.fillHeight: true
        implicitWidth: 1
        color: chineseClock.settings.popupDividerColor
    }

    component Picker: Item {
        default property alias columns: pickerColumns.data

        Layout.fillWidth: true
        implicitHeight: 120

        Rectangle {
            y: 40
            width: parent.width
            height: 40
            radius: 4
            color: chineseClock.settings.popupChosenColor
        }

        RowLayout {
            id: pickerColumns

            anchors.fill: parent
            spacing: 0
        }
    }

    // The two buttons at the bottom of a page
    component ButtonPair: RowLayout {
        id: pair

        property string main
        property string other
        property bool mainEnabled: true
        signal mainClicked()
        signal otherClicked()

        Layout.fillWidth: true
        spacing: 8

        Button {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            text: pair.main
            highlighted: true
            enabled: pair.mainEnabled
            onClicked: pair.mainClicked()
        }

        Button {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            text: pair.other
            onClicked: pair.otherClicked()
        }
    }

    component DayButton: AbstractButton {
        id: dayButton

        required property int modelData
        readonly property int dayIndex: chineseClock.weekdayOrder[modelData]
        readonly property string label: chineseClock.tr.dayNames[dayIndex]
        readonly property bool chosen: chineseClock.editDays.includes(dayIndex)

        text: label[0]
        implicitWidth: 32
        implicitHeight: 32
        hoverEnabled: true
        Accessible.role: Accessible.CheckBox
        Accessible.name: chineseClock.tr.weekdayPrefix + label
        Accessible.checked: chosen
        onClicked: chineseClock.toggleDay(dayIndex)
        contentItem: Text {
            text: dayButton.text
            textFormat: Text.PlainText
            font: chineseClock.settings.popupFont
            color: dayButton.chosen ? chineseClock.settings.todayTextColor : chineseClock.settings.popupSecondaryTextColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 16
            color: dayButton.chosen ? chineseClock.settings.accentColor : chineseClock.settings.popupControlColor
            border.width: dayButton.visualFocus ? 2 : 0
            border.color: chineseClock.settings.popupTextColor

            Rectangle {
                anchors.fill: parent
                radius: 16
                visible: dayButton.hovered && !dayButton.chosen
                color: chineseClock.settings.popupHoverColor
            }
        }
    }

    component Card: Rectangle {
        property string time
        property string info
        property bool on: true
        // Where the buttons start
        property real textEnd: width

        width: ListView.view?.width ?? 0
        height: 60
        radius: 4
        color: chineseClock.settings.popupCardColor
        border.width: 1
        border.color: chineseClock.settings.popupCardBorderColor

        Text {
            x: 12
            y: 6
            text: parent.time
            textFormat: Text.PlainText
            font: chineseClock.settings.timeFont
            color: parent.on ? chineseClock.settings.popupTextColor : chineseClock.settings.popupOffTextColor
        }

        Text {
            x: 12
            y: 33
            width: parent.textEnd - x - 8
            text: parent.info
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font: chineseClock.settings.popupSmallFont
            color: parent.on ? chineseClock.settings.popupSecondaryTextColor : chineseClock.settings.popupOffTextColor
        }
    }

    // Updates its rows in place, to keep the scroll position
    component CardList: ListView {
        property var rows: []

        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 4
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: ListModel {
            id: cards
        }
        onRowsChanged: {
            for (let i = 0; i < rows.length; i++) {
                const row = rows[i]
                if (i >= cards.count) {
                    cards.append(row)
                    continue
                }
                const old = cards.get(i)
                let changed = false
                for (const key of Object.keys(row)) {
                    if (old[key] !== row[key]) {
                        changed = true
                        break
                    }
                }
                if (changed) cards.set(i, row)
            }
            if (cards.count > rows.length)
                cards.remove(rows.length, cards.count - rows.length)
        }
        ScrollBar.vertical: ScrollBar {}
    }

    component TimerCard: Card {
        id: timerCard

        required property var model
        readonly property bool paused: model.paused > 0
        readonly property int secondsLeft: chineseClock.timerLeft(model)

        time: chineseClock.leftText(secondsLeft)
        info: chineseClock.timerText(model)
        on: !paused
        textEnd: timerButtons.x

        Row {
            id: timerButtons

            anchors.right: parent.right
            anchors.rightMargin: 8
            y: 13
            spacing: 4

            IconButton {
                text: timerCard.paused ? chineseClock.settings.icons.resume : chineseClock.settings.icons.pause
                size: 14
                Accessible.name: timerCard.paused ? chineseClock.tr.resume : chineseClock.tr.pause
                onClicked: {
                    if (timerCard.paused)
                        alarms.resumeTimer(timerCard.model.id)
                    else
                        alarms.pauseTimer(timerCard.model.id)
                }
            }

            IconButton {
                text: chineseClock.settings.icons.cancel
                size: 14
                Accessible.name: chineseClock.tr.remove
                onClicked: alarms.cancelTimer(timerCard.model.id)
            }
        }

        Rectangle {
            x: 12
            y: 54
            width: parent.width - 24
            height: 2
            radius: 1
            color: chineseClock.settings.popupDividerColor

            Rectangle {
                width: parent.width * Math.min(1, timerCard.secondsLeft / Math.max(1, timerCard.model.duration))
                height: 2
                radius: 1
                color: timerCard.paused ? chineseClock.settings.popupOffTextColor : chineseClock.settings.accentColor
            }
        }
    }

    component AlarmCard: Card {
        id: card

        required property var model

        time: model.time
        info: model.text
        on: model.on
        textEnd: alarmSwitch.x

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: cardArea.containsMouse
            color: chineseClock.settings.popupHoverColor
        }

        MouseArea {
            id: cardArea

            anchors.fill: parent
            hoverEnabled: true
            Accessible.role: Accessible.Button
            Accessible.name: `${chineseClock.tr.editAlarm} ${card.model.time} ${card.model.text}`
            Accessible.onPressAction: chineseClock.editAlarm(card.model.id)
            onClicked: chineseClock.editAlarm(card.model.id)
        }

        Switch {
            id: alarmSwitch

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 0
            rightPadding: 0
            checked: card.model.on
            Accessible.name: card.model.time
            onToggled: alarms.turnAlarm(card.model.id, checked)
        }
    }

    // Display-only translation of IANA time-zone city names; canonical names stay English
    // so TimeZones.addCity / removeCity / showCity keep working.
    component CityNames: QtObject {
        property string mode: "both"

        readonly property var zh: ({
            "Shanghai": "上海", "Beijing": "北京", "Guangzhou": "广州", "Shenzhen": "深圳",
            "Chengdu": "成都", "Chongqing": "重庆", "Hangzhou": "杭州", "Nanjing": "南京",
            "Wuhan": "武汉", "Xi'an": "西安", "Tianjin": "天津", "Shenyang": "沈阳",
            "Harbin": "哈尔滨", "Jinan": "济南", "Qingdao": "青岛", "Zhengzhou": "郑州",
            "Changsha": "长沙", "Fuzhou": "福州", "Xiamen": "厦门", "Kunming": "昆明",
            "Nanning": "南宁", "Haikou": "海口", "Urumqi": "乌鲁木齐", "Lhasa": "拉萨",
            "Hong Kong": "香港", "Macau": "澳门", "Taipei": "台北", "Tokyo": "东京",
            "Osaka": "大阪", "Nagoya": "名古屋", "Sapporo": "札幌", "Fukuoka": "福冈",
            "Seoul": "首尔", "Pyongyang": "平壤", "Ulaanbaatar": "乌兰巴托",
            "Singapore": "新加坡", "Bangkok": "曼谷", "Jakarta": "雅加达", "Manila": "马尼拉",
            "Hanoi": "河内", "Ho Chi Minh City": "胡志明市", "Phnom Penh": "金边",
            "Vientiane": "万象", "Yangon": "仰光", "Kuala Lumpur": "吉隆坡",
            "Dhaka": "达卡", "Kathmandu": "加德满都", "Colombo": "科伦坡",
            "New Delhi": "新德里", "Mumbai": "孟买", "Kolkata": "加尔各答",
            "Chennai": "金奈", "Bengaluru": "班加罗尔", "Hyderabad": "海得拉巴",
            "Karachi": "卡拉奇", "Lahore": "拉合尔", "Islamabad": "伊斯兰堡",
            "Tashkent": "塔什干", "Almaty": "阿拉木图", "Astana": "阿斯塔纳",
            "Bishkek": "比什凯克", "Dushanbe": "杜尚别", "Ashgabat": "阿什哈巴德",
            "Dubai": "迪拜", "Abu Dhabi": "阿布扎比", "Doha": "多哈",
            "Riyadh": "利雅得", "Jeddah": "吉达", "Kuwait": "科威特城",
            "Baghdad": "巴格达", "Tehran": "德黑兰", "Jerusalem": "耶路撒冷",
            "Amman": "安曼", "Beirut": "贝鲁特", "Damascus": "大马士革",
            "Istanbul": "伊斯坦布尔", "Ankara": "安卡拉", "Tbilisi": "第比利斯",
            "Yerevan": "埃里温", "Baku": "巴库",
            "London": "伦敦", "Dublin": "都柏林", "Paris": "巴黎", "Berlin": "柏林",
            "Madrid": "马德里", "Barcelona": "巴塞罗那", "Rome": "罗马",
            "Milan": "米兰", "Venice": "威尼斯", "Amsterdam": "阿姆斯特丹",
            "Brussels": "布鲁塞尔", "Vienna": "维也纳", "Zurich": "苏黎世",
            "Geneva": "日内瓦", "Prague": "布拉格", "Warsaw": "华沙",
            "Budapest": "布达佩斯", "Stockholm": "斯德哥尔摩", "Oslo": "奥斯陆",
            "Copenhagen": "哥本哈根", "Helsinki": "赫尔辛基", "Athens": "雅典",
            "Lisbon": "里斯本", "Munich": "慕尼黑", "Hamburg": "汉堡",
            "Frankfurt": "法兰克福", "Moscow": "莫斯科", "Saint Petersburg": "圣彼得堡",
            "Kyiv": "基辅", "Bucharest": "布加勒斯特", "Sofia": "索非亚",
            "Belgrade": "贝尔格莱德", "Zagreb": "萨格勒布", "Tallinn": "塔林",
            "Riga": "里加", "Vilnius": "维尔纽斯", "Reykjavik": "雷克雅未克",
            "New York": "纽约", "Los Angeles": "洛杉矶", "San Francisco": "旧金山",
            "San Diego": "圣迭戈", "San Jose": "圣何塞", "Sacramento": "萨克拉门托",
            "Seattle": "西雅图", "Portland": "波特兰", "Las Vegas": "拉斯维加斯",
            "Phoenix": "菲尼克斯", "Denver": "丹佛", "Chicago": "芝加哥",
            "Dallas": "达拉斯", "Houston": "休斯敦", "Austin": "奥斯汀",
            "Miami": "迈阿密", "Atlanta": "亚特兰大", "Boston": "波士顿",
            "Washington": "华盛顿", "Philadelphia": "费城", "Detroit": "底特律",
            "Minneapolis": "明尼阿波利斯", "New Orleans": "新奥尔良",
            "Salt Lake City": "盐湖城", "Honolulu": "檀香山", "Anchorage": "安克雷奇",
            "Toronto": "多伦多", "Vancouver": "温哥华", "Montreal": "蒙特利尔",
            "Ottawa": "渥太华", "Calgary": "卡尔加里", "Edmonton": "埃德蒙顿",
            "Mexico City": "墨西哥城", "Havana": "哈瓦那", "Panama": "巴拿马城",
            "Bogota": "波哥大", "Lima": "利马", "Santiago": "圣地亚哥",
            "Buenos Aires": "布宜诺斯艾利斯", "Sao Paulo": "圣保罗",
            "Rio de Janeiro": "里约热内卢", "Brasilia": "巴西利亚", "Montevideo": "蒙得维的亚",
            "Cairo": "开罗", "Casablanca": "卡萨布兰卡", "Lagos": "拉各斯",
            "Nairobi": "内罗毕", "Johannesburg": "约翰内斯堡", "Cape Town": "开普敦",
            "Sydney": "悉尼", "Melbourne": "墨尔本", "Brisbane": "布里斯班",
            "Perth": "珀斯", "Adelaide": "阿德莱德", "Hobart": "霍巴特",
            "Darwin": "达尔文", "Canberra": "堪培拉", "Auckland": "奥克兰",
            "Wellington": "惠灵顿", "Christchurch": "基督城"
        })

        function label(name: string): string {
            const chinese = zh[name]
            if (!chinese) return name
            if (mode === "zh") return chinese
            if (mode === "en") return name
            return `${chinese} (${name})`
        }
    }

    component CityCard: Card {
        id: cityCard

        required property var model

        time: model.time
        info: model.text
        textEnd: removeButton.x

        HoverHandler {
            id: cityHover
        }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: cityHover.hovered
            color: chineseClock.settings.popupHoverColor
        }

        // On the bar now
        Rectangle {
            x: 1
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: 16
            radius: 1.5
            visible: cityCard.model.shown
            color: chineseClock.settings.accentColor
        }

        MouseArea {
            anchors.fill: parent
            Accessible.role: Accessible.Button
            Accessible.name: `${chineseClock.tr.showCityOnBar} ${cityCard.model.name}`
            Accessible.onPressAction: chineseClock.showCity(cityCard.model.zoneName)
            onClicked: chineseClock.showCity(cityCard.model.zoneName)
        }

        IconButton {
            id: removeButton

            objectName: "remove"
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: cityCard.model.saved && cityHover.hovered
            text: chineseClock.settings.icons.remove
            size: 14
            Accessible.name: `${chineseClock.tr.deleteCity} ${cityCard.model.name}`
            onClicked: zones.removeCity(cityCard.model.zoneName)
        }
    }

    // A city in the search results
    component CityRow: AbstractButton {
        id: cityRow

        required property var modelData

        width: ListView.view?.width ?? 0
        implicitHeight: 32
        leftPadding: 10
        rightPadding: 14
        hoverEnabled: true
        Accessible.name: modelData.label ?? modelData.name ?? ""
        onClicked: chineseClock.saveCity(modelData.zoneName ?? modelData.name)
        contentItem: RowLayout {
            Text {
                Layout.fillWidth: true
                text: cityRow.modelData.label ?? cityRow.modelData.name ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font: chineseClock.settings.popupFont
                color: chineseClock.settings.popupTextColor
            }

            Text {
                text: chineseClock.minute ? chineseClock.zoneTime(cityRow.modelData.zone) : ""
                textFormat: Text.PlainText
                font: chineseClock.settings.popupSmallFont
                color: chineseClock.settings.popupSecondaryTextColor
            }
        }
        background: Rectangle {
            radius: 4
            color: cityRow.hovered || cityRow.visualFocus ? chineseClock.settings.popupHoverColor : "transparent"
        }
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: chineseClock.theme
        onLocaleChanged: chineseClock.refresh()
        onShowLunarChanged: chineseClock.refresh()
    }
    readonly property Strings tr: Strings {}
    readonly property LunarCalendar lunar: LunarCalendar {}
    readonly property CityNames cityNames: CityNames { mode: chineseClock.settings.cityNameMode }

    property bool showAlternate: false
    // The city picked on a clock with its own timeZones, the others share zones.shownCity
    property string ownCity: ""

    readonly property string activeFormat: showAlternate ? settings.alternateFormat : settings.format
    readonly property var shownCity: {
        const name = settings.timeZones.length > 0 ? ownCity : zones.shownCity
        return cities.find(city => city.name === name) ?? cities[0]
    }
    readonly property string timeZone: shownCity.zone
    readonly property var locale: settings.locale ? Qt.locale(settings.locale) : Qt.locale()
    readonly property bool dark: theme.dark
    readonly property string edge: bar.edge
    readonly property bool sideways: edge === "left" || edge === "right"
    // Locale's first day of week (Sunday=1..Saturday=7) mapped to alarm day indices (Monday=0..Sunday=6)
    readonly property int firstDayIndex: (locale.firstDayOfWeek + 5) % 7
    readonly property var weekdayOrder: Array.from({ length: 7 }, (_, i) => (firstDayIndex + i) % 7)

    readonly property bool twelveHours: /ap/i.test(settings.alarmFormat)
    readonly property bool rings: Boolean(alarms.ringing)
    // The one on the bar
    readonly property var nextTimer: alarms.timers[0] ?? null
    // Updates the time in the cities
    property int minute: 0

    // {id, time, text, on}
    readonly property var alarmCards: alarms.alarms.map(alarm => ({
        id: alarm.id,
        time: timeText(new Date(2000, 0, 1, alarm.hour, alarm.minute)),
        text: alarmText(alarm),
        on: alarm.on
    }))

    // {name, zone, saved, label}, canonical name stays English for TimeZones calls
    readonly property var cities: {
        const own = (settings.timeZones.length > 0 ? settings.timeZones : [""]).map(zone => ({
            name: isLocal(zone) ? tr.localTime : zone.split("/").pop().replace(/_/g, " "), zone: zone, saved: false }))
        const all = own.concat(zones.cities.filter(city => !own.some(other => other.name === city.name))
            .map(city => ({ name: city.name, zone: city.zone, saved: true })))
        return all.map(city => Object.assign({}, city, { label: cityNames.label(city.name) }))
    }
    // {name, zoneName, time, text, saved, shown}
    readonly property var cityCards: minute && cities.map(city => ({
        name: city.label,
        zoneName: city.name,
        time: zoneTime(city.zone),
        text: cityText(city),
        saved: city.saved,
        shown: city.name === shownCity.name
    }))

    // "alarm", "timer", "city" or empty; editId 0 is a new alarm
    property string editor: ""
    property int editId: 0
    property var editDays: []

    // The theme's text colour, and the bar's font with the parts settings.font sets
    color: chineseClock.settings.popupTextColor
    font: chineseClock.settings.font
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: sideways ? Text.AlignHCenter : Text.AlignLeft
    wrapMode: sideways ? Text.WordWrap : Text.NoWrap
    // Room for the timer
    rightPadding: timeLeft.visible && !sideways ? timeLeft.width + 10 : 0
    bottomPadding: timeLeft.visible && sideways ? timeLeft.height + 4 : 0

    Component.onCompleted: refresh()
    onActiveFormatChanged: refresh()
    onTimeZoneChanged: refresh()
    onEdgeChanged: if (calendar.visible) chineseClock.placePopup()
    onRingsChanged: {
        if (rings) {
            calendar.close()
            ringWindow.appear()
        } else {
            ringWindow.leave()
        }
    }
    Component.onDestruction: {
        calendar.hide()
        ringWindow.hide()
    }

    // --- Clock and calendar ---

    function todayKey(): string {
        return zones.format(timeZone, "yyyy-M-d", "C")
    }

    function lunarText(): string {
        if (!settings.showLunar)
            return ""
        const parts = todayKey().split("-").map(Number)
        return lunar.date(parts[0], parts[1], parts[2]).text
    }

    // Keeps "today" accurate in the selected time zone, including across midnight
    function syncCalendarToday(force: bool) {
        if (!calendar || (!force && !calendar.visible))
            return
        const parts = todayKey().split("-").map(Number)
        const today = new Date(parts[0], parts[1] - 1, parts[2])
        if (force || calendar.today.toDateString() !== today.toDateString()) {
            calendar.today = today
            calendar.month = today.getMonth()
            calendar.year = today.getFullYear()
        }
    }

    function hasSeconds(format: string): bool {
        return /s/.test(format.replace(/'(''|[^'])*'/g, ""))
    }

    function nextTick(): int {
        const time = new Date()
        if (hasSeconds(activeFormat))
            return 1000 - time.getMilliseconds()
        return 60000 - time.getSeconds() * 1000 - time.getMilliseconds()
    }

    function refresh() {
        if (!zones || !tick)
            return
        const formatted = zones.format(timeZone, activeFormat, settings.locale)
        const dayText = lunarText()
        text = dayText ? dayText + "  " + formatted : formatted
        minute = Math.floor(Date.now() / 60000)
        syncCalendarToday(false)
        tick.interval = nextTick()
        tick.restart()
    }

    function toggleFormat() {
        showAlternate = !showAlternate
    }

    function nextTimeZone() {
        if (cities.length > 1)
            showCity(cities[(cities.indexOf(shownCity) + 1) % cities.length].name)
    }

    function toggleCalendar() {
        if (calendar.visible) {
            calendar.close()
            return
        }
        // The ringing window is there now
        if (rings)
            return
        syncCalendarToday(true)
        tabs.currentIndex = 0
        editor = ""
        // It may still be fading out
        ringWindow.hide()
        placePopup()
        calendar.open()
    }

    function placePopup() {
        calendar.place(chineseClock, edge, settings.popupGap, "center")
    }

    // --- Formatting ---

    function timeText(at: var): string {
        return Qt.formatTime(new Date(at), settings.alarmFormat)
    }

    function daysText(days: var): string {
        switch (days.join("")) {
        case "0123456":
            return tr.everyDay
        case "01234":
            return tr.weekdays
        case "56":
            return tr.weekend
        }
        return days.length === 1 ? tr.everyPrefix + tr.dayFullNames[days[0]]
            : days.map(day => tr.dayFullNames[day]).join("、")
    }

    // For alarms that ring once; depends on alarms.now so it updates at midnight
    function onceText(hour: int, minute: int): string {
        const now = new Date(alarms.now)
        return hour * 60 + minute > now.getHours() * 60 + now.getMinutes() ? tr.today : tr.tomorrow
    }

    function alarmText(alarm: var): string {
        const text = alarm.snoozedUntil ? `${tr.snoozedUntil} ${timeText(alarm.snoozedUntil)}`
            : alarm.days.length > 0 ? daysText(alarm.days)
            : alarm.on ? onceText(alarm.hour, alarm.minute) : tr.once
        return alarm.name ? `${alarm.name}，${text}` : text
    }

    function ringTitle(ring: var): string {
        return ring.name || (ring.kind === "timer" ? tr.timerDone : timeText(ring.at))
    }

    function ringText(ring: var): string {
        if (ring.kind === "alarm")
            return ring.name ? timeText(ring.at) : ""
        return durationText(ring.duration)
    }

    function durationText(seconds: int): string {
        const parts = [
            [Math.floor(seconds / 3600), tr.hours],
            [Math.floor(seconds / 60) % 60, tr.minutes],
            [seconds % 60, tr.seconds]
        ]
        return parts.filter(part => part[0] > 0).map(part => part.join(" ")).join(" ")
    }

    function zoneTime(zone: string): string {
        return zones.format(zone, settings.alarmFormat, settings.locale)
    }

    function isLocal(zone: string): bool {
        return zone === "" || zone === "local"
    }

    function cityText(city: var): string {
        const name = city.label || cityNames.label(city.name)
        if (isLocal(city.zone))
            return name
        const minutes = zones.minutesAhead(city.zone)
        const [day, today] = [city.zone, ""].map(zone => zones.format(zone, "yyyyMMdd", "C"))
        return [
            name,
            day > today ? tr.tomorrow : day < today ? tr.yesterday : "",
            minutes === 0 ? tr.sameTime
                : `${durationText(Math.abs(minutes) * 60)} ${minutes > 0 ? tr.ahead : tr.behind}`
        ].filter(part => part).join("，")
    }

    function findCities(query: string): var {
        const q = query.trim().toLowerCase()
        if (q === "") return []
        // TimeZones searches English names only; combine its results with Chinese matches
        // from the full city list returned by zones.findCities("").
        const found = zones.findCities(q).slice()
        const seen = new Set(found.map(city => city.name))
        for (const city of zones.findCities("")) {
            const chinese = cityNames.zh[city.name] ?? ""
            if (seen.has(city.name)) continue
            if (chinese.includes(q) || cityNames.label(city.name).toLowerCase().includes(q)) {
                found.push(city)
                seen.add(city.name)
            }
        }
        return found.map(city => ({
            name: city.name,
            zone: city.zone,
            label: cityNames.label(city.name),
            zoneName: city.name
        }))
    }

    function leftText(seconds: int): string {
        const hours = Math.floor(seconds / 3600)
        const text = [Math.floor(seconds / 60) % 60, seconds % 60]
            .map(part => String(part).padStart(2, "0")).join(":")
        return hours > 0 ? `${hours}:${text}` : text
    }

    // --- Alarm and timer editing ---

    function addAlarm() {
        openEditor(0, (new Date().getHours() + 1) % 24, 0, [], "")
    }

    function editAlarm(id: int) {
        const alarm = alarms.alarms.find(item => item.id === id)
        openEditor(id, alarm.hour, alarm.minute, alarm.days, alarm.name)
    }

    function openEditor(id: int, hour: int, minute: int, days: var, name: string) {
        editId = id
        editDays = days
        nameField.text = name
        hourLoop.show(twelveHours ? hour % 12 || 12 : hour)
        minuteLoop.show(minute)
        halfList.currentIndex = hour < 12 ? 0 : 1
        editor = "alarm"
        hourLoop.forceActiveFocus()
    }

    function editHour(): int {
        return twelveHours ? hourLoop.value % 12 + halfList.currentIndex * 12 : hourLoop.value
    }

    function saveAlarm() {
        alarms.saveAlarm(editId, editHour(), minuteLoop.value, editDays, nameField.text.trim())
        editor = ""
    }

    function toggleDay(day: int) {
        editDays = editDays.includes(day) ? editDays.filter(other => other !== day) : editDays.concat([day]).sort()
    }

    function timerLeft(timer: var): int {
        return timer.paused || Math.max(0, Math.ceil((timer.endsAt - alarms.now) / 1000))
    }

    function timerText(timer: var): string {
        const text = timer.paused ? tr.timerPaused : `${timeText(timer.endsAt)} ${tr.timerRingsAt}`
        return timer.name ? `${timer.name}，${text}` : text
    }

    function addTimer() {
        timerName.text = ""
        timerHours.show(0)
        timerMinutes.show(5)
        timerSeconds.show(0)
        editor = "timer"
        timerMinutes.forceActiveFocus()
    }

    function startTimer() {
        const seconds = timerHours.value * 3600 + timerMinutes.value * 60 + timerSeconds.value
        if (seconds === 0)
            return
        alarms.runTimer(seconds, timerName.text.trim())
        editor = ""
    }

    function addCity() {
        cityField.text = ""
        editor = "city"
        cityField.forceActiveFocus()
    }

    function showCity(name: string) {
        if (settings.timeZones.length > 0)
            ownCity = name
        else
            zones.showCity(name)
    }

    function saveCity(name: string) {
        zones.addCity(name)
        editor = ""
    }

    TimeZones {
        id: zones
    }

    // Shares Clock's alarms and timers via AlarmService (%LOCALAPPDATA%\YASB\services\clock\alarms.json)
    AlarmClock {
        id: alarms

        soundFile: chineseClock.settings.soundFile.toString()
        soundSeconds: chineseClock.settings.sound ? chineseClock.settings.soundSeconds : 0
        soundInterval: chineseClock.settings.soundInterval
    }

    Timer {
        id: tick

        onTriggered: chineseClock.refresh()
    }

    Connections {
        target: chineseClock.Window.window
        function onVisibleChanged() {
            if (!chineseClock.Window.window?.visible)
                calendar.hide()
        }
        function onXChanged() { if (calendar.visible) chineseClock.placePopup() }
        function onYChanged() { if (calendar.visible) chineseClock.placePopup() }
    }

    Grid {
        id: timeLeft

        x: chineseClock.sideways ? (chineseClock.width - width) / 2 : chineseClock.contentWidth + 10
        y: chineseClock.sideways ? (chineseClock.height - height + chineseClock.contentHeight + 4) / 2 : (chineseClock.height - height) / 2
        visible: chineseClock.nextTimer !== null && chineseClock.settings.showTimeLeft
        columns: chineseClock.sideways ? 1 : 2
        spacing: chineseClock.sideways ? 0 : 5
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        opacity: chineseClock.nextTimer?.paused ? 0.6 : 1

        Text {
            text: chineseClock.settings.icons.timer
            textFormat: Text.PlainText
            color: chineseClock.color
            font.family: chineseClock.settings.iconFont.family
            font.weight: chineseClock.settings.iconFont.weight
            font.variableAxes: chineseClock.settings.iconFont.variableAxes
            font.pixelSize: chineseClock.settings.iconSize
        }

        Text {
            text: chineseClock.nextTimer ? chineseClock.leftText(chineseClock.timerLeft(chineseClock.nextTimer)) : ""
            textFormat: Text.PlainText
            color: chineseClock.color
            font: chineseClock.font
        }
    }

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton)
                chineseClock.toggleCalendar()
            else if (mouse.button === Qt.MiddleButton)
                chineseClock.nextTimeZone()
            else
                chineseClock.toggleFormat()
        }
    }

    ToolTip {
        objectName: "tooltip"
        popupType: Popup.Window
        visible: chineseClock.settings.tooltip && mouseArea.containsMouse && !chineseClock.isLocal(chineseClock.timeZone) && !calendar.visible && !chineseClock.rings
        delay: 400
        text: chineseClock.minute ? chineseClock.cityText(chineseClock.shownCity) : ""
        x: chineseClock.edge === "left" ? chineseClock.width + 6 : chineseClock.edge === "right" ? -implicitWidth - 6 : (chineseClock.width - implicitWidth) / 2
        y: chineseClock.sideways ? (chineseClock.height - implicitHeight) / 2 : chineseClock.edge === "bottom" ? -implicitHeight - 6 : chineseClock.height + 6
    }

    PopupWindow {
        id: ringWindow

        property real reveal: 0
        // Kept while the window closes
        property var ring: ({ kind: "alarm", name: "", at: 0 })

        function appear() {
            ring = alarms.ringing
            placeRing()
            ringFade.to = 1
            ringFade.restart()
            show()
        }

        function placeRing() {
            place(chineseClock, chineseClock.edge, chineseClock.settings.popupGap, "center")
        }

        function leave() {
            ringFade.to = 0
            ringFade.restart()
        }

        objectName: "ringing"
        title: ring.kind === "timer" ? chineseClock.tr.timerWindow : chineseClock.tr.alarmWindow
        width: chineseClock.settings.popupWidth
        height: ringContent.implicitHeight + 32
        // Never takes focus while you type
        flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
            | Qt.WindowDoesNotAcceptFocus
        onHeightChanged: if (visible) placeRing()

        NumberAnimation {
            id: ringFade

            target: ringWindow
            property: "reveal"
            duration: to === 1 ? chineseClock.settings.popupOpenDuration : chineseClock.settings.popupCloseDuration
            easing.type: to === 1 ? Easing.OutCubic : Easing.InCubic
            onFinished: {
                if (to === 0)
                    ringWindow.hide()
            }
        }

        Connections {
            target: alarms
            function onRingingChanged() {
                if (chineseClock.rings)
                    ringWindow.ring = alarms.ringing
            }
        }

        Backdrop {
            bar: ringWindow.visible ? chineseClock.Window.window : null
            item: ringSurface
        }

        Rectangle {
            id: ringSurface

            anchors.fill: parent
            radius: chineseClock.settings.popupRadius
            color: chineseClock.settings.popupColor
            border.width: 1
            border.color: chineseClock.settings.popupBorderColor
            opacity: ringWindow.reveal
            scale: 0.85 + ringWindow.reveal * 0.15
            transformOrigin: chineseClock.edge === "bottom" ? Item.Bottom : chineseClock.edge === "left" ? Item.Left
                : chineseClock.edge === "right" ? Item.Right : Item.Top
            palette.active.accent: chineseClock.settings.accentColor
            palette.inactive.accent: chineseClock.settings.accentColor

            Control {
                x: 16
                y: 16
                width: parent.width - 32
                font: chineseClock.settings.popupFont
                contentItem: ColumnLayout {
                    id: ringContent

                    spacing: 0

                    Row {
                        spacing: 8

                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ringWindow.ring.kind === "timer" ? chineseClock.settings.icons.timer : chineseClock.settings.icons.alarm
                            font.pixelSize: 14
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ringWindow.title
                            textFormat: Text.PlainText
                            font: chineseClock.settings.popupSmallFont
                            color: chineseClock.settings.popupSecondaryTextColor
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        objectName: "ringTitle"
                        text: chineseClock.ringTitle(ringWindow.ring)
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        font: chineseClock.settings.popupTitleFont
                        color: chineseClock.settings.popupTextColor
                    }

                    Text {
                        visible: text !== ""
                        objectName: "ringText"
                        text: chineseClock.ringText(ringWindow.ring)
                        textFormat: Text.PlainText
                        font: chineseClock.settings.popupFont
                        color: chineseClock.settings.popupSecondaryTextColor
                    }

                    ButtonPair {
                        Layout.topMargin: 12
                        main: chineseClock.tr.stop
                        other: `${chineseClock.tr.snooze} ${chineseClock.settings.snoozeMinutes} ${chineseClock.tr.snoozeUnit}`
                        onMainClicked: alarms.stop()
                        onOtherClicked: alarms.snooze(chineseClock.settings.snoozeMinutes)
                    }
                }
            }
        }
    }

    BackdropPopup {
        id: calendar

        readonly property int contentMargin: 16
        readonly property int pageTopMargin: chineseClock.settings.showAlarms ? 57 : 12
        readonly property int tabBarHeight: 45
        readonly property string monthHeading: {
            const shown = `${year}年${month + 1}月`
            if (!chineseClock.settings.showLunar)
                return shown
            const info = chineseClock.lunar.date(year, month + 1, 15)
            return info.monthPrefix ? `${shown}  ${info.ganZhi}年${info.monthPrefix}` : shown
        }

        property real reveal: 0
        property date today: new Date()
        property int month: today.getMonth()
        property int year: today.getFullYear()

        function showMonth(offset: int) {
            const shown = new Date(year, month + offset, 1)
            month = shown.getMonth()
            year = shown.getFullYear()
        }

        objectName: "calendar"
        title: chineseClock.tr.calendar
        width: chineseClock.settings.popupWidth
        height: chineseClock.settings.popupHeight - (chineseClock.settings.showAlarms ? 0 : tabBarHeight)
        anchor: chineseClock
        font: chineseClock.settings.popupFont
        theme: chineseClock.theme
        backdropItem: surface
        enter: NumberAnimation { target: calendar; property: "reveal"; to: 1; duration: chineseClock.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: calendar; property: "reveal"; to: 0; duration: chineseClock.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (visible)
                return
            reveal = 0
            // It waited for the popup to close
            if (chineseClock.rings)
                ringWindow.appear()
        }

        Rectangle {
            id: surface

            anchors.fill: parent
            radius: chineseClock.settings.popupRadius
            color: chineseClock.settings.popupColor
            palette.active.accent: chineseClock.settings.accentColor
            palette.inactive.accent: chineseClock.settings.accentColor
            border.width: 1
            border.color: chineseClock.settings.popupBorderColor
            opacity: calendar.reveal
            scale: 0.85 + calendar.reveal * 0.15
            transformOrigin: chineseClock.edge === "bottom" ? Item.Bottom : chineseClock.edge === "left" ? Item.Left
                : chineseClock.edge === "right" ? Item.Right : Item.Top

            TabBar {
                id: tabs

                objectName: "tabs"
                x: 8
                y: 1
                width: parent.width - 16
                visible: chineseClock.settings.showAlarms
                background: null

                Repeater {
                    model: [chineseClock.tr.calendar, chineseClock.tr.alarms, chineseClock.tr.timer, chineseClock.tr.cities]

                    delegate: TabButton {
                        required property string modelData

                        text: modelData
                        font: chineseClock.settings.popupTabFont
                        leftPadding: 8
                        rightPadding: 8
                        onClicked: chineseClock.editor = ""
                    }
                }
            }

            Rectangle {
                x: 1
                y: 44
                width: parent.width - 2
                height: 1
                visible: tabs.visible
                color: chineseClock.settings.popupDividerColor
            }

            // Calendar page
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: calendar.contentMargin
                anchors.topMargin: calendar.pageTopMargin
                visible: chineseClock.editor === "" && tabs.currentIndex === 0
                spacing: 8

                RowLayout {
                    spacing: 0

                    Text {
                        objectName: "title"
                        Layout.fillWidth: true
                        text: calendar.monthHeading
                        textFormat: Text.PlainText
                        font: chineseClock.settings.popupTitleFont
                        color: chineseClock.settings.popupTextColor
                    }

                    IconButton {
                        text: chineseClock.settings.icons.previous
                        Accessible.name: chineseClock.tr.previousMonth
                        onClicked: calendar.showMonth(-1)
                    }

                    IconButton {
                        text: chineseClock.settings.icons.next
                        Accessible.name: chineseClock.tr.nextMonth
                        onClicked: calendar.showMonth(1)
                    }
                }

                GridLayout {
                    columns: chineseClock.settings.showWeekNumbers ? 2 : 1
                    columnSpacing: 4
                    rowSpacing: 4

                    Item {
                        visible: chineseClock.settings.showWeekNumbers
                    }

                    DayOfWeekRow {
                        Layout.fillWidth: true
                        locale: chineseClock.locale

                        delegate: Text {
                            required property string shortName

                            text: shortName
                            color: chineseClock.settings.popupOffTextColor
                            font: chineseClock.settings.weekdayFont
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }

                    WeekNumberColumn {
                        visible: chineseClock.settings.showWeekNumbers
                        Layout.fillHeight: true
                        month: calendar.month
                        year: calendar.year
                        locale: chineseClock.locale

                        delegate: Text {
                            required property int weekNumber

                            text: weekNumber
                            color: chineseClock.settings.popupOffTextColor
                            font: chineseClock.settings.weekNumberFont
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    MonthGrid {
                        id: grid

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        month: calendar.month
                        year: calendar.year
                        locale: chineseClock.locale

                        delegate: Item {
                            id: day

                            required property var model
                            readonly property bool today: model.date.toDateString() === calendar.today.toDateString()
                            readonly property var lunar: chineseClock.lunar.date(model.date.getFullYear(), model.date.getMonth() + 1, model.date.getDate())
                            readonly property color textColor: today ? chineseClock.settings.todayTextColor
                                : model.month === grid.month ? chineseClock.settings.popupTextColor : chineseClock.settings.popupOffTextColor

                            Rectangle {
                                anchors.centerIn: parent
                                width: 32
                                height: chineseClock.settings.showLunar ? 34 : 28
                                radius: 8
                                color: chineseClock.settings.accentColor
                                visible: day.today
                                z: -1
                            }

                            Column {
                                anchors.centerIn: parent
                                width: parent.width
                                spacing: 0

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: day.model.day
                                    textFormat: Text.PlainText
                                    color: day.textColor
                                    font: chineseClock.settings.popupSmallFont
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: chineseClock.settings.showLunar && day.lunar.short !== ""
                                    text: day.lunar.short
                                    textFormat: Text.PlainText
                                    color: day.textColor
                                    opacity: 0.75
                                    font.family: chineseClock.settings.popupSmallFont.family
                                    font.pixelSize: 8
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }
                        }
                    }
                }
            }

            // Alarms page
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: calendar.contentMargin
                anchors.topMargin: 59
                visible: chineseClock.editor === "" && tabs.currentIndex === 1
                spacing: 12

                CardList {
                    objectName: "alarms"
                    rows: chineseClock.alarmCards
                    delegate: AlarmCard {}

                    Text {
                        anchors.centerIn: parent
                        visible: parent.count === 0
                        text: chineseClock.tr.noAlarms
                        textFormat: Text.PlainText
                        font: chineseClock.settings.popupFont
                        color: chineseClock.settings.popupSecondaryTextColor
                    }
                }

                Button {
                    Layout.fillWidth: true
                    text: chineseClock.tr.addAlarm
                    highlighted: true
                    onClicked: chineseClock.addAlarm()
                }
            }

            // Alarm editor
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: calendar.contentMargin
                anchors.topMargin: calendar.pageTopMargin
                visible: chineseClock.editor === "alarm"
                spacing: 0

                Picker {
                    Loop {
                        id: hourLoop

                        name: chineseClock.tr.hours
                        model: chineseClock.twelveHours ? 12 : 24
                        first: chineseClock.twelveHours ? 1 : 0
                        onAccepted: chineseClock.saveAlarm()
                    }

                    PickerLine {}

                    Loop {
                        id: minuteLoop

                        objectName: "minutes"
                        name: chineseClock.tr.minutes
                        model: 60
                        onAccepted: chineseClock.saveAlarm()
                    }

                    PickerLine {
                        visible: chineseClock.twelveHours
                    }

                    ListView {
                        id: halfList

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        visible: chineseClock.twelveHours
                        clip: true
                        activeFocusOnTab: true
                        boundsBehavior: Flickable.StopAtBounds
                        preferredHighlightBegin: 40
                        preferredHighlightEnd: 80
                        highlightRangeMode: ListView.StrictlyEnforceRange
                        snapMode: ListView.SnapToItem
                        highlightMoveDuration: 150
                        model: [chineseClock.tr.am, chineseClock.tr.pm]
                        Keys.onReturnPressed: chineseClock.saveAlarm()

                        delegate: PickerRow {
                            required property string modelData
                            required property int index

                            width: ListView.view.width
                            text: modelData
                            chosen: ListView.isCurrentItem
                            onClicked: halfList.currentIndex = index
                        }
                    }
                }

                Row {
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    spacing: (width - 7 * 32) / 6

                    Repeater {
                        model: 7

                        delegate: DayButton {}
                    }
                }

                Text {
                    Layout.topMargin: 6
                    text: chineseClock.editDays.length > 0 ? chineseClock.daysText(chineseClock.editDays)
                        : `${chineseClock.tr.once}，${chineseClock.onceText(chineseClock.editHour(), minuteLoop.value)}`
                    textFormat: Text.PlainText
                    font: chineseClock.settings.popupSmallFont
                    color: chineseClock.settings.popupSecondaryTextColor
                }

                RowLayout {
                    Layout.topMargin: 10
                    spacing: 8

                    TextField {
                        id: nameField

                        ContextMenu.menu: null
                        Layout.fillWidth: true
                        placeholderText: chineseClock.tr.name
                        maximumLength: 100
                        onAccepted: chineseClock.saveAlarm()
                    }

                    IconButton {
                        visible: chineseClock.editId > 0
                        text: chineseClock.settings.icons.remove
                        size: 14
                        Accessible.name: chineseClock.tr.deleteAlarm
                        onClicked: {
                            alarms.removeAlarm(chineseClock.editId)
                            chineseClock.editor = ""
                        }
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                ButtonPair {
                    main: chineseClock.tr.save
                    other: chineseClock.tr.cancel
                    onMainClicked: chineseClock.saveAlarm()
                    onOtherClicked: chineseClock.editor = ""
                }
            }

            // Timers page
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: calendar.contentMargin
                anchors.topMargin: 59
                visible: chineseClock.editor === "" && tabs.currentIndex === 2
                spacing: 8

                CardList {
                    rows: alarms.timers
                    delegate: TimerCard {}

                    Text {
                        anchors.centerIn: parent
                        visible: parent.count === 0
                        text: chineseClock.tr.noTimers
                        textFormat: Text.PlainText
                        font: chineseClock.settings.popupFont
                        color: chineseClock.settings.popupSecondaryTextColor
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: chineseClock.settings.timerMinutes

                        delegate: Button {
                            required property int modelData

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            leftPadding: 0
                            rightPadding: 0
                            text: `${modelData} ${chineseClock.tr.quickTimerUnit}`
                            font: chineseClock.settings.popupSmallFont
                            onClicked: alarms.runTimer(modelData * 60, "")
                        }
                    }
                }

                Button {
                    Layout.fillWidth: true
                    Layout.topMargin: 3
                    text: chineseClock.tr.addTimer
                    highlighted: true
                    onClicked: chineseClock.addTimer()
                }
            }

            // Timer editor
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: calendar.contentMargin
                anchors.topMargin: calendar.pageTopMargin
                visible: chineseClock.editor === "timer"
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Repeater {
                        model: [chineseClock.tr.hours, chineseClock.tr.minutes, chineseClock.tr.seconds]

                        delegate: Text {
                            required property string modelData

                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            text: modelData
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            font: chineseClock.settings.popupSmallFont
                            color: chineseClock.settings.popupSecondaryTextColor
                        }
                    }
                }

                Picker {
                    Layout.topMargin: 8

                    Loop {
                        id: timerHours

                        name: chineseClock.tr.hours
                        model: 24
                        onAccepted: chineseClock.startTimer()
                    }

                    PickerLine {}

                    Loop {
                        id: timerMinutes

                        name: chineseClock.tr.minutes
                        model: 60
                        onAccepted: chineseClock.startTimer()
                    }

                    PickerLine {}

                    Loop {
                        id: timerSeconds

                        name: chineseClock.tr.seconds
                        model: 60
                        onAccepted: chineseClock.startTimer()
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                TextField {
                    id: timerName

                    ContextMenu.menu: null
                    Layout.fillWidth: true
                    Layout.bottomMargin: 26
                    placeholderText: chineseClock.tr.name
                    maximumLength: 100
                    onAccepted: chineseClock.startTimer()
                }

                ButtonPair {
                    main: chineseClock.tr.start
                    mainEnabled: timerHours.value + timerMinutes.value + timerSeconds.value > 0
                    other: chineseClock.tr.cancel
                    onMainClicked: chineseClock.startTimer()
                    onOtherClicked: chineseClock.editor = ""
                }
            }

            // Cities page
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                anchors.topMargin: 59
                visible: chineseClock.editor === "" && tabs.currentIndex === 3
                spacing: 12

                CardList {
                    objectName: "cities"
                    rows: chineseClock.cityCards
                    delegate: CityCard {}
                }

                Button {
                    objectName: "addCity"
                    Layout.fillWidth: true
                    text: chineseClock.tr.addCity
                    highlighted: true
                    onClicked: chineseClock.addCity()
                }
            }

            // City search
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                anchors.topMargin: 59
                visible: chineseClock.editor === "city"
                spacing: 8

                TextField {
                    id: cityField

                    objectName: "search"
                    ContextMenu.menu: null
                    Layout.fillWidth: true
                    placeholderText: chineseClock.tr.searchCity
                    onAccepted: {
                        if (text.trim() !== "" && cityList.count > 0)
                            chineseClock.saveCity(cityList.model[0].name)
                    }
                }

                ListView {
                    id: cityList

                    objectName: "found"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: chineseClock.findCities(cityField.text)
                    delegate: CityRow {}
                    ScrollBar.vertical: ScrollBar {}

                    Text {
                        anchors.centerIn: parent
                        visible: parent.count === 0
                        text: chineseClock.tr.noCityFound
                        textFormat: Text.PlainText
                        font: chineseClock.settings.popupFont
                        color: chineseClock.settings.popupSecondaryTextColor
                    }
                }

                Button {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    text: chineseClock.tr.cancel
                    onClicked: chineseClock.editor = ""
                }
            }
        }
    }
}
