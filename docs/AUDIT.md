# Phase 1 — Deep X-ray audit (2026-12-25)

Read-only audit of Naol's PC over Tailscale/SSH. Config names and
rice-relevant settings only; no documents, photos, browser data, tokens
or private files were read or copied. Anything uncertain is marked
**confirm**.

## Base system

| Piece | Found |
|---|---|
| Distro | CachyOS (rolling, Arch-based), kernel 7.3.9-1-cachyos |
| Session | KDE Plasma Wayland (`XDG_SESSION_DESKTOP=KDE`, `DESKTOP_SESSION=plasma`) |
| Plasma | plasma-desktop / plasma-workspace 6.8.4-1.1, kwin 6.8.4-3.1 |
| Noctalia | `noctalia` 5.8.0-1.1 (native binary `/usr/bin/noctalia`, not Quickshell) |
| Login manager | SDDM 0.21.0 enabled as display-manager; theme `material-you-dark` in `/etc/sddm.conf` + `/etc/sddm.conf.d/10-theme.conf` (theme dir not owned by any package = hand-installed). `ly` 1.4.1 also installed but not the DM. |
| Shell | fish (cachyos-fish-config), starship installed; `~/.config/fish/config.fish` is 8 lines, sets `GTK_CSD=0` |
| Terminals | kitty (primary, Super+Enter), alacritty also installed |
| File manager | Nautilus (Dolphin removed; mimeapps still points inode/directory at dolphin — stale entry to fix in installer) |

`plasmashell` IS running (earlier `--version` silence was an SSH-session
artefact). Plasma containments: one folder desktop containment + a
systemtray containment; **no panel/taskbar containment** — Noctalia
provides bar + dock. `containmentActionsEnabled=false` in plasmashellrc.

## How the headline behaviours actually work

### Noctalia look / launch
- Launched **twice over**: systemd user unit `noctalia.service`
  (enabled, `ExecStart=/usr/bin/noctalia`, Restart=always) AND
  `~/.config/autostart/noctalia.desktop`. Installer should keep one.
- Config is NOT in `~/.config/noctalia` (empty). Real config:
  `~/.local/state/noctalia/settings.toml` (config_version 20).
  Highlights: bar thickness 25, radius 25 (bottom corners 12), capsule
  widgets, start = launcher/clock/spacer/group/weather/active_window,
  center = workspaces, end = media/tray/notifications/network/
  brightness/volume/battery/session; dock enabled, auto_hide, icon_size
  75, reserve_space=false; theme builtin "Ayu", mode dark, community
  palette "Osaka jade" present; shell/bar font "Adwaita Sans", clock
  "Google Sans", launcher "icomoon". Lockscreen + wallpaper point at a
  photo in `~/Pictures` (licence/choice needed before bundling).
  Location/weather settings exist in the file — **must be scrubbed/
  templated before bundling**.
- `~/.local/state/noctalia/` also holds plugins, community-palettes,
  community-templates, clipboard + notification history (private — never
  bundle), `kwin-active-window.js`.

### Dodge windows
- Custom KWin script `~/.local/share/kwin/scripts/noctalia-dodge`
  (68 lines), enabled via `noctalia-dodgeEnabled=true` in kwinrc
  [Plugins]. It watches window geometry; when a real window intersects
  the top bar rect (height 26) or bottom dock rect (thickness 72), it
  starts systemd user units via D-Bus:
  `noctalia-dodge-bar-{hide,show}@<output>.service`,
  `noctalia-dodge-dock-{hide,show}.service`, which run
  `noctalia msg bar-hide/bar-show/bar-auto-hide-set` and
  `noctalia msg config-set dock.auto_hide true/false`.
- Installer pieces: KWin script + 4 unit files + kwinrc plugin flag.
  Note bar height in script (26) vs settings.toml thickness (25) —
  **confirm** which is intended.

### Hyprbars-like bar, universally + buttons
- Custom Aurorae theme `~/.local/share/aurorae/themes/WindowizedBars`
  (decoration.svg + close/minimize/maximize/restore/keepabove.svg,
  TitleHeight=28, ButtonWidth/Height=14, ButtonSpacing=3, title text
  fully transparent). kwinrc `[org.kde.kdecoration2]`:
  library=org.kde.kwin.aurorae.v2, theme=__aurorae__svg__WindowizedBars,
  BorderSize=None, ButtonsOnLeft= (empty), ButtonsOnRight=FIAX,
  ShowToolTips=false.
