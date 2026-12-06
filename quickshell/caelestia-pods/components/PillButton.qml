import QtQuick
import Caelestia.Config
import qs

Rectangle {
    id: root
    property string text: ""
    property string icon: ""
    property bool filled: true
    signal clicked

    implicitHeight: 44
    implicitWidth: row.implicitWidth + 40
    radius: height / 2
    color: filled ? Theme.primary : Theme.secondaryContainer
    scale: area.pressed ? 0.96 : 1

    Behavior on scale { NumberAnimation { duration: 120 } }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: root.filled ? Theme.fgPrimary : Theme.fgSecondaryContainer
        opacity: area.containsMouse ? 0.08 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon {
            visible: root.icon !== ""
            text: root.icon
            size: 20
            color: root.filled ? Theme.fgPrimary : Theme.fgSecondaryContainer
            anchors.verticalCenter: parent.verticalCenter
        }
        Label {
            role: "label"; scale: "large"
            text: root.text
            color: root.filled ? Theme.fgPrimary : Theme.fgSecondaryContainer
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
