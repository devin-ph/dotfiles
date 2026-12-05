pragma ComponentBehavior: Bound
import QtQuick

// Settings' Input page, in cards (InputDevices reads and writes them, Hyprland applies them):
// - Keyboard: how long a held key waits before it repeats, and how fast it repeats; the input
//   methods fcitx5 types with, its own settings opened from their row.
// - Touchpad, where the machine has one: on or off (the rest fades while off), its speed, tap to
//   click, scroll speed, natural scrolling, off while typing.
// - Mouse, while one is plugged in: its speed and acceleration, scroll speed, natural scrolling.
// Speeds are libinput's -1…1 shown as 0–100%; scroll speed is Hyprland's factor as a percentage.
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneInput
    spacing: 22
    visible: InputDevices.loaded
    // Read again while on screen: a mouse plugged in, the input methods changed in fcitx5's window.
    Timer {
        interval: 3000; repeat: true; triggeredOnStart: true
        running: Settings.onScreen
        onTriggered: { InputDevices.read(); Fcitx.readMethods(); }
    }
    function number(key: string, fallback: real): real {
        const value = Number(InputDevices.value(key));
        return isFinite(value) ? value : fallback;
    }
    function on(key: string): bool { return InputDevices.value(key) === true; }
    readonly property var percent: value => Math.round(value) + "%"
    function speed(key: string): real { return (number(key, 0) + 1) * 50; }
    function fromPercent(value: real): real { return (Math.round(value) - 50) / 50; }
    readonly property bool touchpadOn: InputDevices.value("touchpad:enabled") !== false

    SettingsCard {
        title: "Keyboard"
        error: InputDevices.errorAt === "keyboard" ? InputDevices.error : ""
        SettingsSlider {
            divider: false
            keyScope: root.keyScope
            symbol: "local/timer"
            title: "Repeat delay"
            from: 200; to: 1000; stepSize: 50
            value: root.number("repeat_delay", 600)
            figureFor: value => Math.round(value) + " ms"
            onMoved: value => InputDevices.set("repeat_delay", Math.round(value))
        }
        SettingsSlider {
            keyScope: root.keyScope
            symbol: "local/repeat"
            title: "Repeat rate"
            from: 5; to: 60; stepSize: 5
            value: root.number("repeat_rate", 25)
            figureFor: value => Math.round(value) + "/s"
            onMoved: value => InputDevices.set("repeat_rate", Math.round(value))
        }
        SettingsRow {
            visible: Fcitx.methods.length > 0
            symbol: "local/translate"
            title: "Input method"
            clickable: true
            onClicked: Fcitx.configure()
            UiText { anchors.verticalCenter: parent.verticalCenter; text: Fcitx.methods.join(" · "); color: Theme.palette.muted }
            SymbolIcon { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; name: "local/arrow-up-right"; ink: Theme.palette.muted }
        }
    }

    SettingsCard {
        title: "Touchpad"
        visible: InputDevices.touchpads.length > 0
        error: InputDevices.errorAt === "touchpad" ? InputDevices.error : ""
        SettingsRow {
            divider: false
            symbol: "local/hand-pointing"
            title: "Touchpad"
            ToggleSwitch {
                checkable: false
                checked: root.touchpadOn
                Accessible.name: "Touchpad · " + (checked ? "on" : "off")
                onClicked: InputDevices.set("touchpad:enabled", !root.touchpadOn)
            }
        }
        // Off, the rest fades as one; its switches' own fading is turned off so they do not fade twice.
        Column {
            width: parent.width
            enabled: root.touchpadOn
            opacity: root.touchpadOn ? 1 : Theme.disabledOpacity
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            SettingsSlider {
                keyScope: root.keyScope
                symbol: "local/gauge"
                title: "Speed"
                from: 0; to: 100; stepSize: 5
                value: root.speed("touchpad:sensitivity")
                figureFor: root.percent
                onMoved: value => InputDevices.set("touchpad:sensitivity", root.fromPercent(value))
            }
            SettingsRow {
                symbol: "local/hand-tap"
                title: "Tap to click"
                ToggleSwitch {
                    opacity: 1
                    checkable: false
                    checked: root.on("touchpad.tap_to_click")
                    Accessible.name: "Tap to click · " + (checked ? "on" : "off")
                    onClicked: InputDevices.set("touchpad.tap_to_click", !checked)
                }
            }
            SettingsSlider {
                keyScope: root.keyScope
                symbol: "local/arrows-vertical"
                title: "Scroll speed"
                from: 20; to: 200; stepSize: 10
                value: root.number("touchpad.scroll_factor", 1) * 100
                figureFor: root.percent
                onMoved: value => InputDevices.set("touchpad.scroll_factor", Math.round(value) / 100)
            }
            SettingsRow {
                symbol: "local/arrows-down-up"
                title: "Natural scrolling"
                ToggleSwitch {
                    opacity: 1
                    checkable: false
                    checked: root.on("touchpad.natural_scroll")
                    Accessible.name: "Natural scrolling · " + (checked ? "on" : "off")
                    onClicked: InputDevices.set("touchpad.natural_scroll", !checked)
                }
            }
            SettingsRow {
                symbol: "local/keyboard"
                title: "Off while typing"
                ToggleSwitch {
                    opacity: 1
                    checkable: false
                    checked: root.on("touchpad.disable_while_typing")
                    Accessible.name: "Off while typing · " + (checked ? "on" : "off")
                    onClicked: InputDevices.set("touchpad.disable_while_typing", !checked)
                }
            }
        }
    }

    SettingsCard {
        title: "Mouse"
        visible: InputDevices.mice.length > 0
        error: InputDevices.errorAt === "mouse" ? InputDevices.error : ""
        SettingsSlider {
            divider: false
            keyScope: root.keyScope
            symbol: "local/gauge"
            title: "Speed"
            from: 0; to: 100; stepSize: 5
            value: root.speed("sensitivity")
            figureFor: root.percent
            onMoved: value => InputDevices.set("sensitivity", root.fromPercent(value))
        }
        SettingsRow {
            symbol: "local/trend-up"
            title: "Acceleration"
            ToggleSwitch {
                checkable: false
                checked: InputDevices.value("accel_profile") !== "flat"
                Accessible.name: "Acceleration · " + (checked ? "on" : "off")
                onClicked: InputDevices.set("accel_profile", checked ? "flat" : "adaptive")
            }
        }
        SettingsSlider {
            keyScope: root.keyScope
            symbol: "local/arrows-vertical"
            title: "Scroll speed"
            from: 20; to: 200; stepSize: 10
            value: root.number("scroll_factor", 1) * 100
            figureFor: root.percent
            onMoved: value => InputDevices.set("scroll_factor", Math.round(value) / 100)
        }
        SettingsRow {
            symbol: "local/arrows-down-up"
            title: "Natural scrolling"
            ToggleSwitch {
                checkable: false
                checked: root.on("natural_scroll")
                Accessible.name: "Natural scrolling · " + (checked ? "on" : "off")
                onClicked: InputDevices.set("natural_scroll", !checked)
            }
        }
    }
}