- Universality: `kwinrulesrc` rule "windowized-bars" forces
  `decorationpolicy=server` for wmclass `.*`, types=33 — every window
  gets server-side WindowizedBars, killing client-side decorations.
- Plus env: `QT_WAYLAND_DISABLE_WINDOWDECORATION=1`, `GTK_CSD=0`
  (in `~/.config/environment.d/gtk-csd.conf` + `90-no-csd.conf`, and
  fish config). xsettingsd still advertises
  `Gtk/DecorationLayout ":minimize,maximize,close"` — stale, **confirm**.
- Login-time enforcement: autostart `windowizedbars-lock.sh`
  (in `~/.config/old-autostart-scripts/`) sed-patches the theme
  (ButtonSpacing=3, svg corner radii), waits 8s, switches decoration
  to Breeze, reconfigures KWin, waits 2s, forces WindowizedBars back.
  This "switch away and back" quirk must be reproduced or proven
  unnecessary on a fresh install.
- Klassy 6.7.4 (AUR) also installed with macOS-style coloured circle
  buttons in `~/.config/klassy/klassyrc` (close red 237,84,84;
  maximize green 56,205,86; minimize yellow 253,187,45; keep-above
  blue 59,130,246; SmallCircle) — but active decoration is
  WindowizedBars, so Klassy may be fallback/leftover. **Confirm.**

### Right-click disabled
- Desktop: `containmentActionsEnabled=false` (plasmashellrc [Plasma]).
- Titlebar: kwinrc `[Decorations][Default] rightClickMenu=false`.
- Any other right-click disabling (apps/context menus) not found yet —
  **confirm** scope with Naol.

### Shortcuts (all as-is)
Three layers, all must ship together:
1. `~/.config/windowized-hotkeys/hotkeys.py` (429 lines, python-evdev,
   systemd user unit `windowized-hotkeys.service`, enabled). Reads
   keyboards directly, tracks modifiers, fires KWin actions via qdbus6
   and `noctalia msg …`. Bindings include Super+Q close, Super+Up
   maximize/restore, Super+Down minimize, Super+M / Super+Shift+M,
   Super+D show desktop, Super+Backspace isolate, Super+F fullscreen,
   Super+Left/Right snap, Super+Alt+arrows corner snap, Alt/Super+Tab
   overview, Super/Alt+Space launcher, Super+. emoji, Super+W overview,
   Super+Enter kitty, Super+E Nautilus, Super+V clipboard,
   Super+Shift+S / Print screenshot, Super+A control center,
   Super+N notifications, Super+Shift+W wallpaper, Super+B bar toggle,
   Super+L lock. Needs evdev + input-device access (check group/
   permissions in installer phase).
2. KWin scripts: `hypr-keys` (Restore-or-Minimize, Restore Last
   Minimized, Isolate Window), `noctalia-launcher`,
   `windowized-shortcuts` (enabled in kwinrc but contents appear
   empty — **confirm**), plus debug scripts `window-move-logger`,
   `window-tracker-output` (probably exclude candidates).
3. `kglobalshortcutsrc` (332 entries) + 22 hidden `Hypr *.desktop`
   launchers in `~/.local/share/applications/` (NoDisplay=true, Exec=
   `noctalia msg …` / kitty / nautilus / spectacle).
- **Conflict to confirm:** Naol said "disable Super+Up maximizing and
  Super+Down minimizing", but hotkeys.py maps Super+Up→maximize/restore
  and Super+Down→minimize, and kglobalshortcutsrc still has
  Meta+Up=Quick Tile Top / Meta+Down=Quick Tile Bottom. Likely meaning:
  disable KDE's snap-tile behaviour, keep Hyprland-style actions.
  Naol to confirm exact intent.

### Lockscreen / wallpaper / globe effect
- Noctalia lockscreen (settings.toml [lockscreen], blur 0, tint 0,
  grace 10s, widgets enabled) + kscreenlocker present but Autolock=
  false, Timeout=0; greeter wallpaper = same Pictures photo.
