import QtQuick 2.15

// A capsule text field, per Noctalia's `capsule = true` bar styling. Serves both
// the username and the password row: set `password: true` to mask input.
//
// Submission goes out as a signal rather than calling sddm.login() directly, so
// this stays testable outside the greeter.
Rectangle {
    id: root

    property var theme
    property string iconFamily: ""
    property bool password: false
    property string placeholder: ""
    property string icon: "user"
    property bool showSubmit: false
    property bool capsLock: false
    property bool busy: false
    property bool failed: false
    property alias text: field.text

    signal accepted(string value)
    signal nextRequested()

    // Caps lock only matters where the text is masked; on the username row the
    // user can see what they typed.
    readonly property bool capsLockVisible: capsLock && password
    readonly property color outlineColor: {
        if (!theme)
            return "#5f6273"
        if (failed)
            return theme.error
        return field.activeFocus ? theme.primary : theme.outline
    }

    function submit() {
        if (field.text.length === 0 || busy)
            return
        root.accepted(field.text)
    }

    function clear() {
        field.text = ""
    }

    function forceFocus() {
        field.forceActiveFocus()
    }

    implicitWidth: 340
    implicitHeight: 46
    radius: height / 2
    color: theme ? theme.fill(theme.surfaceVariant) : Qt.rgba(0.106, 0.133, 0.294, 0.93)
    border.width: 1
    border.color: outlineColor

    Behavior on border.color { ColorAnimation { duration: 150 } }

    Icon {
        id: leadingIcon
        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        name: root.capsLockVisible ? "alert-triangle" : root.icon
        iconFamily: root.iconFamily
        color: root.capsLockVisible
               ? (root.theme ? root.theme.error : "#fd4663")
               : (root.theme ? root.theme.textOnSurfaceVariant : "#afb0b6")
        size: 18
    }

    TextInput {
        id: field
        anchors.left: leadingIcon.right
        anchors.leftMargin: 12
        anchors.right: submitIcon.visible ? submitIcon.left : parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        echoMode: root.password ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        enabled: !root.busy
        color: root.theme ? root.theme.textOnSurface : "#f2f2f3"
        font.family: root.theme ? root.theme.fontFamily : "sans-serif"
        font.pixelSize: 15
        selectionColor: root.theme ? root.theme.primary : "#677ae4"
        selectedTextColor: root.theme ? root.theme.textOnPrimary : "#181a25"
        selectByMouse: true

        onAccepted: root.password ? root.submit() : root.nextRequested()

        // Tab and Down move to the password row, matching the muscle memory of
        // every other login screen.
        Keys.onPressed: function (event) {
            if (!root.password
                    && (event.key === Qt.Key_Tab || event.key === Qt.Key_Down)) {
                root.nextRequested()
                event.accepted = true
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: field.text.length === 0
            text: root.placeholder
            color: root.theme ? root.theme.textOnSurfaceVariant : "#afb0b6"
            font: field.font
        }
    }

    Icon {
        id: submitIcon
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        visible: root.showSubmit
        name: "arrow-right"
        iconFamily: root.iconFamily
        color: root.theme ? root.theme.primary : "#677ae4"
        size: 18
        opacity: field.text.length > 0 ? 1.0 : 0.35

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.submit()
        }
    }
}
