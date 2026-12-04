# Noctalia SDDM Theme — Spec

> **Superseded in part (2026-08-29).** Mid-implementation the design was
> deliberately simplified: the avatar/user-picker was replaced by a plain
> username text field (astronaut-style), and the per-component task breakdown was
> abandoned in favour of building the screen directly. What still holds: the
> `Themes/noctalia.conf` symlink into `/var/lib/sddm-noctalia`, the colours-via-
> template / wallpaper-via-hook split, the ownership model, and the probed facts
> in "Verified environment". An `uninstall.sh` was added, which this spec did not
> cover. See `sddm/themes/noctalia-sddm/README.md` for what was actually built.


**Date:** 2026-08-29
**Repo:** `~/.config` (dotfiles, tracked with an allowlist `.gitignore`)

## Goal

Build an SDDM greeter theme that reads as the same product as the Noctalia
desktop — clean, rounded, capsule-shaped, wallpaper-driven — and that re-themes
itself automatically whenever Noctalia changes the wallpaper or palette, with no
password prompt and no manual sync step.

## Verified environment

Everything below was checked against the live machine on 2026-08-29. Items
marked **probed** were confirmed by running the real binaries, not inferred.

| Fact | Value |
|------|-------|
| SDDM | `0.21.0-7`, greeter binary `sddm-greeter-qt6` |
| Current theme | `sddm-astronaut-theme` (`/etc/sddm.conf.d/` has only `virtualkbd.conf`) |
| Qt | `qt6-declarative`, `qt6-5compat`, `qt6-svg`, `qt6-virtualkeyboard` all `6.11.2-1` |
| `QtQuick.Effects` (`MultiEffect`) | present — **probed**, instantiates and blurs |
| Default `ThemeDir` | `/usr/share/sddm/themes` (`/usr/lib/sddm/sddm.conf.d/default.conf`) |
| `accountsservice` | **not installed** — avatars must come from SDDM's `FacesDir` |
| Noctalia | v5, template engine with `[theme.templates.user.*]` entries |
| Noctalia Tabler icon font | `/usr/share/noctalia/assets/fonts/noctalia-tabler.ttf` + `tabler.json` codepoint map |
| Noctalia docs | `~/Documents/noctalia-docs` (git) |
| Reference theme | `sddm-astronaut-theme` installed locally; structure read from disk |

### Probe results

These four facts decide the architecture and were each verified by running the
real thing:

| # | Question | Result |
|---|----------|--------|
| P1 | Does sddm follow a **symlinked** `ConfigFile`? | **Yes.** `ConfigFile=Themes/noctalia.conf` as a symlink to a file outside the theme dir loads: `Loading theme configuration from ".../Themes/noctalia.conf"`, and `config.mSurface` reached QML as `#10142d`. |
| P2 | What happens to keys absent from the config? | `config.<missing>` is `undefined` — so `config.x \|\| default` fallbacks work, and a theme with no generated config still renders. |
| P3 | Does Qt load an image from an **extension-less** file? | **Yes.** A `.png` copied to a file named `wallpaper` loaded as `4096x2732` via content sniffing. The wallpaper copy needs no extension bookkeeping. |
| P4 | Is `Main.qml` instantiated once, or once per screen? | **Once per screen** (the probe logged twice on a two-output setup). The login form must render on the primary screen only. |

### Constraints discovered

- **C1 — The greeter cannot read `$HOME`.** SDDM's greeter runs as the `sddm`
  user; `/home/felix` is mode 700. Nothing under `~/.config` is reachable, so
  generated colors, the wallpaper, and the avatar must be published outside it.
- **C2 — `felix` cannot write `/usr/share`.** So no path satisfies both sides
  without a one-time privileged step that creates a user-owned drop location.
- **C3 — Qt6 blocks `XMLHttpRequest` on local files** by default
  (`QML_XHR_ALLOW_FILE_READ` gates it; the binary carries the message
  `XMLHttpRequest: Using GET on a local file is disabled by default`). QML
  cannot read a generated JSON file without an env-var drop-in.
- **C4 — sddm 0.21 has no `theme.conf.user`.** It reads exactly one config, the
  `ConfigFile` named in `metadata.desktop`. There is no override layer.
- **C5 — Greeter logging is invisible by default.** Both `sddm-greeter-qt6` and
  `qml6` print nothing until `QT_ASSUME_STDERR_HAS_CONSOLE=1` is set (plus
  `QT_LOGGING_RULES` for `console.log`). This matters for the dev loop.

C3 and C4 together rule out the obvious "write JSON, parse it in QML" approach.
P1 is what makes the chosen design work.

## Decisions

