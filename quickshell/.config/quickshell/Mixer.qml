pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// The audio model (ADR-0005): output and input devices with the default of each, and
// application streams, each with volume and mute; sound cards with their profiles and ports.
// The bar's audio control and the control centre (its volume, the Output and Input panels) draw it; the `mixer` IPC target
// exposes the same functions. Volumes are perceptual percentages, as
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
    // The bar on the focused screen opens or closes the control centre's Output panel (`qs ipc call mixer toggle`).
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
    // The active port's type by device name: Speaker, Headphones, Headset, HDMI…
    property var portTypes: ({})
    function place(node: var): string { return available(node) ? ports[node.name] || label(node) : ""; }
    // A device as people call it: a Bluetooth device by its name, a card by its active port
    // ("Speaker", "Headphones", "Internal Microphone"), else its description.
    function deviceName(node: var): string {
        const props = node && node.properties || {};
        return props["device.api"] === "bluez5" ? label(node) : ports[node ? node.name : ""] || label(node);
    }
    // An application's icon: its desktop entry, else the icon name the stream announces.
    function appIcon(node: var): string {
        const props = node && node.properties || {};
        const name = props["application.icon-name"] || props["application.icon_name"] || "";
        const entry = DesktopEntries.heuristicLookup(props["application.process.binary"] || props["application.name"] || "");
        const icon = entry && entry.icon ? entry.icon : name;
        return icon ? Quickshell.iconPath(icon, true) : "";
    }
    // What plays or picks up the sound. An output: headphones, a headset, a screen, the laptop's
    // own speakers, or a speaker; an input: a headset or a microphone.
    function deviceIcon(node: var): string {
        const props = node && node.properties || {};
        const kind = [props["device.form-factor"], portTypes[node ? node.name : ""], props["device.api"]].join(" ").toLowerCase();
        if (sources.includes(node)) return /headset|bluez/.test(kind) ? "local/headset" : "local/microphone";
        return /headset/.test(kind) ? "local/headset" : /headphone|bluez/.test(kind) ? "local/headphones"
            : /hdmi|displayport/.test(kind) ? "local/monitor" : /speaker/.test(kind) ? "local/laptop" : "local/speaker-hifi";
    }
    function readPorts(): void { if (!portReader.running) portReader.running = true; }
    Component.onCompleted: readPorts()
    Process {
        id: portReader
        command: ["sh", "-c", "pactl -f json list sinks; echo; pactl -f json list sources; echo; pactl -f json list cards"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}, types = {}, choices = {}, cards = [];
                for (const line of text.split("\n")) {
                    let devices;
                    try { devices = JSON.parse(line); } catch (e) { continue; }
                    for (const d of devices) {
                        if (d.profiles) { cards.push(root.readCard(d)); continue; }
                        const port = (d.ports || []).find(p => p.name === d.active_port);
                        if (port) { found[d.name] = port.description; types[d.name] = port.type || ""; }
                        choices[d.name] = {active: d.active_port || "", card: (d.properties || {})["device.name"] || "",
                            ports: (d.ports || []).filter(p => p.availability !== "not available").map(p => ({name: p.name, description: p.description, type: p.type || ""}))};
                    }
                }
                root.ports = found;
                root.portTypes = types;
                root.portChoices = choices;
                root.cards = cards;
            }
        }
    }
    // Sound cards and their profiles (the Output and Input panels' Bluetooth call profile): {name, description, bus, active, profiles:
    // [{name, description}]}, the profiles a user would pick (available ones, Off last, no Pro
    // Audio). A card shows only while it has one to pick besides Off, or is in use.
    property var cards: []
    // A device's ports to choose from, by device name: {active, card, ports: [{name, description, type}]}.
    property var portChoices: ({})
    function readCard(card: var): var {
        const props = card.properties || {};
        const profiles = Object.keys(card.profiles).map(name => Object.assign({name: name}, card.profiles[name]))
            .filter(p => p.available && p.name !== "pro-audio")
            .sort((a, b) => (a.name === "off") - (b.name === "off") || (b.priority || 0) - (a.priority || 0))
            .map(p => ({name: p.name, description: p.description}));
        return {name: card.name, description: props["device.description"] || props["device.product.name"] || card.name,
            bus: props["device.bus"] || "", api: props["device.api"] || "", formFactor: props["device.form_factor"] || "",
            active: card.active_profile, profiles: profiles};
    }
    readonly property var usefulCards: cards.filter(c => c.active !== "off" || c.profiles.some(p => p.name !== "off"))
    function cardIcon(card: var): string {
        const kind = [card.bus, card.api, card.formFactor, card.description].join(" ").toLowerCase();
        return /headset/.test(kind) ? "local/headset" : /bluez|headphone/.test(kind) ? "local/headphones"
            : /hdmi|nvidia|radeon high definition|ad10/.test(kind) ? "local/monitor" : "local/laptop";
    }
    function portIcon(type: string, input: bool): string {
        return /headset/i.test(type) ? "local/headset" : input ? "local/microphone" : /headphone/i.test(type) ? "local/headphones"
            : /hdmi|displayport/i.test(type) ? "local/monitor" : "local/laptop";
    }
    function setProfile(card: var, profile: string): void {
        if (!card || card.active === profile) return;
        cards = cards.map(c => c.name === card.name ? Object.assign({}, c, {active: profile}) : c);
        Quickshell.execDetached(["pactl", "set-card-profile", card.name, profile]);
        portsLater.restart();
    }
    function setPort(node: var, port: string): void {
        const choice = node ? portChoices[node.name] : null;
        if (!choice || choice.active === port) return;
        Quickshell.execDetached(["pactl", sinks.includes(node) ? "set-sink-port" : "set-source-port", node.name, port]);
        portsLater.restart();
    }
    Timer { id: portsLater; interval: 400; onTriggered: root.readPorts() }
    // The Output and Input panels' one list: each device in reach, or each of its ports when it
    // has two or more, as an entry of its own: {key, node, port, card, profile, label, icon, current}.
    // A Bluetooth headset playing in its music profile adds its microphone as an input entry:
    // choosing it switches the headset to its call profile, and choosing another input switches it
    // back.
    function choicesFor(input: bool): var {
        const nodes = (input ? sources : sinks).filter(n => available(n) && !isVirtual(n));
        const chosen = input ? defaultSource : defaultSink, out = [];
        for (const n of nodes) {
            const c = portChoices[n.name];
            if (c && c.ports.length > 1)
                for (const p of c.ports) out.push({key: n.id + "|" + p.name, node: n, port: p.name, label: p.description, icon: portIcon(p.type, input), current: n === chosen && c.active === p.name});
            else out.push({key: String(n.id), node: n, port: "", label: deviceName(n), icon: deviceIcon(n), current: n === chosen});
        }
        if (input) for (const card of cards.filter(c => c.api === "bluez5")) {
            const call = callProfile(card);
            if (call && card.active !== call) out.push({key: "card|" + card.name, node: null, card: card, profile: call, label: card.description, icon: cardIcon(card), current: false});
        }
        return out;
    }
    function callProfile(card: var): string { const p = card.profiles.find(p => /^headset[-_]head[-_]unit|^handsfree/.test(p.name)); return p ? p.name : ""; }
    function musicProfile(card: var): string { const p = card.profiles.find(p => /^a2dp/.test(p.name)); return p ? p.name : ""; }
    property string callCard: ""
    function choose(item: var, input: bool): void {
        if (!item) return;
        if (input) for (const card of cards.filter(c => c.api === "bluez5" && c.active === callProfile(c) && (!item.card || item.card.name !== c.name))) {
            const music = musicProfile(card);
            if (music && !(item.node && item.node.name.includes(card.name.replace(/^bluez_card\./, "")))) setProfile(card, music);
        }
        if (item.card) { callCard = item.card.name; setProfile(item.card, item.profile); callSource.restart(); return; }
        setDefault(item.node);
        if (item.port) setPort(item.node, item.port);
    }
    // The headset's microphone appears a moment after its profile changes: make it the input then.
    Timer {
        id: callSource
        interval: 300; repeat: true
        property int tries: 0
        onRunningChanged: if (running) tries = 0
        onTriggered: {
            const address = root.callCard.replace(/^bluez_card\./, "");
            const source = root.sources.find(n => n.name.includes(address));
            if (source) { root.setDefault(source); stop(); } else if (++tries > 20) stop();
        }
    }
    // Apps recording from a microphone (Discord, a browser call), by name; the shell's own spectrum,
    // EasyEffects' filter chain and other monitors are left out.
    readonly property var listening: recording.filter(n => available(n) && !/cava|easyeffects|quickshell|pipewire|wireplumber/i.test(label(n) + " " + ((n.properties || {})["application.process.binary"] || "")))

    // While the Output or Input panel shows, every card, sink or source change is read again.
    property bool watchDevices: false
    Process {
        running: root.watchDevices
        command: ["pactl", "subscribe"]
        stdout: SplitParser { onRead: line => { if (/on (card|sink|source) #/.test(line) && !/source-output|sink-input/.test(line)) portsLater.restart(); } }
    }
    // Balance between the left and right channels, -1 (left) to 1 (right), from the channel volumes.
    function channelIndex(node: var, channel: int): int { return available(node) && !isVirtual(node) ? node.audio.channels.indexOf(channel) : -1; }
    function hasBalance(node: var): bool { return channelIndex(node, PwAudioChannel.FrontLeft) >= 0 && channelIndex(node, PwAudioChannel.FrontRight) >= 0; }
    function balance(node: var): real {
        if (!hasBalance(node)) return 0;
        const v = node.audio.volumes, l = v[channelIndex(node, PwAudioChannel.FrontLeft)], r = v[channelIndex(node, PwAudioChannel.FrontRight)];
        if (Math.max(l, r) <= 0) return 0;
        return l < r ? 1 - l / r : r < l ? -(1 - r / l) : 0;
    }
    function setBalance(node: var, value: real): void {
        if (!hasBalance(node)) return;
        const b = Math.max(-1, Math.min(1, value)), v = node.audio.volumes.slice(), top = Math.max(...v);
        v[channelIndex(node, PwAudioChannel.FrontLeft)] = top * (b > 0 ? 1 - b : 1);
        v[channelIndex(node, PwAudioChannel.FrontRight)] = top * (b < 0 ? 1 + b : 1);
        node.audio.volumes = v;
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
