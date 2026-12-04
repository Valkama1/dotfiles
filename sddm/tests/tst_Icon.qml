import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "Icon"

    Icon { id: withFont; name: "power"; iconFamily: "Noctalia Tabler" }
    Icon { id: noFont;   name: "power"; iconFamily: "" }
    Icon { id: unknown;  name: "not-a-real-icon"; iconFamily: "Noctalia Tabler" }
    Icon { id: session;  name: "device-desktop";  iconFamily: "Noctalia Tabler" }

    function test_uses_tabler_codepoint_when_font_loaded() {
        compare(withFont.text, "\uEB0D")
        compare(withFont.font.family, "Noctalia Tabler")
    }

    // A missing icon font must never yield an empty login screen.
    function test_falls_back_to_unicode_when_font_missing() {
        compare(noFont.text, "⏻")
        verify(noFont.font.family !== "Noctalia Tabler")
    }

    // The session picker used to borrow the keyboard glyph, which reads as an
    // on-screen-keyboard toggle rather than a desktop-session chooser.
    function test_session_icon_is_a_desktop_not_a_keyboard() {
        compare(session.text, "\uEA89")
        verify(session.text !== withFont.tablerGlyphs["keyboard"])
    }

    function test_unknown_name_renders_nothing_rather_than_tofu() {
        compare(unknown.text, "")
    }
}