Confirmed with the user before planning.

- **D-1 — Lock-screen twin layout.** Large clock and date, avatar and username,
  a rounded password pill, and capsule rows for the session picker and power
  actions. Mirrors Noctalia's lock screen rather than inventing a login look.
- **D-2 — User-owned data directory at `/var/lib/sddm-noctalia/`.** Created once
  as root, chowned to the user. Holds **data only** — never QML. The theme's
  code stays root-owned and read-only, so nothing the user can write is ever
  executed as the `sddm` user.
- **D-3 — Dim + blur background.** The wallpaper is blurred and darkened across
  the whole screen so the UI stays legible over any image.
- **D-4 — All four UI features:** session picker, power actions, user picker,
  virtual keyboard.
- **D-5 — Follow the community theme convention** (as in `sddm-astronaut-theme`):
  PascalCase `Components/`, `Assets/`, `Backgrounds/`, `Fonts/`, `Previews/`,
  `Themes/` directories; `Main.qml`, `metadata.desktop`, `README.md`, `LICENSE`
  and a self-contained `setup.sh` at the root. The theme is a standalone,
  publishable SDDM theme that happens to live in this repo.
- **D-6 — Colors ride the template engine, wallpaper rides the hook.** Each
  mechanism is used for what it is for, rather than forcing both through one.

## Architecture

### Data flow

```
Noctalia (running as felix; wallpaper or palette changes)
   |
   +-- colors ------> template render ------> /var/lib/sddm-noctalia/theme.conf
   |                  theme.toml:                                  felix:felix 644
   |                  [theme.templates.user.sddm]
   |
   +-- wallpaper ---> hooks.toml: wallpaper_changed -------------> /var/lib/sddm-noctalia/wallpaper
                      noctalia/hooks/sddm-wallpaper.sh                        felix:felix 644

/usr/share/sddm/themes/noctalia-sddm/                              root:root, read-only
   metadata.desktop        ConfigFile=Themes/noctalia.conf
   Themes/noctalia.conf ---symlink---> /var/lib/sddm-noctalia/theme.conf
   Main.qml, Components/, Fonts/, ...

At login: sddm reads metadata.desktop -> follows the symlink -> parses the INI
          -> hands every key to QML as config.<key>
```

The symlink is the load-bearing idea (P1). It keeps the writable surface to pure
data in `/var/lib`, keeps all executable QML root-owned, and needs no
`XMLHttpRequest` (C3), no env-var drop-in, and no `theme.conf.user` (C4).

### Why not the alternatives

| Approach | Rejected because |
|----------|------------------|
| Generated JSON read by QML via XHR | Blocked by C3; the workaround is a systemd drop-in setting `QML_XHR_ALLOW_FILE_READ=1`, adding a fragile dependency on env inheritance into the greeter. |
| Generated `Colors.qml` singleton | The generated file would be **executable QML in a user-writable path**, run as the `sddm` user. A local privilege boundary crossing for no benefit. |
| User-owned `theme.conf` inside the theme dir | Works, but mixes ownership inside `/usr/share` and breaks the code/data split of D-2. |
| `sudo` helper invoked from the hook | Needs a NOPASSWD sudoers rule and a root-run script on every wallpaper change. Strictly more privilege than the problem requires. |

## Generated config schema

`/var/lib/sddm-noctalia/theme.conf`, rendered from
`noctalia/templates/sddm-theme.conf`. Flat INI under `[General]`; sddm exposes
every key to QML as `config.<key>`.

Palette — the 16 Noctalia roles, named as in `colors.json` so the vocabulary
matches the rest of the repo:

```
mPrimary mOnPrimary mSecondary mOnSecondary mTertiary mOnTertiary
mError mOnError mSurface mOnSurface mSurfaceVariant mOnSurfaceVariant
mOutline mShadow mHover mOnHover
```

Rendered with `{{ colors.<token>.default.hex }}`, using the documented aliases
`hover -> surface_container_high` and `on_hover -> on_surface`.

Geometry and behaviour, so retuning the look never requires touching QML:

| Key | Default | Meaning |
|-----|---------|---------|
| `background` | `/var/lib/sddm-noctalia/wallpaper` | absolute path to the wallpaper copy |
| `radius` | `12` | matches `bar.toml` `radius` |
| `backgroundOpacity` | `0.93` | matches `bar.toml` |
| `blurRadius` | `48` | background blur strength |
| `dimOpacity` | `0.45` | scrim over the blurred wallpaper |
| `fontFamily` | `sans-serif` | matches `shell.toml` `font_family` |
| `clockFormat` | `HH:mm` | |
| `dateFormat` | `dddd, d MMMM` | |

