import QtQuick

// An area chart of metric history. `series` is a list of {values, color}: values oldest first,
// `capacity` slots wide (fewer values fill from the right). `maximum` fixes the scale (100 for
// percentages); 0 scales to the largest value shown. `shade` marks slots (true per slot, aligned
// with the first series) as a faint band in `shadeColor`: the battery's time on the charger.
Canvas {
    id: root
    property var series: []
    property int capacity: 61
    property real maximum: 100
    property var shade: []
    property color shadeColor: Theme.palette.text
    readonly property real scale: maximum > 0 ? maximum : Math.max(1, ...series.map(s => Math.max(0, ...s.values.filter(v => isFinite(v)))))
    implicitHeight: 96
    renderStrategy: Canvas.Cooperative
    onSeriesChanged: requestPaint()
    onShadeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    Connections { target: Theme; function onPresentedChanged(): void { root.requestPaint(); } }
    function rgba(c: color, a: real): string {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")";
    }
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width, h = height, top = 4, bottom = h - 1.5;
        const y = v => bottom - (bottom - top) * Math.min(1, v / root.scale);
        // Faint guides at a quarter, half and three quarters of the scale.
        ctx.strokeStyle = rgba(Theme.palette.text, .06);
        ctx.lineWidth = 1;
        for (const f of [.25, .5, .75]) {
            const gy = Math.round(bottom - (bottom - top) * f) + .5;
            ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke();
        }
        ctx.strokeStyle = rgba(Theme.palette.text, .12);
        ctx.beginPath(); ctx.moveTo(0, Math.round(bottom) + .5); ctx.lineTo(w, Math.round(bottom) + .5); ctx.stroke();
        const slots = Math.max(2, root.capacity);
        const shade = root.shade || [];
        if (shade.length) {
            const offset = slots - shade.length, step = w / (slots - 1);
            ctx.fillStyle = rgba(root.shadeColor, .1);
            for (let i = 0; i < shade.length; ++i) {
                if (!shade[i]) continue;
                let j = i;
                while (j + 1 < shade.length && shade[j + 1]) ++j;
                const left = Math.max(0, (i + offset - .5) * step), right = Math.min(w, (j + offset + .5) * step);
                ctx.fillRect(left, top, right - left, bottom - top);
                i = j;
            }
        }
        for (const s of root.series) {
            const values = s.values || [];
            const offset = slots - values.length;
            const x = i => w * (i + offset) / (slots - 1);
            const runs = [];
            let run = [];
            for (let i = 0; i < values.length; ++i) {
                if (isFinite(values[i])) run.push({x: x(i), y: y(values[i])});
                else if (run.length) { runs.push(run); run = []; }
            }
            if (run.length) runs.push(run);
            const trace = points => {
                ctx.moveTo(points[0].x, points[0].y);
                for (let i = 1; i < points.length; ++i) {
                    const mx = (points[i - 1].x + points[i].x) / 2, my = (points[i - 1].y + points[i].y) / 2;
                    ctx.quadraticCurveTo(points[i - 1].x, points[i - 1].y, mx, my);
                }
                const last = points[points.length - 1];
                ctx.lineTo(last.x, last.y);
            };
            const fill = rgba(s.color, root.series.length > 1 ? .12 : .18);
            for (const points of runs) {
                if (points.length < 2) continue;
                ctx.beginPath(); trace(points);
                ctx.lineTo(points[points.length - 1].x, bottom); ctx.lineTo(points[0].x, bottom); ctx.closePath();
                ctx.fillStyle = fill; ctx.fill();
                ctx.beginPath(); trace(points);
                ctx.strokeStyle = rgba(s.color, 1); ctx.lineWidth = 1.75; ctx.lineJoin = "round"; ctx.stroke();
                // The latest reading as a dot.
                const last = points[points.length - 1];
                ctx.fillStyle = rgba(s.color, 1);
                ctx.beginPath(); ctx.arc(Math.min(w - 3, last.x), last.y, 3, 0, Math.PI * 2); ctx.fill();
            }
        }
    }
}
