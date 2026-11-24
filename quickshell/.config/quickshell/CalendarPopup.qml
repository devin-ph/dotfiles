pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "CalendarMath.js" as Dates

PopupSheet {
    id: root
    tone: Theme.palette.toneCalendar
    required property date now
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
    title: "Calendar"
    onOpened: pickingYear = false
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
        root.focusContent();
    }
    function choose(day: date): void {
        if (day.getFullYear() < 1600 || day.getFullYear() > 9999) return;
        selected = day;
        month = Dates.monthStart(day);
        root.focusContent();
    }
    component Action: ControlButton {
        implicitWidth: Theme.controlHeight
        Keys.forwardTo: [root.keyScope]
    }
    sheetBody: Component {
        Column {
            id: body
            spacing: Theme.sectionGap
            Connections {
                target: root
                function onNavigationKey(event): void {
                    if (yearEntry.focus) return;
                    let delta = 0;
                    if (event.key === Qt.Key_Left) delta = -1;
                    else if (event.key === Qt.Key_Right) delta = 1;
                    else if (event.key === Qt.Key_Up) delta = -7;
                    else if (event.key === Qt.Key_Down) delta = 7;
                    else if (event.key === Qt.Key_PageUp) root.browse(event.modifiers & Qt.ControlModifier ? -12 : -1);
                    else if (event.key === Qt.Key_PageDown) root.browse(event.modifiers & Qt.ControlModifier ? 12 : 1);
                    else if (event.key === Qt.Key_Home || event.key === Qt.Key_T) root.today();
                    else return;
                    if (delta) root.choose(Dates.shiftDay(root.selected, delta));
                    event.accepted = true;
                }
            }
            // Hero: the selected day, its weekday above its date.
            Column {
                width: parent.width; spacing: 2
                UiText { text: root.locale.dayName(root.selected.getDay(), Locale.LongFormat); role: "overline"; color: root.tone }
                UiText { width: parent.width; elide: Text.ElideRight; text: root.selected.toLocaleDateString(root.locale, root.dateFormat); role: "hero"; color: Theme.palette.bright }
            }
            Rectangle { width: parent.width; height: 1; color: Theme.fade(Theme.palette.text, .07) }
            // Month navigation: ‹ Month Year › and Today.
            RowLayout {
                width: parent.width; height: Theme.controlHeight; spacing: Theme.tightGap
                Action {
                    symbol: "go-previous"; category: "actions"
                    hint: root.pickingYear ? "Previous 12 years" : "Previous month"; Accessible.name: hint
                    onClicked: root.pickingYear ? root.yearPage -= 12 : root.browse(-1)
                }
                Action {
                    Layout.fillWidth: true
                    text: root.pickingYear ? root.yearPage + " – " + (root.yearPage + 11) : root.locale.standaloneMonthName(root.month.getMonth()) + " " + root.month.getFullYear()
                    textRole: "label"; emphasized: true
                    hint: root.pickingYear ? "Back to the month" : "Choose a year"; Accessible.name: text
                    onClicked: { root.yearPage = Math.floor(root.month.getFullYear() / 12) * 12; root.pickingYear = !root.pickingYear; }
                }
                Action {
                    symbol: "go-next"; category: "actions"
                    hint: root.pickingYear ? "Next 12 years" : "Next month"; Accessible.name: hint
                    onClicked: root.pickingYear ? root.yearPage += 12 : root.browse(1)
                }
                Action {
                    text: "Today"; implicitWidth: 64; textRole: "body"
                    accent: root.tone
                    hint: "Arrows select a day · PgUp/PgDn month · Ctrl+PgUp/PgDn year · T today"
                    Accessible.name: "Today"
                    onClicked: root.today()
                }
            }
            Item {
                id: calendarArea
                width: parent.width; height: 22 + 6 * 36
                // The selected day's soft tint: one circle that slides from cell to cell. It
                // snaps instead when the month changes, and gives way to today's solid circle.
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
                    const y = 22 + Math.floor(selectedCell / 7) * 36 + (36 - tint.height) / 2;
                    tintX.stop(); tintY.stop();
                    if (!animate) { tint.x = x; tint.y = y; return; }
                    tintX.to = x; tintY.to = y;
                    tintX.start(); tintY.start();
                }
                onSelectedCellChanged: placeTint()
                onCellWidthChanged: { tintMonth = ""; placeTint(); }
                Connections { target: root; function onMonthChanged(): void { calendarArea.placeTint(); } }
                Component.onCompleted: placeTint()
                Rectangle {
                    id: tint
                    width: 32; height: 32; radius: 16
                    color: Theme.fade(root.tone, Theme.selectedAlpha)
                    opacity: calendarArea.selectedCell >= 0 && !root.pickingYear && !Dates.same(root.selected, root.now) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutQuint } }
                    NumberAnimation { id: tintX; target: tint; property: "x"; duration: 280; easing.type: Easing.OutQuint }
                    NumberAnimation { id: tintY; target: tint; property: "y"; duration: 280; easing.type: Easing.OutQuint }
                }
                Column {
                    anchors.fill: parent
                    visible: !root.pickingYear
                    Row {
                        width: parent.width; height: 22
                        Repeater {
                            model: 7
                            UiText {
                                required property int index
                                width: body.width / 7; height: 22
                                text: root.locale.dayName((root.firstDay + index) % 7, Locale.ShortFormat); role: "overline"
                                color: Theme.palette.muted
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                    Grid {
                        columns: 7; width: parent.width
                        Repeater {
                            model: 42
                            delegate: Action {
                                id: day
                                required property int index
                                readonly property date dayDate: Dates.cell(root.month, index, root.firstDay)
                                readonly property bool isToday: Dates.same(dayDate, root.now)
                                readonly property bool isSelected: Dates.same(dayDate, root.selected)
                                readonly property bool inMonth: dayDate.getMonth() === root.month.getMonth()
                                width: body.width / 7; height: 36
                                text: dayDate.getDate()
                                Accessible.name: dayDate.toLocaleDateString(root.locale, Locale.LongFormat)
                                background: Item {
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 32; height: 32; radius: 16
                                        color: day.isToday ? root.tone
                                            : day.hovered && !day.isSelected ? Theme.fade(Theme.palette.text, Theme.hoverAlpha) : "transparent"
                                        // Only keyboard focus draws a ring.
                                        border.width: day.visualFocus ? Theme.focusWidth : 0
                                        border.color: Theme.palette.focus
                                        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                                    }
                                }
                                contentItem: UiText {
                                    text: day.text
                                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                                    color: day.isToday ? Theme.palette.onAccent : day.isSelected ? Theme.palette.bright : Theme.palette.text
                                    opacity: day.inMonth ? 1 : .35
                                    strong: day.isSelected || day.isToday
                                }
                                onClicked: root.choose(dayDate)
                            }
                        }
                    }
                }
                Column {
                    anchors.fill: parent; visible: root.pickingYear; spacing: Theme.headerGap
                    Grid {
                        columns: 3
                        Repeater {
                            model: 12
                            Action {
                                required property int index
                                width: body.width / 3; height: 44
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
                        width: parent.width; spacing: Theme.gap
                        UiText { text: "Go to year"; role: "supporting" }
                        TextField {
                            id: yearEntry
                            Layout.fillWidth: true; implicitHeight: Theme.controlHeight
                            text: root.month.getFullYear()
                            selectByMouse: true; maximumLength: 4
                            cursorVisible: focus
                            font.family: Theme.monoFont; font.pixelSize: Theme.typeScale.label
                            color: Theme.palette.text
                            selectionColor: Theme.palette.selectionFill; selectedTextColor: Theme.palette.onSelection
                            validator: IntValidator { bottom: 1600; top: 9999 }
                            background: Rectangle {
                                radius: Theme.controlRadius
                                color: Theme.palette.cardRaised
                                border.width: 1; border.color: yearEntry.activeFocus ? Theme.palette.focus : Theme.palette.edge
                            }
                            onAccepted: if (acceptableInput) root.chooseYear(Number(text))
                        }
                        Action { text: "Go"; accent: root.tone; onClicked: if (yearEntry.acceptableInput) root.chooseYear(Number(yearEntry.text)) }
                    }
                }
            }
        }
    }
}
