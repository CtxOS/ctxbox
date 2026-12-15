pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Exposes per-device facts from local/hardware.toml and generated
// shell-layout.json so modules can adapt (compact bar, minimal mode,
// GPU-specific widgets) without parsing TOML themselves.
QtObject {
    id: hardware

    readonly property string configDir:
        (typeof Quickshell.env === "function" && Quickshell.env("CTXOS_CONFIG_DIR"))
            ? Quickshell.env("CTXOS_CONFIG_DIR")
            : ((typeof Quickshell.env === "function" && Quickshell.env("HOME")) || "") + "/.config/ctxos"

    // Parsed lazily from the flat key = value hardware.toml.
    property var facts: ({})

    // Layout flags compiled by ctxos-core (screen_class, compact, etc.).
    property var layout: ({})

    readonly property string ramTier: facts["ram_tier"] || "standard"
    readonly property string gpuVendor: facts["gpu_vendor"] || "unknown"
    readonly property string powerMode: facts["power_mode"] || "auto"
    readonly property bool isCompact: layout["compact"] === true ||
        (facts["screen_class"] || "") === "compact"
    readonly property bool minimal: powerMode === "minimal" ||
        gpuAccelSoftware

    readonly property string gpuAccel: facts["gpu_accel"] || ""
    readonly property bool gpuAccelSoftware: gpuAccel === "software"

    FileView {
        id: hwFile
        path: hardware.configDir + "/local/hardware.toml"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: hardware._parseToml(hwFile.text())
    }

    FileView {
        id: layoutFile
        path: hardware.configDir + "/generated/shell-layout.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { hardware.layout = JSON.parse(layoutFile.text()) }
            catch (e) { console.warn("HardwareService: bad shell-layout.json:", e) }
        }
    }

    function _parseToml(text) {
        var out = {}
        var lines = String(text).split("\n")
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].replace(/#.*/, "").trim()
            var eq = line.indexOf("=")
            if (eq < 0) continue
            var key = line.substring(0, eq).trim()
            var value = line.substring(eq + 1).trim().replace(/^"|"$/g, "")
            if (value === "true") value = true
            else if (value === "false") value = false
            else if (/^-?\d+$/.test(value)) value = parseInt(value, 10)
            out[key] = value
        }
        hardware.facts = out
    }

    Component.onCompleted: {
        hwFile.reload()
        layoutFile.reload()
    }
}
