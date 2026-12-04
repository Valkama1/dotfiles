# Noctalia SDDM Theme Implementation Plan

> **Abandoned after Task 6 (2026-08-29), deliberately.** The 15-task breakdown
> was more process than this job needed. Tasks 1-6 were completed and their
> components survive (`Palette`, `Icon`, `Clock`, `Input`, `Background`); the
> user-picker from Task 6 was dropped. Tasks 7-15 were replaced by writing
> `Main.qml`, `setup.sh` and `uninstall.sh` directly. The plan is kept for the
> defects it records - several were real bugs found by executing it. See
> `sddm/themes/noctalia-sddm/README.md` for the delivered design.


> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build an SDDM greeter theme matching Noctalia's rounded, capsule-shaped visual language that re-themes itself automatically whenever Noctalia changes the wallpaper or palette.

**Architecture:** The theme's `Themes/noctalia.conf` is a root-owned **symlink** into a user-owned data directory (`/var/lib/sddm-noctalia/`) that Noctalia's template engine writes. SDDM follows the symlink, parses the INI, and hands every key to QML as `config.<key>`. All executable QML stays root-owned; only data is user-writable. `Main.qml` is the sole file touching greeter globals — every component takes plain properties and emits signals, so all of them are unit-testable outside the greeter.

**Tech Stack:** QML / Qt 6.11 (`QtQuick`, `QtQuick.Effects`, `QtQuick.VirtualKeyboard`), SDDM 0.21, Noctalia v5 template engine, Bash, `qmltestrunner` (QtTest).

**Spec:** `docs/superpowers/specs/2026-08-29-noctalia-sddm-theme-design.md`

## Global Constraints

- **Qt6 tooling lives at `/usr/lib/qt6/bin/`.** The `qmltestrunner`, `qmllint` and `qmlformat` on `$PATH` are **Qt5** (`5.15.19`) and must not be used.
- **`qmltestrunner` requires versioned imports.** Write `import QtQuick 2.15`, never bare `import QtQuick`. Bare imports fail with `Library import requires a version`.
- **Qt suppresses all console output unless `QT_ASSUME_STDERR_HAS_CONSOLE=1` is set.** Every test and probe command below sets it. Without it you get silent, empty output and will misread a pass as a no-op.
- **Every SDDM config value reaches QML as a string.** `radius` reads back as `"12"` (`typeof "string"`), never a number. Numeric keys require explicit `Number()`.
- **A config key that is present but empty reads as `""`; an absent key reads as `undefined`.** Both must fall back to defaults.
- **`Main.qml` is instantiated once per screen.** The login form renders on the primary screen only; the background renders on all. Confirmed on this machine: the greeter logs `Adding view for "DP-2"` (2560x1440 landscape) and `Adding view for "HDMI-A-2"` (**1440x2560 portrait**).
- **The layout must not assume a landscape screen.** One of this machine's outputs is portrait. Size text and controls relative to the shorter edge, never to a fixed 1920x1080 assumption, and never let the form exceed the screen width.
- **Only `Main.qml` may reference `config`, `sddm`, `userModel`, `sessionModel`, or `keyboard`.** Components receive properties and emit signals.
- **Translucent surfaces use `theme.fill(colour)`, never `opacity` on the item.** QML `opacity` is inherited multiplicatively by children, so setting it on a pill fades the text and icons inside it. `Palette.fill()` composites `surfaceOpacity` into the fill colour instead. A component that sets `opacity:` on a container holding text or icons is a defect.
- **A test that asserts a value flows from the theme MUST use a non-default `cfg`.** Every component's no-theme fallback literal deliberately equals `Palette`'s default for the same key, so an assertion made against `Palette { cfg: ({}) }` passes whether the theme is wired up or not — it restates a constant instead of testing a binding. Assert wiring with values only a live binding can produce, and keep a separate test for the fallback path.
- **Never place a `MouseArea` (or anything anchored) directly inside a `Row`/`Column`/`Grid`.** Positioners manage their children's geometry and forbid anchors on them; Qt logs "Row will not function" and the element is laid out as another cell, silently breaking both the layout and the click target. Wrap the positioner and the click target as siblings in a sized `Item`.
- **An `Instantiator` delegate must declare `required property var model`.** A bare `model.name` is an unqualified lookup that `qmllint` flags.
- **The palette property on components is named `theme`, never `palette`.** Every Item-derived type already has an `Item.palette` from Qt 6; declaring `property var palette` shadows it and `qmllint` reports `[property-override]`. Verified on this machine: `Member "palette" shadows member "palette" from base type "QQuickItem"`. `qmllint` still exits 0, so the harness will not catch a regression here — keep the name `theme`. The component *type* is still `Palette` (that is a filename, not an Item property), and in `Main.qml` its instance id is `themePalette`.
- **Design tokens, copied from the live Noctalia config:** `radius = 12` (`bar.toml`), `backgroundOpacity = 0.93` (`bar.toml`), `fontFamily = "sans-serif"` (`shell.toml`).
- **`metadata.desktop` must carry `Theme-API=2.0` and `QtVersion=6`.**
- **No git commits.** This repo's history is being reset, so tasks end with a verification checkpoint instead of a commit. Do not run `git add`, `git commit`, or create branches.
- **The theme is installed by copy, never symlink.** The greeter cannot traverse `$HOME` (mode 700).

---

## File Structure

```
sddm/
  themes/noctalia-sddm/
    Main.qml                      per-screen root; the only file touching greeter globals
    metadata.desktop              theme manifest
    setup.sh                      standalone installer (install.sh calls this)
    README.md  LICENSE
    Components/
      Palette.qml                 config -> typed color/geometry properties, with defaults
      Background.qml              wallpaper + blur + dim scrim, with fallback image
      Icon.qml                    Tabler glyph by name, Unicode fallback
      Clock.qml                   time + date
      Input.qml                   rounded password pill
      UserButton.qml              user picker
      SessionButton.qml           session capsule dropdown
      SystemButtons.qml           shutdown / reboot / suspend capsule
      VirtualKeyboardButton.qml   keyboard toggle
      LoginForm.qml               avatar + name + password composition
    Fonts/                        noctalia-tabler.ttf (copied at install time)
    Backgrounds/fallback.jpg      shipped default
    Previews/noctalia.png         Screenshot= target
    Themes/
      default.conf                tracked static palette
      noctalia.conf               symlink -> /var/lib/sddm-noctalia/theme.conf
  tests/
    run-tests.sh                  qmllint + qmltestrunner
    tst_Palette.qml  tst_Icon.qml  tst_Clock.qml  tst_Input.qml
    tst_Background.qml  tst_UserButton.qml  tst_SessionButton.qml
    tst_SystemButtons.qml  tst_LoginForm.qml
noctalia/
  templates/sddm-theme.conf       INI template rendered by Noctalia
  hooks/sddm-wallpaper.sh         wallpaper_changed hook
  theme.toml                      + [theme.templates.user.sddm]
  hooks.toml                      + wallpaper_changed
install.sh                        + setup_sddm(), packages, lint sweep
.gitignore                        + !sddm/**
```

---

### Task 1: Test harness and Palette

The foundation: every other component consumes `Palette`, and nothing else can be tested until the runner works.

**Files:**
- Create: `sddm/tests/run-tests.sh`
- Create: `sddm/tests/tst_Palette.qml`
- Create: `sddm/themes/noctalia-sddm/Components/Palette.qml`

**Interfaces:**
- Consumes: nothing.
- Produces: `Palette` — a `QtObject` with `property var cfg`, helper functions `str(key, fallback) -> string` and `num(key, fallback) -> number`, and readonly properties: colors `primary, onPrimary, secondary, onSecondary, tertiary, onTertiary, error, onError, surface, onSurface, surfaceVariant, onSurfaceVariant, outline, shadow, hover, onHover`; plus `background: string`, `radius: int`, `surfaceOpacity: real`, `blurRadius: real`, `dimOpacity: real`, `fontFamily: string`, `clockFormat: string`, `dateFormat: string`.

- [ ] **Step 1: Write the test runner**

`sddm/tests/run-tests.sh`:

```bash
#!/usr/bin/env bash
# Unit-test the SDDM theme's QML components outside the greeter.
#
# The Qt6 tools are NOT the ones on $PATH - those are Qt5 (5.15.19) and cannot
# load Qt6 components. Qt also swallows all console output unless
# QT_ASSUME_STDERR_HAS_CONSOLE is set, which makes a broken run look empty.
set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly HERE
readonly THEME_DIR="$HERE/../themes/noctalia-sddm"
readonly QT6_BIN=/usr/lib/qt6/bin

export QT_QPA_PLATFORM=offscreen
export QT_ASSUME_STDERR_HAS_CONSOLE=1

log() { printf '\033[1;34m::\033[0m %s\n' "$*"; }

log "linting QML"
"$QT6_BIN/qmllint" "$THEME_DIR"/Components/*.qml "$THEME_DIR/Main.qml"

log "running component tests"
"$QT6_BIN/qmltestrunner" -input "$HERE"
```

