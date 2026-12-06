import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Caelestia.Config
import qs.components

// Small pill at the top when the noise mode changes.
PanelWindow {
    id: win

    property bool shown: false
    property string mode: ""

    visible: shown || pill.opacity > 0
    screen: {
        const m = Hyprland.focusedMonitor;
        return Quickshell.screens.find(s => m && s.name === m.name) ?? Quickshell.screens[0];
    }
    anchors.top: true
    margins.top: 8
    implicitWidth: pill.width + 40
    implicitHeight: pill.height + 40
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    WlrLayershell.namespace: "caelestia-pods"
    WlrLayershell.layer: WlrLayer.Overlay

    Connections {
        target: Pods
        function onModeSwitched(m) {
            win.mode = m;
            win.shown = true;
            hide.restart();
        }
    }
    Timer { id: hide; interval: 1600; onTriggered: win.shown = false }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: 20 + (win.shown ? 0 : -12)
        width: row.implicitWidth + 36
        height: 48
        radius: 24
        color: Theme.surfaceContainerHigh
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.9

        Behavior on y { NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1] } }
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 400; easing.type: Easing.OutBack } }

        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Qt.alpha(Theme.shadow, 0.4); shadowBlur: 0.6; shadowVerticalOffset: 3 }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 10
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                text: win.mode ? Pods.noiseInfo[win.mode].icon : ""
                size: 22; fill: 1
                color: Theme.primary
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                role: "title"; scale: "small"
                text: win.mode ? Pods.noiseInfo[win.mode].label : ""
            }
        }
    }
}
