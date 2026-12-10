pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// The audio model (ADR-0005): output and input devices with the default of each, and
// application streams, each with volume and mute; sound cards with their profiles and ports. The
// bar's audio control and the control centre (its volume, the Output and Input panels) draw it;
// the `mixer` IPC target exposes the same functions. Volumes are perceptual percentages, as wpctl
// shows them, limited to 100. Setting a default writes PipeWire's configured default (what wpctl
// set-default writes); the session manager then switches to it. Everything is written to PipeWire
// and WirePlumber, nothing kept here.
// The microphone's noise filter is EasyEffects' chain (the easyeffects config), always on: while
// EasyEffects runs, its filtered source is the default input, and the filter listens to the
// microphone with the highest priority (EasyEffects picks it itself, a USB or Bluetooth one over
// the laptop's). `microphone` is that real microphone: its level and meter are what the person
// speaks into, and muting mutes it with the filter (the microphone key comes here too).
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
    // The output people mean: the default sink, or the one chosen while WirePlumber has moved the
    // default to EasyEffects' own sink. It does that when the chosen port is unavailable, as the
    // laptop's speakers are while headphones are in the jack: they still play, through that sink.
    readonly property var output: defaultSink && !isDevice(defaultSink) && Pipewire.preferredDefaultAudioSink ? Pipewire.preferredDefaultAudioSink : defaultSink
    readonly property var defaultSource: ready ? Pipewire.defaultAudioSource : null
    // EasyEffects' filtered microphone, while EasyEffects runs.
    readonly property var filterSource: virtualSources.find(n => n.name === "easyeffects_source") || null
    // Sources a person speaks into: hardware ones, not a filter's.
    readonly property var microphones: sources.filter(n => isDevice(n))
    // The one the filter listens to: EasyEffects' own pick, the highest priority.session (the
    // newest on a tie).
    readonly property var filterInput: microphones.reduce((best, n) => !best || outranks(n, best) ? n : best, null)
    function outranks(a: var, b: var): bool {
        const pa = a.properties || {}, pb = b.properties || {};
        const ra = Number(pa["priority.session"]) || 0, rb = Number(pb["priority.session"]) || 0;
        return ra > rb || ra === rb && (Number(pa["object.serial"]) || 0) > (Number(pb["object.serial"]) || 0);
    }
    readonly property bool filtered: !!filterSource && defaultSource === filterSource
    readonly property var microphone: filtered ? filterInput : defaultSource
    // Muting mutes the real microphone and the filter together, so an app moved to the real one
    // hears nothing either.
    readonly property bool micMuted: muted(microphone) || filtered && muted(filterSource)
    function setMicMuted(mute: bool): void {
        setMuted(microphone, mute);
        if (filtered) setMuted(filterSource, mute);
    }
    function toggleMicMute(): void { setMicMuted(!micMuted); }
    // The filter is the default input while it runs and takes the microphone the system would
    // pick anyway. A lower microphone chosen on purpose stays the default, unfiltered.
    function keepFilter(): void {
        if (filterSource && defaultSource && defaultSource !== filterSource && defaultSource === filterInput) setDefault(filterSource);
    }
    Timer { id: filterLater; interval: 600; onTriggered: root.keepFilter() }
    onDefaultSourceChanged: filterLater.restart()
    onFilterSourceChanged: { filterLater.restart(); if (filterSource) filterStarting = false; }
    onFilterInputChanged: filterLater.restart()
    // Whether the easyeffects config is installed, and asking EasyEffects to start.
    property bool filterInstalled: false
    property bool filterStarting: false
    Process {
        running: true
        command: ["sh", "-c", 'test -x "$HOME/.local/bin/easyeffects-login"']
        onExited: code => root.filterInstalled = code === 0
    }
    function startFilter(): void {
        if (filterSource || filterStarting) return;
        filterStarting = true;
        startGrace.restart();
        Quickshell.execDetached(["sh", "-c", 'exec "$HOME/.local/bin/easyeffects-login"']);
    }
    Timer { id: startGrace; interval: 10000; onTriggered: root.filterStarting = false }
    PwObjectTracker { objects: root.sinks.concat(root.sources, root.streams) }
    PwObjectTracker { objects: root.untyped }
    // Virtual sources' levels by node id: {volume (perceptual 0..1, as wpctl), muted}.
    property var virtualLevels: ({})
    function isVirtual(node: var): bool { return !!node && virtualSources.includes(node); }
    // A device sound can go to or come from: not a filter's own (EasyEffects' sink and source).
    function isDevice(node: var): bool { return available(node) && !isVirtual(node) && String((node.properties || {})["node.virtual"]) !== "true"; }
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
    // PulseAudio's change events. Any card, sink or source change re-reads the ports: plugging
    // headphones into the jack switches the active port of the same sink, which Quickshell's
    // nodes do not show, and the bar's icon follows that port. Any source change (volume,
    // mute, a new node) also re-reads the virtual levels.
    Process {
        running: root.ready
        command: ["pactl", "subscribe"]
        stdout: SplitParser {
            onRead: line => {
                if (/on (card|sink|source) #/.test(line)) portsLater.restart();
                if (line.indexOf("on source #") >= 0 && root.virtualSources.length > 0) virtualRefresh.restart();
            }
        }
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
    function streamAppName(node: var): string {
        const props = node && node.properties || {};
        const rawName = String(props["application.name"] || "").trim();
        const bin = String(props["application.process.binary"] || "").trim();
        const appId = String(props["application.id"] || "").trim();
        const cleanBin = bin.replace(/\.bin$|-bin$/i, "");
        const engineName = /^(webrtc\s*voiceengine|audioipc|chromium|electron|pulseaudio|pipewire|alsa\s*plug-in|cubeb)/i.test(rawName);
        for (const candidate of [appId, bin, cleanBin, engineName ? "" : rawName]) {
            if (!candidate) continue;
            const entry = DesktopEntries.heuristicLookup(candidate);
            if (entry && entry.name) return entry.name;
        }
        if (!engineName && rawName.length) return rawName;
        if (cleanBin.length) return cleanBin[0].toUpperCase() + cleanBin.slice(1);
        return rawName;
    }
    function label(node: var): string {
        if (!node) return "Device unavailable";
        return (isStream(node) ? streamAppName(node) : "") || node.description || node.nickname || node.name;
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
    // The bar's volume icon: muted, the speaker struck through; headphones or a headset as
    // themselves; speakers (the laptop's, a screen's) by their level.
    readonly property string outputIcon: {
        if (!available(output) || muted(output)) return "local/speaker-slash";
        const device = deviceIcon(output), v = volume(output);
        if (device === "local/headphones" || device === "local/headset") return device;
        return speakerIcon(v, false);
    }
    // A speaker by its level, struck through while muted.
    function speakerIcon(level: real, mute: bool): string {
        return mute ? "local/speaker-slash" : level <= 0 ? "local/speaker-none" : level < 50 ? "local/speaker-low" : "local/speaker-high";
    }
    // Each device's active port by device name ("Headphones", "Internal Microphone"), which
    // Quickshell's nodes do not carry.
    property var ports: ({})
    // The active port's type by device name: Speaker, Headphones, Headset, HDMI…
    property var portTypes: ({})
    // A device as people call it: a Bluetooth device by its name, a card by its active port
    // ("Speaker", "Headphones", "Internal Microphone"), else its description.
    function deviceName(node: var): string {
        if (node && node === filterSource) return "Noise filter";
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
        // A microphone by where it is: the laptop's own, a headset's, or a separate one.
        if (sources.includes(node)) return /headset|bluez/.test(kind) ? "local/headset"
            : /internal|built-?in/i.test(kind + " " + (ports[node ? node.name : ""] || "")) ? "local/laptop" : "local/microphone";
        return /headset/.test(kind) ? "local/headset" : /headphone|bluez/.test(kind) ? "local/headphones"
            : /hdmi|displayport/.test(kind) ? "local/monitor" : /speaker/.test(kind) ? "local/laptop" : "local/speaker-hifi";
    }
    function readPorts(): void { if (!portReader.running) portReader.running = true; }
    // A port built into the machine (its speakers, its own microphone) is always there to choose:
    // ALSA calls the speakers unavailable while headphones are in the jack, yet they still play
    // when chosen. A jack's port (headphones, a headset, HDMI) is hidden while nothing is plugged in.
    function builtIn(port: var): bool { return /^speaker$/i.test(port.type || "") || /internal/i.test(port.name || ""); }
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
                            ports: (d.ports || []).filter(p => p.availability !== "not available" || root.builtIn(p)).map(p => ({name: p.name, description: p.description, type: p.type || ""}))};
                    }
                }
                root.ports = found;
                root.portTypes = types;
                root.portChoices = choices;
                root.cards = cards;
            }
        }
    }
    // Sound cards and their profiles, for a Bluetooth headset's call and music profiles in the input
    // list: {name, description, bus, active, profiles: [{name, description}]} (available ones, Off
    // last, no Pro Audio).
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
    function cardIcon(card: var): string {
        const kind = [card.bus, card.api, card.formFactor, card.description].join(" ").toLowerCase();
        return /headset/.test(kind) ? "local/headset" : /bluez|headphone/.test(kind) ? "local/headphones"
            : /hdmi|nvidia|radeon high definition|ad10/.test(kind) ? "local/monitor" : "local/laptop";
    }
    function portIcon(type: string, input: bool, name: string): string {
        return /headset/i.test(type) ? "local/headset" : input ? (/internal/i.test(name) ? "local/laptop" : "local/microphone")
            : /headphone/i.test(type) ? "local/headphones" : /hdmi|displayport/i.test(type) ? "local/monitor" : "local/laptop";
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
        // A filter's own devices (EasyEffects' sink and source) are not places for sound to go.
        const nodes = input ? microphones : sinks.filter(n => isDevice(n));
        const chosen = input ? microphone : output, out = [];
        for (const n of nodes) {
            const c = portChoices[n.name];
            if (c && c.ports.length > 1)
                for (const p of c.ports) out.push({key: n.id + "|" + p.name, node: n, port: p.name, label: p.description, icon: portIcon(p.type, input, p.name), current: n === chosen && c.active === p.name});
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
        if (input) useMicrophone(item.node); else setDefault(item.node);
        if (item.port) setPort(item.node, item.port);
    }
    // A microphone to speak into: through the filter when the filter takes it, else on its own
    // (keepFilter turns the filter on once a microphone left this one).
    function useMicrophone(node: var): void {
        setDefault(filterSource && node === filterInput ? filterSource : node);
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
            if (source) { root.useMicrophone(source); stop(); } else if (++tries > 20) stop();
        }
    }
    // Apps recording from a microphone (Discord, a browser call), by name; the shell's own spectrum,
    // EasyEffects' filter chain and other monitors are left out.
    readonly property var listening: recording.filter(n => available(n) && !/cava|easyeffects|quickshell|pipewire|wireplumber/i.test(label(n) + " " + ((n.properties || {})["application.process.binary"] || "")))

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
            output: name(output), filter: {source: name(filterSource), input: name(filterInput), filtered: filtered, installed: filterInstalled},
            microphone: entry(microphone), micMuted: micMuted,
            preferredSink: ready ? name(Pipewire.preferredDefaultAudioSink) : null,
            preferredSource: ready ? name(Pipewire.preferredDefaultAudioSource) : null,
            sinks: sinks.map(entry), sources: sources.map(entry),
            outputs: choicesFor(false).map(c => c.label), inputs: choicesFor(true).map(c => c.label),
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
        // The volume and microphone keys (volume-control): up, down, mute or mic-mute on what the
        // sheets show (the output, the real microphone with the filter), then the OSD.
        function key(name: string): bool {
            if (name === "mic-mute") {
                const next = !root.micMuted;
                root.setMicMuted(next);
                return Osd.show("microphone", root.volume(root.microphone), next);
            }
            const sink = root.output;
            if (!root.available(sink)) return false;
            if (name === "mute") {
                const next = !root.muted(sink);
                root.setMuted(sink, next);
                return Osd.show("volume", root.volume(sink), next);
            }
            if (name !== "up" && name !== "down") return false;
            const level = Math.max(0, Math.min(100, root.volume(sink) + (name === "up" ? 5 : -5)));
            root.setVolume(sink, level);
            return Osd.show("volume", level, root.muted(sink));
        }
    }
}
