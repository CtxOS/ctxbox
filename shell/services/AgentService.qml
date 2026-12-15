pragma Singleton
import Quickshell
import QtQuick

// AI coding agent status surface (Super+Ctrl+X panel). Phase 3 will add
// adapter manifests under /usr/share/ctxos/agents/*.toml and per-agent
// status providers; this scaffold exposes the state modules bind to.
QtObject {
    id: agents

    property string defaultAgent: ""
    property var agents: []
    property bool panelVisible: false

    function togglePanel() { panelVisible = !panelVisible }
    function launch(agentId) {
        // Phase 3: resolve adapter TOML -> launch_cmd, secrets via keyring.
        console.log("AgentService: launch", agentId)
    }
}
