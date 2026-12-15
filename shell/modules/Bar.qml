import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.services

// Top bar. Compact mode (HardwareService.isCompact) hides text labels and
// shrinks the tray area per the cross-device adaptation matrix.
PanelWindow {
    id: bar

    anchors.top: true
    anchors.left: true
    anchors.right: true
    implicitHeight: HardwareService.isCompact ? 24 : 30

    color: Qt.rgba(ThemeService.color("bg", "#1e1e2e"), 0.85)

    WlrLayershell.namespace: "ctxos-bar"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Normal

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: HardwareService.isCompact ? 6 : 12

        Text {
            text: "ctxos"
            color: ThemeService.color("accent", "#89b4fa")
            font.bold: true
            font.pixelSize: HardwareService.isCompact ? 11 : 13
            visible: !HardwareService.isCompact
        }

        // Workspace indicators 1-4 (Phase 1.5: bind to HyprService events).
        Repeater {
            model: 4
            Text {
                required property int index
                text: String(index + 1)
                color: HyprService.focusedWorkspace === index + 1
                    ? ThemeService.color("accent", "#89b4fa")
                    : ThemeService.color("fg", "#cdd6f4")
                font.pixelSize: HardwareService.isCompact ? 10 : 12
                opacity: 0.8
            }
        }

        Item { Layout.fillWidth: true }

        Text {
            // Clock; updates every second.
            property date current: new Date()
            text: Qt.formatDateTime(current, HardwareService.isCompact
                ? "HH:mm" : "ddd HH:mm")
            color: ThemeService.color("fg", "#cdd6f4")
            font.pixelSize: HardwareService.isCompact ? 10 : 12
            Timer {
                interval: 1000
                running: true
                repeat: true
                onTriggered: parent.current = new Date()
            }
        }
    }
}
