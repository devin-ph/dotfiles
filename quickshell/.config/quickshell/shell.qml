//@ pragma DefaultEnv QSG_RHI_BACKEND = opengl
// GL renderer. To compare with the software renderer, start with QT_QUICK_BACKEND=software.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

ShellRoot {
    SystemClock { id: clock; precision: SystemClock.Seconds }
    // The OSD (its `osd` IPC target lives in Osd) and the mixer's `mixer` target, both up from the start.
    OsdWindow {}
    // The notification server (Notifications owns org.freedesktop.Notifications and the
    // `notifications` target) and its popups.
    NotificationPopups {}
    // The launcher (`launcher` target in Launcher) and the wallpaper picker (`picker` in Picker).
    LauncherWindow {}
    PickerWindow {}
    // The Key guide (`keyguide` target in KeyGuide).
    KeyGuideWindow {}
    // The power overlay (`power` target in Power), opened from a bar's power button or Super+Escape.
    PowerWindow {}
    // Captures (`capture` target in Capture): the capture overlay, the annotator and the pins.
    CaptureWindow {}
    AnnotatorWindow {}
    // Settings (`settings` target in Settings), a window of its own.
    SettingsWindow {}
    Variants {
        model: Pins.items
        delegate: PinWindow {}
    }
    // Singletons are made on first use. These must be up at login, before anything shows them:
    // night light's saved state and schedule, the charge limit and the low battery notifications,
    // the profile for the power source, and what the power button and the lid do.
    Component.onCompleted: { void Mixer.ready; void Launcher.visible; void Picker.visible; void KeyGuide.visible; void Power.visible; void Capture.phase; void Annotator.visible; void Settings.visible; void NightLight.on; void Battery.available; void Performance.available; void PowerButtons.button; }
    Variants {
        model: Quickshell.screens
        delegate: Bar {
            required property var modelData
            screen: modelData
            now: clock.date
        }
    }
}
