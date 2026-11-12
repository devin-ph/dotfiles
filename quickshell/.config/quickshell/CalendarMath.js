.pragma library

// Local noon avoids DST midnight discontinuities. Never writes the system clock.
function date(year, month, day) { return new Date(year, month, day, 12); }
function same(a, b) { return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate(); }
function monthStart(d) { return date(d.getFullYear(), d.getMonth(), 1); }
function daysInMonth(year, month) { return date(year, month + 1, 0).getDate(); }
function shiftMonth(d, offset) {
    const first = date(d.getFullYear(), d.getMonth() + offset, 1);
    return date(first.getFullYear(), first.getMonth(), Math.min(d.getDate(), daysInMonth(first.getFullYear(), first.getMonth())));
}
function shiftDay(d, offset) { return date(d.getFullYear(), d.getMonth(), d.getDate() + offset); }
function cell(month, index) {
    const first = monthStart(month);
    return date(first.getFullYear(), first.getMonth(), 1 - (first.getDay() + 6) % 7 + index);
}
