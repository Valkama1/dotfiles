import QtQuick 2.15
import QtQuick.Effects

// Blurred, dimmed wallpaper. Noctalia copies the wallpaper to a fixed,
// extension-less filename; Qt detects the format from content, so the path is
// passed through untouched.
//
// A broken login screen is a serious failure, so a missing or corrupt image
// falls back to the shipped default rather than rendering black.
Item {
    id: root

    property var theme
    property string source: ""

    readonly property real dimOpacity: theme ? theme.dimOpacity : 0.45
    readonly property real blurRadius: theme ? theme.blurRadius : 48

    property bool loadFailed: false
    readonly property bool usingFallback: source.length === 0 || loadFailed
    readonly property url fallbackSource: Qt.resolvedUrl("../Backgrounds/fallback.jpg")
    // The plain path -> file:// conversion is kept separate from the fallback
    // choice so it can be asserted on its own. Folding both into one property
    // makes the conversion untestable: the image load fails asynchronously, so
    // the property's value depends on when you happen to read it.
    readonly property url wallpaperSource:
        source.length > 0 ? Qt.resolvedUrl("file://" + source) : ""
    readonly property url resolvedSource:
        usingFallback ? fallbackSource : wallpaperSource

    onSourceChanged: loadFailed = false

    Image {
        id: image
        anchors.fill: parent
        source: root.resolvedSource
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: false
        onStatusChanged: if (status === Image.Error) root.loadFailed = true
    }

    MultiEffect {
        anchors.fill: parent
        source: image
        blurEnabled: true
        blur: 1.0
        blurMax: root.blurRadius
        autoPaddingEnabled: false
    }

    Rectangle {
        anchors.fill: parent
        color: root.theme ? root.theme.surface : "#10142d"
        opacity: root.dimOpacity
    }
}
