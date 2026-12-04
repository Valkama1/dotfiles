import QtQuick 2.15
import QtQuick.VirtualKeyboard 2.15
import "Components"

// The only file that touches the greeter's globals: config, sddm, userModel,
// sessionModel and keyboard. Everything in Components/ takes plain properties
// and reports intent through signals, so it stays testable outside the greeter.
//
// SDDM instantiates this once per screen. `primaryScreen` is not guaranteed to
// exist, so the guard degrades to showing the form on every screen.
Rectangle {
    id: root

    width: 1920
    height: 1080
    color: themePalette.surface

    readonly property bool isPrimary:
        typeof primaryScreen === "undefined" ? true : primaryScreen

    // One of this machine's outputs is portrait (1440x2560), so nothing is sized
    // against a landscape assumption; everything scales off the shorter edge.
    readonly property real shortEdge: Math.min(width, height)
    readonly property real uiScale: Math.max(0.75, Math.min(1.25, shortEdge / 1080))

    // The on-screen keyboard covers the bottom of the screen, including the
    // button that opened it, so the bottom bars ride above it while it is up -
    // otherwise there is no way left to put it away. Measuring the panel's own
    // y borrows its slide animation instead of duplicating it.
    readonly property real bottomBarMargin:
        28 + Math.max(0, height - inputPanel.y)

    // The panel is driven by this toggle rather than by input focus, so opening
    // it also has to focus a field and tell the input method to show: its keys
    // need a destination, and its own hide key needs something to switch off.
    function setKeyboardShown(on) {
        inputPanel.shown = on
        if (on) {
            passwordField.forceFocus()
            Qt.inputMethod.show()
        } else {
            Qt.inputMethod.hide()
        }
    }

    // Escape closes the keyboard even if the pointer never finds the toggle.
    Shortcut {
        sequence: "Esc"
        enabled: inputPanel.shown
        onActivated: root.setKeyboardShown(false)
    }

    Palette {
        id: themePalette
        cfg: typeof config !== "undefined" ? config : ({})
    }

    FontLoader {
        id: iconFont
        source: Qt.resolvedUrl("Fonts/noctalia-tabler.ttf")
    }

    readonly property string iconFamily:
        iconFont.status === FontLoader.Ready ? iconFont.name : ""

    property bool busy: false
    property string status: ""

    function attemptLogin() {
        if (busy || passwordField.text.length === 0)
            return
        busy = true
        status = ""
        sddm.login(nameField.text, passwordField.text, sessionIndex)
    }

    Background {
        anchors.fill: parent
        theme: themePalette
        source: themePalette.background
    }

    // ---- Centre stack: clock, username, password ---------------------------

    Column {
        id: form
        visible: root.isPrimary
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -60 * root.uiScale
        scale: root.uiScale
        spacing: 10

        Clock {
            anchors.horizontalCenter: parent.horizontalCenter
            theme: themePalette
        }

        Item { width: 1; height: 28 }

        Input {
            id: nameField
            anchors.horizontalCenter: parent.horizontalCenter
            theme: themePalette
            iconFamily: root.iconFamily
            password: false
            icon: "user"
            placeholder: qsTr("Username")
            busy: root.busy
            text: typeof userModel !== "undefined" ? userModel.lastUser : ""
            onNextRequested: passwordField.forceFocus()
        }

        Input {
            id: passwordField
            anchors.horizontalCenter: parent.horizontalCenter
            theme: themePalette
            iconFamily: root.iconFamily
            password: true
            icon: "lock"
            placeholder: qsTr("Password")
            showSubmit: true
            busy: root.busy
            failed: root.status.length > 0
            capsLock: typeof keyboard !== "undefined" ? keyboard.capsLock : false
            onAccepted: root.attemptLogin()
        }

        Item { width: 1; height: 4 }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.status
            visible: root.status.length > 0
            color: themePalette.error
            font.family: themePalette.fontFamily
            font.pixelSize: 13
        }
    }

    // ---- Session picker, bottom left ---------------------------------------

    property int sessionIndex:
        typeof sessionModel !== "undefined" ? sessionModel.lastIndex : 0

    // sessionModel is a C++ model with no get(); an Instantiator reads rows from
    // it the same way it reads them from a ListModel.
    Instantiator {
        id: sessionRows
        model: typeof sessionModel !== "undefined" ? sessionModel : null
        delegate: QtObject {
            required property var model
            readonly property string rowName:
                model.name !== undefined ? String(model.name) : ""
        }
    }

    function sessionName(index) {
        if (index < 0 || index >= sessionRows.count)
            return ""
        var r = sessionRows.objectAt(index)
        return r ? r.rowName : ""
    }

    Rectangle {
        id: sessionPill
        visible: root.isPrimary && sessionRows.count > 0
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: 28
        anchors.bottomMargin: root.bottomBarMargin
        width: sessionRow.implicitWidth + 28
        height: 36
        radius: height / 2
        color: themePalette.fill(themePalette.surfaceVariant)

        Row {
            id: sessionRow
            anchors.centerIn: parent
            spacing: 8

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: "device-desktop"
                iconFamily: root.iconFamily
                color: themePalette.textOnSurfaceVariant
                size: 15
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.sessionName(root.sessionIndex)
                color: themePalette.textOnSurface
                font.family: themePalette.fontFamily
                font.pixelSize: 13
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: sessionRows.count > 1
                name: "chevron-down"
                iconFamily: root.iconFamily
                color: themePalette.textOnSurfaceVariant
                size: 13
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: sessionRows.count > 1
            cursorShape: Qt.PointingHandCursor
            onClicked: root.sessionIndex = (root.sessionIndex + 1) % sessionRows.count
        }
    }

    // ---- Keyboard toggle and power actions, bottom right -------------------

    Row {
        visible: root.isPrimary
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: 28
        anchors.bottomMargin: root.bottomBarMargin
        spacing: 10

        Rectangle {
            width: 36
            height: 36
            radius: height / 2
            color: inputPanel.shown
                   ? themePalette.fill(themePalette.primary)
                   : themePalette.fill(themePalette.surfaceVariant)

            Icon {
                anchors.centerIn: parent
                name: "keyboard"
                iconFamily: root.iconFamily
                color: inputPanel.shown ? themePalette.textOnPrimary
                                        : themePalette.textOnSurfaceVariant
                size: 16
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.setKeyboardShown(!inputPanel.shown)
            }
        }

        Rectangle {
            width: powerRow.implicitWidth + 16
            height: 36
            radius: height / 2
            color: themePalette.fill(themePalette.surfaceVariant)

            Row {
                id: powerRow
                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: [
                        { "icon": "power",   "action": "shutdown" },
                        { "icon": "refresh", "action": "reboot" },
                        { "icon": "moon",    "action": "suspend" }
                    ]

                    Rectangle {
                        required property var modelData

                        width: 30
                        height: 30
                        radius: width / 2
                        color: hover.containsMouse ? themePalette.hover : "transparent"
                        opacity: {
                            if (modelData.action === "shutdown")
                                return sddm.canPowerOff ? 1.0 : 0.35
                            if (modelData.action === "reboot")
                                return sddm.canReboot ? 1.0 : 0.35
                            return sddm.canSuspend ? 1.0 : 0.35
                        }

                        Icon {
                            anchors.centerIn: parent
                            name: parent.modelData.icon
                            iconFamily: root.iconFamily
                            color: hover.containsMouse ? themePalette.textOnHover
                                                       : themePalette.textOnSurfaceVariant
                            size: 16
                        }

                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (parent.modelData.action === "shutdown")
                                    sddm.powerOff()
                                else if (parent.modelData.action === "reboot")
                                    sddm.reboot()
                                else
                                    sddm.suspend()
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- On-screen keyboard ------------------------------------------------

    InputPanel {
        id: inputPanel
        property bool shown: false
        anchors.left: parent.left
        anchors.right: parent.right
        y: shown ? parent.height - height : parent.height
        visible: root.isPrimary && y < parent.height

        // `active` mirrors Qt.inputMethod.visible, so this is how the keyboard's
        // own hide key - and any loss of input focus - closes the panel.
        onActiveChanged: if (!active) shown = false

        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }
    }

    // ---- Greeter wiring ----------------------------------------------------

    Connections {
        target: typeof sddm !== "undefined" ? sddm : null

        function onLoginSucceeded() {
            root.busy = false
            root.status = ""
        }

        function onLoginFailed() {
            root.busy = false
            root.status = qsTr("Incorrect username or password")
            passwordField.clear()
            passwordField.forceFocus()
        }
    }

    Component.onCompleted: {
        if (nameField.text.length > 0)
            passwordField.forceFocus()
        else
            nameField.forceFocus()
    }
}
