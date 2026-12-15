import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.services

// Control center: network, audio, power overlays (Super+Space menu entries
// deep-link here via IPC in later phases).
PanelWindow {
    id: controlCenter

    property bool open: false
    onOpenChanged: visible = open

    anchors.right: true
    anchors.top: true
    width: HardwareService.isCompact ? 300 : 380
    height: 420
    visible: false
    color: Qt.rgba(ThemeService.color("bg", "#1e1e2e"), 0.95)

    WlrLayershell.namespace: "ctxos-control-center"
    WlrLayershell.layer: WlrLayer.Overlay

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        Text {
            text: "Control Center"
            color: ThemeService.color("accent", "#89b4fa")
            font.bold: true
            font.pixelSize: 15
        }

        // Placeholder tiles — Phase 1.5 wires NetworkManager, Pipewire,
        // and power-profiles-daemon services into these.
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            spacing: 8
            Repeater {
                model: ["Wi-Fi", "Bluetooth", "Audio", "Power", "Night light", "Settings"]
                delegate: Rectangle {
                    required property string modelData
                    Layout.fillWidth: true
                    height: 64
                    color: Qt.rgba(ThemeService.color("surface", "#313244"), 0.7)
                    radius: 8
                    Text {
                        anchors.centerIn: parent
                        text: parent.modelData
                        color: ThemeService.color("fg", "#cdd6f4")
                        font.pixelSize: 12
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        Text {
            text: "Power: " + HardwareService.powerMode +
                  "  •  GPU: " + HardwareService.gpuVendor
            color: ThemeService.color("fg", "#cdd6f4")
            opacity: 0.6
            font.pixelSize: 11
        }
    }

    function toggle() { open = !open }
}
