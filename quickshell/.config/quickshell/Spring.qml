import QtQuick

// A critically/gently damped spring on a unit mass (Silk & Breath, DESIGN.md §4.1) that drives
// `value` towards `target`, carrying its velocity into a new target. Stiffness and damping come
// from Theme.springs (accepting {stiffness, damping} or legacy {k, c}). Integrated with
// semi-implicit Euler in 4 ms substeps so it feels identical at any refresh rate.
QtObject {
    id: root
    property real value: 0
    property real target: 0
    property real velocity: 0
    property real stiffness: 210
    property real damping: 29
    // At rest once within epsilon of the target and slower than 20 epsilon per second.
    property real epsilon: .01
    readonly property bool running: frames.running
    function to(next: real, spec: var, impulse: var): void {
        if (spec) {
            const k = spec.stiffness !== undefined ? spec.stiffness : spec.k;
            const c = spec.damping !== undefined ? spec.damping : spec.c;
            if (k !== undefined) stiffness = k;
            if (c !== undefined) damping = c;
        }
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
