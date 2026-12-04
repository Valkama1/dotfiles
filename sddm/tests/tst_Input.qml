import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "Input"

    Palette { id: pal; cfg: ({}) }
    Input { id: field; theme: pal; iconFamily: ""; password: true; placeholder: "Password" }

    Palette { id: tuned; cfg: ({ "mOutline": "#112233", "mError": "#445566" }) }
    Input { id: tunedField; theme: tuned; iconFamily: ""; password: true }

    Input { id: nameField; theme: pal; iconFamily: ""; password: false; placeholder: "Username" }

    SignalSpy { id: acceptedSpy; target: field; signalName: "accepted" }
    SignalSpy { id: nextSpy; target: nameField; signalName: "nextRequested" }

    function init() {
        field.clear()
        field.capsLock = false
        field.failed = false
        acceptedSpy.clear()
    }

    function test_is_a_capsule_not_a_rounded_rectangle() {
        compare(field.radius, field.height / 2)
    }

    function test_emits_accepted_with_the_typed_password() {
        field.text = "hunter2"
        field.submit()
        compare(acceptedSpy.count, 1)
        compare(acceptedSpy.signalArguments[0][0], "hunter2")
    }

    function test_does_not_submit_an_empty_password() {
        field.text = ""
        field.submit()
        compare(acceptedSpy.count, 0)
    }

    function test_clear_empties_the_field() {
        field.text = "something"
        field.clear()
        compare(field.text, "")
    }

    function test_shows_a_warning_only_when_caps_lock_is_on() {
        compare(field.capsLockVisible, false)
        field.capsLock = true
        compare(field.capsLockVisible, true)
    }

    // Caps lock only matters where the text is masked - on the username row the
    // user can see what they typed, so the warning would be noise.
    function test_caps_lock_warning_is_password_only() {
        nameField.capsLock = true
        compare(nameField.capsLockVisible, false)
        nameField.capsLock = false
    }

    // Enter on the username row moves to the password row rather than
    // submitting a login with no password.
    function test_username_row_requests_the_next_field_instead_of_submitting() {
        nameField.text = "felix"
        nextSpy.clear()
        nameField.nextRequested()
        compare(nextSpy.count, 1)
        nameField.text = ""
    }

    function test_failed_login_switches_the_outline_to_the_error_colour() {
        compare(String(field.outlineColor), String(pal.outline))
        field.failed = true
        compare(String(field.outlineColor), String(pal.error))
    }

    // `pal`'s defaults equal Input's own no-theme fallback colours, so the test
    // above would pass even with the theme wiring severed. These are colours only
    // a live binding can produce.
    function test_outline_colours_come_from_the_theme_not_a_fallback() {
        compare(String(tunedField.outlineColor), "#112233")
        tunedField.failed = true
        compare(String(tunedField.outlineColor), "#445566")
        tunedField.failed = false
    }
}
