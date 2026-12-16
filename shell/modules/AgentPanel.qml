import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.services

// AI agents panel (Super+Ctrl+X). Lists adapters from generated/agents.json
// via AgentService; click launches, "diag" collects a crash bundle.
PanelWindow {
    id: agentPanel

    property bool open: false
    onOpenChanged: visible = open

    anchors.right: true
    anchors.top: true
    anchors.bottom: true
    width: HardwareService.isCompact ? 280 : 340
    visible: false
    color: Qt.rgba(ThemeService.color("bg", "#1e1e2e"), 0.92)

    WlrLayershell.namespace: "ctxos-agents"
    WlrLayershell.layer: WlrLayer.Top

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        Text {
            text: "AI Agents"
            color: ThemeService.color("accent", "#89b4fa")
            font.bold: true
            font.pixelSize: 15
        }

        Text {
            visible: AgentService.agents.length === 0
            text: "No agents installed.\nctxos install ai cli"
            color: ThemeService.color("fg", "#cdd6f4")
            opacity: 0.7
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Repeater {
            model: AgentService.agents
            delegate: Rectangle {
                id: card
                required property var modelData
                Layout.fillWidth: true
                height: 44
                color: Qt.rgba(ThemeService.color("surface", "#313244"), 0.6)
                radius: 6
                opacity: modelData.installed ? 1.0 : 0.45

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 6
                    spacing: 6

                    Column {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: (card.modelData.default ? "★ " : "") +
                                  (card.modelData.display_name ||
                                   card.modelData.id)
                            color: ThemeService.color("fg", "#cdd6f4")
                            font.pixelSize: 12
                        }
                        Text {
                            text: card.modelData.installed
                                ? (card.modelData.version || "installed")
                                : "not installed — ctxos install ai cli " +
                                  card.modelData.id
                            color: ThemeService.color("fg", "#cdd6f4")
                            opacity: 0.6
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Text {
                        visible: card.modelData.env_key !== "" &&
                                 !card.modelData.key_set
                        text: "no key"
                        color: ThemeService.color("urgent", "#f38ba8")
                        font.pixelSize: 9
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: modelData.installed
                    onClicked: AgentService.launch(modelData.id)
                }
            }
        }

        Item { Layout.fillHeight: true }

        Text {
            text: "ctxos agent doctor · ctxos agent use <id>"
            color: ThemeService.color("fg", "#cdd6f4")
            opacity: 0.4
            font.pixelSize: 10
        }
    }

    function toggle() { open = !open }
}
