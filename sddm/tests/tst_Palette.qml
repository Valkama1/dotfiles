import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "Palette"

    Palette { id: empty;  cfg: ({}) }
    Palette { id: filled; cfg: ({ "mSurface": "#123456", "mPrimary": "#abcdef",
                                  "radius": "20", "dimOpacity": "0.25",
                                  "mOnSurface": "#fedcba" }) }
    Palette { id: blanks; cfg: ({ "mSurface": "", "radius": "" }) }

    function test_falls_back_when_config_is_empty() {
        compare(String(empty.surface), "#10142d")
        compare(String(empty.primary), "#677ae4")
        compare(empty.radius, 12)
        compare(empty.fontFamily, "sans-serif")
    }

    // A property named on<X> silently resolves as a signal handler when a
    // property named <X> also exists, yielding #000000 - which is how every
    // foreground colour rendered black on the real login screen while every
    // test still passed. These assertions exist so that cannot recur.
    function test_foreground_colours_are_not_swallowed_by_handler_naming() {
        compare(String(empty.textOnSurface), "#f2f2f3")
        compare(String(empty.textOnPrimary), "#181a25")
        compare(String(empty.textOnSurfaceVariant), "#afb0b6")
        compare(String(filled.textOnSurface), "#fedcba")
        verify(String(empty.textOnSurface) !== "#000000")
    }

    function test_reads_values_from_config() {
        compare(String(filled.surface), "#123456")
        compare(String(filled.primary), "#abcdef")
    }

    // SDDM hands numbers over as strings; a string would silently poison
    // arithmetic and binding to int properties.
    function test_numeric_keys_are_converted_to_numbers() {
        verify(typeof filled.radius === "number")
        compare(filled.radius, 20)
        compare(filled.radius + 1, 21)
        compare(filled.dimOpacity, 0.25)
    }

    // A key present but empty in the INI arrives as "" - distinct from absent.
    function test_empty_string_falls_back_to_default() {
        compare(String(blanks.surface), "#10142d")
        compare(blanks.radius, 12)
    }

    function test_defaults_match_noctalia_design_tokens() {
        compare(empty.radius, 12)
        compare(empty.surfaceOpacity, 0.93)
    }

    // fill() must tint only the surface. Whole-item opacity would fade child
    // text and icons too, because QML opacity is inherited.
    function test_fill_composites_surface_opacity_into_the_colour() {
        var c = empty.fill(Qt.rgba(1, 0, 0, 1))
        compare(c.r, 1)
        compare(c.g, 0)
        compare(Math.round(c.a * 100) / 100, 0.93)
    }
}