Then `chmod +x sddm/tests/run-tests.sh`.

- [ ] **Step 2: Write the failing test**

`sddm/tests/tst_Palette.qml`:

```qml
import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "Palette"

    Palette { id: empty;  cfg: ({}) }
    Palette { id: filled; cfg: ({ "mSurface": "#123456", "mPrimary": "#abcdef",
                                  "radius": "20", "dimOpacity": "0.25" }) }
    Palette { id: blanks; cfg: ({ "mSurface": "", "radius": "" }) }

    function test_falls_back_when_config_is_empty() {
        compare(String(empty.surface), "#10142d")
        compare(String(empty.primary), "#677ae4")
        compare(empty.radius, 12)
        compare(empty.fontFamily, "sans-serif")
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
```

- [ ] **Step 3: Run the test to verify it fails**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `Palette is not a type` (the component does not exist yet).

- [ ] **Step 4: Write the implementation**

`sddm/themes/noctalia-sddm/Components/Palette.qml`:

```qml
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
    readonly property color onPrimary:        str("mOnPrimary", "#181a25")
    readonly property color secondary:        str("mSecondary", "#875cd6")
    readonly property color onSecondary:      str("mOnSecondary", "#181a25")
    readonly property color tertiary:         str("mTertiary", "#cf6ebb")
    readonly property color onTertiary:       str("mOnTertiary", "#181a25")
    readonly property color error:            str("mError", "#fd4663")
    readonly property color onError:          str("mOnError", "#181a25")
    readonly property color surface:          str("mSurface", "#10142d")
    readonly property color onSurface:        str("mOnSurface", "#f2f2f3")
    readonly property color surfaceVariant:   str("mSurfaceVariant", "#1b224b")
    readonly property color onSurfaceVariant: str("mOnSurfaceVariant", "#afb0b6")
    readonly property color outline:          str("mOutline", "#5f6273")
    readonly property color shadow:           str("mShadow", "#10142d")
    readonly property color hover:            str("mHover", "#cf6ebb")
    readonly property color onHover:          str("mOnHover", "#181a25")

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
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS — 5 `Palette` tests plus `initTestCase`/`cleanupTestCase`.

Note: `qmllint` will warn that `Main.qml` does not exist yet. Until Task 10 creates it, temporarily drop `"$THEME_DIR/Main.qml"` from the lint line, and restore it in Task 10.

---

### Task 2: Icon

**Files:**
- Create: `sddm/themes/noctalia-sddm/Components/Icon.qml`
- Create: `sddm/tests/tst_Icon.qml`

**Interfaces:**
- Consumes: nothing.
- Produces: `Icon` — a `Text` with `property string name`, `property string iconFamily` (empty means the Tabler font failed to load), `property color color`, `property int size`. Valid `name` values: `power`, `refresh`, `moon`, `keyboard`, `chevron-down`, `user`, `arrow-right`, `alert-triangle`, `lock`.

- [ ] **Step 1: Write the failing test**

`sddm/tests/tst_Icon.qml`:

```qml
import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "Icon"

    Icon { id: withFont; name: "power"; iconFamily: "Noctalia Tabler" }
    Icon { id: noFont;   name: "power"; iconFamily: "" }
    Icon { id: unknown;  name: "not-a-real-icon"; iconFamily: "Noctalia Tabler" }

    function test_uses_tabler_codepoint_when_font_loaded() {
        compare(withFont.text, "\uEB0D")
        compare(withFont.font.family, "Noctalia Tabler")
    }

    // A missing icon font must never yield an empty login screen.
    function test_falls_back_to_unicode_when_font_missing() {
        compare(noFont.text, "⏻")
        verify(noFont.font.family !== "Noctalia Tabler")
    }

    function test_unknown_name_renders_nothing_rather_than_tofu() {
        compare(unknown.text, "")
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `Icon is not a type`.

- [ ] **Step 3: Write the implementation**

`sddm/themes/noctalia-sddm/Components/Icon.qml`:

```qml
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
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS — `Palette` and `Icon` suites.

---

### Task 3: Clock

**Files:**
- Create: `sddm/themes/noctalia-sddm/Components/Clock.qml`
- Create: `sddm/tests/tst_Clock.qml`

**Interfaces:**
- Consumes: `Palette` (Task 1) — reads `fontFamily`, `clockFormat`, `dateFormat`, `onSurface`.
- Produces: `Clock` — a `Column` with `property var theme`, `property date now`, and readonly `timeText: string` / `dateText: string`.

- [ ] **Step 1: Write the failing test**

`sddm/tests/tst_Clock.qml`:

```qml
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
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `Clock is not a type`.

- [ ] **Step 3: Write the implementation**

`sddm/themes/noctalia-sddm/Components/Clock.qml`:

```qml
import QtQuick 2.15

// Large time over a smaller date, matching Noctalia's lock screen.
// `now` is a plain property rather than a hidden internal, so tests can pin it.
Column {
    id: root

    property var theme
    property date now: new Date()

    readonly property string timeText:
        Qt.formatDateTime(now, theme ? theme.clockFormat : "HH:mm")
    readonly property string dateText:
        Qt.formatDateTime(now, theme ? theme.dateFormat : "dddd, d MMMM")

    spacing: 4

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.timeText
        color: root.theme ? root.theme.onSurface : "#f2f2f3"
        font.family: root.theme ? root.theme.fontFamily : "sans-serif"
        font.pixelSize: 96
        font.weight: Font.Light
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.dateText
        color: root.theme ? root.theme.onSurfaceVariant : "#afb0b6"
        font.family: root.theme ? root.theme.fontFamily : "sans-serif"
        font.pixelSize: 18
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS.

If `test_formats_date_from_palette_format` fails on locale (a non-English system locale would render the month differently), change the assertion to `verify(clock.dateText.indexOf("29") !== -1)` rather than changing the format string — the format is a design decision, the locale is the machine's.

---

### Task 4: Input — the password pill

**Files:**
- Create: `sddm/themes/noctalia-sddm/Components/Input.qml`
- Create: `sddm/tests/tst_Input.qml`

**Interfaces:**
- Consumes: `Palette` (Task 1), `Icon` (Task 2).
- Produces: `Input` — `property var theme`, `property string iconFamily`, `property bool capsLock`, `property bool busy`, `property bool failed`, `property alias text`, `signal accepted(string password)`, and `function clear()`.

- [ ] **Step 1: Write the failing test**

`sddm/tests/tst_Input.qml`:

```qml
import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "Input"

    Palette { id: pal; cfg: ({}) }
    Input { id: field; theme: pal; iconFamily: "" }

    Palette { id: tuned; cfg: ({ "mOutline": "#112233", "mError": "#445566" }) }
    Input { id: tunedField; theme: tuned; iconFamily: "" }

    SignalSpy { id: acceptedSpy; target: field; signalName: "accepted" }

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
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `Input is not a type`.

- [ ] **Step 3: Write the implementation**

`sddm/themes/noctalia-sddm/Components/Input.qml`:

```qml
import QtQuick 2.15

// The password field: a capsule, per Noctalia's `capsule = true` bar styling.
// Submission goes out as a signal rather than calling sddm.login() directly, so
// this stays testable outside the greeter.
Rectangle {
    id: root

    property var theme
    property string iconFamily: ""
    property bool capsLock: false
    property bool busy: false
    property bool failed: false
    property alias text: field.text

    signal accepted(string password)

    readonly property bool capsLockVisible: capsLock
    readonly property color outlineColor: {
        if (!theme)
            return "#5f6273"
        return failed ? theme.error : theme.outline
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

    implicitWidth: 360
    implicitHeight: 48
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
        name: root.capsLockVisible ? "alert-triangle" : "lock"
        iconFamily: root.iconFamily
        color: root.capsLockVisible
               ? (root.theme ? root.theme.error : "#fd4663")
               : (root.theme ? root.theme.onSurfaceVariant : "#afb0b6")
        size: 18
    }

    TextInput {
        id: field
        anchors.left: leadingIcon.right
        anchors.leftMargin: 12
        anchors.right: submitIcon.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        echoMode: TextInput.Password
        passwordCharacter: "•"
        enabled: !root.busy
        color: root.theme ? root.theme.onSurface : "#f2f2f3"
        font.family: root.theme ? root.theme.fontFamily : "sans-serif"
        font.pixelSize: 16
        selectionColor: root.theme ? root.theme.primary : "#677ae4"
        selectedTextColor: root.theme ? root.theme.onPrimary : "#181a25"
        onAccepted: root.submit()

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: field.text.length === 0
            text: qsTr("Password")
            color: root.theme ? root.theme.onSurfaceVariant : "#afb0b6"
            font: field.font
        }
    }

    Icon {
        id: submitIcon
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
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
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS — 6 `Input` tests.

---

### Task 5: Background

**Files:**
- Create: `sddm/themes/noctalia-sddm/Components/Background.qml`
- Create: `sddm/tests/tst_Background.qml`

**Interfaces:**
- Consumes: `Palette` (Task 1).
- Produces: `Background` — `property var theme`, `property string source` (a filesystem path, not a URL), readonly `usingFallback: bool`, readonly `wallpaperSource: url` (the plain path converted to `file://`, independent of fallback state), readonly `resolvedSource: url` (the URL actually displayed).

- [ ] **Step 1: Write the failing test**

`sddm/tests/tst_Background.qml`:

```qml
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
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `Background is not a type`.

- [ ] **Step 3: Write the implementation**

`sddm/themes/noctalia-sddm/Components/Background.qml`:

```qml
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
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS.

`test_a_missing_wallpaper_falls_back_rather_than_going_black` uses `tryCompare` because the image loads asynchronously. If it is flaky, raise the timeout rather than switching to synchronous loading — synchronous loading of a 4K wallpaper would stall the greeter's first frame.

---

### Task 6: UserButton

**Files:**
- Create: `sddm/themes/noctalia-sddm/Components/UserButton.qml`
- Create: `sddm/tests/tst_UserButton.qml`

**Interfaces:**
- Consumes: `Palette` (Task 1), `Icon` (Task 2).
- Produces: `UserButton` — `property var theme`, `property string iconFamily`, `property var users` (any model with `name`, `realName` and `icon` roles — works with both `ListModel` and SDDM's C++ `userModel`), `property int currentIndex`, readonly `currentUserName: string`, readonly `displayName: string`, readonly `avatarSource: url`, readonly `expandable: bool`, `function cycle()`, `signal userSelected(int index)`.

- [ ] **Step 1: Write the failing test**

`sddm/tests/tst_UserButton.qml`:

```qml
import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "UserButton"

    Palette { id: pal; cfg: ({}) }

    ListModel {
        id: oneUser
        ListElement { name: "felix"; realName: "Felix" }
    }

    ListModel {
        id: twoUsers
        ListElement { name: "felix"; realName: "Felix" }
        ListElement { name: "guest"; realName: "" }
    }

    ListModel { id: noUsers }

    UserButton { id: single; theme: pal; users: oneUser; currentIndex: 0 }
    UserButton { id: multi;  theme: pal; users: twoUsers; currentIndex: 0 }
    UserButton { id: none;   theme: pal; users: noUsers;  currentIndex: 0 }

    SignalSpy { id: cycleSpy; target: multi; signalName: "userSelected" }
    SignalSpy { id: noneCycleSpy; target: none; signalName: "userSelected" }

    function test_reports_the_selected_username() {
        compare(single.currentUserName, "felix")
    }

    function test_prefers_the_real_name_for_display() {
        compare(single.displayName, "Felix")
    }

    function test_falls_back_to_the_username_when_there_is_no_real_name() {
        multi.currentIndex = 1
        compare(multi.displayName, "guest")
        multi.currentIndex = 0
    }

    // A single-user machine should not show a dropdown affordance for nothing.
    function test_is_not_expandable_with_only_one_user() {
        compare(single.expandable, false)
        compare(multi.expandable, true)
    }

    // The switch-user path had no coverage at all, which is how a broken click
    // target reached review unnoticed. This covers the state transition; the
    // hitbox itself is checked in the real greeter at Task 10.
    function test_cycling_advances_and_reports_the_new_user() {
        multi.currentIndex = 0
        cycleSpy.clear()
        multi.cycle()
        compare(multi.currentIndex, 1)
        compare(multi.currentUserName, "guest")
        compare(cycleSpy.count, 1)
        compare(cycleSpy.signalArguments[0][0], 1)
        multi.cycle()
        compare(multi.currentIndex, 0)
        multi.currentIndex = 0
    }

    // The signal count is what makes this test able to fail. Asserting only
    // currentIndex proves nothing: with the guard removed, `% 0` yields NaN,
    // which coerces to 0 on an int property — the value it already had.
    function test_cycling_is_a_no_op_with_no_users() {
        compare(none.userCount, 0)
        noneCycleSpy.clear()
        none.cycle()
        compare(none.currentIndex, 0)
        compare(noneCycleSpy.count, 0)
    }

    // No icon role on the model means no avatar image - the glyph shows instead
    // of a broken-image box.
    function test_avatar_is_empty_when_the_model_has_no_icon() {
        compare(String(single.avatarSource), "")
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `UserButton is not a type`.

- [ ] **Step 3: Write the implementation**

`sddm/themes/noctalia-sddm/Components/UserButton.qml`:

```qml
import QtQuick 2.15
import QtQml 2.15

// Avatar, name, and - only when the machine actually has more than one user -
// a dropdown to switch between them.
//
// Rows are read through an Instantiator rather than users.get(index): SDDM's
// userModel is a C++ model with no get() method, so get() would work in tests
// against a ListModel and then fail at runtime in the real greeter.
Column {
    id: root

    property var theme
    property string iconFamily: ""
    property var users
    property int currentIndex: 0

    signal userSelected(int index)

    Instantiator {
        id: rows
        model: root.users
        delegate: QtObject {
            // `required property var model` qualifies the model reference;
            // bare `model.name` is an unqualified lookup and qmllint flags it.
            required property var model

            readonly property string rowName:
                model.name !== undefined ? String(model.name) : ""
            readonly property string rowRealName:
                model.realName !== undefined ? String(model.realName) : ""
            readonly property string rowIcon:
                model.icon !== undefined ? String(model.icon) : ""
        }
    }

    readonly property int userCount: rows.count
    readonly property bool expandable: userCount > 1

    function row(index) {
        if (index < 0 || index >= rows.count)
            return null
        return rows.objectAt(index)
    }

    readonly property string currentUserName: {
        var r = row(currentIndex)
        return r ? r.rowName : ""
    }

    readonly property string displayName: {
        var r = row(currentIndex)
        if (!r)
            return ""
        return r.rowRealName.length > 0 ? r.rowRealName : r.rowName
    }

    // SDDM serves avatars from its FacesDir; the model's icon role is already a
    // usable URL when one exists.
    readonly property url avatarSource: {
        var r = row(currentIndex)
        return r && r.rowIcon.length > 0 ? Qt.resolvedUrl(r.rowIcon) : ""
    }

    // Named rather than inlined in onClicked, mirroring SessionButton.cycle(),
    // so the state transition is testable without synthesising a mouse event.
    // Hit-test geometry still is not unit-testable — that is checked in the real
    // greeter at Task 10.
    function cycle() {
        if (userCount === 0)
            return
        currentIndex = (currentIndex + 1) % userCount
        root.userSelected(currentIndex)
    }

    spacing: 12

    Rectangle {
        id: avatar
        anchors.horizontalCenter: parent.horizontalCenter
        width: 96
        height: 96
        radius: width / 2
        color: root.theme ? root.theme.surfaceVariant : "#1b224b"
        border.width: 2
        border.color: root.theme ? root.theme.primary : "#677ae4"
        clip: true

        Image {
            id: avatarImage
            anchors.fill: parent
            source: root.avatarSource
            fillMode: Image.PreserveAspectCrop
            visible: status === Image.Ready
        }

        Icon {
            anchors.centerIn: parent
            visible: !avatarImage.visible
            name: "user"
            iconFamily: root.iconFamily
            color: root.theme ? root.theme.onSurfaceVariant : "#afb0b6"
            size: 44
        }
    }

    Item {
        id: nameRow
        anchors.horizontalCenter: parent.horizontalCenter
        width: nameRowContent.implicitWidth
        height: nameRowContent.implicitHeight

        // A Row positions its children itself and forbids anchors on them, so a
        // MouseArea placed directly inside one is laid out as a third column and
        // Qt logs "Row will not function" — the click target silently breaks.
        // The Row and the click target are siblings inside this wrapper instead.
        Row {
            id: nameRowContent
            anchors.fill: parent
            spacing: 6

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.displayName
                color: root.theme ? root.theme.onSurface : "#f2f2f3"
                font.family: root.theme ? root.theme.fontFamily : "sans-serif"
                font.pixelSize: 20
            }

            Icon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.expandable
                name: "chevron-down"
                iconFamily: root.iconFamily
                color: root.theme ? root.theme.onSurfaceVariant : "#afb0b6"
                size: 16
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.expandable
            cursorShape: Qt.PointingHandCursor
            onClicked: root.cycle()
        }
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS.

---

### Task 7: SessionButton and SystemButtons

The two capsule controls that sit at the bottom of the screen. They share a shape and are reviewed together.

**Files:**
- Create: `sddm/themes/noctalia-sddm/Components/SessionButton.qml`
- Create: `sddm/themes/noctalia-sddm/Components/SystemButtons.qml`
- Create: `sddm/tests/tst_SessionButton.qml`
- Create: `sddm/tests/tst_SystemButtons.qml`

**Interfaces:**
- Consumes: `Palette` (Task 1), `Icon` (Task 2).
- Produces:
  - `SessionButton` — `property var theme`, `property string iconFamily`, `property var sessions` (model with a `name` role), `property int currentIndex`, readonly `currentSessionName: string`, `signal sessionSelected(int index)`.
  - `SystemButtons` — `property var theme`, `property string iconFamily`, signals `shutdownRequested()`, `rebootRequested()`, `suspendRequested()`.

- [ ] **Step 1: Write the failing tests**

`sddm/tests/tst_SessionButton.qml`:

```qml
import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "SessionButton"

    Palette { id: pal; cfg: ({}) }

    ListModel {
        id: sessions
        ListElement { name: "Hyprland" }
        ListElement { name: "Niri" }
    }

    ListModel { id: noSessions }

    SessionButton { id: button; theme: pal; sessions: sessions; currentIndex: 0 }
    SessionButton { id: empty;  theme: pal; sessions: noSessions; currentIndex: 0 }

    SignalSpy { id: spy; target: button; signalName: "sessionSelected" }
    SignalSpy { id: emptySpy; target: empty; signalName: "sessionSelected" }

    function init() {
        button.currentIndex = 0
        spy.clear()
    }

    function test_shows_the_current_session_name() {
        compare(button.currentSessionName, "Hyprland")
    }

    function test_cycling_advances_and_reports_the_new_session() {
        button.cycle()
        compare(button.currentSessionName, "Niri")
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], 1)
    }

    function test_cycling_wraps_around() {
        button.cycle()
        button.cycle()
        compare(button.currentIndex, 0)
    }

    function test_is_a_capsule() {
        compare(button.radius, button.height / 2)
    }

    // The signal count is what makes this able to fail: with the guard removed,
    // `% 0` yields NaN, which coerces to 0 on an int property — the value it
    // already had, so asserting currentIndex alone would pass either way.
    function test_cycling_is_a_no_op_with_no_sessions() {
        compare(empty.sessionCount, 0)
        emptySpy.clear()
        empty.cycle()
        compare(empty.currentIndex, 0)
        compare(emptySpy.count, 0)
    }
}
```

`sddm/tests/tst_SystemButtons.qml`:

```qml
import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "SystemButtons"

    Palette { id: pal; cfg: ({}) }
    SystemButtons { id: buttons; theme: pal; iconFamily: "" }

    SignalSpy { id: shutdownSpy; target: buttons; signalName: "shutdownRequested" }
    SignalSpy { id: rebootSpy;   target: buttons; signalName: "rebootRequested" }
    SignalSpy { id: suspendSpy;  target: buttons; signalName: "suspendRequested" }

    function init() {
        shutdownSpy.clear()
        rebootSpy.clear()
        suspendSpy.clear()
    }

    // Power actions are reported as signals so Main.qml owns every call into
    // the sddm object - nothing here can power the machine off during a test.
    function test_requests_shutdown_without_calling_sddm() {
        buttons.requestShutdown()
        compare(shutdownSpy.count, 1)
        compare(rebootSpy.count, 0)
        compare(suspendSpy.count, 0)
    }

    function test_requests_reboot() {
        buttons.requestReboot()
        compare(rebootSpy.count, 1)
    }

    function test_requests_suspend() {
        buttons.requestSuspend()
        compare(suspendSpy.count, 1)
    }

    function test_is_a_capsule() {
        compare(buttons.radius, buttons.height / 2)
    }
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `SessionButton is not a type`, `SystemButtons is not a type`.

- [ ] **Step 3: Write SessionButton**

`sddm/themes/noctalia-sddm/Components/SessionButton.qml`:

```qml
import QtQuick 2.15
import QtQml 2.15

// Capsule showing the session that will be started, cycling on click.
Rectangle {
    id: root

    property var theme
    property string iconFamily: ""
    property var sessions
    property int currentIndex: 0

    signal sessionSelected(int index)

    // As in UserButton: sessionModel is a C++ model with no get().
    Instantiator {
        id: rows
        model: root.sessions
        delegate: QtObject {
            // As in UserButton: qualify the model reference, or qmllint flags
            // the unqualified lookup.
            required property var model

            readonly property string rowName:
                model.name !== undefined ? String(model.name) : ""
        }
    }

    readonly property int sessionCount: rows.count

    readonly property string currentSessionName: {
        if (currentIndex < 0 || currentIndex >= rows.count)
            return ""
        var r = rows.objectAt(currentIndex)
        return r ? r.rowName : ""
    }

    function cycle() {
        if (sessionCount === 0)
            return
        currentIndex = (currentIndex + 1) % sessionCount
        root.sessionSelected(currentIndex)
    }

    implicitWidth: content.width + 32
    implicitHeight: 40
    radius: height / 2
    color: theme ? theme.fill(theme.surfaceVariant) : Qt.rgba(0.106, 0.133, 0.294, 0.93)

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 8

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            name: "keyboard"
            iconFamily: root.iconFamily
            color: root.theme ? root.theme.onSurfaceVariant : "#afb0b6"
            size: 16
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.currentSessionName
            color: root.theme ? root.theme.onSurface : "#f2f2f3"
            font.family: root.theme ? root.theme.fontFamily : "sans-serif"
            font.pixelSize: 14
        }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.sessionCount > 1
            name: "chevron-down"
            iconFamily: root.iconFamily
            color: root.theme ? root.theme.onSurfaceVariant : "#afb0b6"
            size: 14
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.sessionCount > 1
        cursorShape: Qt.PointingHandCursor
        onClicked: root.cycle()
    }
}
```

- [ ] **Step 4: Write SystemButtons**

`sddm/themes/noctalia-sddm/Components/SystemButtons.qml`:

```qml
import QtQuick 2.15

// Shutdown / reboot / suspend, as a single capsule of icon buttons.
// Intent only - Main.qml decides what actually happens.
Rectangle {
    id: root

    property var theme
    property string iconFamily: ""

    signal shutdownRequested()
    signal rebootRequested()
    signal suspendRequested()

    function requestShutdown() { root.shutdownRequested() }
    function requestReboot()   { root.rebootRequested() }
    function requestSuspend()  { root.suspendRequested() }

    implicitWidth: row.width + 24
    implicitHeight: 40
    radius: height / 2
    color: theme ? theme.fill(theme.surfaceVariant) : Qt.rgba(0.106, 0.133, 0.294, 0.93)

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 4

        Repeater {
            model: [
                { "icon": "power",   "action": "shutdown" },
                { "icon": "refresh", "action": "reboot" },
                { "icon": "moon",    "action": "suspend" }
            ]

            Rectangle {
                width: 32
                height: 32
                radius: width / 2
                color: hover.containsMouse
                       ? (root.theme ? root.theme.hover : "#cf6ebb")
                       : "transparent"

                Icon {
                    anchors.centerIn: parent
                    name: modelData.icon
                    iconFamily: root.iconFamily
                    color: hover.containsMouse
                           ? (root.theme ? root.theme.onHover : "#181a25")
                           : (root.theme ? root.theme.onSurfaceVariant : "#afb0b6")
                    size: 17
                }

                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (modelData.action === "shutdown")     root.requestShutdown()
                        else if (modelData.action === "reboot")  root.requestReboot()
                        else                                     root.requestSuspend()
                    }
                }
            }
        }
    }
}
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS — 8 new tests across the two suites.

