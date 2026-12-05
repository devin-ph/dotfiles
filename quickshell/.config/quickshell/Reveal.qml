import QtQuick

// Content that opens and closes in place (a setting's Manual fields): its height grows to the
// content's and back while the content fades with it, so what lies below slides instead of jumping.
Item {
    id: root
    property bool shown: false
    default property alias content: body.data
    width: parent ? parent.width : 0
    height: shown ? body.implicitHeight : 0
    clip: true
    visible: height > 0
    Behavior on height { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutCubic } }
    Item {
        id: body
        width: parent.width
        implicitHeight: childrenRect.height
        opacity: root.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutCubic } }
    }
}
