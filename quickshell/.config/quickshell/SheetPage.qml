import QtQuick

// One page of a sheet that pushes pages sideways (the right island's sheets and the control centre's panels).
// arrive(direction) slides it in from Theme.pushDistance on that side and fades it in; leave(direction) slides
// it out the other way and fades it, then hides it and signals gone(). A shared-axis push: a page
// going deeper arrives from the right (direction 1), going back from the left (-1).
Item {
    id: page
    signal gone()
    visible: false
    opacity: 0
    x: shift.value
    Spring { id: shift; epsilon: .05 }
    function show(): void {
        arriving.stop(); leaving.stop();
        shift.jump(0);
        opacity = 1; visible = true;
    }
    function arrive(direction: int): void {
        leaving.stop();
        visible = true;
        shift.jump(Theme.pushDistance * direction); shift.to(0, Theme.springs.move);
        arriving.restart();
    }
    function leave(direction: int): void {
        arriving.stop();
        shift.to(-Theme.pushDistance * direction, Theme.springs.move);
        leaving.restart();
    }
    SequentialAnimation {
        id: arriving
        PropertyAction { target: page; property: "opacity"; value: 0 }
        PauseAnimation { duration: Theme.motionPushDelay }
        NumberAnimation { target: page; property: "opacity"; to: 1; duration: Theme.motionPushIn; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEaseOut }
    }
    SequentialAnimation {
        id: leaving
        NumberAnimation { target: page; property: "opacity"; to: 0; duration: Theme.motionPushOut; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEaseIn }
        PropertyAction { target: page; property: "visible"; value: false }
        ScriptAction { script: page.gone() }
    }
}
