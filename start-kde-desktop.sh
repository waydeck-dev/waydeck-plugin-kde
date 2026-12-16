#!/usr/bin/env bash
set -euo pipefail

# Isolated nested KDE Plasma Desktop plugin for Waydeck (Moonlight).
# - Runs KWin Wayland nested inside Waydeck's headless compositor ($WAYLAND_DISPLAY).
# - Uses its own Wayland socket (wayland-waydeck-kde) and isolated D-Bus bus.
# - Isolates KDE desktop config files (kwinrc / plasmashellrc / appletsrc / globals / kded6rc / baloo) from host.
# - Tunes KWin 6 LatencyPolicy & disables heavy compositing animations/effects for smooth 60 FPS streaming.
# - Pins discrete AMD GPU on multi-GPU systems to avoid cross-GPU PCIe copies.
# - Masks noisy/broken headless D-Bus services (Notifications deadlock, Documents FUSE, KSplash, KDE Connect).
# - Keeps $HOME, Steam, Lutris, Wine/Proton prefixes, and game saves 100% shared!
# - Inherits Waydeck's bwrap physical-gamepad masking and PipeWire sink isolation.

# Strip host desktop shell overrides (e.g. Niri + dms-plasma-shell PlasmaShim)
# so real Plasma QML (`ContainmentItem`, Desktop.qml) loads cleanly from /usr/lib/qt6/qml.
unset QML_IMPORT_PATH QML2_IMPORT_PATH DMS_SHELL_DIR NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK I3SOCK

PARENT_WL="${WAYLAND_DISPLAY:-}"
if [[ -z "$PARENT_WL" ]]; then
  echo "ERROR: WAYLAND_DISPLAY is not set; launch from Waydeck compositor mode." >&2
  exit 1
fi

STATE_DIR="${WAYDECK_PLUGIN_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/waydeck/plugins/kde-desktop}"
KDE_CFG_DIR="$STATE_DIR/kde-config"
mkdir -p "$KDE_CFG_DIR"

# Build a writable directory overlay for ~/.config so Qt's atomic QSaveFile renames
# (`rename(kwinrc.XXXXXX, kwinrc)`, `plasma-org.kde.plasma.desktop-appletsrc`, etc.)
# succeed without `EBUSY / Disk full?` errors, while keeping all non-KDE app configs
# (Steam, Lutris, fontconfig, etc.) symlinked and shared with host ~/.config.
KDE_XDG_DIR="$STATE_DIR/kde-xdg-config"
mkdir -p "$KDE_XDG_DIR"

KDE_ISOLATED_FILES=(
  kwinrc
  plasmashellrc
  plasma-org.kde.plasma.desktop-appletsrc
  kdeglobals
  kglobalshortcutsrc
  kwinoutputconfig.json
  ksplashrc
  kded6rc
  baloofilerc
  powerdevilrc
  autostart
)

# Remove any legacy symlinks for newly isolated entries so we never write through to host ~/.config.
for kf in "${KDE_ISOLATED_FILES[@]}"; do
  if [[ -L "$KDE_XDG_DIR/$kf" ]]; then
    rm -f "$KDE_XDG_DIR/$kf"
  fi
done
# Keep an empty isolated autostart dir so host desktop autostart apps do not launch inside headless KDE.
mkdir -p "$KDE_XDG_DIR/autostart"

