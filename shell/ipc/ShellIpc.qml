import Quickshell
import qs.modules

// Typed IPC surface. Keybinds call `qs ipc call <target> <method>`.
Item {
    id: ipc

    IpcHandler {
        target: "menu"
        function toggle() { menu.toggle() }
    }

    IpcHandler {
        target: "panel"
        function toggleAi() { agentPanel.toggle() }
        function toggleControl() { controlCenter.toggle() }
    }

    IpcHandler {
        target: "session"
        function lock() { lockScreen.lock() }
    }

    IpcHandler {
        target: "theme"
        function reload() {
            // theme.json is FileView-watched; this is an explicit nudge.
            console.log("theme reload requested")
        }
    }

    IpcHandler {
        target: "osd"
        function showVolume(level) {
            // Phase 1.5: volume OSD widget.
            console.log("osd volume", level)
        }
    }
}
