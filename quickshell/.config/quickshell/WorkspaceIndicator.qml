pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland

// The workspace indicator (DESIGN.md §6.1): clean round dots for inactive/occupied workspaces and
// a balanced full-pill active capsule (radius = height / 2, zero irregular distortion) blooming
// smoothly on Theme.springs.glide with a faint ambient accent glow.
Item {
    id: root
    required property ShellScreen screen
    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspaces: Hyprland.workspaces.values.filter(w => w.monitor === monitor && !w.name.startsWith("special:"))
    readonly property int activeIndex: workspaces.findIndex(w => w.active)
    readonly property var active: activeIndex >= 0 ? workspaces[activeIndex] : null
    readonly property bool empty: active ? active.toplevels.values.length === 0 : true
    readonly property bool urgent: active ? active.urgent : false
    property bool ready: false
    readonly property int dot: 8
    readonly property int capsule: 24
    readonly property int gap: 7
    width: row.width
    height: Theme.barHeight
    Component.onCompleted: { sync(); Qt.callLater(() => { ready = true; }); }
    onWorkspacesChanged: sync()

    // A local copy of the workspace list, so a closed workspace can animate out before it goes.
    ListModel { id: slotModel }
    function indexOfId(id: int): int {
        for (let i = 0; i < slotModel.count; ++i) if (slotModel.get(i).wsId === id) return i;
        return -1;
    }
    function sync(): void {
        const ids = workspaces.map(w => w.id);
        for (let i = 0; i < slotModel.count; ++i) slotModel.setProperty(i, "leaving", !ids.includes(slotModel.get(i).wsId));
        ids.forEach((id, k) => {
            if (indexOfId(id) >= 0) return;
            let at = slotModel.count;
            for (let j = k + 1; j < ids.length; ++j) { const p = indexOfId(ids[j]); if (p >= 0) { at = p; break; } }
            slotModel.insert(at, {wsId: id, leaving: false, fresh: ready});
        });
    }
    function forget(id: int): void {
        const i = indexOfId(id);
        if (i >= 0 && slotModel.get(i).leaving) slotModel.remove(i);
    }
    function indicatorState(): var {
        const visuals = [];
        let current = null;
        for (let i = 0; i < slots.count; ++i) {
            const slot = slots.itemAt(i);
            if (!slot) continue;
            const v = {id: slot.wsId, x: slot.x + slot.markerX, width: slot.markerWidth, active: slot.current, born: slot.born, leaving: slot.leaving};
            visuals.push(v);
            if (slot.current) current = v;
        }
        return {x: current ? current.x : 0, target: capsule, width: current ? current.width : 0,
            animating: visuals.some(v => v.active && v.width !== capsule || v.born !== (v.leaving ? 0 : 1)), empty: empty, visuals: visuals};
    }
    function scroll(delta: real): void {
        if (!delta) return;
        const direction = delta > 0 ? "e+1" : "e-1";
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({workspace='" + direction + "'})" : "workspace " + direction);
    }
    Row {
        id: row
        height: root.height
        Repeater {
            id: slots
            model: slotModel
            delegate: Item {
                id: slot
                required property int wsId
                required property bool leaving
                required property bool fresh
                // The live workspace; the last one seen is kept while a closed slot animates out.
                readonly property var live: root.workspaces.find(w => w.id === wsId) || null
                property var workspace: null
                onLiveChanged: if (live) workspace = live
                readonly property bool current: !!live && live.active
                readonly property bool occupied: !!workspace && workspace.toplevels.values.length > 0
                readonly property bool urgent: !!workspace && workspace.urgent
                readonly property color pillAccent: urgent ? Theme.palette.critical : Theme.palette.primary
                // 0 -> 1 as the slot grows in, back to 0 as it goes.
                Spring { id: birth; value: slot.fresh ? 0 : 1; target: value; epsilon: .002 }
                readonly property real born: Math.max(0, birth.value)
                onLeavingChanged: birth.to(leaving ? 0 : 1, Theme.springs.glide)
                Spring { id: marker; epsilon: .05 }
                readonly property real markerWidth: marker.value
                onCurrentChanged: if (root.ready) marker.to(current ? root.capsule : root.dot, Theme.springs.glide); else marker.jump(current ? root.capsule : root.dot)
                readonly property real markerX: (width - markerWidth * born) / 2
                Component.onCompleted: {
                    if (live) workspace = live;
                    marker.jump(current ? root.capsule : root.dot);
                    birth.to(leaving ? 0 : 1, Theme.springs.glide);
                }
                onBornChanged: if (leaving && born <= 0) Qt.callLater(() => root.forget(slot.wsId))
                width: (markerWidth + root.gap) * born
                height: root.height

                // Balanced full-pill capsule (radius = height / 2, zero irregular distortion, zero glow).
                Rectangle {
                    id: pill
                    x: slot.markerX
                    anchors.verticalCenter: parent.verticalCenter
                    width: slot.markerWidth * slot.born
                    height: root.dot * (.5 + .5 * slot.born)
                    radius: height / 2
                    opacity: slot.born
                    color: slot.urgent ? Theme.palette.critical
                        : slot.current ? Theme.palette.primary
                        : Theme.fade(Theme.palette.text, (slot.occupied ? .56 : .24) + (mouse.containsMouse ? .16 : 0))
                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionIsland; easing.type: Easing.OutQuint } }
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    enabled: !!slot.live
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: slot.live.activate()
                    onWheel: event => { root.scroll(event.angleDelta.y); event.accepted = true; }
                }
                Accessible.role: Accessible.Button
                Accessible.name: "Workspace " + (workspace ? workspace.name : wsId)
                Accessible.onPressAction: if (live) live.activate()
            }
        }
    }
}
