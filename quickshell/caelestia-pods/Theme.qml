pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Live colours from the active Caelestia scheme.
Singleton {
    id: root

    property var c: ({})

    function col(name, fallback) {
        return c[name] ? "#" + c[name] : fallback;
    }

    readonly property color surface: col("surface", "#141414")
    readonly property color surfaceContainer: col("surfaceContainer", "#202020")
    readonly property color surfaceContainerHigh: col("surfaceContainerHigh", "#2a2a2a")
    readonly property color surfaceContainerHighest: col("surfaceContainerHighest", "#353535")
    readonly property color fg: col("onSurface", "#e3e3e3")
    readonly property color fgVariant: col("onSurfaceVariant", "#c4c7c5")
    readonly property color outlineVariant: col("outlineVariant", "#444746")
    readonly property color primary: col("primary", "#c6c6c6")
    readonly property color fgPrimary: col("onPrimary", "#303030")
    readonly property color secondaryContainer: col("secondaryContainer", "#474747")
    readonly property color fgSecondaryContainer: col("onSecondaryContainer", "#e3e3e3")
    readonly property color error: col("error", "#ffb4ab")
    readonly property color success: col("success", "#b5ccba")
    readonly property color shadow: col("shadow", "#000000")

    FileView {
        path: `${Quickshell.env("HOME")}/.local/state/caelestia/scheme.json`
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.c = JSON.parse(text()).colours ?? {};
            } catch (e) {
                root.c = {};
            }
        }
    }
}
