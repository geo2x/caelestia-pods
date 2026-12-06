import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Caelestia.Config
import qs.components

// The iPhone-style card. Slides up from the bottom on its own when:
//  - the case opens nearby and the buds are not connected here (offers Connect)
//  - the buds connect
//  - the buds go into the open case while connected
// Connected, it also carries noise control. Hides itself; hovering keeps it up.
PanelWindow {
    id: win

    property bool shown: false
    property bool connecting: false
    property bool nearbyDismissed: false
    readonly property var n: Pods.nearby
    readonly property var d: Pods.device
    readonly property bool live: Pods.live
    readonly property bool caseIn: !!(d && d.battery && d.battery["case"])

    function pop(ms) {
        shown = true;
        hideTimer.interval = ms ?? 7000;
        if (!hover.hovered)
            hideTimer.restart();
    }

    function close() {
        shown = false;
        hideTimer.stop();
        if (n)
            nearbyDismissed = true;
    }

    visible: shown || card.opacity > 0
    screen: {
        const m = Hyprland.focusedMonitor;
        return Quickshell.screens.find(s => m && s.name === m.name) ?? Quickshell.screens[0];
    }
    anchors.bottom: true
    margins.bottom: 16
    implicitWidth: card.width + 48
    implicitHeight: card.height + 48
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.namespace: "caelestia-pods"
    WlrLayershell.layer: WlrLayer.Overlay

    // Case opened nearby while not connected here.
    onNChanged: {
        if (!n) {
            nearbyDismissed = false;
            if (!live && !connecting)
                shown = false;
            return;
        }
        if (!live && !nearbyDismissed && !shown)
            pop(15000);
    }

    // Buds connected (from the card's Connect button or any other way).
    onLiveChanged: {
        if (live) {
            connecting = false;
            connectTimeout.stop();
            pop(6000);
        } else if (shown && !n) {
            shown = false;
        }
    }

    // Buds dropped into the open case while connected.
    onCaseInChanged: if (caseIn && live) pop(6000)

    Timer {
        id: hideTimer
        onTriggered: win.close()
    }

    Timer {
        id: connectTimeout
        interval: 15000
        onTriggered: {
            win.connecting = false;
            win.pop(4000);
        }
    }

    Rectangle {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        y: 24 + (win.shown ? 0 : 60)
        width: 400
        height: col.implicitHeight + Tokens.padding.extraLarge * 2
        radius: Tokens.rounding.extraLarge * 2
        color: Theme.surfaceContainer
        border.width: 1
        border.color: Qt.alpha(Theme.outlineVariant, 0.5)
        opacity: win.shown ? 1 : 0

        Behavior on y { NumberAnimation { duration: 550; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1] } }
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.alpha(Theme.shadow, 0.5)
            shadowBlur: 1
            shadowVerticalOffset: 6
        }

        HoverHandler {
            id: hover
            onHoveredChanged: hovered ? hideTimer.stop() : hideTimer.restart()
        }

        ColumnLayout {
            id: col
            anchors.fill: parent
            anchors.margins: Tokens.padding.extraLarge
            spacing: Tokens.spacing.large

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    role: "title"; scale: "large"
                    text: win.d ? win.d.name : win.n ? win.n.name : ""
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    role: "body"; scale: "small"
                    color: Theme.fgVariant
                    text: win.live ? "Connected" : win.connecting ? "Connecting" : "Not connected"
                }
            }

            // Batteries: live numbers when connected, the case broadcast otherwise.
            RowLayout {
                id: rings
                Layout.fillWidth: true
                spacing: 0

                readonly property var b: {
                    if (win.live)
                        return win.d.battery;
                    const s = win.n;
                    if (!s)
                        return ({});
                    const mk = (v, c) => v === null || v === undefined ? null : { level: v, charging: c };
                    return {
                        left: mk(s.left, s.left_charging),
                        right: mk(s.right, s.right_charging),
                        "case": mk(s["case"], s.case_charging),
                        headset: null
                    };
                }
                readonly property bool single: !!win.d?.single_battery

                Item { Layout.fillWidth: true }
                Ring {
                    visible: rings.single
                    battery: rings.b.headset ?? rings.b.left ?? rings.b.right ?? null
                    icon: "headphones"; label: "Battery"; diameter: 80; stroke: 6
                }
                Ring {
                    visible: !rings.single
                    battery: rings.b.left ?? null
                    icon: "earbuds"; label: "Left"; diameter: 76; stroke: 6
                }
                Item { Layout.fillWidth: true; visible: !rings.single }
                Ring {
                    visible: !rings.single
                    battery: rings.b.right ?? null
                    icon: "earbuds"; label: "Right"; diameter: 76; stroke: 6; mirror: true
                }
                Item { Layout.fillWidth: true; visible: !rings.single }
                Ring {
                    visible: !rings.single
                    battery: rings.b["case"] ?? null
                    icon: "pill"; label: "Case"; diameter: 76; stroke: 6
                }
                Item { Layout.fillWidth: true }
            }

            Segmented {
                visible: win.live && Pods.modes.length > 0
                Layout.fillWidth: true
                modes: Pods.modes
                current: Pods.shownNoise
                onPicked: id => {
                    Pods.setNoise(id);
                    win.pop(6000);
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spacing.medium

                PillButton {
                    Layout.fillWidth: true
                    filled: false
                    text: win.live ? "Disconnect" : "Not now"
                    icon: win.live ? "link_off" : ""
                    onClicked: {
                        if (win.live)
                            Pods.send("disconnect");
                        win.connecting = false;
                        win.close();
                    }
                }
                PillButton {
                    Layout.fillWidth: true
                    icon: win.live ? "check" : win.connecting ? "progress_activity" : "link"
                    text: win.live ? "Done" : win.connecting ? "Connecting" : "Connect"
                    onClicked: {
                        if (win.live) {
                            win.close();
                            return;
                        }
                        if (win.connecting)
                            return;
                        win.connecting = true;
                        hideTimer.stop();
                        connectTimeout.restart();
                        Pods.send("connect");
                    }
                }
            }
        }
    }
}
