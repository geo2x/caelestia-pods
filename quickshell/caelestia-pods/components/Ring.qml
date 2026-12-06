import QtQuick
import QtQuick.Shapes
import Caelestia.Config
import qs

// One battery ring: arc for the level, an icon in the middle, label underneath.
Item {
    id: root

    property var battery: null      // { level, charging } or null
    property string icon: "earbuds"
    property string label: ""
    property real diameter: 64
    property real stroke: 5
    property bool mirror: false

    readonly property bool known: !!battery
    readonly property real level: known ? battery.level : 0
    readonly property bool charging: known && battery.charging
    readonly property bool low: known && level <= 20 && !charging
    readonly property color arcColour: low ? Theme.error : charging ? Theme.success : Theme.primary

    implicitWidth: Math.max(diameter, caption.implicitWidth)
    implicitHeight: diameter + Tokens.spacing.small + caption.implicitHeight + pct.implicitHeight

    property real shown: known ? level : 0
    Behavior on shown {
        NumberAnimation { duration: 700; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
    }

    Item {
        id: dial

        width: root.diameter
        height: root.diameter
        anchors.horizontalCenter: parent.horizontalCenter
        opacity: root.known ? 1 : 0.45

        Behavior on opacity { NumberAnimation { duration: 250 } }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: Qt.alpha(Theme.fg, 0.12)
                strokeWidth: root.stroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: root.diameter / 2; centerY: root.diameter / 2
                    radiusX: (root.diameter - root.stroke) / 2; radiusY: radiusX
                    startAngle: -90; sweepAngle: 360
                }
            }
            ShapePath {
                strokeColor: root.arcColour
                strokeWidth: root.stroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: root.diameter / 2; centerY: root.diameter / 2
                    radiusX: (root.diameter - root.stroke) / 2; radiusY: radiusX
                    startAngle: -90; sweepAngle: 3.6 * root.shown
                }
            }
        }

        Icon {
            id: glyph
            anchors.centerIn: parent
            text: root.icon
            size: root.diameter * 0.42
            fill: 1
            color: Theme.fg
            transform: Scale { origin.x: glyph.width / 2; xScale: root.mirror ? -1 : 1 }
        }

        Rectangle {
            visible: root.charging
            width: root.diameter * 0.34
            height: width
            radius: width / 2
            color: Theme.success
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            Icon {
                anchors.centerIn: parent
                text: "bolt"
                fill: 1
                size: parent.width * 0.8
                color: Theme.surface
            }
        }
    }

    Label {
        id: pct
        anchors.top: dial.bottom
        anchors.topMargin: Tokens.spacing.small
        anchors.horizontalCenter: parent.horizontalCenter
        role: "title"; scale: "small"
        text: root.known ? `${root.level}%` : "--"
        color: root.low ? Theme.error : Theme.fg
    }

    Label {
        id: caption
        anchors.top: pct.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        role: "label"; scale: "medium"
        text: root.label
        color: Theme.fgVariant
    }
}
