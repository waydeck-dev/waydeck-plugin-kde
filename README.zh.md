# waydeck-plugin-kde

[English](README.md)

适用于 [Waydeck](https://github.com/waydeck-dev/waydeck) 的隔离嵌套 **KDE Plasma 6** 无头远程桌面插件。

## 特性

- 在 Waydeck 的无头 Smithay 合成器（`$WAYLAND_DISPLAY`）内嵌套启动 `kwin_wayland + plasmashell`，自动匹配当前 Moonlight 会话分辨率（`WAYDECK_SESSION_WIDTH` × `WAYDECK_SESSION_HEIGHT`）。
- 将 KDE 桌面配置（`kwinrc`、`plasmashellrc`、`plasma-org.kde.plasma.desktop-appletsrc`、`kdeglobals` 等）隔离在 `$WAYDECK_PLUGIN_STATE_DIR` 中，完全不影响宿主机桌面配置。
- 与宿主机共享 `$HOME`、Steam、Lutris、Wine/Proton 前缀及游戏存档。
- 自动解除隔离 D-Bus 下的 `org.freedesktop.Notifications` / `plasma_waitforname` 120 秒死锁。
- 强制单平面合成（`KWIN_USE_OVERLAYS=0`、`KWIN_FORCE_SW_CURSOR=1`、`KWIN_DRM_NO_DIRECT_SCANOUT=1`），避免零拷贝推流闪烁。

## 系统依赖

- `kwin_wayland`（KDE Plasma 6）
- `plasmashell`
- `bwrap`（`bubblewrap`）
- `dbus-run-session`（`dbus`）

## 安装方式

### 用户级安装（推荐）

```bash
make install-user
```

会将 `plugin.toml` 和 `start-kde-desktop.sh` 安装到 `~/.local/share/waydeck/plugins/kde-desktop/`。

安装完成后，在 Waydeck Web UI（`http://127.0.0.1:47990/`）进入 **插件管理** 点击 **重新扫描插件**，即可免重启热更新到 Moonlight 应用列表。

### 系统级安装

```bash
sudo make install
```

## 许可协议

采用 `MIT` 或 `Apache-2.0` 双许可。
