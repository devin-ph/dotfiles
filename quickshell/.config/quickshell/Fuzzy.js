.pragma library

// Fuzzy matching for the launcher and the wallpaper picker's filter (ticket 14). A query
// matches a text when its characters appear in order (case-insensitive). Better matches
// score higher: the whole text, then a prefix, then a word start, then a substring, then a
// subsequence, preferring runs of consecutive characters and word starts and penalising gaps.
// No match is -1.

function boundary(text, index) {
    if (index === 0) return true;
    const before = text[index - 1], here = text[index];
    return " -_./()[]:".indexOf(before) >= 0 || (before === before.toLowerCase() && here !== here.toLowerCase());
}

function score(query, text) {
    const q = String(query || "").trim().toLowerCase();
    const original = String(text || "");
    const t = original.toLowerCase();
    if (!q.length) return 0;
    if (!t.length || q.length > t.length) return -1;
    if (t === q) return 1000;
    if (t.startsWith(q)) return 900 - Math.min(80, t.length - q.length);
    let at = t.indexOf(q);
    while (at > 0 && !boundary(original, at)) at = t.indexOf(q, at + 1);
    if (at > 0) return 800 - Math.min(80, at);
    at = t.indexOf(q);
    if (at > 0) return 650 - Math.min(80, at);
    // Subsequence: greedy from the left, but jump to a word start when the next one is close.
    let total = 300, position = 0, run = 0, first = -1;
    for (let i = 0; i < q.length; i++) {
        let found = t.indexOf(q[i], position);
        if (found < 0) return -1;
        for (let next = found; next >= 0 && next - found < 6; next = t.indexOf(q[i], next + 1)) {
            if (boundary(original, next)) { found = next; break; }
        }
        if (first < 0) first = found;
        if (found === position && i > 0) { run++; total += 8 * run; }
        else { run = 0; total -= Math.min(20, found - position); }
        if (boundary(original, found)) total += 18;
        position = found + 1;
    }
    return Math.max(1, total - Math.min(40, first));
}

// The best weighted score over several fields: [[text, weight], ...].
function best(query, fields) {
    let result = -1;
    for (const field of fields) {
        const s = score(query, field[0]);
        if (s >= 0) result = Math.max(result, s * field[1]);
    }
    return result;
}
