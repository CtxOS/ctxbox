pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Quickshell plugin host. Loads only plugins pinned in
// portable/plugins.lock (repo URL + commit SHA). Honors Safe Mode:
// when CTXOS_SAFE_MODE=1 (set by the crash supervisor after repeated
// failures) no third-party plugin code is loaded (ARCH.md 5C, Phase 2).
QtObject {
    id: plugins

    readonly property bool safeMode:
        (typeof Quickshell.env === "function" &&
         Quickshell.env("CTXOS_SAFE_MODE") === "1")

    property var lockEntries: []

    readonly property string lockPath:
        ((typeof Quickshell.env === "function" && Quickshell.env("CTXOS_CONFIG_DIR")) ||
         ((typeof Quickshell.env === "function" && Quickshell.env("HOME")) || "") + "/.config/ctxos") +
        "/portable/plugins.lock"

    FileView {
        id: lockFile
        path: plugins.lockPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: plugins._parse(lockFile.text())
    }

    function _parse(text) {
        var entries = []
        var lines = String(text).split("\n")
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i].trim()
            if (line === "" || line.charAt(0) === "#") continue
            var parts = line.split(/\s+/)
            if (parts.length >= 3) {
                entries.push({ id: parts[0], url: parts[1], sha: parts[2] })
            }
        }
        plugins.lockEntries = entries
    }

    // Phase 2: actually load plugin QML only after capability prompts and
    // commit-SHA verification. For now we expose the pinned list.
    readonly property var activePlugins: safeMode ? [] : lockEntries

    Component.onCompleted: lockFile.reload()
}
