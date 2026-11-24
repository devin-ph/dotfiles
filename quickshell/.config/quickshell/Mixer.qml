pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// The audio model (ADR-0005): output and input devices with the default of each, and
// application streams, each with volume and mute. The bar's audio control and MixerView draw it;
// the `mixer` IPC target exposes the same functions. Volumes are perceptual percentages, as
// wpctl shows them, limited to 100. Setting a default writes PipeWire's configured default
// (what wpctl set-default and pavucontrol write); the session manager then switches to it.
Singleton {
    id: root
    readonly property bool ready: Pipewire.ready
    readonly property var nodes: ready ? Pipewire.nodes.values : []
    readonly property var sinks: nodes.filter(n => n.type === PwNodeType.AudioSink)
    // Quickshell 0.3.2 types only Audio/Sink, Audio/Source and Audio/Duplex. A virtual source
    // (EasyEffects' processed microphone: media.class Audio/Source/Virtual) stays Untracked with
    // no audio object, so it is found by its class once tracked, and its volume and mute are
    // read and written with wpctl (`virtualLevels`).
    readonly property var untyped: nodes.filter(n => n.type === PwNodeType.Untracked)
    readonly property var virtualSources: untyped.filter(n => n.ready
        && (n.properties || {})["media.class"] === "Audio/Source/Virtual")
    readonly property var sources: nodes.filter(n => n.type === PwNodeType.AudioSource).concat(virtualSources)
    readonly property var playback: nodes.filter(n => n.type === PwNodeType.AudioOutStream)
    readonly property var recording: nodes.filter(n => n.type === PwNodeType.AudioInStream)
    readonly property var streams: playback.concat(recording)
    readonly property var defaultSink: ready ? Pipewire.defaultAudioSink : null
    readonly property var defaultSource: ready ? Pipewire.defaultAudioSource : null
    PwObjectTracker { objects: root.sinks.concat(root.sources, root.streams) }
    PwObjectTracker { objects: root.untyped }
    // Virtual sources' levels by node id: {volume (perceptual 0..1, as wpctl), muted}.
    property var virtualLevels: ({})
    function isVirtual(node: var): bool { return !!node && virtualSources.includes(node); }
    onVirtualSourcesChanged: virtualRefresh.restart()
    Timer { id: virtualRefresh; interval: 40; onTriggered: root.readVirtualLevels() }
    function readVirtualLevels(): void {
        if (!virtualSources.length) { virtualLevels = {}; return; }
        if (virtualReader.running) { virtualRefresh.restart(); return; }
        virtualReader.command = ["sh", "-c", 'for id; do printf "%s " "$id"; wpctl get-volume "$id" || echo; done', "sh"]
            .concat(virtualSources.map(n => String(n.id)));
        virtualReader.running = true;
    }
    Process {
        id: virtualReader
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {};
                for (const line of text.split("\n")) {
                    const m = line.match(/^(\d+) Volume: ([\d.]+)( \[MUTED\])?/);
                    if (m) next[m[1]] = {volume: Number(m[2]), muted: !!m[3]};
                }
                root.virtualLevels = next;
            }
        }
    }
    // Any source change (volume, mute, a new node) re-reads the virtual levels.
    Process {
        running: root.ready && root.virtualSources.length > 0
        command: ["pactl", "subscribe"]
        stdout: SplitParser { onRead: line => { if (line.indexOf("on source #") >= 0) virtualRefresh.restart(); } }
    }
    function setVirtual(node: var, level: var): void {
        const next = Object.assign({}, virtualLevels);
        next[node.id] = Object.assign({}, virtualLevels[node.id], level);
        virtualLevels = next;
    }
    // The bar on the focused screen opens or closes its audio sheet (`qs ipc call mixer toggle`).
    signal toggleRequested()

    function find(id: int): var { return nodes.find(n => n.id === id) || null; }
    function available(node: var): bool {
        if (isVirtual(node)) return virtualLevels[node.id] !== undefined;
        return !!node && node.ready && !!node.audio && node.audio.channels.length > 0
            && isFinite(node.audio.volume) && node.audio.volume >= 0;
    }
    function volume(node: var): int {
        if (!available(node)) return 0;
        return Math.round((isVirtual(node) ? virtualLevels[node.id].volume : node.audio.volume) * 100);
    }
    function muted(node: var): bool {
        return available(node) && (isVirtual(node) ? virtualLevels[node.id].muted : node.audio.muted);
    }
    function isStream(node: var): bool { return streams.includes(node); }
    function isDefault(node: var): bool { return !!node && (node === defaultSink || node === defaultSource); }
    function label(node: var): string {
        if (!node) return "Device unavailable";
        const props = node.properties || {};
        return (isStream(node) ? props["application.name"] : "") || node.description || node.nickname || node.name;
    }
    function detail(node: var): string {
        const props = node && node.properties || {};
        return props["media.name"] || "";
    }
    function setVolume(node: var, percent: real): bool {
        if (!available(node) || !isFinite(percent)) return false;
        const next = Math.max(0, Math.min(100, percent)) / 100;
        if (isVirtual(node)) {
            setVirtual(node, {volume: next});
            Quickshell.execDetached(["wpctl", "set-volume", String(node.id), next.toFixed(4)]);
        } else if (Math.abs(node.audio.volume - next) > .00001) node.audio.volume = next;
        return true;
    }
    function setMuted(node: var, mute: bool): bool {
        if (!available(node)) return false;
        if (isVirtual(node)) {
            setVirtual(node, {muted: mute});
            Quickshell.execDetached(["wpctl", "set-mute", String(node.id), mute ? "1" : "0"]);
        } else if (node.audio.muted !== mute) node.audio.muted = mute;
        return true;
    }
    function toggleMute(node: var): bool { return setMuted(node, !muted(node)); }
    function step(node: var, delta: real): bool { return delta !== 0 && setVolume(node, volume(node) + delta); }
    // The level as words: "40%", "Muted" or "n/a".
    function reading(node: var): string { return !available(node) ? "n/a" : muted(node) ? "Muted" : volume(node) + "%"; }
    readonly property string outputIcon: !available(defaultSink) || muted(defaultSink) ? "audio-volume-muted"
        : volume(defaultSink) < 34 ? "audio-volume-low" : volume(defaultSink) < 67 ? "audio-volume-medium" : "audio-volume-high"
    // Where a device plays or listens: its active port ("Headphones", "Internal Microphone"),
    // which Quickshell's nodes do not carry, else its name.
    property var ports: ({})
    function place(node: var): string { return available(node) ? ports[node.name] || label(node) : ""; }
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
    function setDefault(node: var): bool {
        // Quickshell does not write an Untracked node as the preferred default; wpctl writes the
        // same configured default.
        if (isVirtual(node)) Quickshell.execDetached(["wpctl", "set-default", String(node.id)]);
        else if (sinks.includes(node)) Pipewire.preferredDefaultAudioSink = node;
        else if (sources.includes(node)) Pipewire.preferredDefaultAudioSource = node;
        else return false;
        return true;
    }
    function entry(node: var): var {
        if (!node) return null;
        return {id: node.id, name: node.name, description: label(node), volume: volume(node), muted: muted(node),
            available: available(node), default: isDefault(node)};
    }
    function inspection(): var {
        const name = node => node ? node.name : null;
        return {ready: ready, defaultSink: name(defaultSink), defaultSource: name(defaultSource),
            preferredSink: ready ? name(Pipewire.preferredDefaultAudioSink) : null,
            preferredSource: ready ? name(Pipewire.preferredDefaultAudioSource) : null,
            sinks: sinks.map(entry), sources: sources.map(entry),
            streams: streams.map(node => ({id: node.id, name: node.name, application: label(node), media: detail(node),
                direction: playback.includes(node) ? "playback" : "recording",
                volume: volume(node), muted: muted(node), available: available(node)}))};
    }
    IpcHandler {
        target: "mixer"
        function inspect(): string { return JSON.stringify(root.inspection()); }
        function toggle(): void { root.toggleRequested(); }
        function setDefault(id: int): bool { return root.setDefault(root.find(id)); }
        function setVolume(id: int, percent: real): bool { return root.setVolume(root.find(id), percent); }
        function setMuted(id: int, muted: bool): bool { return root.setMuted(root.find(id), muted); }
    }
}
