# Must-include checklist — status after Phase 1 audit

Legend: ✅ found & mechanism known · ⚠️ found, needs Naol confirm ·
❓ not found yet · ⏳ later phase (bundle/install/test)

## Window behaviour
- [x] Dodge windows — ✅ noctalia-dodge KWin script + 4 systemd units
- [x] Hyprbars-looking bar universally — ✅ WindowizedBars Aurorae +
  kwinrulesrc server-decoration rule for all windows
- [x] Minimize/maximize/close removed/hidden everywhere — ⚠️ buttons
  exist as 14px WindowizedBars dots (FIAX on right, no left buttons),
  CSD disabled via env + server-decoration rule. Confirm this matches
  "remove or hide" intent vs Klassy coloured circles.
- [ ] Snap: disable Super+Up maximizing / Super+Down minimizing — ⚠️
  conflict found: hotkeys.py maps Super+Up→maximize, Super+Down→
  minimize; kglobalshortcuts still has Meta+Up/Down = Quick Tile.
  Confirm exact intent.
- [x] Right-click disabled — ✅ desktop containmentActionsEnabled=false,
  decoration rightClickMenu=false. ⚠️ confirm wider scope.
- [x] No KDE bars/taskbar — ✅ no panel containment; Noctalia bar+dock.

## Look exactly as-is
- [x] Noctalia look — ✅ settings.toml located
  (~/.local/state/noctalia/settings.toml); ⏳ bundle after scrubbing
  location/weather + wallpaper paths.
- [x] Lockscreen + desktop wallpaper — ⚠️ same ~/Pictures photo in
  Noctalia lockscreen, kscreenlocker, floatingwallpaper; licence +
  bundle choice needed.
- [ ] Lockscreen globe wallpaper effect — ⚠️ floatingwallpaper plugin
  identified as likely mechanism; plugin origin not traced.
- [ ] SDDM qylock theme — ⚠️ active SDDM theme is material-you-dark
  (hand-installed); qylock greeter pieces exist but quickshell absent.
  Confirm which is the intended login look.
- [x] Cursor style — ⚠️ Bibata-Modern-Ice present, theme name
  "default", size 24; Inherits line looks mistyped, verify resolution.
- [x] Fonts exact + sizes + optimisation — ✅ Inter 10.5 / Adwaita Mono
  10.5, fontconfig hintnone/antialias, fontreal env. ⚠️ fontreal
  package origin + hinting conflicts to resolve.
- [x] Icon pack exact, everywhere — ✅ Adwaita (KDE/GTK/qt6ct/xsettingsd).
  Papirus installed but unused.

## System behaviour
- [x] No sleep lid close — ✅ logind HandleLidSwitch*=ignore (system).
- [x] All shortcuts as-is — ✅ hotkeys.py + hypr-keys + kglobalshortcuts
  + Hypr launchers mapped. ⏳ bundle.
- [x] KDE bloat/defaults deleted — ✅ absent list captured;
  installer removal list in EXCLUSIONS.md §G, Naol to confirm.
- [x] GNOME alternatives — ✅ nautilus/eog/evince/file-roller/gnome-*
  present with versions in AUDIT.md.

## Apps & scripts
- [ ] Naol exclusion choices — ⏳ waiting on EXCLUSIONS.md marks.
- [ ] Bundled apps with all configs as-is — ⏳ after exclusions.
- [ ] Scripts bundled (minus excluded) — ⏳ after exclusions.
- [ ] Small fixes/patches/quirks — ⚠️ captured: windowizedbars-lock
  theme-switch quirk, plasmashell restart override, dodge bar-height
  mismatch, stale mimeapps/xsettingsd entries, duplicate Noctalia
  launch, duplicate ONLYOFFICE. Full patched-file scan (pacman -Qkk)
  still owed — too slow over SSH this phase.

## Release gates
- [ ] Secrets/private scan of everything bundled — ⏳
- [ ] Licence check (themes/fonts/icons/wallpaper/qylock/Noctalia) — ⏳
- [ ] Installer with backup + rollback — ⏳
- [ ] Fresh stock CachyOS KDE test — ⏳
- [ ] Naol sign-off item by item — ⏳
- [ ] Go public — ⏳ only after all above

## Phase 2 update (2026-12-25)
Naol decision: include ALL apps/scripts, exclude personal stuff only,
everything AS IS (explicit authorisation after safety-check stop).
Bundled + installer + verification: see docs/VERIFICATION.md.
Confirms still open: docs/CONFIRMS.md. Skipped with reasons:
docs/SKIPPED.md. Licences before public: docs/LICENCES.md.
Fresh-VM test still owed — not yet \"absolutely same\" proven.