# Symlink all non-KDE entries from host ~/.config into the writable overlay.
for entry in "$HOME/.config"/* "$HOME/.config"/.[!.]*; do
  [[ -e "$entry" || -L "$entry" ]] || continue
  base="$(basename "$entry")"
  is_kde=false
  for kf in "${KDE_ISOLATED_FILES[@]}"; do
    if [[ "$base" == "$kf" ]]; then
      is_kde=true
      break
    fi
  done
  if [[ "$is_kde" == false && ! -e "$KDE_XDG_DIR/$base" && ! -L "$KDE_XDG_DIR/$base" ]]; then
    ln -s "$entry" "$KDE_XDG_DIR/$base"
  fi
done

# Seed minimal writable KDE config files once (never touches host ~/.config/*).
if [[ ! -s "$KDE_XDG_DIR/kdeglobals" ]]; then
  cat > "$KDE_XDG_DIR/kdeglobals" <<'EOF'
[General]
ColorScheme=BreezeDark

[KDE]
SingleClick=false
AnimationDurationFactor=0
EOF
fi

if [[ ! -s "$KDE_XDG_DIR/kwinrc" ]]; then
  cat > "$KDE_XDG_DIR/kwinrc" <<'EOF'
[Compositing]
Backend=OpenGL
Enabled=true
LatencyPolicy=High

[Plugins]
blurEnabled=false
contrastEnabled=false
kscreenEnabled=false
slideEnabled=false
slidingpopupsEnabled=false
wobblywindowsEnabled=false
magiclampEnabled=false
translucencyEnabled=false
kwin4_effect_fadeEnabled=false
kwin4_effect_scaleEnabled=false
kwin4_effect_maximizeEnabled=false

[Xwayland]
Scale=1
EOF
fi

# Idempotently enforce streaming-optimized KWin 6 & Plasma settings even on existing
# plugin state directories, while preserving user panel/wallpaper/tiling customizations.
if command -v kwriteconfig6 >/dev/null 2>&1; then
  kwriteconfig6 --file "$KDE_XDG_DIR/kwinrc" --group Compositing --key Backend OpenGL
  kwriteconfig6 --file "$KDE_XDG_DIR/kwinrc" --group Compositing --key Enabled true
  # LatencyPolicy=High tells KWin 6's RenderLoop to start compositing immediately after
  # frame callbacks instead of waiting until ~2ms before VSync (prevents 30 FPS half-rate lock).
  kwriteconfig6 --file "$KDE_XDG_DIR/kwinrc" --group Compositing --key LatencyPolicy High
  for eff in \
    blurEnabled \
    contrastEnabled \
    kscreenEnabled \
    slideEnabled \
    slidingpopupsEnabled \
    wobblywindowsEnabled \
    magiclampEnabled \
    translucencyEnabled \
    kwin4_effect_fadeEnabled \
    kwin4_effect_scaleEnabled \
    kwin4_effect_maximizeEnabled
  do
    kwriteconfig6 --file "$KDE_XDG_DIR/kwinrc" --group Plugins --key "$eff" false
  done
  kwriteconfig6 --file "$KDE_XDG_DIR/kdeglobals" --group KDE --key AnimationDurationFactor 0
fi

if [[ ! -s "$KDE_XDG_DIR/ksplashrc" ]]; then
  cat > "$KDE_XDG_DIR/ksplashrc" <<'EOF'
[KSplash]
Engine=none
Theme=None
EOF
fi

# Disable Baloo file indexing and unneeded hardware kded6 modules inside the headless session.
cat > "$KDE_XDG_DIR/baloofilerc" <<'EOF'
[Basic Settings]
Indexing-Enabled=false
EOF

cat > "$KDE_XDG_DIR/kded6rc" <<'EOF'
[Module-bluedevil]
autoload=false

[Module-colord]
autoload=false

[Module-device_automounter]
autoload=false

[Module-freespacenotifier]
autoload=false

[Module-kscreen]
autoload=false

[Module-networkmanagement]
autoload=false

[Module-plasma-welcome]
autoload=false

[Module-powerdevil]
autoload=false

[Module-smart]
autoload=false

[Module-smbwatcher]
autoload=false

[Module-touchpad]
autoload=false
EOF

# Remove any leftover 0-byte appletsrc from previous single-file bind runs so plasmashell
# runs its default layout script and creates the taskbar panel & application launcher.
if [[ -f "$KDE_XDG_DIR/plasma-org.kde.plasma.desktop-appletsrc" && ! -s "$KDE_XDG_DIR/plasma-org.kde.plasma.desktop-appletsrc" ]]; then
  rm -f "$KDE_XDG_DIR/plasma-org.kde.plasma.desktop-appletsrc"
fi

# Break the classic isolated-DBus KDE deadlock (`plasma_waitforname`) and silence noisy
# headless-only services (Documents FUSE portal, KDE Connect, KSplash) with fast `/bin/false` stubs.
make_stub_dbus_service() {
  local svc_name="$1"
  local out_file="$2"
  cat > "$out_file" <<EOF
[D-BUS Service]
Name=$svc_name
Exec=/bin/false
EOF
}

NOTIF_SVC="$STATE_DIR/org.kde.plasma.Notifications.service"
DOCS_SVC="$STATE_DIR/org.freedesktop.portal.Documents.service"
KDECONNECT_SVC="$STATE_DIR/org.kde.kdeconnect.service"
KSPLASH_SVC="$STATE_DIR/org.kde.KSplash.service"
make_stub_dbus_service "org.freedesktop.Notifications" "$NOTIF_SVC"
make_stub_dbus_service "org.freedesktop.portal.Documents" "$DOCS_SVC"
make_stub_dbus_service "org.kde.kdeconnect" "$KDECONNECT_SVC"
make_stub_dbus_service "org.kde.KSplash" "$KSPLASH_SVC"

# Prefer session geometry injected directly by Waydeck's plugin contract;
# fall back to Web UI /api/status or static defaults when invoked manually.
WIDTH="${WAYDECK_KDE_WIDTH:-${WAYDECK_SESSION_WIDTH:-}}"
HEIGHT="${WAYDECK_KDE_HEIGHT:-${WAYDECK_SESSION_HEIGHT:-}}"
if [[ -z "$WIDTH" || -z "$HEIGHT" ]]; then
  WIDTH="${WIDTH:-2560}"
  HEIGHT="${HEIGHT:-1664}"
  if command -v python3 >/dev/null 2>&1 && command -v curl >/dev/null 2>&1; then
    RES="$(curl -fsS --max-time 1 "http://127.0.0.1:${WAYDECK_WEB_PORT:-47990}/api/status" 2>/dev/null | python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
    s = d.get("active_session")
    if s and s.get("width") and s.get("height"):
        print(s["width"], s["height"])
    else:
        c = d.get("config", {})
        print(c.get("default_width", 2560), c.get("default_height", 1664))
except Exception:
    pass
' 2>/dev/null || true)"
    if [[ -n "$RES" ]]; then
      read -r WIDTH HEIGHT <<< "$RES"
    fi
  fi
fi

# On multi-GPU hosts (e.g. Intel Xe iGPU + AMD discrete GPU), pin KWin & Plasma to the
# discrete AMD GPU so OpenGL/Vulkan compositing stays zero-copy on the same GPU as Waydeck's encoder.
if [[ -z "${DRI_PRIME:-}" && -z "${MESA_VK_DEVICE_SELECT:-}" ]]; then
  for card in /sys/class/drm/card[0-9]*/device; do
    [[ "$card" == *-* ]] && continue
    [[ -f "$card/vendor" && -f "$card/device" ]] || continue
    vid="$(cat "$card/vendor" 2>/dev/null || true)"
    did="$(cat "$card/device" 2>/dev/null || true)"
    if [[ "$vid" == "0x1002" ]]; then
      pci="$(basename "$(readlink -f "$card")")"
      export DRI_PRIME="pci-${pci//[:.]/_}"
      export MESA_VK_DEVICE_SELECT="${vid#0x}:${did#0x}"
      break
    fi
  done
