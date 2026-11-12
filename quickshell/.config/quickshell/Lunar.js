.pragma library

// Vietnamese lunisolar calendar (Hồ Ngọc Đức's algorithm, time zone UTC+7) and the Vietnamese
// holidays the calendar sheet highlights. Pure arithmetic: no network, no tables.

var TZ = 7.0;

function jdFromDate(dd, mm, yy) {
    var a = Math.floor((14 - mm) / 12);
    var y = yy + 4800 - a;
    var m = mm + 12 * a - 3;
    var jd = dd + Math.floor((153 * m + 2) / 5) + 365 * y + Math.floor(y / 4) - Math.floor(y / 100) + Math.floor(y / 400) - 32045;
    if (jd < 2299161) jd = dd + Math.floor((153 * m + 2) / 5) + 365 * y + Math.floor(y / 4) - 32083;
    return jd;
}

function newMoon(k) {
    var T = k / 1236.85, T2 = T * T, T3 = T2 * T, dr = Math.PI / 180;
    var Jd1 = 2415020.75933 + 29.53058868 * k + 0.0001178 * T2 - 0.000000155 * T3;
    Jd1 += 0.00033 * Math.sin((166.56 + 132.87 * T - 0.009173 * T2) * dr);
    var M = 359.2242 + 29.10535608 * k - 0.0000333 * T2 - 0.00000347 * T3;
    var Mpr = 306.0253 + 385.81691806 * k + 0.0107306 * T2 + 0.00001236 * T3;
    var F = 21.2964 + 390.67050646 * k - 0.0016528 * T2 - 0.00000239 * T3;
    var C1 = (0.1734 - 0.000393 * T) * Math.sin(M * dr) + 0.0021 * Math.sin(2 * dr * M);
    C1 = C1 - 0.4068 * Math.sin(Mpr * dr) + 0.0161 * Math.sin(dr * 2 * Mpr);
    C1 = C1 - 0.0004 * Math.sin(dr * 3 * Mpr);
    C1 = C1 + 0.0104 * Math.sin(dr * 2 * F) - 0.0051 * Math.sin(dr * (M + Mpr));
    C1 = C1 - 0.0074 * Math.sin(dr * (M - Mpr)) + 0.0004 * Math.sin(dr * (2 * F + M));
    C1 = C1 - 0.0004 * Math.sin(dr * (2 * F - M)) - 0.0006 * Math.sin(dr * (2 * F + Mpr));
    C1 = C1 + 0.0010 * Math.sin(dr * (2 * F - Mpr)) + 0.0005 * Math.sin(dr * (2 * Mpr + M));
    var deltat = T < -11 ? 0.001 + 0.000839 * T + 0.0002261 * T2 - 0.00000845 * T3 - 0.000000081 * T * T3
        : -0.000278 + 0.000265 * T + 0.000262 * T2;
    return Jd1 + C1 - deltat;
}

function newMoonDay(k) { return Math.floor(newMoon(k) + 0.5 + TZ / 24); }

function sunLongitude(jdn) {
    var T = (jdn - 2451545.5 - TZ / 24) / 36525, T2 = T * T, dr = Math.PI / 180;
    var M = 357.52910 + 35999.05030 * T - 0.0001559 * T2 - 0.00000048 * T * T2;
    var L0 = 280.46645 + 36000.76983 * T + 0.0003032 * T2;
    var DL = (1.914600 - 0.004817 * T - 0.000014 * T2) * Math.sin(dr * M);
    DL += (0.019993 - 0.000101 * T) * Math.sin(dr * 2 * M) + 0.000290 * Math.sin(dr * 3 * M);
    var L = (L0 + DL) * dr;
    L = L - Math.PI * 2 * Math.floor(L / (Math.PI * 2));
    return Math.floor(L / Math.PI * 6);
}

function lunarMonth11(yy) {
    var off = jdFromDate(31, 12, yy) - 2415021;
    var k = Math.floor(off / 29.530588853);
    var nm = newMoonDay(k);
    if (sunLongitude(nm) >= 9) nm = newMoonDay(k - 1);
    return nm;
}

