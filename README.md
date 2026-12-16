# waydeck-plugin-kde

[中文说明](README.zh.md)

Isolated nested **KDE Plasma 6** headless desktop plugin for [Waydeck](https://github.com/waydeck-dev/waydeck).

## Features

- Runs `kwin_wayland` nested inside Waydeck's headless Smithay compositor (`$WAYLAND_DISPLAY`) at the active Moonlight session resolution (`WAYDECK_SESSION_WIDTH` × `WAYDECK_SESSION_HEIGHT`).
- Isolates KDE desktop config files (`kwinrc`, `plasmashellrc`, `plasma-org.kde.plasma.desktop-appletsrc`, `kdeglobals`, etc.) under `$WAYDECK_PLUGIN_STATE_DIR` so your host desktop config is never modified.
- Keeps `$HOME`, Steam, Lutris, Wine/Proton prefixes, and game saves 100% shared.
- Breaks the isolated D-Bus `org.freedesktop.Notifications` / `plasma_waitforname` deadlock automatically.
- Forces single-plane compositing (`KWIN_USE_OVERLAYS=0`, `KWIN_FORCE_SW_CURSOR=1`, `KWIN_DRM_NO_DIRECT_SCANOUT=1`) for flicker-free zero-copy streaming.

## Requirements

- `kwin_wayland` (KDE Plasma 6)
- `plasmashell`
- `bwrap` (`bubblewrap`)
- `dbus-run-session` (`dbus`)

## Installation

### User-level (recommended)

```bash
make install-user
```

This installs `plugin.toml` and `start-kde-desktop.sh` into `~/.local/share/waydeck/plugins/kde-desktop/`.

Then open Waydeck Web UI (`http://127.0.0.1:47990/`) → **插件管理** → click **重新扫描插件** (Moonlight `/applist` hot-reloads without restarting `waydeck-server`).

### System-wide

```bash
sudo make install
```

## License

Dual-licensed under `MIT` or `Apache-2.0`.
