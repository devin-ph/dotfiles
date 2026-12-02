pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The emoji the launcher's emoji mode lists (Launcher): every fully-qualified emoji in Unicode's
// emoji test file (the unicode-emoji package), with its CLDR name and group, in Unicode's order.
// Skin tone variants are not listed on their own: an emoji that has them carries its five
// single-tone variants (`skinTones`, light to dark), which the launcher offers on Enter. The file is
// read the first time the mode opens. Emoji picked from the launcher are counted, and ranked
// first among equals.
Singleton {
    id: root
    readonly property string source: Quickshell.env("Q0_EMOJI_DATA") || "/usr/share/unicode/emoji/emoji-test.txt"
    property var items: []          // [{glyph, name, group, skinTones}]
    property string error: ""
    // Emoji picked from the launcher: {glyph: count}.
    property var counts: ({})
    function load(): void { if (!file.path) file.path = source; }
    function parse(text: string): var {
        const out = [];
        const variants = {};
        let group = "";
        for (const line of text.split("\n")) {
            if (line.startsWith("# group:")) { group = line.slice(8).trim(); continue; }
            if (!line.length || line[0] === "#" || group === "Component") continue;
            const m = line.match(/^([0-9A-F ]+?)\s*;\s*fully-qualified\s*#\s*(\S+)\s+E\d+\.\d+\s+(.+)$/);
            if (!m) continue;
            // Skin tones are the modifiers U+1F3FB to U+1F3FF; a variant with one tone is kept
            // under its emoji's name ("waving hand: light skin tone"), those mixing two are not.
            if (/\b1F3F[B-F]\b/.test(m[1])) {
                const t = m[3].match(/^(.+): (?:light|medium-light|medium|medium-dark|dark) skin tone$/);
                if (t) (variants[t[1]] = variants[t[1]] || []).push(m[2]);
                continue;
            }
            out.push({glyph: m[2], name: m[3].charAt(0).toUpperCase() + m[3].slice(1), group: group, key: m[3]});
        }
        return out.map(item => ({glyph: item.glyph, name: item.name, group: item.group,
            skinTones: (variants[item.key] || []).length === 5 ? variants[item.key] : []}));
    }
    function picked(glyph: string): void {
        const next = Object.assign({}, counts);
        next[glyph] = (next[glyph] || 0) + 1;
        counts = next;
        history.setText(JSON.stringify(next) + "\n");
    }
    FileView {
        id: file
        printErrors: false
        onLoaded: { root.items = root.parse(text()); root.error = root.items.length ? "" : "No emoji in " + root.source; }
        onLoadFailed: error => root.error = "Emoji data unavailable: " + root.source + " (install unicode-emoji)"
    }
    FileView {
        id: history
        path: Quickshell.statePath("emoji-history.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (data && typeof data === "object" && !Array.isArray(data)) root.counts = data;
            } catch (e) {}
        }
    }
}
