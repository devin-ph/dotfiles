import QtQuick

// A spring that follows `goal`: it jumps there at first, then springs to each new goal on `spec`
// (the move spring unless told otherwise).
Spring {
    id: root
    property real goal: 0
    property var spec: Theme.springs.move
    property bool seeded: false
    onGoalChanged: if (seeded) to(goal, spec); else jump(goal)
    Component.onCompleted: { jump(goal); seeded = true; }
}