**Every value arrives in QML as a string** — **probed**: `radius` reads back as
`"12"` with `typeof "string"`, not a number, so numeric keys need explicit
`Number()` conversion. A key that is present but empty reads as `""`, while an
absent key reads as `undefined` (P2); both must fall back.

Every key is consumed through the `Palette` helpers (P2), so a
machine where Noctalia has never rendered still gets a correct, on-brand login
screen from `Themes/default.conf`.

## Theme layout

Lives in the repo at `sddm/themes/noctalia-sddm/`, installed to
`/usr/share/sddm/themes/noctalia-sddm/`.

```
Main.qml                      per-screen root; background + blur; login form on primary only (P4)
metadata.desktop              Name, Description, Author, License, Type, Version,
                              ConfigFile=Themes/noctalia.conf, Screenshot=Previews/noctalia.png,
                              MainScript=Main.qml, Theme-Id, Theme-API=2.0, QtVersion=6
setup.sh                      standalone installer; the single implementation
README.md  LICENSE
Components/
  Palette.qml                 singleton: config.* -> roles, with defaults
  Clock.qml                   time + date, live via Timer
  LoginForm.qml               avatar, username, password stack; owns focus
  Input.qml                   rounded password pill; caps-lock hint; error state
  UserButton.qml              user picker; collapses to static label when 1 user
  SessionButton.qml           session capsule dropdown; remembers last session
  SystemButtons.qml           shutdown / reboot / suspend capsule
  VirtualKeyboardButton.qml   toggle (the InputPanel itself lives in Main.qml,
                              which must own the top of the scene stack)
  Background.qml              wallpaper + blur + dim scrim; falls back on load error
  Icon.qml                    Tabler glyph by name; Unicode fallback if font missing
Backgrounds/fallback.jpg      shipped default, used before Noctalia first renders
Fonts/noctalia-tabler.ttf     copied in at install time, + tabler-icons-license.txt
Previews/noctalia.png         screenshot for the Screenshot= key
Themes/
  default.conf                tracked static palette (the no-Noctalia fallback)
  noctalia.conf               symlink -> /var/lib/sddm-noctalia/theme.conf
```

The icon font is **copied into the theme** rather than referenced at
`/usr/share/noctalia/`, so the login screen keeps working if Noctalia is ever
uninstalled — the failure mode of a broken login screen is severe enough to
justify the duplicated 200 KB.

## Noctalia integration

Three tracked files change or appear under `noctalia/`.

**`noctalia/templates/sddm-theme.conf`** (new) — the INI template above.

**`noctalia/theme.toml`** (edit) — one new user template entry, mirroring the
existing `hyprland` one:

```toml
[theme.templates.user.sddm]
input_path  = "$XDG_CONFIG_HOME/noctalia/templates/sddm-theme.conf"
output_path = "/var/lib/sddm-noctalia/theme.conf"
```

No `post_hook`: the greeter reads the file fresh at every login, so nothing needs
reloading.

**`noctalia/hooks.toml`** (edit) — the wallpaper half:

```toml
wallpaper_changed = "~/.config/noctalia/hooks/sddm-wallpaper.sh"
```

**`noctalia/hooks/sddm-wallpaper.sh`** (new) — copies
`$NOCTALIA_WALLPAPER_PATH` to `/var/lib/sddm-noctalia/wallpaper` with mode 644.
Exits silently when the destination directory does not exist, so the hook is
harmless on a machine where the theme was never installed. Copying is forced
rather than symlinking: the original lives under `~/Pictures/Wallpapers`, behind
C1.

## Installation

`sddm/themes/noctalia-sddm/setup.sh` is the single implementation, idempotent and
supporting `--check`:

1. `install -Dm644` the theme tree to `/usr/share/sddm/themes/noctalia-sddm/`.
2. Copy the Tabler font from `/usr/share/noctalia/assets/fonts/` into `Fonts/`.
3. `install -d -o $SUDO_USER -g $SUDO_USER -m 755 /var/lib/sddm-noctalia`.
4. Seed `/var/lib/sddm-noctalia/theme.conf` from `Themes/default.conf` if absent,
   chowned to the user, so the first boot has a palette before Noctalia runs.
5. `ln -sfn /var/lib/sddm-noctalia/theme.conf Themes/noctalia.conf`.
6. Seed `/usr/share/sddm/faces/<user>.face.icon` from `shell.toml`'s
   `avatar_path` — **only if that file is a real image** (see Open items).
7. Write `/etc/sddm.conf.d/10-noctalia.conf` with `[Theme] Current=noctalia-sddm`.

`install.sh` changes:

