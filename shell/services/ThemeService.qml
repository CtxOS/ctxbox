pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Watches ~/.config/ctxos/generated/theme.json (written atomically by
// `ctxos theme set` / `ctxos-core theme compile`) and exposes the palette
// to every shell component. FileView + JsonAdapter = reactive reload with
// no shell restart (ARCH.md section 5B).
QtObject {
    id: theme

    function _env(name) {
        return (typeof Quickshell.env === "function")
            ? Quickshell.env(name) : undefined
    }

    readonly property string configDir:
        (_env("CTXOS_CONFIG_DIR") ||
         (_env("HOME") || "") + "/.config/ctxos")

    property var palette: ({
        "bg": "#1e1e2e", "surface": "#313244", "fg": "#cdd6f4",
        "accent": "#89b4fa", "urgent": "#f38ba8",
        "border_active": "#89b4fa", "border_inactive": "#45475a"
    })
    property string variant: "dark"
    property string themeName: "default"
    property bool minimalMode: false
    property var wallpaper: ({ "static": "", "video": "" })

    FileView {
        id: themeFile
        path: theme.configDir + "/generated/theme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                var data = JSON.parse(themeFile.text())
                theme.palette = data.palette || theme.palette
                theme.variant = data.variant || theme.variant
                theme.themeName = data.name || theme.themeName
                theme.minimalMode = !!data.minimal_mode
                theme.wallpaper = data.wallpaper || theme.wallpaper
            } catch (e) {
                console.warn("ThemeService: failed to parse theme.json:", e)
            }
        }
    }

    FileView {
        id: layoutFile
        path: theme.configDir + "/generated/shell-layout.json"
        watchChanges: true
        onFileChanged: reload()
        property var layout: ({})
        onLoaded: {
            try { layout = JSON.parse(layoutFile.text()) }
            catch (e) { console.warn("ThemeService: bad shell-layout.json:", e) }
        }
    }

    // Convenience color accessors used across modules.
    function color(name, fallback) {
        var c = palette[name]
        return c !== undefined ? c : (fallback || "#888888")
    }

    Component.onCompleted: {
        themeFile.reload()
        layoutFile.reload()
    }
}
