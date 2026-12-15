import Quickshell
import qs.services
import qs.modules
import qs.ipc

// ctxos shell root — launched by ctxos-shell.service (systemd --user).
// Modules are PanelWindows anchored via wlr-layer-shell; services are
// QML singletons under qs.services (see services/qmldir).
ShellRoot {
    id: root

    // Reactive theme state is exposed for bindings everywhere.
    property var palette: ThemeService.palette
    property string themeName: ThemeService.themeName
    property bool minimalMode: ThemeService.minimalMode || HardwareService.minimal

    ShellIpc { id: ipc }

    Bar { }
    Menu { id: menu }
    AgentPanel { id: agentPanel }
    ControlCenter { id: controlCenter }
    LockScreen { id: lockScreen }
}
