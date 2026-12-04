import QtQuick 2.15

// Maps SDDM's theme.conf into typed, defaulted properties.
//
// SDDM hands every value to QML as a *string*: numbers arrive as "12", a key
// that exists but is empty arrives as "", and an absent key arrives as
// undefined. Both empty and absent fall back, so a machine where Noctalia has
// never rendered still gets a correct login screen.
QtObject {
    id: root

    property var cfg: ({})

    function raw(key) {
        if (!cfg)
            return undefined
        var v = cfg[key]
        if (v === undefined || v === null)
            return undefined
        v = String(v)
        return v.length > 0 ? v : undefined
    }

    function str(key, fallback) {
        var v = raw(key)
        return v === undefined ? fallback : v
    }

    function num(key, fallback) {
        var v = raw(key)
        if (v === undefined)
            return fallback
        var n = Number(v)
        return isNaN(n) ? fallback : n
    }

    // Noctalia's background_opacity is a BACKGROUND setting. Applying it as
    // Item.opacity would fade child text and icons too, because QML opacity is
    // inherited multiplicatively by children — a 0.35 disabled icon inside a
    // 0.93 pill would render at 0.33. Composite the alpha into the fill colour
    // instead, so only the surface is translucent.
    function fill(c) {
        return Qt.rgba(c.r, c.g, c.b, surfaceOpacity)
    }

    // The 16 Noctalia roles, named as in noctalia/colors.json.
    readonly property color primary:          str("mPrimary", "#677ae4")
    readonly property color textOnPrimary:        str("mOnPrimary", "#181a25")
    readonly property color secondary:        str("mSecondary", "#875cd6")
    readonly property color textOnSecondary:      str("mOnSecondary", "#181a25")
    readonly property color tertiary:         str("mTertiary", "#cf6ebb")
    readonly property color textOnTertiary:       str("mOnTertiary", "#181a25")
    readonly property color error:            str("mError", "#fd4663")
    readonly property color textOnError:          str("mOnError", "#181a25")
    readonly property color surface:          str("mSurface", "#10142d")
    readonly property color textOnSurface:        str("mOnSurface", "#f2f2f3")
    readonly property color surfaceVariant:   str("mSurfaceVariant", "#1b224b")
    readonly property color textOnSurfaceVariant: str("mOnSurfaceVariant", "#afb0b6")
    readonly property color outline:          str("mOutline", "#5f6273")
    readonly property color shadow:           str("mShadow", "#10142d")
    readonly property color hover:            str("mHover", "#cf6ebb")
    readonly property color textOnHover:          str("mOnHover", "#181a25")

    // Geometry and behaviour, so retuning never requires touching QML.
    // `radius` is exposed for completeness and to mirror Noctalia's own config,
    // which sets both radius and capsule; every surface this theme ships is a
    // capsule (radius = height / 2), so nothing binds to it today.
    readonly property string background:      str("background", "/var/lib/sddm-noctalia/wallpaper")
    readonly property int    radius:          num("radius", 12)
    readonly property real   surfaceOpacity:  num("backgroundOpacity", 0.93)
    readonly property real   blurRadius:      num("blurRadius", 48)
    readonly property real   dimOpacity:      num("dimOpacity", 0.45)
    readonly property string fontFamily:      str("fontFamily", "sans-serif")
    readonly property string clockFormat:     str("clockFormat", "HH:mm")
    readonly property string dateFormat:      str("dateFormat", "dddd, d MMMM")
}
