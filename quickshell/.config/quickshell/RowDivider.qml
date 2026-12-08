import QtQuick

// A delicate 1 px ink divider between groups in a row (DESIGN.md §3.2).
Rectangle {
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: 1; height: 22
    color: Theme.palette.divider
}
