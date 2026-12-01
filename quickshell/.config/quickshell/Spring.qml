import QtQuick

// A damped spring on a unit mass that drives `value` towards `target`, carrying its velocity
// into a new target. Stiffness and damping come from Theme.springs. Integrated with
// semi-implicit Euler in 4 ms substeps, so it feels the same at any frame rate.
QtObject {
    id: root
    property real value: 0
    property real target: 0
    property real velocity: 0
    property real stiffness: 300
    property real damping: 26
    // At rest once within epsilon of the target and slower than 20 epsilon per second.
    property real epsilon: .01
    readonly property bool running: frames.running
    function to(next: real, spec: var, impulse: var): void {
        if (spec) { stiffness = spec.k; damping = spec.c; }
        target = next;
        if (impulse !== undefined) velocity = impulse;
        frames.running = true;
    }
    function jump(next: real): void {
        frames.running = false;
        velocity = 0;
        target = next;
        value = next;
    }
    function stop(): void { frames.running = false; velocity = 0; }
    property FrameAnimation frames: FrameAnimation {
        onTriggered: {
            const dt = Math.min(.05, Math.max(0, frameTime));
            const n = Math.max(1, Math.ceil(dt / .004)), h = dt / n;
            let x = root.value, v = root.velocity;
            for (let i = 0; i < n; ++i) {
                v += (-root.stiffness * (x - root.target) - root.damping * v) * h;
                x += v * h;
            }
            if (Math.abs(x - root.target) < root.epsilon && Math.abs(v) < root.epsilon * 20) {
                running = false;
                root.velocity = 0;
                root.value = root.target;
            } else {
                root.velocity = v;
                root.value = x;
            }
        }
    }
}