---

### Task 8: VirtualKeyboardButton

**Files:**
- Create: `sddm/themes/noctalia-sddm/Components/VirtualKeyboardButton.qml`
- Create: `sddm/tests/tst_VirtualKeyboardButton.qml`

**Interfaces:**
- Consumes: `Palette` (Task 1), `Icon` (Task 2).
- Produces: `VirtualKeyboardButton` — `property var theme`, `property string iconFamily`, `property bool active`, `signal toggled()`.

The `InputPanel` itself lives in `Main.qml` (Task 10): it must sit above everything else in the scene and is not meaningfully testable in isolation.

- [ ] **Step 1: Write the failing test**

`sddm/tests/tst_VirtualKeyboardButton.qml`:

```qml
import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "VirtualKeyboardButton"

    Palette { id: pal; cfg: ({}) }
    VirtualKeyboardButton { id: button; theme: pal; iconFamily: "" }
    SignalSpy { id: spy; target: button; signalName: "toggled" }

    function init() {
        button.active = false
        spy.clear()
    }

    function test_reports_a_toggle_request() {
        button.toggle()
        compare(spy.count, 1)
    }

    function test_indicates_the_active_state() {
        compare(button.indicatorVisible, false)
        button.active = true
        compare(button.indicatorVisible, true)
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `VirtualKeyboardButton is not a type`.

- [ ] **Step 3: Write the implementation**

`sddm/themes/noctalia-sddm/Components/VirtualKeyboardButton.qml`:

```qml
import QtQuick 2.15

