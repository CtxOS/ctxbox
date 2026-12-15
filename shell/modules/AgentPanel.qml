import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.services

// AI agents panel (Super+Ctrl+X). Lists adapters from AgentService and
// launches sessions; Phase 3 fills in status/quota providers.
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
                required property var modelData
                Layout.fillWidth: true
                height: 40
                color: Qt.rgba(ThemeService.color("surface", "#313244"), 0.6)
                radius: 6
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    text: parent.modelData.display_name || parent.modelData.id
                    color: ThemeService.color("fg", "#cdd6f4")
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: AgentService.launch(parent.modelData.id)
                }
            }
        }

        Item { Layout.fillHeight: true }
    }

    function toggle() { open = !open }
}