- Add `sddm` to `MANAGED_DIRS` and `!sddm/**` to the `.gitignore` allowlist.
- Add `sddm`, `qt6-svg`, `qt6-virtualkeyboard` to `PACKAGES`.
- New `setup_sddm()` that **calls** `setup.sh`, honouring `--check` — one caller,
  not a second implementation.
- Extend `verify()`'s shellcheck sweep to cover `noctalia/hooks/` and the theme's
  `setup.sh`, and add a `qmllint` pass over `sddm/` when the tool is available.

Because the greeter cannot traverse `$HOME` (C1), the theme must be **copied**
into `/usr/share`, not symlinked from the repo. `install.sh --sddm-only` gives a
fast re-copy for iteration.

## Failure modes and fallbacks

| Situation | Behaviour |
|-----------|-----------|
| Noctalia has never rendered | `theme.conf` seeded from `Themes/default.conf` at install; login screen is correct, just not wallpaper-derived. |
| `/var/lib/sddm-noctalia/theme.conf` deleted | Symlink dangles; sddm logs "Loaded empty theme configuration"; every `config.*` is `undefined` (P2) and QML defaults render a working screen. |
| Wallpaper missing or corrupt | `Image.status === Image.Error` falls back to `Backgrounds/fallback.jpg`. |
| Icon font missing | `Icon.qml` falls back to Unicode glyphs (U+23FB power, U+27F3 reboot, U+263E moon, U+2328 keyboard) rendered in the UI font. |
| Theme uninstalled but hooks remain | Hook script exits silently on a missing destination directory. |

## Testing

### Testability principle

`Main.qml` is the **only** file that touches the greeter's global objects
(`config`, `sddm`, `userModel`, `sessionModel`, `keyboard`). Every component in
`Components/` receives what it needs as plain properties and reports user intent
through signals that `Main.qml` wires to `sddm.login()`, `sddm.powerOff()` and so
on. This keeps every component instantiable — and therefore unit-testable —
outside the greeter.

### Unit tests

`qmltestrunner` and the QtTest QML module are installed. **Note the Qt6 binary is
at `/usr/lib/qt6/bin/qmltestrunner`** — the one on `$PATH` is Qt5 (`5.15.19`) and
will not do. Tests live in `sddm/tests/` and import components by relative path.
Per C5, the runner needs `QT_ASSUME_STDERR_HAS_CONSOLE=1`, and `QT_QPA_PLATFORM=offscreen`
to run without a display. `qmltestrunner` also **requires versioned imports**
(`import QtQuick 2.15`), not bare Qt6-style ones.

### Greeter smoke test

`sddm-greeter-qt6 --test-mode --theme <dir>` renders the real greeter in a window
against the live theme — no logout, no reboot. Confirmed working on this machine.
Per C5 the dev loop needs:

```sh
QT_ASSUME_STDERR_HAS_CONSOLE=1 QT_LOGGING_RULES="qml=true;js=true;default=true" \
  sddm-greeter-qt6 --test-mode --theme sddm/themes/noctalia-sddm
```

Checks to run before declaring the theme done:

1. Renders with a full generated `theme.conf`.
2. Renders with the symlink target deleted (defaults path).
3. Renders with `background` pointing at a missing file (fallback image).
4. Palette actually changes after `noctalia msg templates-apply` with a new
   wallpaper — i.e. the whole pipeline end to end, not just the QML.
5. `shellcheck` clean on `setup.sh` and the hook script; `qmllint` clean on the
   QML if available.
6. A real login on the physical machine, last — test mode does not exercise PAM.

## Limitations, accepted

- **Multi-monitor wallpaper.** The `wallpaper_changed` hook fires once per
  changed connector, so with per-screen wallpapers the last write wins and SDDM
  shows that one on every screen. SDDM has no reliable connector mapping at
  greeter time, so building machinery for this is not worth it.
- **Palette follows the desktop's theme mode.** The greeter gets whichever of
  dark/light Noctalia last rendered; it has no independent mode toggle.

## Out of scope

- Switching to `noctalia-greeter` (the project's own greetd-based greeter, which
  does this natively). Raised with the user; SDDM is the deliberate choice.
- Publishing the theme as its own repository. The layout keeps that possible
  later without rework.

## Open items

- **`shell.toml`'s `avatar_path` points at `~/Documents/avatar.jpg`, which is not
  an image** — the file contains JSON (`{"uuid":...}`). Avatar seeding cannot use
  it as-is. `setup.sh` will validate with `file(1)` and skip seeding with a
  warning rather than installing a broken face icon. The user should point
  `avatar_path` at a real image; this also affects Noctalia's own avatar display.