// Toggles the on-screen keyboard. The panel itself lives in Main.qml.
Rectangle {
    id: root

    property var theme
    property string iconFamily: ""
    property bool active: false

    signal toggled()

    readonly property bool indicatorVisible: active

    function toggle() { root.toggled() }

    implicitWidth: 40
    implicitHeight: 40
    radius: height / 2
    color: theme
           ? theme.fill(active ? theme.primary : theme.surfaceVariant)
           : (active ? Qt.rgba(0.404, 0.478, 0.894, 0.93)
                     : Qt.rgba(0.106, 0.133, 0.294, 0.93))

    Icon {
        anchors.centerIn: parent
        name: "keyboard"
        iconFamily: root.iconFamily
        color: root.active
               ? (root.theme ? root.theme.onPrimary : "#181a25")
               : (root.theme ? root.theme.onSurfaceVariant : "#afb0b6")
        size: 18
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggle()
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS.

---

### Task 9: LoginForm

**Files:**
- Create: `sddm/themes/noctalia-sddm/Components/LoginForm.qml`
- Create: `sddm/tests/tst_LoginForm.qml`

**Interfaces:**
- Consumes: `Palette` (Task 1), `Icon` (Task 2), `Clock` (Task 3), `Input` (Task 4), `UserButton` (Task 6).
- Produces: `LoginForm` — `property var theme`, `property string iconFamily`, `property var users`, `property bool busy`, `property bool failed`, `signal loginRequested(string user, string password)`, `function reset()`.

- [ ] **Step 1: Write the failing test**

`sddm/tests/tst_LoginForm.qml`:

```qml
import QtQuick 2.15
import QtTest 1.15
import "../themes/noctalia-sddm/Components"

TestCase {
    name: "LoginForm"

    Palette { id: pal; cfg: ({}) }

    ListModel {
        id: users
        ListElement { name: "felix"; realName: "Felix" }
    }

    LoginForm { id: form; theme: pal; iconFamily: ""; users: users }
    SignalSpy { id: spy; target: form; signalName: "loginRequested" }

    function init() {
        form.reset()
        spy.clear()
    }

    // The form must never call sddm.login() itself - Main.qml owns that.
    function test_reports_the_selected_user_and_typed_password() {
        form.password = "hunter2"
        form.submit()
        compare(spy.count, 1)
        compare(spy.signalArguments[0][0], "felix")
        compare(spy.signalArguments[0][1], "hunter2")
    }

    function test_reset_clears_the_password_and_the_failure_state() {
        form.password = "hunter2"
        form.failed = true
        form.reset()
        compare(form.password, "")
        compare(form.failed, false)
    }

    function test_a_busy_form_does_not_submit_twice() {
        form.password = "hunter2"
        form.busy = true
        form.submit()
        compare(spy.count, 0)
        form.busy = false
    }
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `sddm/tests/run-tests.sh`
Expected: FAIL — `LoginForm is not a type`.

- [ ] **Step 3: Write the implementation**

`sddm/themes/noctalia-sddm/Components/LoginForm.qml`:

```qml
import QtQuick 2.15

// Clock, avatar, name, password - the centre column of the login screen.
// Reports intent only; Main.qml performs the actual login.
Column {
    id: root

    property var theme
    property string iconFamily: ""
    property var users
    property bool busy: false
    property bool failed: false
    property bool capsLock: false
    property alias password: passwordField.text

    signal loginRequested(string user, string password)

    function submit() {
        if (busy || password.length === 0)
            return
        root.loginRequested(userButton.currentUserName, password)
    }

    function reset() {
        passwordField.clear()
        root.failed = false
        root.busy = false
    }

    function focusPassword() {
        passwordField.forceFocus()
    }

    spacing: 40

    Clock {
        anchors.horizontalCenter: parent.horizontalCenter
        theme: root.theme
    }

    UserButton {
        id: userButton
        anchors.horizontalCenter: parent.horizontalCenter
        theme: root.theme
        iconFamily: root.iconFamily
        users: root.users
        onUserSelected: root.reset()
    }

    Input {
        id: passwordField
        anchors.horizontalCenter: parent.horizontalCenter
        theme: root.theme
        iconFamily: root.iconFamily
        busy: root.busy
        failed: root.failed
        capsLock: root.capsLock
        onAccepted: root.submit()
    }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `sddm/tests/run-tests.sh`
Expected: PASS.

---

### Task 10: Main.qml, metadata.desktop and the default palette

This is the first task that produces a **runnable theme**. `Main.qml` is the only file allowed to touch greeter globals.

**Files:**
- Create: `sddm/themes/noctalia-sddm/Main.qml`
- Create: `sddm/themes/noctalia-sddm/metadata.desktop`
- Create: `sddm/themes/noctalia-sddm/Themes/default.conf`
- Modify: `sddm/tests/run-tests.sh` (restore `Main.qml` to the lint line)

**Interfaces:**
- Consumes: every component from Tasks 1–9.
- Produces: a loadable SDDM theme.

- [ ] **Step 1: Write the default palette**

`sddm/themes/noctalia-sddm/Themes/default.conf` — the no-Noctalia fallback, seeded into `/var/lib/sddm-noctalia/theme.conf` at install time. Values mirror `noctalia/colors.json`:

```ini
[General]
mPrimary=#677ae4
mOnPrimary=#181a25
mSecondary=#875cd6
mOnSecondary=#181a25
mTertiary=#cf6ebb
mOnTertiary=#181a25
mError=#fd4663
mOnError=#181a25
mSurface=#10142d
mOnSurface=#f2f2f3
mSurfaceVariant=#1b224b
mOnSurfaceVariant=#afb0b6
mOutline=#5f6273
mShadow=#10142d
mHover=#cf6ebb
mOnHover=#181a25

background=/var/lib/sddm-noctalia/wallpaper
radius=12
backgroundOpacity=0.93
blurRadius=48
dimOpacity=0.45
fontFamily=sans-serif
clockFormat=HH:mm
dateFormat=dddd, d MMMM
```

- [ ] **Step 2: Write the theme manifest**

`sddm/themes/noctalia-sddm/metadata.desktop`:

```ini
[SddmGreeterTheme]
Name=noctalia-sddm
Description=Noctalia-matched login screen; colours and wallpaper follow the desktop
Author=Valkama
License=MIT
Type=sddm-theme
Version=1.0
Screenshot=Previews/noctalia.png
MainScript=Main.qml
ConfigFile=Themes/noctalia.conf
Theme-Id=noctalia-sddm
Theme-API=2.0
QtVersion=6
```

`ConfigFile` points at the symlink created by `setup.sh` in Task 13. Until then the file is absent, sddm logs `Loaded empty theme configuration`, and the theme renders on `Palette`'s built-in defaults — which is exactly the fallback behaviour Task 1 tested.

- [ ] **Step 3: Write Main.qml**

`sddm/themes/noctalia-sddm/Main.qml`:

```qml
import QtQuick 2.15
import QtQuick.VirtualKeyboard 2.15
import "Components"

// The only file that touches the greeter's globals: config, sddm, userModel,
// sessionModel and keyboard. Everything below receives plain properties and
// reports intent through signals, which is what makes the components testable
// outside the greeter.
//
// SDDM instantiates this once PER SCREEN, so the background paints everywhere
// but the login form is rendered only on the primary screen.
Rectangle {
    id: root

    width: 1920
    height: 1080
    color: themePalette.surface

    readonly property bool isPrimary:
        typeof primaryScreen === "undefined" ? true : primaryScreen

    // One of this machine's outputs is portrait (1440x2560), so nothing may be
    // sized against a landscape assumption. Everything scales off the shorter
    // edge, clamped so a large screen does not produce a comically large clock.
    readonly property real shortEdge: Math.min(width, height)
    readonly property real uiScale: Math.max(0.7, Math.min(1.3, shortEdge / 1080))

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

    Background {
        anchors.fill: parent
        theme: themePalette
        source: theme.background
    }

    LoginForm {
        id: form
        visible: root.isPrimary
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -40 * root.uiScale
        scale: root.uiScale
        theme: themePalette
        iconFamily: root.iconFamily
        users: typeof userModel !== "undefined" ? userModel : null
        capsLock: typeof keyboard !== "undefined" ? keyboard.capsLock : false

        onLoginRequested: function (user, password) {
            form.busy = true
            sddm.login(user, password, sessionButton.currentIndex)
        }
    }

    SessionButton {
        id: sessionButton
        visible: root.isPrimary
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 32
        theme: themePalette
        iconFamily: root.iconFamily
        sessions: typeof sessionModel !== "undefined" ? sessionModel : null
        currentIndex: typeof sessionModel !== "undefined" ? sessionModel.lastIndex : 0
    }

    Row {
        visible: root.isPrimary
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 32
        spacing: 12

        VirtualKeyboardButton {
            id: keyboardButton
            theme: themePalette
            iconFamily: root.iconFamily
            active: inputPanel.active
            onToggled: inputPanel.active = !inputPanel.active
        }

        SystemButtons {
            theme: themePalette
            iconFamily: root.iconFamily
            onShutdownRequested: sddm.powerOff()
            onRebootRequested: sddm.reboot()
            onSuspendRequested: sddm.suspend()
        }
    }

    InputPanel {
        id: inputPanel
        property bool active: false
        anchors.left: parent.left
        anchors.right: parent.right
        y: active ? parent.height - height : parent.height
        visible: root.isPrimary && y < parent.height

        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
    }

    Connections {
        target: typeof sddm !== "undefined" ? sddm : null

        function onLoginSucceeded() {
            form.busy = false
        }

        function onLoginFailed() {
            form.busy = false
            form.failed = true
            form.password = ""
            form.focusPassword()
        }
    }

    Component.onCompleted: form.focusPassword()
}
```

- [ ] **Step 4: Restore Main.qml to the lint line**

In `sddm/tests/run-tests.sh`, the lint command must read:

```bash
"$QT6_BIN/qmllint" "$THEME_DIR"/Components/*.qml "$THEME_DIR/Main.qml"
```

- [ ] **Step 5: Run the unit tests**

Run: `sddm/tests/run-tests.sh`
Expected: PASS, and `qmllint` clean on `Main.qml`.

`qmllint` may warn about `config`, `sddm`, `userModel`, `sessionModel`, `primaryScreen` and `keyboard` being unqualified — they are injected by the greeter and cannot be resolved statically. These specific warnings are expected. Any *other* warning is a real defect and must be fixed.

- [ ] **Step 6: Smoke-test the real greeter**

```bash
QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_LOGGING_RULES="qml=true;js=true;default=true" \
  timeout 20 sddm-greeter-qt6 --test-mode \
  --theme sddm/themes/noctalia-sddm 2>&1 | grep -aiE "error|warning|qml:"
```

Expected: a window renders showing the clock, avatar, password pill, session capsule and power capsule over a dimmed background. No QML errors. The wallpaper will be the shipped fallback until Task 12 wires Noctalia up.

The log will show one `Adding view for "<connector>"` line per output. Check **both** views: this machine has a 2560x1440 landscape output and a 1440x2560 **portrait** one, and the form must fit inside the portrait screen without clipping or overflowing its width. The session capsule (bottom left) and power capsule (bottom right) must not overlap on the narrow screen.

Test mode does not exercise PAM — do not attempt to log in here.

---

### Task 11: Theme packaging

**Files:**
- Create: `sddm/themes/noctalia-sddm/README.md`
- Create: `sddm/themes/noctalia-sddm/LICENSE`
- Create: `sddm/themes/noctalia-sddm/Backgrounds/fallback.jpg`
- Create: `sddm/themes/noctalia-sddm/Previews/noctalia.png`
- Create: `sddm/themes/noctalia-sddm/Fonts/.gitkeep`

- [ ] **Step 1: Add the fallback background**

Copy any wallpaper from `~/Pictures/Wallpapers` and downscale it — this file ships with the theme and only ever appears when the real wallpaper is missing, so it should be small:

```bash
mkdir -p sddm/themes/noctalia-sddm/Backgrounds
W=$(find ~/Pictures/Wallpapers -maxdepth 1 -type f \( -name '*.jpg' -o -name '*.png' \) | head -1)
if command -v magick >/dev/null; then
    magick "$W" -resize 1920x1080^ -quality 82 sddm/themes/noctalia-sddm/Backgrounds/fallback.jpg
else
    cp "$W" sddm/themes/noctalia-sddm/Backgrounds/fallback.jpg
fi
```

Verify it is a real image and note its size — if the copy path was taken and the file is over ~3 MB, install ImageMagick and redo the resize:

```bash
file sddm/themes/noctalia-sddm/Backgrounds/fallback.jpg
du -h sddm/themes/noctalia-sddm/Backgrounds/fallback.jpg
```

- [ ] **Step 2: Capture the preview screenshot**

Run the greeter in test mode (as in Task 10 Step 6), then with it on screen:

```bash
mkdir -p sddm/themes/noctalia-sddm/Previews
grim -g "$(hyprctl clients -j | python3 -c 'import json,sys; c=[x for x in json.load(sys.stdin) if "sddm" in x["class"].lower() or "greeter" in x["title"].lower()][0]; print(f"{c[\"at\"][0]},{c[\"at\"][1]} {c[\"size\"][0]}x{c[\"size\"][1]}")')" \
  sddm/themes/noctalia-sddm/Previews/noctalia.png
```

If the window cannot be located automatically, use `grim -g "$(slurp)"` and select it by hand.

- [ ] **Step 3: Add the font directory placeholder**

The Tabler font is copied in at install time from `/usr/share/noctalia/`, not tracked in the repo — it belongs to Noctalia and would otherwise be duplicated in git:

```bash
mkdir -p sddm/themes/noctalia-sddm/Fonts
touch sddm/themes/noctalia-sddm/Fonts/.gitkeep
```

- [ ] **Step 4: Write the LICENSE**

`sddm/themes/noctalia-sddm/LICENSE` — MIT, holder `Valkama`, year 2026. Use the standard MIT text verbatim.

- [ ] **Step 5: Write the README**

`sddm/themes/noctalia-sddm/README.md` must cover, as a standalone theme readme:
- what the theme is and a screenshot reference to `Previews/noctalia.png`
- requirements: SDDM ≥ 0.20, Qt 6, `qt6-declarative`, `qt6-svg`, `qt6-virtualkeyboard`
- install: `sudo ./setup.sh`
- how the Noctalia integration works: the `Themes/noctalia.conf` symlink into `/var/lib/sddm-noctalia/`, written by Noctalia's template engine and the `wallpaper_changed` hook
- how to use it **without** Noctalia: point `ConfigFile` at `Themes/default.conf` in `metadata.desktop`
- the full key table from the spec's "Generated config schema" section
- credit: Tabler Icons (MIT) via Noctalia

- [ ] **Step 6: Verify the package**

```bash
sddm/tests/run-tests.sh
file sddm/themes/noctalia-sddm/Previews/noctalia.png
ls -la sddm/themes/noctalia-sddm/
```

Expected: tests pass; the preview is a real PNG; every file listed in the plan's File Structure exists except `Themes/noctalia.conf` (created by `setup.sh`) and `Fonts/noctalia-tabler.ttf` (copied by `setup.sh`).

---

### Task 12: Noctalia integration

Makes the theme actually follow the desktop.

**Files:**
- Create: `noctalia/templates/sddm-theme.conf`
- Create: `noctalia/hooks/sddm-wallpaper.sh`
- Modify: `noctalia/theme.toml`
- Modify: `noctalia/hooks.toml`

- [ ] **Step 1: Write the colour template**

`noctalia/templates/sddm-theme.conf`. Noctalia uses `{{ }}` for expressions — **not** Tera/matugen syntax. `hover` and `on_hover` are documented aliases for `surface_container_high` and `on_surface`:

```ini
# GENERATED BY NOCTALIA - DO NOT EDIT.
# Source: ~/.config/noctalia/templates/sddm-theme.conf
# Consumed by: /usr/share/sddm/themes/noctalia-sddm (via Themes/noctalia.conf)
[General]
mPrimary={{ colors.primary.default.hex }}
mOnPrimary={{ colors.on_primary.default.hex }}
mSecondary={{ colors.secondary.default.hex }}
mOnSecondary={{ colors.on_secondary.default.hex }}
mTertiary={{ colors.tertiary.default.hex }}
mOnTertiary={{ colors.on_tertiary.default.hex }}
mError={{ colors.error.default.hex }}
mOnError={{ colors.on_error.default.hex }}
mSurface={{ colors.surface.default.hex }}
mOnSurface={{ colors.on_surface.default.hex }}
mSurfaceVariant={{ colors.surface_variant.default.hex }}
mOnSurfaceVariant={{ colors.on_surface_variant.default.hex }}
mOutline={{ colors.outline.default.hex }}
mShadow={{ colors.shadow.default.hex }}
mHover={{ colors.hover.default.hex }}
mOnHover={{ colors.on_hover.default.hex }}

background=/var/lib/sddm-noctalia/wallpaper
radius=12
backgroundOpacity=0.93
blurRadius=48
dimOpacity=0.45
fontFamily=sans-serif
clockFormat=HH:mm
dateFormat=dddd, d MMMM
```

- [ ] **Step 2: Write the wallpaper hook**

`noctalia/hooks/sddm-wallpaper.sh`:

```bash
#!/usr/bin/env bash
# Publish the current wallpaper where the SDDM greeter can read it.
#
# The greeter runs as the `sddm` user and cannot traverse $HOME (mode 700), so
# the image has to be copied out rather than linked. /var/lib/sddm-noctalia is
# created by the theme's setup.sh and owned by this user, so no privilege is
# needed here.
#
# Fired by Noctalia's `wallpaper_changed` hook, which sets
# NOCTALIA_WALLPAPER_PATH. With per-connector wallpapers the hook fires once per
# connector and the last one wins - SDDM shows one wallpaper on every screen.
set -euo pipefail

readonly DEST_DIR=/var/lib/sddm-noctalia
readonly DEST="$DEST_DIR/wallpaper"

# Not an error: the theme simply is not installed on this machine.
[[ -d "$DEST_DIR" ]] || exit 0
[[ -w "$DEST_DIR" ]] || exit 0

src="${NOCTALIA_WALLPAPER_PATH:-}"
[[ -n "$src" && -r "$src" ]] || exit 0

# Written to a temp file in the same directory, then renamed, so the greeter
# never reads a half-copied image.
tmp="$(mktemp "$DEST_DIR/.wallpaper.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
cp -- "$src" "$tmp"
chmod 644 "$tmp"
mv -- "$tmp" "$DEST"
trap - EXIT
```

Then `chmod +x noctalia/hooks/sddm-wallpaper.sh`.

- [ ] **Step 3: Register the template**

Append to `noctalia/theme.toml`:

```toml
# Renders the live palette into the INI that the SDDM theme reads through its
# Themes/noctalia.conf symlink. No post_hook: the greeter reads the file fresh
# at every login, so there is nothing to reload.
[theme.templates.user.sddm]
input_path  = "$XDG_CONFIG_HOME/noctalia/templates/sddm-theme.conf"
output_path = "/var/lib/sddm-noctalia/theme.conf"
```

- [ ] **Step 4: Register the hook**

In `noctalia/hooks.toml`, add inside the existing `[hooks]` table:

```toml
# Publish the wallpaper for the SDDM greeter, which cannot read $HOME.
wallpaper_changed = "~/.config/noctalia/hooks/sddm-wallpaper.sh"
```

- [ ] **Step 5: Verify the config still parses**

```bash
noctalia config validate
bash -n noctalia/hooks/sddm-wallpaper.sh
```

Expected: both silent/zero-exit. If `shellcheck` is installed, also run `shellcheck noctalia/hooks/sddm-wallpaper.sh`.

- [ ] **Step 6: Verify the template renders**

This cannot fully succeed until `setup.sh` (Task 13) creates `/var/lib/sddm-noctalia/`. Confirm the template's *syntax* is accepted by rendering it to a scratch path:

```bash
noctalia theme --list-templates | grep -i sddm
```

Expected: the `sddm` user template is listed. Full end-to-end rendering is verified in Task 15.

---

### Task 13: setup.sh

**Files:**
- Create: `sddm/themes/noctalia-sddm/setup.sh`

- [ ] **Step 1: Write the installer**

`sddm/themes/noctalia-sddm/setup.sh`:

```bash
#!/usr/bin/env bash
# Install the noctalia-sddm greeter theme.
#
#   sudo ./setup.sh            install
#   sudo ./setup.sh --check    report what would change, touch nothing
#
# Idempotent. The theme is COPIED into /usr/share rather than symlinked from the
# dotfiles repo: the greeter runs as the `sddm` user and cannot traverse $HOME.
#
# The split matters. Everything under /usr/share stays root-owned and read-only,
# so nothing the desktop user can write is ever executed as the sddm user. Only
# data - the palette and the wallpaper - lives in the user-owned
# /var/lib/sddm-noctalia, reached through a root-owned symlink.
set -euo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SOURCE_DIR
readonly THEME_NAME=noctalia-sddm
readonly THEME_DIR="/usr/share/sddm/themes/$THEME_NAME"
readonly DATA_DIR=/var/lib/sddm-noctalia
readonly FACES_DIR=/usr/share/sddm/faces
readonly TABLER_SRC=/usr/share/noctalia/assets/fonts/noctalia-tabler.ttf
readonly TABLER_LICENSE=/usr/share/noctalia/assets/fonts/tabler-icons-license.txt
readonly SDDM_CONF=/etc/sddm.conf.d/10-noctalia.conf

CHECK_ONLY=0
[[ "${1:-}" == "--check" ]] && CHECK_ONLY=1

log()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

run() {
    if (( CHECK_ONLY )); then
        printf '   would run: %s\n' "$*"
    else
        "$@"
    fi
}

# The user who will own the data directory: the human behind sudo, not root.
target_user() {
    if [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != "root" ]]; then
        printf '%s' "$SUDO_USER"
    else
        die "run with sudo from your normal user; cannot tell who should own $DATA_DIR"
    fi
}

preflight() {
    [[ $EUID -eq 0 ]] || die "must run as root: sudo $0"
    command -v sddm >/dev/null || die "sddm is not installed"
    [[ -f "$SOURCE_DIR/Main.qml" ]] || die "run this from inside the theme directory"
}

install_theme() {
    log "installing theme to $THEME_DIR"
    run install -d -m 755 "$THEME_DIR"

    local rel
    while IFS= read -r -d '' rel; do
        rel="${rel#"$SOURCE_DIR"/}"
        # Themes/noctalia.conf is a symlink created below, never a copied file.
        [[ "$rel" == "Themes/noctalia.conf" ]] && continue
        run install -Dm644 "$SOURCE_DIR/$rel" "$THEME_DIR/$rel"
    done < <(find "$SOURCE_DIR" -type f \
                  -not -name 'setup.sh' \
                  -not -name '.gitkeep' \
                  -print0)

    run install -Dm755 "$SOURCE_DIR/setup.sh" "$THEME_DIR/setup.sh"
}

install_font() {
    if [[ ! -r "$TABLER_SRC" ]]; then
        warn "Noctalia's Tabler font not found at $TABLER_SRC"
        warn "  icons will fall back to Unicode glyphs; install noctalia to fix"
        return
    fi
    log "installing the Tabler icon font"
    run install -Dm644 "$TABLER_SRC" "$THEME_DIR/Fonts/noctalia-tabler.ttf"
    [[ -r "$TABLER_LICENSE" ]] && \
        run install -Dm644 "$TABLER_LICENSE" "$THEME_DIR/Fonts/tabler-icons-license.txt"
}

setup_data_dir() {
    local user
    user="$(target_user)"

    log "creating $DATA_DIR owned by $user"
    run install -d -o "$user" -g "$user" -m 755 "$DATA_DIR"

    # Seed a palette so the first boot has colours before Noctalia ever renders.
    if [[ ! -e "$DATA_DIR/theme.conf" ]]; then
        log "seeding the palette from Themes/default.conf"
        run install -o "$user" -g "$user" -m 644 \
            "$SOURCE_DIR/Themes/default.conf" "$DATA_DIR/theme.conf"
    else
        log "palette already present; leaving it alone"
    fi

    log "linking Themes/noctalia.conf -> $DATA_DIR/theme.conf"
    run ln -sfn "$DATA_DIR/theme.conf" "$THEME_DIR/Themes/noctalia.conf"
}

seed_avatar() {
    local user avatar shell_toml
    user="$(target_user)"
    shell_toml="/home/$user/.config/noctalia/shell.toml"

    [[ -r "$shell_toml" ]] || { warn "no $shell_toml; skipping avatar"; return; }

    avatar="$(sed -n 's/^ *avatar_path *= *"\([^"]*\)".*/\1/p' "$shell_toml" | head -1)"
    [[ -n "$avatar" ]] || { log "no avatar_path set; skipping avatar"; return; }
    avatar="${avatar/#\~//home/$user}"

    if [[ ! -r "$avatar" ]]; then
        warn "avatar_path points at $avatar, which is not readable; skipping"
        return
    fi

    # shell.toml can point at a non-image; installing that would give the
    # greeter a broken face icon rather than the intended fallback.
    if ! file --mime-type -b "$avatar" | grep -q '^image/'; then
        warn "avatar_path points at $avatar, which is not an image"
        warn "  ($(file -b "$avatar")) - skipping; point avatar_path at a real image"
        return
    fi

    log "seeding $FACES_DIR/$user.face.icon"
    run install -Dm644 "$avatar" "$FACES_DIR/$user.face.icon"
}

select_theme() {
    log "selecting $THEME_NAME in $SDDM_CONF"
    if (( CHECK_ONLY )); then
        printf '   would write: %s\n' "$SDDM_CONF"
        return
    fi
    install -d -m 755 "$(dirname "$SDDM_CONF")"
    cat > "$SDDM_CONF" <<EOF
# Written by the noctalia-sddm theme's setup.sh.
[Theme]
Current=$THEME_NAME
EOF
}

verify() {
    local failures=0
    [[ -f "$THEME_DIR/Main.qml" ]]              || { warn "Main.qml missing"; failures=1; }
    [[ -L "$THEME_DIR/Themes/noctalia.conf" ]]  || { warn "config symlink missing"; failures=1; }
    [[ -r "$THEME_DIR/Themes/noctalia.conf" ]]  || { warn "config symlink dangles"; failures=1; }
    [[ -d "$DATA_DIR" ]]                        || { warn "$DATA_DIR missing"; failures=1; }
    (( failures == 0 )) || die "verification failed"
    log "verified"
}

main() {
    preflight
    install_theme
    install_font
    setup_data_dir
    seed_avatar
    select_theme
    (( CHECK_ONLY )) || verify

    log "done."
    if (( CHECK_ONLY )); then
        log "this was --check; nothing was modified"
    else
        log "test it without logging out:"
        log "  QT_ASSUME_STDERR_HAS_CONSOLE=1 sddm-greeter-qt6 --test-mode --theme $THEME_DIR"
    fi
}

main "$@"
```

Then `chmod +x sddm/themes/noctalia-sddm/setup.sh`.

- [ ] **Step 2: Syntax-check it**

```bash
bash -n sddm/themes/noctalia-sddm/setup.sh
```

Expected: silent.

- [ ] **Step 3: Dry-run it**

```bash
sudo sddm/themes/noctalia-sddm/setup.sh --check
```

Expected: a list of `would run:` lines and no filesystem changes. Confirm nothing was created:

```bash
ls /var/lib/sddm-noctalia 2>&1
```

Expected: `No such file or directory`.

- [ ] **Step 4: Install for real**

```bash
sudo sddm/themes/noctalia-sddm/setup.sh
```

Expected: ends with `verified` and `done.`. It will warn that `avatar_path` is not an image — that is the known open item from the spec, not a failure.

- [ ] **Step 5: Verify the permission split**

```bash
ls -ld /usr/share/sddm/themes/noctalia-sddm /var/lib/sddm-noctalia
ls -l  /usr/share/sddm/themes/noctalia-sddm/Themes/
sudo -u sddm test -r /var/lib/sddm-noctalia/theme.conf && echo "sddm CAN read the palette"
```

Expected: the theme dir is `root root`; the data dir is your user; `Themes/noctalia.conf` is a symlink to `/var/lib/sddm-noctalia/theme.conf`; and the `sddm` user can read the palette. **No file under `/usr/share/sddm/themes/noctalia-sddm/` may be user-writable** — if any is, the code/data split is broken and must be fixed before continuing.

- [ ] **Step 6: Run the greeter against the installed theme**

```bash
QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_LOGGING_RULES="qml=true;js=true;default=true" \
  timeout 20 sddm-greeter-qt6 --test-mode \
  --theme /usr/share/sddm/themes/noctalia-sddm 2>&1 | grep -aiE "error|Loading theme|empty theme"
```

Expected: `Loading theme configuration from ".../Themes/noctalia.conf"` and no errors.

---

### Task 14: install.sh and .gitignore integration

**Files:**
- Modify: `install.sh`
- Modify: `.gitignore`

- [ ] **Step 1: Track the new directory**

In `.gitignore`, add `!sddm/**` alongside the other allowlist entries, and add the generated font to the ignore list at the bottom:

```
!sddm/**
```

and, in the "Dynamically generated" block:

```
# Copied in from /usr/share/noctalia at install time, not ours to track
sddm/themes/noctalia-sddm/Fonts/noctalia-tabler.ttf
sddm/themes/noctalia-sddm/Fonts/tabler-icons-license.txt
```

Verify:

```bash
git status --short sddm/ | head -20
git check-ignore -v sddm/themes/noctalia-sddm/Main.qml || echo "Main.qml is tracked - correct"
```

- [ ] **Step 2: Add the packages**

In `install.sh`, add to the `PACKAGES` array with comments matching the existing style:

```bash
    sddm                         # display manager, noctalia-sddm theme
    qt6-svg                      # SVG rendering in the greeter
    qt6-virtualkeyboard          # on-screen keyboard at the login screen
    shellcheck                   # shell lint, used by verify()
```

`shellcheck` is currently missing, which is why `verify()` silently skips shell linting today.

- [ ] **Step 3: Add sddm to the managed directories**

```bash
readonly MANAGED_DIRS=(hypr noctalia kitty yazi atuin nvim MangoHud sddm)
```

- [ ] **Step 4: Add setup_sddm()**

Insert after `enable_services()`, before `render_theme()`:

```bash
#--- SDDM theme -------------------------------------------------------------

setup_sddm() {
    local setup="$CONFIG_HOME/sddm/themes/noctalia-sddm/setup.sh"

    if [[ ! -x "$setup" ]]; then
        warn "no SDDM theme installer at $setup; skipping"
        return
    fi

    # The theme's own setup.sh is the single implementation; this is just the
    # caller. It needs root to write /usr/share and /var/lib.
    log "installing the noctalia-sddm greeter theme"
    if (( CHECK_ONLY )); then
        sudo "$setup" --check
    else
        sudo "$setup"
    fi
}
```

And call it from `main()` between `enable_services` and `render_theme`:

```bash
    enable_services
    setup_sddm
    render_theme
```

- [ ] **Step 5: Extend the lint sweep**

In `verify()`, replace the shellcheck block's `find` so it covers the new scripts:

```bash
    if command -v shellcheck >/dev/null; then
        log "validating shell scripts"
        while IFS= read -r -d '' file; do
            if ! shellcheck "$file" >/dev/null 2>&1; then
                warn "  shellcheck failed: $file"
                failures=$(( failures + 1 ))
            fi
        done < <(find "$CONFIG_HOME/hypr/scripts" "$CONFIG_HOME/noctalia/hooks" \
                      "$CONFIG_HOME/sddm" -name '*.sh' -print0 2>/dev/null)
    else
        warn "shellcheck not installed; skipping shell lint"
    fi
```

And add a QML validation block after it:

```bash
    if [[ -x "$CONFIG_HOME/sddm/tests/run-tests.sh" ]]; then
        log "validating the SDDM theme"
        if ! "$CONFIG_HOME/sddm/tests/run-tests.sh" >/dev/null 2>&1; then
            warn "  SDDM theme tests failed"
            failures=$(( failures + 1 ))
        fi
    fi
```

- [ ] **Step 6: Verify**

```bash
bash -n install.sh
./install.sh --check
```

Expected: `--check` reports the SDDM step and changes nothing. Then, with shellcheck installed:

```bash
sudo pacman -S --needed --noconfirm shellcheck
shellcheck install.sh sddm/themes/noctalia-sddm/setup.sh \
           sddm/tests/run-tests.sh noctalia/hooks/sddm-wallpaper.sh
```

Expected: clean. Fix anything it reports.

---

### Task 15: End-to-end verification

Proves the whole pipeline, not just the pieces.

**Files:** none — this task only verifies.

- [ ] **Step 1: Render the palette from the live wallpaper**

```bash
noctalia msg templates-apply
cat /var/lib/sddm-noctalia/theme.conf
```

Expected: the file contains real hex colours derived from the current wallpaper — **not** the seeded `default.conf` values. If it is unchanged, the `[theme.templates.user.sddm]` entry from Task 12 is not being picked up.

- [ ] **Step 2: Verify ownership survived the render**

```bash
ls -l /var/lib/sddm-noctalia/theme.conf
```

Expected: still owned by your user, mode 644. If Noctalia's write changed the owner or mode, the next wallpaper change would fail.

- [ ] **Step 3: Change the wallpaper and confirm both halves follow**

Change the wallpaper through Noctalia, then:

```bash
ls -l /var/lib/sddm-noctalia/wallpaper
file /var/lib/sddm-noctalia/wallpaper
grep mSurface /var/lib/sddm-noctalia/theme.conf
```

Expected: the wallpaper file is a real image with a fresh mtime, and `mSurface` reflects the new wallpaper's palette. This is the whole point of the feature — if only one of the two updates, the hook or the template entry is wrong.

- [ ] **Step 4: Confirm the greeter shows the change**

```bash
QT_ASSUME_STDERR_HAS_CONSOLE=1 timeout 20 sddm-greeter-qt6 --test-mode \
  --theme /usr/share/sddm/themes/noctalia-sddm
```

Expected: the greeter renders with the new wallpaper, blurred and dimmed, and UI colours drawn from it.

- [ ] **Step 5: Exercise the fallback paths**

```bash
mv /var/lib/sddm-noctalia/wallpaper /var/lib/sddm-noctalia/wallpaper.bak
QT_ASSUME_STDERR_HAS_CONSOLE=1 timeout 15 sddm-greeter-qt6 --test-mode \
  --theme /usr/share/sddm/themes/noctalia-sddm
mv /var/lib/sddm-noctalia/wallpaper.bak /var/lib/sddm-noctalia/wallpaper

mv /var/lib/sddm-noctalia/theme.conf /var/lib/sddm-noctalia/theme.conf.bak
QT_ASSUME_STDERR_HAS_CONSOLE=1 timeout 15 sddm-greeter-qt6 --test-mode \
  --theme /usr/share/sddm/themes/noctalia-sddm
mv /var/lib/sddm-noctalia/theme.conf.bak /var/lib/sddm-noctalia/theme.conf
```

Expected: the first renders the shipped fallback wallpaper; the second renders the built-in default palette with a dangling symlink. **Neither may render a black or empty screen** — these are the states a real user would hit after a failed update, and a broken login screen locks them out.

- [ ] **Step 6: Full repo verification**

```bash
./install.sh --check
sddm/tests/run-tests.sh
noctalia config validate
```

Expected: all clean.

- [ ] **Step 7: Real login**

Log out and log back in through the actual greeter. This is the only step that exercises PAM, the session picker against real sessions, and the power buttons.

Check before starting: `sddm-astronaut-theme` is still installed, so recovery from a broken greeter is `sudo sed -i 's/Current=.*/Current=sddm-astronaut-theme/' /etc/sddm.conf.d/10-noctalia.conf` from a TTY (`Ctrl+Alt+F2`).

Verify: the password field has focus on arrival; a wrong password shows the error outline and clears; the session picker lists real sessions and starts the chosen one; the virtual keyboard toggle opens the panel.
