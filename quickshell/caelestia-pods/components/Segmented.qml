import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs

// Noise control picker over a list of mode names.
Item {
    id: root

    property var modes: []
    property string current: ""
    signal picked(string id)

    readonly property int idx: {
        return modes.indexOf(current);
    }

    implicitHeight: 76

    Rectangle {
        anchors.fill: parent
        radius: Tokens.rounding.extraLarge
        color: Theme.surfaceContainerHighest
    }

    Rectangle {
        id: pill
        visible: root.idx >= 0 && root.modes.length > 0
        y: 4
        height: parent.height - 8
        width: (root.width - 8) / Math.max(1, root.modes.length)
        x: 4 + width * Math.max(0, root.idx)
        radius: Tokens.rounding.extraLarge - 2
        color: Theme.primary

        Behavior on x {
            NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1] }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 0

        Repeater {
            model: root.modes

            Item {
                required property string modelData
                required property int index
                readonly property bool active: index === root.idx

                Layout.fillWidth: true
                Layout.fillHeight: true

                Column {
                    anchors.centerIn: parent
                    spacing: 2
                    Icon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Pods.noiseInfo[modelData].icon
                        size: 22
                        fill: active ? 1 : 0
                        color: active ? Theme.fgPrimary : Theme.fgVariant
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }
                    Label {
                        width: parent.parent.width - 8
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        lineHeight: 0.9
                        role: "label"; scale: "medium"
                        text: root.modes.length > 3 && modelData === "anc" ? "ANC" : Pods.noiseInfo[modelData].label
                        color: active ? Theme.fgPrimary : Theme.fgVariant
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(modelData)
                }
            }
        }
    }
}
