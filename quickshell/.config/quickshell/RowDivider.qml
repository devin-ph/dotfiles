import QtQuick

// A thin vertical rule between groups in a row (the annotator's pill).
Rectangle {
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: 1; height: 22
    color: Theme.fade(Theme.palette.text, .1)
}
