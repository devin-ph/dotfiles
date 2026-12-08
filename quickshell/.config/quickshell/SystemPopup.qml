pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

// 4-Ring Organic System Sheet (DESIGN.md §6.4):
// Top row shows 4 organic circular ring gauges (CPU · GPU · MEM · DSK) at a single glance.
// Clicking any ring selects it with a soft ink wash and morphs the single detail card below.
PopupSheet {
    id: root
    tone: Theme.palette.primary
    property string tab: "CPU"
    title: "System"
    readonly property var tabs: [
        {key: "CPU", label: "CPU"},
        {key: "GPU", label: "GPU"},
        {key: "MEM", label: "RAM"},
        {key: "DSK", label: "DISK"}
    ]

    function open(key: string): void {
        if (shown && tab === key) { dismiss(); return; }
        tab = key;
        present();
    }
    function readingFor(key: string): string {
        return key === "CPU" ? Metrics.cpu
            : key === "GPU" ? Metrics.gpu
            : key === "MEM" ? Metrics.memory
            : Metrics.disk;
    }
    function fractionFor(key: string): real {
        const m = String(readingFor(key) || "").match(/^(\d+(?:\.\d+)?)%/);
        return m ? Math.max(0, Math.min(1, Number(m[1]) / 100)) : 0;
    }
    // Line directly under each ring's label reflects the exact quantity that ring measures.
    function subReadingFor(key: string): string {
        if (key === "CPU") {
            const m = String(Metrics.cpuHint || "").match(/Frequency:\s*([\d.]+)\s*GHz/i);
            return m ? Number(m[1]).toFixed(1) + " GHz" : "Usage";
        }
        if (key === "GPU") {
            const m = String(Metrics.gpuHint || "").match(/Clock:\s*([\d.]+)\s*(MHz|GHz)/i);
            if (m) {
                const v = Number(m[1]);
                return m[2].toUpperCase() === "MHZ" && v >= 1000 ? (v / 1000).toFixed(1) + " GHz" : Math.round(v) + " " + m[2];
            }
            return "Usage";
        }
        if (key === "MEM") {
            const m = String(Metrics.memoryHint || "").match(/RAM:\s*([\d.]+)\s*GiB\s*\/\s*([\d.]+)\s*GiB/i);
            return m ? Number(m[1]).toFixed(1) + "/" + Math.round(Number(m[2])) + "G" : "RAM";
        }
        return Metrics.rate(Metrics.diskRead + Metrics.diskWrite);
    }

    Connections {
        target: root
        function onNavigationKey(event): void {
            if (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right) return;
            const i = root.tabs.findIndex(t => t.key === root.tab) + (event.key === Qt.Key_Left ? -1 : 1);
            if (i >= 0 && i < root.tabs.length) root.tab = root.tabs[i].key;
            event.accepted = true;
        }
    }

    sheetBody: Column {
        spacing: Theme.headerGap
        readonly property real reserveHeight: ringsRow.height + spacing + pages.reserveHeight

        // Top row: 4 organic circular ring gauges showing all four metrics at once.
        Row {
            id: ringsRow
            width: parent.width
            spacing: 6
            readonly property real tileWidth: (width - spacing * 3) / 4

            Repeater {
                model: root.tabs
                delegate: AbstractButton {
                    id: ringBtn
                    required property var modelData
                    readonly property string metricKey: modelData.key
                    readonly property bool selected: root.tab === metricKey
                    readonly property string raw: root.readingFor(metricKey)
                    readonly property string subReading: root.subReadingFor(metricKey)
                    readonly property real fraction: root.fractionFor(metricKey)
                    readonly property string severity: Metrics.severityFor(metricKey)
                    readonly property color ringColor: severity === "critical" ? Theme.palette.critical
                        : severity === "warning" ? Theme.palette.warning
                        : selected ? Theme.palette.primary
                        : Theme.fade(Theme.palette.muted, .85)

                    width: ringsRow.tileWidth
                    implicitHeight: 100
                    hoverEnabled: true
                    focusPolicy: Qt.TabFocus
                    Keys.forwardTo: [root.keyScope]
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.label + " · " + raw + " · " + subReading

                    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
                    scale: press.value
                    onPressedChanged: press.to(pressed ? .965 : 1, Theme.springs.press)

                    // Smoothly animated arc fraction on Theme.springs.glide.
                    property bool seeded: false
                    Spring { id: arcSpring; value: 0; target: 0; epsilon: .002 }
                    Component.onCompleted: { arcSpring.jump(fraction); seeded = true; }
                    onFractionChanged: if (seeded) arcSpring.to(fraction, Theme.springs.glide); else arcSpring.jump(fraction)

                    onClicked: {
                        rippleAnim.restart();
                        root.tab = metricKey;
                    }

                    background: Rectangle {
                        radius: Theme.cardRadius
                        clip: true
                        color: ringBtn.selected ? Theme.fade(ringBtn.ringColor, Theme.selectedAlpha)
                            : ringBtn.down || ringBtn.hovered ? Theme.palette.cardRaised
                            : Theme.palette.card
                        border.width: ringBtn.visualFocus ? Theme.focusWidth : ringBtn.selected ? 1 : 0
                        border.color: ringBtn.visualFocus ? Theme.palette.focus : Theme.fade(ringBtn.ringColor, .28)
                        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }

                        // Subtle Karesansui still-water ink ripple on selection.
                        Rectangle {
                            id: ripple
                            anchors.centerIn: parent
                            width: 16; height: 16; radius: width / 2
                            color: Theme.fade(ringBtn.ringColor, .20)
                            opacity: 0
                            scale: 0.2
                            ParallelAnimation {
                                id: rippleAnim
                                NumberAnimation { target: ripple; property: "scale"; from: 0.2; to: 5.5; duration: 540; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEaseOut }
                                SequentialAnimation {
                                    NumberAnimation { target: ripple; property: "opacity"; from: 0; to: 0.9; duration: 90 }
                                    NumberAnimation { target: ripple; property: "opacity"; from: 0.9; to: 0; duration: 450; easing.type: Easing.OutCubic }
                                }
                            }
                        }
                    }

                    contentItem: Column {
                        anchors.centerIn: parent
                        width: ringBtn.width - 8
                        spacing: 3

                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 50
                            height: 50

                            Canvas {
                                id: gauge
                                anchors.fill: parent
                                renderStrategy: Canvas.Cooperative

                                readonly property real progress: arcSpring.value
                                readonly property color strokeColor: ringBtn.ringColor
                                readonly property bool lit: ringBtn.selected
                                onProgressChanged: requestPaint()
                                onStrokeColorChanged: requestPaint()
                                onLitChanged: requestPaint()
                                Connections { target: Theme; function onPresentedChanged(): void { gauge.requestPaint(); } }

                                function rgba(c: color, a: real): string {
                                    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")";
                                }

                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.reset();
                                    const cx = width / 2, cy = height / 2, r = (Math.min(width, height) / 2) - 4;
                                    const start = -Math.PI / 2;
                                    const span = Math.max(0.015, Math.min(1, gauge.progress)) * Math.PI * 2;

                                    // Quiet neutral ink track.
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                    ctx.strokeStyle = rgba(Theme.palette.text, .10);
                                    ctx.lineWidth = 2.6;
                                    ctx.stroke();

                                    // Soft ambient ink glow on active ring.
                                    if (gauge.lit && gauge.progress > 0.005) {
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, start, start + span);
                                        ctx.strokeStyle = rgba(gauge.strokeColor, .18);
                                        ctx.lineWidth = 6.0;
                                        ctx.lineCap = "round";
                                        ctx.stroke();
                                    }

                                    // Rounded-cap foreground arc.
                                    if (gauge.progress > 0.005) {
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, start, start + span);
                                        ctx.strokeStyle = rgba(gauge.strokeColor, 1);
                                        ctx.lineWidth = 2.8;
                                        ctx.lineCap = "round";
                                        ctx.stroke();
                                    }
                                }
                            }

                            UiText {
                                anchors.centerIn: parent
                                text: ringBtn.raw
                                role: "supporting"
                                numeric: true
                                strong: ringBtn.selected
                                color: ringBtn.severity !== "normal" ? ringBtn.ringColor
                                    : ringBtn.selected ? Theme.palette.bright : Theme.palette.text
                            }
                        }

                        UiText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ringBtn.modelData.label
                            role: "overline"
                            strong: ringBtn.selected
                            color: ringBtn.severity !== "normal" ? ringBtn.ringColor
                                : ringBtn.selected ? Theme.roles.accent_bright : Theme.palette.muted
                        }

                        UiText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: ringBtn.subReading
                            role: "caption"
                            numeric: true
                            color: Theme.palette.muted
                        }
                    }
                }
            }
        }

        // Single switchable detail card below: morphs cleanly on Theme.springs.glide without blind tabs.
        Item {
            id: pages
            width: parent.width
            property var current: pageA
            readonly property real target: current.implicitHeight
            Spring { id: glass; epsilon: .1 }
            implicitHeight: glass.value
            // The window never shrinks while the sheet is open (see RightSheet).
            property real peak: 0
            readonly property real reserveHeight: Math.ceil(Math.max(peak, target) * 1.01)
            onTargetChanged: { peak = Math.max(peak, glass.value, target); if (ready) glass.to(target, Theme.springs.glide); else glass.jump(target); }
            property bool ready: false
            function rank(key: string): int { return root.tabs.findIndex(t => t.key === key); }
            Component.onCompleted: {
                pageA.key = root.tab;
                pageA.show();
                glass.jump(target);
                ready = true;
            }
            Connections {
                target: root
                function onTabChanged(): void {
                    const out = pages.current;
                    const outKey = out === pageA ? viewA.key : viewB.key;
                    if (!pages.ready || outKey === root.tab) return;
                    const into = out === pageA ? pageB : pageA;
                    const intoView = out === pageA ? viewB : viewA;
                    const direction = pages.rank(root.tab) > pages.rank(outKey) ? 1 : -1;
                    intoView.key = root.tab;
                    out.leave(direction);
                    into.arrive(direction);
                    pages.current = into;
                }
            }
            SheetPage {
                id: pageA
                property alias key: viewA.key
                width: parent.width; implicitHeight: viewA.implicitHeight
                MetricPage { id: viewA; width: parent.width }
            }
            SheetPage {
                id: pageB
                property alias key: viewB.key
                width: parent.width; implicitHeight: viewB.implicitHeight
                MetricPage { id: viewB; width: parent.width }
            }
        }
    }
}
