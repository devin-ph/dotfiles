.pragma library

// IP addresses as typed into Settings' Network page (its Edit IP settings and Edit DNS settings
// dialogs). The network helper checks them again before it saves anything; these only say early
// which field is wrong.

function isIpv4(s) {
    return /^(\d{1,3})(\.\d{1,3}){3}$/.test(s) && s.split(".").every(n => Number(n) <= 255);
}

// Full or shortened with one "::", up to eight groups of up to four hex digits; the last two may
// be an IPv4 address (::ffff:1.2.3.4).
function isIpv6(s) {
    if (!/^[0-9a-fA-F:.]+$/.test(s) || !s.includes(":")) return false;
    const halves = s.split("::");
    if (halves.length > 2) return false;
    const groups = halves.reduce((all, h) => all.concat(h.length ? h.split(":") : []), []);
    let count = groups.length;
    const last = groups[groups.length - 1] || "";
    if (last.includes(".")) {
        if (!isIpv4(last)) return false;
        groups.pop();
        count += 1;
    }
    if (!groups.every(g => /^[0-9a-fA-F]{1,4}$/.test(g))) return false;
    return halves.length === 2 ? count < 8 : count === 8;
}

function isAddress(s, family) { return family === 6 ? isIpv6(s) : isIpv4(s); }

// 24 → 255.255.255.0
function maskOf(prefix) {
    return [0, 1, 2, 3].map(i => 256 - Math.pow(2, 8 - Math.max(0, Math.min(8, prefix - 8 * i)))).join(".");
}

// A subnet mask typed as 255.255.255.0, 24 or /24 → 24; -1 when it is none.
function prefixOf(mask) {
    const m = mask.trim().replace(/^\//, "");
    if (/^\d{1,2}$/.test(m)) return Number(m) >= 1 && Number(m) <= 32 ? Number(m) : -1;
    if (!isIpv4(m)) return -1;
    const bits = m.split(".").map(n => Number(n).toString(2).padStart(8, "0")).join("");
    return /^1+0*$/.test(bits) ? (bits.indexOf("0") < 0 ? 32 : bits.indexOf("0")) : -1;
}

// An IPv6 subnet prefix length, 1–128 (64 for most networks); -1 when it is none.
function prefix6Of(text) {
    const m = text.trim().replace(/^\//, "");
    return /^\d{1,3}$/.test(m) && Number(m) >= 1 && Number(m) <= 128 ? Number(m) : -1;
}
