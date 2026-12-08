pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "CalendarMath.js" as Dates

// Calendar view embedded inside the shared CenterSheet (DESIGN.md §6.4): Editorial Serif (Lora)
// date hero above a spacious borderless Washi month grid, with today marked by a clean Enso ink
// ring (1.6 px accent ring + 14% tint wash). Zero hover hints.
Item {
    id: root
    required property date now
    property Item keyScope: null
    property color tone: Theme.palette.primary
    property date selected: Dates.date(now.getFullYear(), now.getMonth(), now.getDate())
    property date month: Dates.monthStart(now)
    property bool pickingYear: false
    property int yearPage: Math.floor(month.getFullYear() / 12) * 12
    readonly property string selectedIso: Qt.formatDate(selected, "yyyy-MM-dd")
    readonly property string monthIso: Qt.formatDate(month, "yyyy-MM")
    // Names, formats and the first day of the week follow the system locale.
    readonly property var locale: Qt.locale()
    readonly property int firstDay: locale.firstDayOfWeek
    // The locale's long date without its weekday ("MMMM d, yyyy" for en_US).
    readonly property string dateFormat: locale.dateFormat(Locale.LongFormat).replace(/^dddd[,.\s]*|[,\s]*dddd/, "")
    readonly property var rows: Array.from(body.children)
    signal focusSheetRequested()

    implicitHeight: body.implicitHeight

    function resetView(): void {
        pickingYear = false;
    }
    function today(): void {
        selected = Dates.date(now.getFullYear(), now.getMonth(), now.getDate());
        month = Dates.monthStart(selected);
        pickingYear = false;
    }
    function browse(offset: int): void {
        const next = Dates.shiftMonth(month, offset);
        if (next.getFullYear() >= 1600 && next.getFullYear() <= 9999) month = next;
    }
    function chooseYear(year: int): void {
        if (year < 1600 || year > 9999) return;
        month = Dates.date(year, month.getMonth(), 1);
        pickingYear = false;
        focusSheetRequested();
    }
    function choose(day: date): void {
        if (day.getFullYear() < 1600 || day.getFullYear() > 9999) return;
        selected = day;
        month = Dates.monthStart(day);
        focusSheetRequested();
    }
    function handleNavigationKey(event: var): void {
        if (yearEntry.focus) return;
        let delta = 0;
        if (event.key === Qt.Key_Left) delta = -1;
        else if (event.key === Qt.Key_Right) delta = 1;
        else if (event.key === Qt.Key_Up) delta = -7;
        else if (event.key === Qt.Key_Down) delta = 7;
        else if (event.key === Qt.Key_PageUp) browse(event.modifiers & Qt.ControlModifier ? -12 : -1);
        else if (event.key === Qt.Key_PageDown) browse(event.modifiers & Qt.ControlModifier ? 12 : 1);
        else if (event.key === Qt.Key_Home || event.key === Qt.Key_T) today();
        else return;
        if (delta) choose(Dates.shiftDay(selected, delta));
        event.accepted = true;
    }

    component Action: ControlButton {
        implicitWidth: Theme.controlHeight
        Keys.forwardTo: root.keyScope ? [root.keyScope] : []
    }

    Column {
        id: body
        width: parent.width
        spacing: Theme.headerGap

        // Editorial Serif (Lora) date hero: calm weekday above large date.
        Column {
            width: parent.width
            spacing: 3
            UiText {
                text: root.locale.dayName(root.selected.getDay(), Locale.LongFormat)
                role: "editorial"
                face: "serif"
                font.pixelSize: 13
                color: Theme.roles.accent_bright
            }
            UiText {
                width: parent.width
                elide: Text.ElideRight
                text: root.selected.toLocaleDateString(root.locale, root.dateFormat)
                role: "hero"
                face: "serif"
                font.pixelSize: 28
                color: Theme.palette.bright
            }
        }

        // Delicate 1 px ink divider.
        Rectangle { width: parent.width; height: 1; color: Theme.palette.divider }

        // Month navigation: light Phosphor carets, centered Month Year, and Today.
        RowLayout {
            width: parent.width
            height: Theme.controlHeight
            spacing: Theme.tightGap
            Action {
                symbol: "go-previous"; category: "actions"
                Accessible.name: root.pickingYear ? "Previous 12 years" : "Previous month"
                onClicked: root.pickingYear ? root.yearPage -= 12 : root.browse(-1)
            }
            Action {
                Layout.fillWidth: true
                text: root.pickingYear ? root.yearPage + " – " + (root.yearPage + 11) : root.locale.standaloneMonthName(root.month.getMonth()) + " " + root.month.getFullYear()
                textRole: "label"; emphasized: true
                Accessible.name: text
                onClicked: { root.yearPage = Math.floor(root.month.getFullYear() / 12) * 12; root.pickingYear = !root.pickingYear; }
            }
            Action {
                symbol: "go-next"; category: "actions"
                Accessible.name: root.pickingYear ? "Next 12 years" : "Next month"
                onClicked: root.pickingYear ? root.yearPage += 12 : root.browse(1)
            }
            Action {
                text: "Today"; implicitWidth: 64; textRole: "body"
                accent: root.tone
                Accessible.name: "Today"
                onClicked: root.today()
            }
        }

        Item {
            id: calendarArea
            width: parent.width
            height: 24 + 6 * 36
            readonly property real cellWidth: width / 7
            readonly property int selectedCell: {
                for (let i = 0; i < 42; ++i) if (Dates.same(Dates.cell(root.month, i, root.firstDay), root.selected)) return i;
                return -1;
            }
            property string tintMonth: ""
            function placeTint(): void {
                const key = root.month.getFullYear() + "-" + root.month.getMonth();
                const animate = key === tintMonth && tint.opacity > 0;
                tintMonth = key;
                if (selectedCell < 0) return;
                const x = (selectedCell % 7) * cellWidth + (cellWidth - tint.width) / 2;
                const y = 24 + Math.floor(selectedCell / 7) * 36 + (36 - tint.height) / 2;
                if (!animate) { tintX.jump(x); tintY.jump(y); return; }
                tintX.to(x, Theme.springs.glide); tintY.to(y, Theme.springs.glide);
            }
            onSelectedCellChanged: placeTint()
            onCellWidthChanged: { tintMonth = ""; placeTint(); }
            Connections { target: root; function onMonthChanged(): void { calendarArea.placeTint(); } }
            Component.onCompleted: placeTint()

            // Soft ink wash sliding smoothly to the selected day (gives way to Today's Enso ring).
            Rectangle {
                id: tint
                width: 32; height: 32; radius: 16
                color: Theme.fade(root.tone, Theme.selectedAlpha)
                opacity: calendarArea.selectedCell >= 0 && !root.pickingYear && !Dates.same(root.selected, root.now) ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEaseOut } }
                x: tintX.value; y: tintY.value
                Spring { id: tintX; epsilon: .05 }
                Spring { id: tintY; epsilon: .05 }
            }

            Column {
                anchors.fill: parent
                visible: !root.pickingYear

                Row {
                    width: parent.width
                    height: 24
                    Repeater {
                        model: 7
                        UiText {
                            required property int index
                            width: body.width / 7
                            height: 24
                            text: root.locale.dayName((root.firstDay + index) % 7, Locale.ShortFormat)
                            role: "overline"
                            color: Theme.palette.muted
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                Grid {
                    columns: 7
                    width: parent.width
                    Repeater {
                        model: 42
                        delegate: Action {
                            id: day
                            required property int index
                            readonly property date dayDate: Dates.cell(root.month, index, root.firstDay)
                            readonly property bool isToday: Dates.same(dayDate, root.now)
                            readonly property bool isSelected: Dates.same(dayDate, root.selected)
                            readonly property bool inMonth: dayDate.getMonth() === root.month.getMonth()
                            width: body.width / 7
                            height: 36
                            text: dayDate.getDate()
                            Accessible.name: dayDate.toLocaleDateString(root.locale, Locale.LongFormat)

                            background: Item {
                                // Clean Enso ink ring for Today: 1.6 px accent ring + soft 14% accent tint wash.
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 32; height: 32; radius: 16
                                    color: day.isToday ? Theme.fade(root.tone, .14)
                                        : day.hovered && !day.isSelected ? Theme.fade(Theme.palette.text, Theme.hoverAlpha)
                                        : "transparent"
                                    border.width: day.isToday ? 1.6 : (day.visualFocus ? Theme.focusWidth : 0)
                                    border.color: day.isToday ? root.tone : Theme.palette.focus
                                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                                }
                                // Preserve crisp keyboard focus ring around Today without erasing its Enso stroke.
                                Rectangle {
                                    anchors.centerIn: parent
                                    visible: day.isToday && day.visualFocus
                                    width: 36; height: 36; radius: 18
                                    color: "transparent"
                                    border.width: Theme.focusWidth
                                    border.color: Theme.palette.focus
                                }
                            }

                            contentItem: UiText {
                                text: day.text
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                color: day.isToday ? Theme.roles.accent_bright
                                    : day.isSelected ? Theme.palette.bright
                                    : Theme.palette.text
                                opacity: day.inMonth ? 1 : .35
                                strong: day.isSelected || day.isToday
                            }
                            onClicked: root.choose(dayDate)
                        }
                    }
                }
            }

            Column {
                anchors.fill: parent
                visible: root.pickingYear
                spacing: Theme.headerGap
                Grid {
                    columns: 3
                    Repeater {
                        model: 12
                        Action {
                            required property int index
                            width: body.width / 3
                            height: 44
                            text: root.yearPage + index
                            textRole: "label"
                            selected: Number(text) === root.month.getFullYear()
                            accent: root.tone
                            enabled: Number(text) >= 1600 && Number(text) <= 9999
                            onClicked: root.chooseYear(Number(text))
                        }
                    }
                }
                RowLayout {
                    width: parent.width
                    spacing: Theme.gap
                    UiText { text: "Go to year"; role: "supporting" }
                    TextField {
                        id: yearEntry
                        Layout.fillWidth: true
                        implicitHeight: Theme.controlHeight
                        text: root.month.getFullYear()
                        selectByMouse: true
                        maximumLength: 4
                        cursorVisible: focus
                        font.family: Theme.monoFont
                        font.pixelSize: Theme.typeScale.label
                        color: Theme.palette.text
                        selectionColor: Theme.palette.selectionFill
                        selectedTextColor: Theme.palette.onSelection
                        validator: IntValidator { bottom: 1600; top: 9999 }
                        background: Rectangle {
                            radius: Theme.controlRadius
                            color: Theme.palette.cardRaised
                            border.width: 1
                            border.color: yearEntry.activeFocus ? Theme.palette.focus : Theme.palette.edge
                        }
                        onAccepted: if (acceptableInput) root.chooseYear(Number(text))
                    }
                    Action { text: "Go"; accent: root.tone; onClicked: if (yearEntry.acceptableInput) root.chooseYear(Number(yearEntry.text)) }
                }
            }
        }
    }
}
