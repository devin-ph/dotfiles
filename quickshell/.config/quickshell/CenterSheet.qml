pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// Shared centered Washi sheet anchored directly below the Living Centrepiece (DESIGN.md §6.4):
// hosts both Calendar ("calendar") and Media ("media") on one surface so clicking between the
// clock and now-playing glides horizontally in place without closing and reopening.
// In Option C 2-column editorial split, Media widens smoothly along Theme.springs.glide to 640 px
// whenever synced or plain lyrics are available (MediaDeck left, divider, Lora LyricsView right),
// and stays compact at Theme.sheetWidth (412 px) for Calendar or lyric-less tracks.
PopupSheet {
    id: root
    headed: false
    required property date now
    // Active page: "calendar" or "media".
    property string page: "calendar"
    // Asked for while the sheet is still closing; restored as it reopens.
    property string reopening: "calendar"

    readonly property var player: deck.player
    onPlayerChanged: if (shown && page === "media" && !player) dismiss()
    readonly property bool isMusicPlayer: !!deck.player && Media.followed(deck.player)
    readonly property bool playerHasLyrics: {
        const res = Lyrics.resultFor(deck.player);
        return !!res && (res.kind === "synced" || res.kind === "plain") && !!res.lines && res.lines.length > 0;
    }
    readonly property bool lyricsShown: page === "media" && isMusicPlayer

    // Calendar state mirrored for inspection even when the sheet body is unloaded.
    property string monthIso: Qt.formatDate(now, "yyyy-MM")
    property string selectedIso: Qt.formatDate(now, "yyyy-MM-dd")
    property bool pickingYear: false

    tone: page === "media" ? deckArt.tone : Theme.palette.primary

    function targetWidthFor(name: string): real {
        return name === "media" && isMusicPlayer ? 640 : Theme.sheetWidth;
    }
    readonly property real targetWidth: targetWidthFor(page)

    Spring { id: sheetWidthSpring; value: Theme.sheetWidth; target: Theme.sheetWidth; epsilon: .3 }
    property bool widthSeeded: false
    onTargetWidthChanged: {
        if (visible && widthSeeded) sheetWidthSpring.to(targetWidth, Theme.springs.glide);
        else sheetWidthSpring.jump(targetWidth);
    }
    // Keep the Wayland PopupWindow at a constant steady width (640 px) so Hyprland never
    // reallocates the popup buffer or shifts anchor.rect.x mid-animation; only `glassWidth`
    // glides smoothly 412 <-> 640 centered inside the transparent click-through window.
    implicitWidth: 640
    glassWidth: Math.round(sheetWidthSpring.value)

    function show(name: string): void {
        if (name === "media") {
            if (!deck.players.length) return;
            if (!shown || page !== "media") deck.reset();
            UpNext.ask();
        }
        page = name;
        if (shown) return;
        reopening = name;
        sheetWidthSpring.jump(targetWidthFor(name));
        widthSeeded = true;
        present();
        reopening = "calendar";
    }
    function toggle(name: string): void {
        if (shown && page === name) { dismiss(); return; }
        show(name);
    }

    onVisibleChanged: {
        if (visible) {
            sheetWidthSpring.jump(targetWidth);
            widthSeeded = true;
        } else {
            page = reopening;
            pickingYear = false;
        }
    }

    // The media deck outlives the sheet's body so artwork and selected player persist cleanly,
    // and ArtTone extracts the track's pigment colour before the sheet blooms.
    ArtTone { id: deckArt; source: deck.art }
    Item {
        id: deckHome
        visible: false
        MediaDeck { id: deck; keyScope: root.keyScope }
    }

    // Ambient cover backdrop behind the Media page: softly blurred album art veiled under Shoji.
    backdrop: Item {
        Item {
            id: ambientLayer
            anchors.fill: parent
            opacity: root.page === "media" && ambient.ready ? (Theme.isLight ? .32 : .44) : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionRow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
            visible: opacity > 0
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true; maskSource: glassMask
                blurEnabled: true; blur: 1; blurMax: 48; saturation: Theme.isLight ? -.35 : -.55
                autoPaddingEnabled: false
            }
            CoverArt {
                id: ambient
                anchors.fill: parent; anchors.margins: -44
                source: deck.art; owner: deck.player ? deck.player.dbusName : ""; sourceSize: 128
                SequentialAnimation on scale {
                    running: root.visible && root.page === "media" && ambient.ready && deck.playing
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.05; duration: 4200; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 4200; easing.type: Easing.InOutSine }
                }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.sheetRadius
            visible: ambientLayer.visible
            opacity: ambientLayer.opacity > 0 ? 1 : 0
            color: Theme.fade(Theme.palette.veil, Theme.isLight ? .56 : .38)
        }
        Rectangle { id: glassMask; anchors.fill: parent; radius: Theme.sheetRadius; visible: false; layer.enabled: true }
    }

    sheetBody: Item {
        id: pages
        property SheetPage current: calendarPage
        property string currentName: "calendar"
        readonly property real target: current ? current.implicitHeight : 0
        Spring { id: glass; epsilon: .1 }
        implicitHeight: glass.value
        property real peak: 0
        readonly property real reserveHeight: Math.ceil(Math.max(peak, target) * 1.01)
        onTargetChanged: {
            peak = Math.max(peak, glass.value, target);
            if (ready) glass.to(target, Theme.springs.glide);
            else glass.jump(target);
        }
        property bool ready: false
        function rank(name: string): int { return name === "calendar" ? 0 : 1; }
        function pageFor(name: string): SheetPage { return name === "media" ? mediaPage : calendarPage; }

        Component.onCompleted: {
            current = pageFor(root.page);
            currentName = root.page;
            calendarView.resetView();
            current.show();
            glass.jump(target);
            ready = true;
        }

        readonly property var rows: current === calendarPage ? calendarView.rows : mediaPage.rows

        Connections {
            target: root
            function onPageChanged(): void {
                if (!pages.ready) return;
                const out = pages.current, was = pages.currentName, name = root.page;
                if (was === name) return;
                if (name === "calendar") calendarView.resetView();
                const direction = pages.rank(name) > pages.rank(was) ? 1 : -1;
                const into = pages.pageFor(name);
                out.leave(direction);
                into.arrive(direction);
                pages.current = into;
                pages.currentName = name;
                Qt.callLater(() => root.focusContent());
            }
            function onNavigationKey(event): void {
                if (root.page === "calendar") calendarView.handleNavigationKey(event);
            }
        }

        // Calendar page (left position in Living Centrepiece).
        SheetPage {
            id: calendarPage
            width: pages.width
            implicitHeight: calendarView.implicitHeight
            CalendarPopup {
                id: calendarView
                width: parent.width
                now: root.now
                keyScope: root.keyScope
                tone: Theme.palette.primary
                onFocusSheetRequested: root.focusContent()
            }
            Binding { target: root; property: "monthIso"; value: calendarView.monthIso; restoreMode: Binding.RestoreNone }
            Binding { target: root; property: "selectedIso"; value: calendarView.selectedIso; restoreMode: Binding.RestoreNone }
            Binding { target: root; property: "pickingYear"; value: calendarView.pickingYear; restoreMode: Binding.RestoreNone }
        }

        // Media page (right position in Living Centrepiece): steady 2-column Option C split
        // for Spotify (MediaDeck left + delicate 1 px vertical divider + Lora LyricsView right)
        // so switching songs never collapses the sheet; clean single-column 412 px for web players.
        SheetPage {
            id: mediaPage
            width: pages.width
            readonly property bool split: root.isMusicPlayer
            readonly property real splitGap: 14
            implicitHeight: split ? Math.max(264, deckSlot.height) : deckSlot.height
            readonly property var rows: split ? deck.rows.concat([lyricsRow]) : deck.rows

            Item {
                id: deckSlot
                x: 0
                y: 0
                width: mediaPage.split ? Math.min(270, Math.max(210, mediaPage.width * 0.45)) : mediaPage.width
                height: deck.implicitHeight
                property Item home: null
                Component.onCompleted: {
                    home = deck.parent;
                    deck.parent = deckSlot;
                    deck.width = Qt.binding(() => deckSlot.width);
                }
                Component.onDestruction: if (deck.parent === deckSlot) deck.parent = home
            }

            Rectangle {
                id: splitDivider
                visible: mediaPage.split
                x: deckSlot.width + mediaPage.splitGap
                y: 2
                width: 1
                height: Math.max(0, mediaPage.implicitHeight - 4)
                color: Theme.palette.divider
                opacity: mediaPage.split ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
            }

            Item {
                id: lyricsRow
                x: deckSlot.width + mediaPage.splitGap * 2 + 1
                y: 0
                width: mediaPage.split ? Math.max(0, mediaPage.width - x) : 0
                height: mediaPage.split ? mediaPage.implicitHeight : 0
                visible: mediaPage.split
                opacity: mediaPage.split ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                LyricsView {
                    id: lyrics
                    anchors.fill: parent
                    player: deck.player
                }
            }
        }
    }
}