- Plasma wallpaper: floatingwallpaper plugin
  (`org.kde.plasma.floatingwallpaper`) with the same photo — likely
  the "globe wallpaper effect"; plugin origin/package not yet traced.
- `~/.local/bin/sddm-lock`, `sddm-lock-suspend`, `sddm-logout`:
  lock session then ask SDDM to show greeter.
- qylock: `~/.local/bin/qylock-greeter` (+ `-dm` copy),
  `/usr/local/bin/qylock-greeter`, `/usr/local/bin/qylock-dm-run`,
  `~/.config/qylock/theme` (18 bytes). Qylock is a Quickshell greeter
  speaking greetd IPC — but current DM is SDDM, and quickshell/qs are
  NOT installed. So qylock pieces look dormant/experimental.
  **Confirm:** is qylock the SDDM theme he means, a lockscreen, or
  leftover? SDDM's active theme is material-you-dark (hand-installed).

### No sleep on lid close
- `/etc/systemd/logind.conf`: HandleLidSwitch=ignore,
  HandleLidSwitchExternalPower=ignore, HandleLidSwitchDocked=ignore,
  LidSwitchIgnoreInhibited=no. System-level; installer needs sudo +
  backup. powerdevil installed; powermanagementprofilesrc nearly empty.

### Fonts / icons / cursor / theme
- UI font Inter 10.5 (kdeglobals), fixed Adwaita Mono 10.5,
  smallestReadable Inter 9.5; GTK font "Inter, 11".
- fontconfig `~/.config/fontconfig/fonts.conf`: antialias=true,
  hinting=false, hintstyle=hintnone, rgba=none, lcdfilter=lcddefault,
  embeddedbitmap=false; sans-serif/system-ui → Inter, monospace →
  Adwaita Mono. Plus conf.d/10-subpixel-rgb.conf (rgba=rgb — conflicts
  with fonts.conf rgba=none; order matters, **confirm**).
- "fontreal" optimisation: environment.d/fontreal.conf sets
  QT_PLUGIN_PATH=/usr/lib/fontreal/qt6/plugins,
  QT_QPA_GENERIC_PLUGINS=fontreal-cached-probe,fontreal-quick-default-probe,
  FONTREAL_QUAL_TONE=1. Package origin of /usr/lib/fontreal not yet
  traced — **must find** before installer.
- Icons: Adwaita everywhere (kdeglobals, GTK3/4, qt6ct, xsettingsd),
  even though papirus-icon-theme is installed. Sound theme ocean.
- Cursor: theme name "default", size 24; `~/.icons/default/index.theme`
  Inherits=Bibata-Modern-Icecursors, and
  `~/.local/share/icons/Bibata-Modern-Ice` exists (with hyprcursors).
  The Inherits name looks like a typo/concatenation — verify it
  actually resolves to Bibata-Modern-Ice.
- Colour scheme CachyDark (`~/.local/share/color-schemes/CachyDark.colors`),
  widgetStyle Breeze, qt6ct style Fusion + AdwaitaDark colours +
  adwaita.qss. GTK theme name empty, prefer-dark=true, hintfull/rgb in
  GTK settings (vs fontconfig hintnone — **confirm** intended combo).
- KWin effects: shapecorners (rounded-corners-git, radius 10, no
  shadows/outlines), sheet, minimizeall, overview border activate,
  frozenapp disabled. 3 virtual desktops, tiling padding 4
  (25/50/25), FocusFollowsMouse, ElectricBorders=1,
  ElectricBorderMaximize/Tiling=false, EdgeBarrier=0.
  Touchpad: natural scroll, tap-to-click, accel 0.9, scroll speed 2.0.
- Splash: ksplashrc Engine=none. Plymouth + CachyOS boot animation
  packages present.

### Services / autostart
- User units enabled: noctalia, windowized-hotkeys, plasma-plasmashell
  (+ override Restart=always, RestartSec=1), xdg-user-dirs.
  Dodge units are oneshot, triggered by KWin script, not enabled.
- Autostart: noctalia.desktop, Flameshot.desktop,
  windowizedbars-lock.sh.desktop.
- System enabled: sddm, NetworkManager, bluetooth, power-profiles-daemon,
  systemd-resolved/timesyncd/oomd, avahi, ufw, ananicy-cpp,
  proton.VPN, sshd + tailscaled (added for this project — not rice).
  No masked units (system or user).