fi

# Inner session script executed inside nested KWin once its Wayland + XWayland sockets are ready.
INNER_SCRIPT="$STATE_DIR/kde-inner-session.sh"
cat > "$INNER_SCRIPT" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

unset QML_IMPORT_PATH QML2_IMPORT_PATH DMS_SHELL_DIR NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE SWAYSOCK I3SOCK

export XDG_CURRENT_DESKTOP=KDE
export XDG_SESSION_TYPE=wayland
export XDG_SESSION_DESKTOP=KDE
export DESKTOP_SESSION=plasma
export KDE_FULL_SESSION=true
export KDE_SESSION_VERSION=6
export QT_QPA_PLATFORM=wayland
export GDK_BACKEND=wayland,x11
export SDL_VIDEODRIVER=wayland,x11
export SDL_AUDIODRIVER=pulseaudio
export GTK_USE_PORTAL=0
export NO_AT_BRIDGE=1
export QT_LOGGING_RULES="*.debug=false;qt.qpa.*=false"

# Only build ksycoca6 cache if missing (or incrementally in background) to keep startup fast.
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}"
if command -v kbuildsycoca6 >/dev/null 2>&1; then
  if ! compgen -G "$CACHE_DIR/ksycoca6_*" >/dev/null 2>&1; then
    kbuildsycoca6 >/dev/null 2>&1 || true
  else
    kbuildsycoca6 >/dev/null 2>&1 &
  fi
