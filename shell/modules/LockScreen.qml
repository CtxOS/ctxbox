import Quickshell
import QtQuick

// Lock screen surface. Phase 1 delegates to hyprlock (session lock is a
// keybind away via `qs ipc call session lock`); this component exists so
// the IPC target and WlSessionLock integration have a home in Phase 1.5.
Item {
    id: lockScreen

    function lock() {
        Quickshell.execDetached(["hyprlock"])
    }

    function unlock() {
        Quickshell.execDetached(["hyprctl", "dispatch", "dpms", "on"])
    }
}
