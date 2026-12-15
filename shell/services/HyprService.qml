pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Hyprland IPC bridge. Phase 1 scaffold: exposes window/workspace state
// once `hyprctl` subscriptions are wired; until then it provides the
// interface modules bind against.
QtObject {
    id: hypr

    property int focusedWorkspace: 1
    property int workspaceCount: 10
    property string focusedWindowTitle: ""
    property string focusedWindowClass: ""

    // Stub: real implementation subscribes to the Hyprland socket2 event
    // stream via a long-running `socat`/`hyprctl` Process in Phase 1.5.
    function focusWorkspace(index) {
        Quickshell.execDetached(["hyprctl", "dispatch", "workspace", String(index)])
    }

    function killActive() {
        Quickshell.execDetached(["hyprctl", "dispatch", "killactive"])
    }
}