fi

exec plasmashell --no-respawn
EOF
chmod +x "$INNER_SCRIPT"

NESTED_SOCKET="wayland-waydeck-kde"
RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
rm -f "$RUNTIME_DIR/$NESTED_SOCKET" "$RUNTIME_DIR/$NESTED_SOCKET.lock"

# Use a dedicated XDG_CONFIG_HOME directory where KDE desktop config files are real
# writable files (so Qt's atomic QSaveFile renames succeed without `EBUSY / Disk full?`
# errors and host ~/.config/* is never touched), while all non-KDE entries are symlinked
# to the real $HOME/.config/* (no bind-mount over $HOME/.config, so zero symlink loops!).
export XDG_CONFIG_HOME="$KDE_XDG_DIR"
export GTK_USE_PORTAL=0
export NO_AT_BRIDGE=1
export QT_LOGGING_RULES="*.debug=false;qt.qpa.*=false"
# Force KWin 6's nested Wayland backend to composite wallpaper + panel + windows + cursor
# into a SINGLE primary framebuffer instead of splitting them across multiple wl_subsurface
# overlay/cursor planes (which would otherwise flicker between wallpaper, panel, and cursor
# on a single-plane direct-scanout compositor).
export KWIN_USE_OVERLAYS=0
export KWIN_FORCE_SW_CURSOR=1
export KWIN_DRM_NO_DIRECT_SCANOUT=1
BWRAP_ARGS=(--die-with-parent --dev-bind / / --tmpfs /tmp/.X11-unix)
for pair in \
  "$NOTIF_SVC:/usr/share/dbus-1/services/org.kde.plasma.Notifications.service" \
  "$DOCS_SVC:/usr/share/dbus-1/services/org.freedesktop.portal.Documents.service" \
  "$KDECONNECT_SVC:/usr/share/dbus-1/services/org.kde.kdeconnect.service" \
  "$KSPLASH_SVC:/usr/share/dbus-1/services/org.kde.KSplash.service"
do
  src="${pair%%:*}"
  dst="${pair#*:}"
  if [[ -f "$dst" ]]; then
    BWRAP_ARGS+=(--ro-bind "$src" "$dst")
  fi
done

echo "Starting isolated nested KDE Plasma (${WIDTH}x${HEIGHT}) inside ${PARENT_WL} -> ${NESTED_SOCKET}"
echo "  Plugin state   : $STATE_DIR"
echo "  KDE config dir : $KDE_XDG_DIR"
echo "  GPU pin        : DRI_PRIME=${DRI_PRIME:-auto} MESA_VK_DEVICE_SELECT=${MESA_VK_DEVICE_SELECT:-auto}"
echo "  Game saves     : shared from $HOME"
echo "  Audio sink     : ${PULSE_SINK:-waydeck-sink}"

if bwrap --dev-bind / / true >/dev/null 2>&1; then
  exec bwrap "${BWRAP_ARGS[@]}" -- \
    dbus-run-session -- \
    kwin_wayland \
      --wayland-display "$PARENT_WL" \
      --socket "$NESTED_SOCKET" \
      --xwayland \
      --width "$WIDTH" \
      --height "$HEIGHT" \
      --no-lockscreen \
      --exit-with-session "$INNER_SCRIPT"
else
  echo "  NOTE: outer bwrap active; running kwin_wayland directly"
  exec kwin_wayland \
    --wayland-display "$PARENT_WL" \
    --socket "$NESTED_SOCKET" \
    --xwayland \
    --width "$WIDTH" \
    --height "$HEIGHT" \
    --no-lockscreen \
    --exit-with-session "$INNER_SCRIPT"
fi
