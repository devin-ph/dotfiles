pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

// The system sheet, opened from a metric in the left island: one tab per metric. Processor,
// graphics and memory show their last two minutes as a chart with the provider's details;
// the disk shows its usage and a chart of what it reads and writes (MetricPage).
PopupSheet {
    id: root
    tone: Theme.metricTone(tab)
    property string tab: "CPU"
    title: "System"
    readonly property var tabs: [{key: "CPU", label: "CPU"}, {key: "GPU", label: "GPU"}, {key: "MEM", label: "Memory"}, {key: "DSK", label: "Disk"}]
    function open(key: string): void {
        if (shown && tab === key) { dismiss(); return; }
        tab = key;
        present();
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
        spacing: Theme.sectionGap
        readonly property real reserveHeight: tabBar.height + spacing + pages.reserveHeight
        SegmentedControl {
            id: tabBar
            width: parent.width
            model: root.tabs
            current: root.tab
            onChosen: key => root.tab = key
        }
        // Another metric pushes its page in from its tab's side while the glass springs to the
        // new height, as the right island's sheets do.
        Item {
            id: pages
            width: parent.width
            property SheetPage current: pageA
            readonly property real target: current.implicitHeight
            Spring { id: glass; epsilon: .1 }
            implicitHeight: glass.value
            // The window never shrinks while the sheet is open (see RightSheet).
            property real peak: 0
            readonly property real reserveHeight: Math.ceil(Math.max(peak, target) * 1.01)
            onTargetChanged: { peak = Math.max(peak, glass.value, target); if (ready) glass.to(target, Theme.springs.move); else glass.jump(target); }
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
                    if (!pages.ready || out.key === root.tab) return;
                    const into = out === pageA ? pageB : pageA;
                    const direction = pages.rank(root.tab) > pages.rank(out.key) ? 1 : -1;
                    into.key = root.tab;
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
