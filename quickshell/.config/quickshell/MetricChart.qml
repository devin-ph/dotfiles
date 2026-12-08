import QtQuick

// Smooth cubic-spline ink history curve with soft gradient wash fill (DESIGN.md §6.4).
// `series` is a list of {values, color}: values oldest first, `capacity` slots wide (fewer values
// fill from the right). `maximum` fixes the scale (100 for percentages); 0 scales to the largest
// value shown. `shade` marks slots (true per slot) as a faint band in `shadeColor`.
Canvas {
    id: root
    property var series: []
    property int capacity: 61
    property real maximum: 100
    property var shade: []
    property color shadeColor: Theme.palette.text
    readonly property real yMax: maximum > 0 ? maximum : Math.max(1, ...series.map(s => Math.max(0, ...s.values.filter(v => isFinite(v)))))
    implicitHeight: 84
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
        const w = width, h = height;
        if (w <= 2 || h <= 2) return;
        const top = 6, bottom = h - 3;
        const clampY = py => Math.max(top, Math.min(bottom, py));
        const y = v => bottom - (bottom - top) * Math.max(0, Math.min(1, v / root.yMax));

        // Whisper-subtle horizontal ink guides.
        ctx.strokeStyle = rgba(Theme.palette.text, .05);
        ctx.lineWidth = 1;
        for (const f of [.25, .5, .75]) {
            const gy = Math.round(bottom - (bottom - top) * f) + .5;
            ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke();
        }
        ctx.strokeStyle = rgba(Theme.palette.text, .09);
        ctx.beginPath(); ctx.moveTo(0, Math.round(bottom) + .5); ctx.lineTo(w, Math.round(bottom) + .5); ctx.stroke();

        const slots = Math.max(2, root.capacity);
        const shade = root.shade || [];
        if (shade.length) {
            const offset = slots - shade.length, step = w / (slots - 1);
            ctx.fillStyle = rgba(root.shadeColor, .09);
            for (let i = 0; i < shade.length; ++i) {
                if (!shade[i]) continue;
                let j = i;
                while (j + 1 < shade.length && shade[j + 1]) ++j;
                const left = Math.max(0, (i + offset - .5) * step), right = Math.min(w, (j + offset + .5) * step);
                ctx.fillRect(left, top, right - left, bottom - top);
                i = j;
            }
        }

        // Smooth Catmull-Rom to cubic Bezier trace with clamped control points (no overshoot).
        const traceCubic = points => {
            ctx.moveTo(points[0].x, points[0].y);
            if (points.length === 2) {
                ctx.lineTo(points[1].x, points[1].y);
                return;
            }
            const tension = 0.22;
            for (let i = 0; i < points.length - 1; ++i) {
                const p0 = points[Math.max(0, i - 1)];
                const p1 = points[i];
                const p2 = points[i + 1];
                const p3 = points[Math.min(points.length - 1, i + 2)];
                const c1x = p1.x + (p2.x - p0.x) * tension;
                const c1y = clampY(p1.y + (p2.y - p0.y) * tension);
                const c2x = p2.x - (p3.x - p1.x) * tension;
                const c2y = clampY(p2.y - (p3.y - p1.y) * tension);
                ctx.bezierCurveTo(c1x, c1y, c2x, c2y, p2.x, p2.y);
            }
        };

        const multi = root.series.length > 1;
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

            const grad = ctx.createLinearGradient(0, top, 0, bottom);
            grad.addColorStop(0.0, rgba(s.color, multi ? .16 : .24));
            grad.addColorStop(0.75, rgba(s.color, multi ? .03 : .05));
            grad.addColorStop(1.0, rgba(s.color, 0.0));

            for (const points of runs) {
                if (points.length < 2) continue;
                // Soft ink gradient wash beneath curve.
                ctx.beginPath();
                traceCubic(points);
                ctx.lineTo(points[points.length - 1].x, bottom);
                ctx.lineTo(points[0].x, bottom);
                ctx.closePath();
                ctx.fillStyle = grad;
                ctx.fill();

                // Crisp rounded-cap calligraphic ink stroke.
                ctx.beginPath();
                traceCubic(points);
                ctx.strokeStyle = rgba(s.color, 1);
                ctx.lineWidth = 2.0;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";
                ctx.stroke();

                // Latest reading ink drop with subtle outer halo.
                const last = points[points.length - 1];
                const lx = Math.min(w - 4, last.x);
                ctx.fillStyle = rgba(s.color, .22);
                ctx.beginPath();
                ctx.arc(lx, last.y, 5, 0, Math.PI * 2);
                ctx.fill();

                ctx.fillStyle = rgba(s.color, 1);
                ctx.beginPath();
                ctx.arc(lx, last.y, 2.7, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }
}
