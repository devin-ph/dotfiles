pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property var sink: Pipewire.ready ? Pipewire.defaultAudioSink : null
    readonly property var source: Pipewire.ready ? Pipewire.defaultAudioSource : null
    PwObjectTracker { objects: [root.sink, root.source].filter(node => node !== null) }
    // A gesture carries its original node. A changed default can never receive
    // the final write from a gesture started on the previous device.
    component Endpoint: QtObject {
        property var node
        readonly property bool available: !!node && node.ready && !!node.audio
            && node.audio.channels.length > 0 && isFinite(node.audio.volume) && node.audio.volume >= 0
        readonly property real volume: available ? node.audio.volume * 100 : 0
        readonly property bool muted: available && node.audio.muted
        readonly property string value: available ? (muted ? "Mute" : Math.round(volume) + "%") : "n/a"
        readonly property string description: available ? (node.description || node.nickname || node.name) : "Device unavailable"
        function setVolume(percent: real, expected: var): void {
            if (!available || node !== expected || !isFinite(percent)) return;
            // Quickshell 0.3.2 exposes perceptual/cubic volume, matching wpctl.
            const next = Math.max(0, Math.min(100, percent)) / 100;
            if (Math.abs(node.audio.volume - next) > .00001) node.audio.volume = next;
        }
        function toggleMute(expected: var): void {
            if (available && node === expected) node.audio.muted = !node.audio.muted;
        }
        function step(delta: real): void { setVolume(volume + delta, node); }
    }
    readonly property Endpoint output: Endpoint { node: root.sink }
    readonly property Endpoint input: Endpoint { node: root.source }
    // Where each default device plays or listens: its active port ("Headphones", "Internal
    // Microphone"), which Quickshell's nodes do not carry, else the device's name.
    property var ports: ({})
    function place(endpoint: var): string { return endpoint.available ? ports[endpoint.node.name] || endpoint.description : ""; }
    function readPorts(): void { if (!portReader.running) portReader.running = true; }
    Component.onCompleted: readPorts()
    Process {
        id: portReader
        command: ["sh", "-c", "pactl -f json list sinks; echo; pactl -f json list sources"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                for (const line of text.split("\n")) {
                    let devices;
                    try { devices = JSON.parse(line); } catch (e) { continue; }
                    for (const d of devices) {
                        const port = (d.ports || []).find(p => p.name === d.active_port);
                        if (port) found[d.name] = port.description;
                    }
                }
                root.ports = found;
            }
        }
    }
    readonly property string outputIcon: !output.available || output.muted ? "audio-volume-muted"
        : output.volume < 34 ? "audio-volume-low" : output.volume < 67 ? "audio-volume-medium" : "audio-volume-high"
}
