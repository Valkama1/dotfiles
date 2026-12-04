import QtQuick 2.15

// Large time over a smaller date, matching Noctalia's lock screen.
// `now` is a plain property rather than a hidden internal, so tests can pin it.
Column {
    id: root

    property var theme
    property date now: new Date()

    readonly property string timeText:
        Qt.formatDateTime(now, theme ? theme.clockFormat : "HH:mm")
    readonly property string dateText:
        Qt.formatDateTime(now, theme ? theme.dateFormat : "dddd, d MMMM")

    spacing: 4

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.timeText
        color: root.theme ? root.theme.textOnSurface : "#f2f2f3"
        font.family: root.theme ? root.theme.fontFamily : "sans-serif"
        font.pixelSize: 96
        font.weight: Font.Light
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.dateText
        color: root.theme ? root.theme.textOnSurfaceVariant : "#afb0b6"
        font.family: root.theme ? root.theme.fontFamily : "sans-serif"
        font.pixelSize: 18
    }
}
