import QtQuick
import Caelestia.Config
import qs

Text {
    property string role: "body"
    property string scale: "medium"

    font: Tokens.font[role][scale]
    color: Theme.fg
    renderType: Text.NativeRendering
    elide: Text.ElideRight
}
