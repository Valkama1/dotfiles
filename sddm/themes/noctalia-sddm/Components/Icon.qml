import QtQuick 2.15

// A single Tabler glyph, by name. Codepoints are taken from Noctalia's own
// tabler.json so the login screen speaks the same icon language as the bar.
//
// If the font fails to load the theme must still be usable, so every icon has a
// Unicode fallback that renders in any normal UI font.
Text {
    id: root

    property string name: ""
    property string iconFamily: ""
    property int size: 20

    readonly property var tablerGlyphs: ({
        "power":          "\uEB0D",
        "refresh":        "\uEB13",
        "moon":           "\uEAF8",
        "keyboard":       "\uEBD6",
        "device-desktop": "\uEA89",
        "chevron-down":   "\uEA5F",
        "user":           "\uEB4D",
        "arrow-right":    "\uEA1F",
        "alert-triangle": "\uEA06",
        "lock":           "\uEAE2"
    })

    readonly property var unicodeGlyphs: ({
        "power":          "⏻",
        "refresh":        "⟳",
        "moon":           "☾",
        "keyboard":       "⌨",
        "device-desktop": "▣",
        "chevron-down":   "▾",
        "user":           "●",
        "arrow-right":    "→",
        "alert-triangle": "⚠",
        "lock":           "●"
    })

    readonly property bool fontReady: iconFamily.length > 0

    text: {
        var table = fontReady ? tablerGlyphs : unicodeGlyphs
        return table[name] !== undefined ? table[name] : ""
    }

    font.family: fontReady ? iconFamily : "sans-serif"
    font.pixelSize: size
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: Text.AlignHCenter
}
