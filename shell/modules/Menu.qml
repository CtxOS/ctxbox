import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.services

// Unified application/command menu on SUPER+SPACE.
// Phase 1 scaffold: static action list; Phase 1.5 adds walker-style
// fuzzy search over .desktop entries and `ctxos` subcommands.
PanelWindow {
    id: menu

    property bool open: false
    onOpenChanged: visible = open

    anchors.centerIn: parent
    width: 520
    height: 360
    visible: false
    color: Qt.rgba(ThemeService.color("surface", "#313244"), 0.95)
    flags: Qt.Popup | Qt.FramelessWindowHint

    WlrLayershell.namespace: "ctxos-menu"
    WlrLayershell.layer: WlrLayer.Overlay

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        Text {
            text: "ctxos"
            color: ThemeService.color("accent", "#89b4fa")
            font.bold: true
            font.pixelSize: 16
        }

        TextField {
            id: query
            Layout.fillWidth: true
            placeholderText: "Type a command or search apps…"
            color: ThemeService.color("fg", "#cdd6f4")
            placeholderTextColor: ThemeService.color("border_inactive", "#45475a")
            background: Rectangle {
                color: Qt.rgba(ThemeService.color("bg", "#1e1e2e"), 0.9)
                radius: 6
            }
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) menu.open = false
            }
        }

        ListView {
            id: actions
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: [
                { label: "Terminal",        run: ["foot"] },
                { label: "Browser",         run: ["chromium"] },
                { label: "Files",           run: ["nautilus"] },
                { label: "Settings",        run: ["ctxos", "settings"] },
                { label: "Theme selector",  run: ["ctxos", "theme", "list"] },
                { label: "Lock screen",     run: ["qs", "ipc", "call", "session", "lock"] },
                { label: "Power off…",      run: ["systemctl", "poweroff"] }
            ]
            delegate: Rectangle {
                required property var modelData
                required property int index
                width: actions.width
                height: 34
                color: actions.currentIndex === index
                    ? Qt.rgba(ThemeService.color("accent", "#89b4fa"), 0.25)
                    : "transparent"
                radius: 6
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    text: parent.modelData.label
                    color: ThemeService.color("fg", "#cdd6f4")
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        Quickshell.execDetached(parent.modelData.run)
                        menu.open = false
                    }
                }
            }
        }
    }

    function toggle() { open = !open }
}
