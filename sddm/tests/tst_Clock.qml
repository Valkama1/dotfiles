import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "Clock"

    Palette { id: pal; cfg: ({}) }
    Clock {
        id: clock
        theme: pal
        now: new Date(2026, 7, 29, 14, 32, 0)   // 29 Aug 2026, 14:32 (month is 0-based)
    }

    function test_formats_time_from_palette_format() {
        compare(clock.timeText, "14:32")
    }

    function test_formats_date_from_palette_format() {
        compare(clock.dateText, "Saturday, 29 August")
    }

    function test_updates_when_time_changes() {
        clock.now = new Date(2026, 7, 29, 23, 5, 0)
        compare(clock.timeText, "23:05")
    }

    // `pal`'s default formats are identical to Clock's own no-theme fallbacks, so
    // the tests above would still pass with the theme wiring severed. These
    // formats are ones only a live binding can produce.
    Palette { id: tuned; cfg: ({ "clockFormat": "h:mm AP", "dateFormat": "yyyy-MM-dd" }) }
    Clock {
        id: tunedClock
        theme: tuned
        now: new Date(2026, 7, 29, 14, 32, 0)
    }

    function test_formats_come_from_the_theme_not_a_fallback() {
        compare(tunedClock.timeText, "2:32 PM")
        compare(tunedClock.dateText, "2026-08-29")
    }
}
