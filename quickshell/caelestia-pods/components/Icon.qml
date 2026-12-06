import QtQuick
import Caelestia.Config

Text {
    property real size: 20
    property real fill: 0

    font.family: "Material Symbols Rounded"
    font.pixelSize: size
    font.variableAxes: ({ FILL: fill, opsz: Math.min(48, Math.max(20, size)), wght: 400 })
    renderType: Text.NativeRendering
    color: "white"
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter

    Behavior on fill {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
}
