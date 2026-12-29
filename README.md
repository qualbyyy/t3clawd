# t3clawd

<p>
  <img src="clawd-icon.png" alt="t3clawd" width="72" />
</p>

A pixel crab companion for Linux desktops (Wayland / Niri + Quickshell) that tracks T3 Code activity, matches your active theme, and keeps waiting threads visible without getting in the way.

<p>
  <img src="clawd-notification.png" alt="T3 Code notification banner" width="380" />
  <img src="clawd-threads.png" alt="Threads menu" width="335" />
</p>

## Features

- **Live T3 Code status**: reads `statev2.sqlite` (read-only), switches to the laptop animation while an agent is running, and displays a count badge whenever threads need your reply or approval.
- **Desktop notifications**: listens to T3 Code D-Bus notifications, shows a compact banner next to the crab, and gives a quick wave.
- **Right-click menu**: lists active and waiting threads with direct jump links, an "Open T3 Code" action, collapsible **Play** mini-games (**Stars**, **Juggle**, **Dino**, and **Flap** with saved best scores), and collapsible **Settings** (notifications, roaming, size, display, and language).
- **Multi-language UI**: English by default, with built-in switcher for **English (`EN`)**, **Russian (`RU`)**, **Spanish (`ES`)**, **German (`DE`)**, and **Japanese (`JA`)**.
- **Left-click reactions**: random hop + wave, full flip, dance with a music note, heart pop, and a dizzy shake with spinning stars on rapid clicks.
- **Multi-display & physics**: drag or throw the crab straight across adjacent monitors (with Niri output layout detection and Settings fallback), wall rebounds with combo counter, occasional roaming, hover-rub petting, nap mode when idle, and persistent position and settings.
- **Theme sync**: pulls colors directly from the active T3 Code theme.

## Requirements

- Linux with a Wayland compositor supporting `wlr-layer-shell` (tested on **Niri**)
- **Quickshell** (Qt 6)
- **Python 3** with `dbus-python` and `PyGObject` (`gi.repository.GLib`)
- **T3 Code** (override data root with `T3CODE_HOME` if needed)

## Quick start

```bash
git clone https://github.com/qualbyyy/t3clawd.git
cd t3clawd
quickshell --no-duplicate --path "$PWD/shell.qml"
```

### Autostart in Niri

Add this line to `~/.config/niri/config.kdl`:

```kdl
spawn-at-startup "quickshell" "--no-duplicate" "--path" "/absolute/path/to/t3clawd/shell.qml"
```

## Controls

| Action | Result |
| --- | --- |
| Left click | Random reaction (wave, flip, dance, heart) |
| 4+ rapid clicks | Dizzy shake with spinning stars |
| Drag & throw | Fly across the screen, bounce off edges, save spot |
| Right click | Threads list, open T3 Code, collapsible settings |
| Click notification banner | Focus T3 Code |

## Project layout

- `shell.qml`: Quickshell overlay, physics, menu, i18n strings, banners, and reaction animations.
- `ClawdSprite.qml`: pixel sprite renderer and eye/note/heart/star overlays.
- `t3_activity.py`: read-only SQLite watcher, D-Bus notification monitor, theme reader, and Niri focus helper.
- `clawd-*.png`: sprite sheets and project icon.

## License

[MIT](LICENSE)
