pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// AI coding agent status surface (Super+Ctrl+X panel). Reads
// generated/agents.json, written by `ctxos-core agent refresh` /
// provision / recompile, so the panel never parses TOML or shells out.
QtObject {
    id: agents

    property string defaultAgent: ""
    property var agents: []
    property bool panelVisible: false

    readonly property string agentsJsonPath:
        ((typeof Quickshell.env === "function" && Quickshell.env("CTXOS_CONFIG_DIR")) ||
         ((typeof Quickshell.env === "function" && Quickshell.env("HOME")) || "") + "/.config/ctxos") +
        "/generated/agents.json"

    FileView {
        id: agentsFile
        path: agents.agentsJsonPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var data = JSON.parse(agentsFile.text())
                agents.defaultAgent = data.default_agent || ""
                agents.agents = data.agents || []
            } catch (e) {
                console.warn("AgentService: bad agents.json:", e)
            }
        }
    }

    function togglePanel() { panelVisible = !panelVisible }

    // Launch via `ctxos agent launch` which resolves the adapter, injects
    // keyring secrets, and opens a terminal. Requires ctxos on PATH.
    function launch(agentId) {
        var proc = launchProcess
        proc.command = ["ctxos", "agent", "launch", agentId]
        proc.running = true
    }

    Process {
        id: launchProcess
        onExited: function(exitCode) {
            if (exitCode !== 0)
                console.warn("AgentService: launch failed for", command)
        }
    }

    Component.onCompleted: agentsFile.reload()
}
