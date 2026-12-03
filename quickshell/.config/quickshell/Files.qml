pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The files and folders the launcher's files mode searches (Launcher): what fd finds under home,
// which leaves out hidden ones, what a git repo ignores and what fd's own ignore file
// (~/.config/fd/ignore) lists. Read again each time the mode opens. Matching ignores accents
// ("tim lai" finds "TìmLại"). A file's icon is its type's, found from its name through
// shared-mime-info's globs and named as the icon theme names it.
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    // [{path, rel, name, folder, directory, depth, searchText, foldName, foldPath}]: `rel` is the
    // path under home, `folder` the parent as shown ("~/dotfiles/docs"), `searchText` the folded,
    // lowercase `rel` that every word of a query must be in, `foldName`/`foldPath` the folded name
    // and `rel`.
    property var items: []
    property bool loaded: false
    property bool loading: false
    property string error: ""
    // shared-mime-info: an extension or a whole file name -> MIME type, MIME type -> generic icon.
    property var extensionTypes: ({})
    property var nameTypes: ({})
    property var genericIcons: ({})
    property var iconCache: ({})

    Component { id: jobComponent; Job {} }
    // Accents off and đ as d, case kept (Fuzzy reads word starts from the case).
    function fold(text: string): string {
        return String(text || "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/\u0111/g, "d").replace(/\u0110/g, "D");
    }
    function load(): void {
        if (!globFile.path) { globFile.path = "/usr/share/mime/globs2"; genericIconFile.path = "/usr/share/mime/generic-icons"; }
        if (loading) return;
        loading = true;
        const job = jobComponent.createObject(root, {
            command: ["fd", "--type", "f", "--type", "d", "--color", "never", "--base-directory", home, "."],
            done: (code, out, err) => {
                loading = false;
                loaded = true;
                if (code !== 0) { items = []; error = err.trim() || "fd is not installed"; return; }
                error = "";
                items = parse(out);
            }
        });
        job.running = true;
    }
    // fd's lines, relative to home; a folder's ends in a slash.
    function parse(text: string): var {
        const out = [];
        for (const line of text.split("\n")) {
            if (!line.length) continue;
            const directory = line.endsWith("/");
            const rel = directory ? line.slice(0, -1) : line;
            const cut = rel.lastIndexOf("/");
            const name = rel.slice(cut + 1);
            const foldPath = fold(rel);
            out.push({path: home + "/" + rel, rel: rel, name: name, folder: cut < 0 ? "~" : "~/" + rel.slice(0, cut),
                directory: directory, depth: rel.split("/").length - 1, searchText: foldPath.toLowerCase(),
                foldName: fold(name), foldPath: foldPath});
        }
        return out;
    }
    // The MIME type for a file name: a whole name first (Makefile), then its extensions from the
    // longest (.tar.gz before .gz).
    function typeOf(name: string): string {
        const lower = name.toLowerCase();
        if (nameTypes[name] || nameTypes[lower]) return nameTypes[name] || nameTypes[lower];
        for (let at = lower.indexOf("."); at >= 0; at = lower.indexOf(".", at + 1)) {
            const type = extensionTypes[lower.slice(at + 1)];
            if (type) return type;
        }
        return "";
    }
    // The icon for an item: a folder's, its type's own (text/x-python is text-x-python), the
    // type's generic one (shared-mime-info's, else image-x-generic for image/…), or a plain page.
    function icon(item: var): string {
        if (item.directory) return Quickshell.iconPath("folder", "inode-directory");
        const type = typeOf(item.name);
        if (iconCache[type] !== undefined) return iconCache[type];
        const path = type.length && Quickshell.iconPath(type.replace("/", "-"), true)
            || type.length && Quickshell.iconPath(genericIcons[type] || type.split("/")[0] + "-x-generic", true)
            || Quickshell.iconPath("text-x-generic", "unknown");
        iconCache[type] = path;
        return path;
    }
    // globs2 lines are weight:type:pattern[:flags], heaviest first: the first type for a pattern wins.
    function parseGlobs(text: string): void {
        const byExtension = {}, byName = {};
        for (const line of text.split("\n")) {
            if (!line.length || line[0] === "#") continue;
            const parts = line.split(":");
            if (parts.length < 3) continue;
            const type = parts[1], pattern = parts[2];
            const extension = pattern.match(/^\*\.([^*?\[\]]+)$/);
            if (extension) { const key = extension[1].toLowerCase(); if (!byExtension[key]) byExtension[key] = type; }
            else if (!/[*?\[\]]/.test(pattern) && !byName[pattern]) byName[pattern] = type;
        }
        iconCache = {};
        extensionTypes = byExtension;
        nameTypes = byName;
    }
    FileView {
        id: globFile
        printErrors: false
        onLoaded: root.parseGlobs(text())
    }
    FileView {
        id: genericIconFile
        printErrors: false
        onLoaded: {
            const map = {};
            for (const line of text().split("\n")) {
                const at = line.indexOf(":");
                if (at > 0) map[line.slice(0, at)] = line.slice(at + 1);
            }
            root.iconCache = {};
            root.genericIcons = map;
        }
    }
}