function leapMonthOffset(a11) {
    var k = Math.floor((a11 - 2415021.076998695) / 29.530588853 + 0.5);
    var last, i = 1;
    var arc = sunLongitude(newMoonDay(k + i));
    do {
        last = arc;
        i++;
        arc = sunLongitude(newMoonDay(k + i));
    } while (arc !== last && i < 14);
    return i - 1;
}

// {day, month, year, leap} for a solar date (day 1-31, month 1-12).
function fromSolar(dd, mm, yy) {
    var dayNumber = jdFromDate(dd, mm, yy);
    var k = Math.floor((dayNumber - 2415021.076998695) / 29.530588853);
    var monthStart = newMoonDay(k + 1);
    if (monthStart > dayNumber) monthStart = newMoonDay(k);
    var a11 = lunarMonth11(yy), b11 = a11, lunarYear;
    if (a11 >= monthStart) { lunarYear = yy; a11 = lunarMonth11(yy - 1); }
    else { lunarYear = yy + 1; b11 = lunarMonth11(yy + 1); }
    var lunarDay = dayNumber - monthStart + 1;
    var diff = Math.floor((monthStart - a11) / 29);
    var leap = false, lunarMonth = diff + 11;
    if (b11 - a11 > 365) {
        var leapDiff = leapMonthOffset(a11);
        if (diff >= leapDiff) {
            lunarMonth = diff + 10;
            if (diff === leapDiff) leap = true;
        }
    }
    if (lunarMonth > 12) lunarMonth -= 12;
    if (lunarMonth >= 11 && diff < 4) lunarYear -= 1;
    return {day: lunarDay, month: lunarMonth, year: lunarYear, leap: leap};
}

var CAN = ["Giáp", "Ất", "Bính", "Đinh", "Mậu", "Kỷ", "Canh", "Tân", "Nhâm", "Quý"];
var CHI = ["Tý", "Sửu", "Dần", "Mão", "Thìn", "Tỵ", "Ngọ", "Mùi", "Thân", "Dậu", "Tuất", "Hợi"];
function yearName(year) { return CAN[(year + 6) % 10] + " " + CHI[(year + 8) % 12]; }

var SOLAR = {
    "1-1": "Tết Dương lịch", "14-2": "Lễ Tình nhân", "3-2": "Ngày thành lập Đảng Cộng sản Việt Nam",
    "8-3": "Quốc tế Phụ nữ", "30-4": "Ngày Giải phóng miền Nam", "1-5": "Quốc tế Lao động",
    "19-5": "Ngày sinh Chủ tịch Hồ Chí Minh", "1-6": "Quốc tế Thiếu nhi", "27-7": "Ngày Thương binh – Liệt sĩ",
    "2-9": "Quốc khánh", "20-10": "Ngày Phụ nữ Việt Nam", "20-11": "Ngày Nhà giáo Việt Nam",
    "22-12": "Ngày thành lập Quân đội Nhân dân Việt Nam", "24-12": "Đêm Giáng sinh", "25-12": "Lễ Giáng sinh"
};
var LUNAR = {
    "1-1": "Tết Nguyên Đán", "2-1": "Mùng 2 Tết", "3-1": "Mùng 3 Tết", "15-1": "Tết Nguyên Tiêu",
    "3-3": "Tết Hàn thực", "10-3": "Giỗ Tổ Hùng Vương", "15-4": "Lễ Phật đản", "5-5": "Tết Đoan Ngọ",
    "15-7": "Lễ Vu Lan", "15-8": "Tết Trung thu", "23-12": "Ông Công Ông Táo"
};

// The holidays on a JS Date (an array of names; empty for an ordinary day).
function holidays(date) {
    var d = date.getDate(), m = date.getMonth() + 1, y = date.getFullYear();
    var names = [];
    if (SOLAR[d + "-" + m]) names.push(SOLAR[d + "-" + m]);
    var l = fromSolar(d, m, y);
    if (!l.leap && LUNAR[l.day + "-" + l.month]) names.push(LUNAR[l.day + "-" + l.month]);
    // Giao thừa: the last day of the lunar year (the day before Tết).
    if (l.month === 12 && !l.leap) {
        var next = new Date(y, m - 1, d + 1, 12);
        var ln = fromSolar(next.getDate(), next.getMonth() + 1, next.getFullYear());
        if (ln.day === 1 && ln.month === 1) names.push("Giao thừa");
    }
    return names;
}
