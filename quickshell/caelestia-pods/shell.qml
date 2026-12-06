//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    CaseCard { id: card }
    ModeOsd {}

    // Stop Hyprland fading the card on top of its own animation. Applied live,
    // so your Hyprland config is never edited. Lua config first, then hyprlang.
    Process {
        running: true
        command: ["hyprctl", "eval", 'hl.layer_rule({ match = { namespace = "caelestia-pods" }, no_anim = true })']
        onExited: code => { if (code !== 0) legacyRule.running = true; }
    }
    Process {
        id: legacyRule
        command: ["hyprctl", "keyword", "layerrule", "noanim, caelestia-pods"]
    }

    // Optional: bind these yourself if you want a key for it.
    //   qs -c caelestia-pods ipc call pods popup
    IpcHandler {
        target: "pods"

        function popup(): void { card.pop(8000); }
        function dismiss(): void { card.close(); }
        function cycle(): void { Pods.send("cycle"); }
        function noise(mode: string): void { Pods.setNoise(mode); }
    }
}
