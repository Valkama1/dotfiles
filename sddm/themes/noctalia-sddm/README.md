# noctalia-sddm

An SDDM login theme that matches the [Noctalia](https://github.com/noctalia-dev/noctalia)
desktop shell, and follows it: when Noctalia changes the wallpaper, the login
screen's colours and background change with it, automatically and without a
password prompt.

Clock, a username field, a password field, a session picker and power buttons —
rounded capsules over a blurred, dimmed copy of your wallpaper.

## Requirements

- SDDM 0.20+ with the Qt 6 greeter (`sddm-greeter-qt6`)
- `qt6-declarative`, `qt6-svg`, `qt6-virtualkeyboard`
- Noctalia (optional — without it the theme uses its shipped fallback palette)

## Install

```sh
sudo ./setup.sh            # install and select the theme
sudo ./setup.sh --check    # show what would change, touch nothing
```

Preview it without logging out:

```sh
QT_ASSUME_STDERR_HAS_CONSOLE=1 \
  sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/noctalia-sddm
```

`QT_ASSUME_STDERR_HAS_CONSOLE=1` matters: without it Qt prints nothing at all,
and a theme that failed to load looks identical to one that worked.

## Uninstall

```sh
sudo ./uninstall.sh            # remove, restore the previous theme
sudo ./uninstall.sh --purge    # also delete the generated palette and wallpaper
sudo ./uninstall.sh --check    # show what would change, touch nothing
```

`uninstall.sh` records which theme was active before installation and puts it
back, refusing to leave SDDM pointing at a theme that is not on disk — a display
manager that fails to start locks you out of the machine.

## How the Noctalia integration works

The greeter runs as the `sddm` user, which cannot read `$HOME` (mode 700), so
nothing under `~/.config` is reachable from the login screen. Two files are
published to a place it *can* read:

```
Noctalia (running as you, when the wallpaper changes)
   |
   +-- colours ----> template render ----> /var/lib/sddm-noctalia/theme.conf
   |                 [theme.templates.user.sddm] in noctalia/theme.toml
   |
   +-- wallpaper --> wallpaper_changed hook -> /var/lib/sddm-noctalia/wallpaper
                     noctalia/hooks/sddm-wallpaper.sh

/usr/share/sddm/themes/noctalia-sddm/        root-owned, read-only
   Themes/noctalia.conf --symlink--> /var/lib/sddm-noctalia/theme.conf
```

`setup.sh` creates `/var/lib/sddm-noctalia` once, owned by you. After that every
wallpaper change is an ordinary file write — no `sudo`, no polkit prompt.

The split is deliberate: **all QML stays root-owned and read-only**, and only
data lives in the user-writable directory. Nothing you can write is ever executed
as the `sddm` user. `setup.sh --check` verifies this and fails if any file inside
the theme directory is user-owned.

The wallpaper is copied rather than linked, because the original lives in your
home directory where the greeter cannot follow.

## Using it without Noctalia

Point `ConfigFile` at the tracked fallback palette in `metadata.desktop`:

```ini
ConfigFile=Themes/default.conf
```

## Configuration

Every value below is read from the active `.conf` and can be changed without
touching any QML. Missing keys fall back to the built-in defaults, so a partial
file is fine.

| Key | Default | Meaning |
|-----|---------|---------|
| `mPrimary` … `mOnHover` | Noctalia dark palette | the 16 Noctalia colour roles |
| `background` | `/var/lib/sddm-noctalia/wallpaper` | wallpaper path; falls back to `Backgrounds/fallback.jpg` |
| `radius` | `12` | corner radius for non-capsule surfaces |
| `backgroundOpacity` | `0.93` | opacity of the capsule fills |
| `blurRadius` | `48` | background blur strength |
| `dimOpacity` | `0.45` | scrim over the blurred wallpaper |
| `fontFamily` | `sans-serif` | UI font |
| `clockFormat` | `HH:mm` | Qt date/time format |
| `dateFormat` | `dddd, d MMMM` | Qt date/time format |

SDDM hands every value to QML as a **string**, so numeric keys are converted
explicitly — `radius=12` arrives as `"12"`, never as a number.

## Tests

```sh
../../tests/run-tests.sh
```

Runs `qmllint` over the components and the QtTest suite via
`/usr/lib/qt6/bin/qmltestrunner`. Note the Qt 6 binaries live under
`/usr/lib/qt6/bin/`; the ones on `$PATH` are Qt 5 and cannot load these
components.

## Credits

Icons are [Tabler Icons](https://tabler.io/icons) (MIT), taken from Noctalia's
bundled font so the login screen speaks the same visual language as the bar.