## Packages

Explicit + AUR + Flatpak inventory captured in the working notes
(inventory-apps.txt, not committed — it contains machine detail).
Key points:
- AUR/foreign: ani-cli, google-chrome, klassy,
  kwin-effect-rounded-corners-git, xampp (+ python-retry,
  python-timeout-decorator, sdx, tclkit, ucl — likely dependencies).
- Flatpak: IntelliJ IDEA Community, Spotify, VS Code, GNOME Snapshot,
  ONLYOFFICE (onlyoffice-bin also in pacman — duplicate, **confirm**).
- KDE bloat absent: dolphin, konsole, kate, spectacle (binary still
  referenced by Hypr shot-full + hotkeys — **broken reference?**),
  ark, gwenview, okular, plasma-discover, elisa, dragon, kmail/kontact
  suite, kwalletmanager, partitionmanager, kdeconnect, kcalc and most
  small KDE utils. print-manager remains.
- GNOME alternatives present: nautilus, eog, evince, file-roller,
  gnome-calculator, gnome-text-editor, gnome-control-center,
  gnome-photos, gnome-screenshot, gnome-characters, gnome-logs,
  baobab, pavucontrol.
- Still-present Plasma pieces: plasma-desktop/workspace, systemsettings,
  kscreen, powerdevil, bluedevil, plasma-nm/pa, kscreenlocker,
  polkit-kde-agent, xdg-desktop-portal-kde, drkonqi, kinfocenter,
  kmenuedit, milou, plasma-systemmonitor, etc.

## Dependency map (behaviour → pieces)

| Behaviour | Config | Script/unit | Package/service |
|---|---|---|---|
| Bar + dock + launcher + lockscreen | ~/.local/state/noctalia/settings.toml | noctalia.service (+ autostart dup) | noctalia |
| Dodge windows | kwinrc [Plugins] flag | kwin script noctalia-dodge + 4 dodge units | kwin, systemd user |
| Hyprbars titlebars | kwinrc decoration2, kwinrulesrc | WindowizedBars aurorae theme, windowizedbars-lock.sh autostart | aurorae, kwin |
| No CSD anywhere | environment.d gtk-csd/90-no-csd, fish GTK_CSD | — | qt6-wayland, gtk |
| Right-click off | plasmashellrc, kwinrc Decorations | — | plasma-workspace, kwin |
| Shortcuts | kglobalshortcutsrc, Hypr *.desktop | hotkeys.py + unit, hypr-keys, noctalia-launcher | python-evdev, kwin |
| Lid close no sleep | /etc/systemd/logind.conf | — | systemd-logind |
| Fonts exact | kdeglobals, gtk settings, fontconfig, environment.d/fontreal | — | inter-font, fontreal (**trace**) |
| Icons/cursor | kdeglobals, gtk, qt6ct, ~/.icons/default | — | Adwaita icons, Bibata-Modern-Ice (local) |
| Login screen | /etc/sddm.conf(.d) | qylock pieces (**confirm**) | sddm, material-you-dark theme (hand-installed) |
| Rounded corners | kwinrc [Round-Corners] | — | kwin-effect-rounded-corners-git (AUR) |
| Colour scheme | kdeglobals, CachyDark.colors, qt6ct | — | breeze, qt6ct config |

## Gaps / blocked in this phase

- `pacman -Qkk` full modified-file scan and per-file /etc ownership scan
  were too slow over SSH (broken pipe); patched system files list is
  therefore incomplete. Known hand-installed system pieces:
  SDDM material-you-dark theme, /usr/local/bin/qylock-*,
  /etc/systemd/logind.conf edits, /etc/sddm.conf edits.
  Re-run Qkk locally/background in installer phase.
- fontreal package origin, floatingwallpaper plugin origin,
  Bibata cursor resolution, Klassy role, qylock role, spectacle
  reference, Super+Up/Down intent — all flagged **confirm** above.
- Wallpaper/lockscreen photo + dock launcher image live in ~/Pictures;
  not copied. Licence + Naol's choice needed.
- No app configs bundled yet — exclusions are Naol's choice
  (see EXCLUSIONS.md).
