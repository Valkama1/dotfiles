import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "Background"

    Palette { id: pal; cfg: ({}) }
    Background { id: bg; theme: pal; source: "/definitely/not/a/real/wallpaper" }
    Background { id: empty; theme: pal; source: "" }

    // Noctalia writes an extension-less file; Qt detects the format from
    // content, so the path must be passed through untouched.
    //
    // Asserted on wallpaperSource, not resolvedSource: qmltestrunner runs test
    // functions in ALPHABETICAL order, so the fallback test below runs first and
    // latches this same `bg` into fallback mode. Reading resolvedSource here
    // would test whichever state won the race.
    function test_converts_a_plain_path_to_a_file_url() {
        compare(String(bg.wallpaperSource), "file:///definitely/not/a/real/wallpaper")
    }

    function test_uses_the_shipped_fallback_when_source_is_empty() {
        compare(empty.usingFallback, true)
        verify(String(empty.resolvedSource).indexOf("Backgrounds/fallback.jpg") !== -1)
    }

    function test_a_missing_wallpaper_falls_back_rather_than_going_black() {
        tryCompare(bg, "usingFallback", true, 3000)
    }

    // A default Palette's values are identical to Background's own no-theme
    // fallbacks, so asserting them proves nothing: the test would still pass with
    // the theme wiring severed. `tuned` uses values only a live binding produces.
    Palette { id: tuned; cfg: ({ "dimOpacity": "0.9", "blurRadius": "10" }) }
    Background { id: tunedBg; theme: tuned; source: "" }

    function test_dim_and_blur_come_from_the_theme() {
        compare(tunedBg.dimOpacity, 0.9)
        compare(tunedBg.blurRadius, 10)
    }

    function test_dim_and_blur_fall_back_without_a_theme() {
        compare(bg.dimOpacity, 0.45)
        compare(bg.blurRadius, 48)
    }
}
