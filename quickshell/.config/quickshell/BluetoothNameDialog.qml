import QtQuick

// Edit name, for a paired Bluetooth device: one field holding its name, selected to type over.
// Save while it holds a name other than the one the device has. The name is BlueZ's for it on
// this computer (its alias); the device itself keeps its own.
SettingsDialog {
    id: root
    property var device: null
    // The name asked for, until BlueZ reports it.
    property string asked: ""
    title: "Edit name"
    canSave: !!device && field.text.trim().length > 0 && field.text.trim() !== device.name
    function begin(): void {
        if (!device) return;
        field.text = device.name;
        open();
        field.forceActiveFocus();
        field.selectAll();
    }
    onSave: {
        asked = field.text.trim();
        device.name = asked;
        check.restart();
    }
    InputField {
        id: field
        width: parent.width
        maximumLength: 248
        Accessible.name: "Name"
    }
    Connections {
        target: root.device
        function onNameChanged(): void { if (root.busy && root.device.name === root.asked) { check.stop(); root.done(true, ""); } }
    }
    Timer { id: check; interval: 3000; onTriggered: if (root.busy) root.done(false, "The name could not be saved. Try again.") }
}
