pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Client for caelestia-podsd over its local socket.
Singleton {
    id: root

    property var device: null
    property var nearby: null
    property string pendingNoise: ""

    readonly property bool live: !!device && device.connected && device.aap
    readonly property var modes: device ? device.noise_modes : []
    readonly property string noise: device?.noise ?? ""
    readonly property string shownNoise: pendingNoise || noise

    readonly property var noiseInfo: ({
        off: { icon: "noise_control_off", label: "Off" },
        transparency: { icon: "hearing", label: "Transparency" },
        adaptive: { icon: "graphic_eq", label: "Adaptive" },
        anc: { icon: "noise_control_on", label: "Noise Cancellation" }
    })

    signal modeSwitched(string mode)

    function send(cmd, mode) {
        sock.write(JSON.stringify({ cmd: cmd, mode: mode ?? null }) + "\n");
        sock.flush();
    }

    function setNoise(mode) {
        pendingNoise = mode;
        pendingClear.restart();
        send("noise", mode);
    }

    Socket {
        id: sock

        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/caelestia-pods/podsd.sock`
        connected: true
        onConnectedChanged: if (!connected) root.device = root.nearby = null

        parser: SplitParser {
            onRead: line => {
                let msg;
                try {
                    msg = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (msg.type !== "state")
                    return;
                const before = root.noise;
                root.device = msg.device;
                root.nearby = msg.nearby;
                if (root.noise === root.pendingNoise)
                    root.pendingNoise = "";
                if (before && root.noise && before !== root.noise)
                    root.modeSwitched(root.noise);
            }
        }
    }

    // Reconnect while the daemon is down (restart, update).
    Timer {
        interval: 2000
        repeat: true
        running: !sock.connected
        onTriggered: {
            sock.connected = false;
            sock.connected = true;
        }
    }

    Timer {
        id: pendingClear
        interval: 2500
        onTriggered: root.pendingNoise = ""
    }
}
