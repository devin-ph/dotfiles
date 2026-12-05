import QtQuick
import Quickshell.Io

// A logind inhibitor, held while `active`: systemd-inhibit runs `cat` on the UI host's pipe, so it
// lets go with the UI host (a crash closes the pipe, cat ends, and the lock goes with it).
Process {
    property string what: ""
    property string why: ""
    property bool active: false
    running: active
    stdinEnabled: true
    command: ["systemd-inhibit", "--what=" + what, "--who=UI host", "--why=" + why, "--mode=block", "cat"]
}
