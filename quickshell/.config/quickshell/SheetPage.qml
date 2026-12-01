import QtQuick

// One page of a sheet that pushes pages sideways (the control centre's main page and panels).
// arrive(direction) slides it in from 44 px on that side and fades it in; leave(direction) slides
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
        shift.jump(44 * direction); shift.to(0, Theme.springs.panel);
        arriving.restart();
    }
    function leave(direction: int): void {
        arriving.stop();
        shift.to(-44 * direction, Theme.springs.panel);
        leaving.restart();
    }
    SequentialAnimation {
        id: arriving
        PropertyAction { target: page; property: "opacity"; value: 0 }
        PauseAnimation { duration: 40 }
        NumberAnimation { target: page; property: "opacity"; to: 1; duration: 150; easing.type: Easing.OutCubic }
    }
    SequentialAnimation {
        id: leaving
        NumberAnimation { target: page; property: "opacity"; to: 0; duration: 110; easing.type: Easing.InCubic }
        PropertyAction { target: page; property: "visible"; value: false }
        ScriptAction { script: page.gone() }
    }
}
