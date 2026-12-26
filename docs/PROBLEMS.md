# Problems found (Phase 3 hunt, 2026-12-25)

Four parallel investigators: completeness diff, installer logic,
dependencies/compat, simulated deploy + licences. Governing principle
(Naol): exact setup he has now; mistakes must not return; personal excluded.

Status key: FIXED = fixed in repo/installer and pushed. OPEN = still to do.
NEEDS-NAOL = his decision. VM-ONLY = only a fresh stock CachyOS KDE VM
install can prove it. Nothing here claims "absolutely same" until VM test.

## Blockers found

1. systemd `.wants` entries bundled as regular files, not symlinks —
   `systemctl --user enable` would collide/fail silently. **FIXED** (3a/3b):
   wants dirs removed from bundle; installer enables noctalia, hotkeys and
   plasma-plasmashell and reports enable failures.
2. System qylock helpers deployed with literal `@HOME@`/`@USER@`, hardcoded
   UID 1000, predictable world-accessible `/tmp` password files, and
   quickshell/greetd/Hyprland not installed. **FIXED**: qylock is archived
   history only; installer no longer installs the helpers. Earthrise
   (Plasma lockscreen) is the real lockscreen and needs no quickshell.
3. Default file manager pointed at deleted Dolphin; Chrome Wayland desktop
   override missing (fresh Chrome would run XWayland). **FIXED**: mime →
   Nautilus; Chrome override bundled.
4. Installer never set login shell, display manager, or system services;
   three DMs installed (sddm/ly/plasma-login-manager), SDDM assumed.
   **FIXED**: ly/plasma-login-manager moved to optional list; installer
   disables plasmalogin/ly, enables sddm, verifies display-manager target,
   offers chsh fish, adds input/video/audio/storage/network groups.
   Live `/etc/sddm.conf` greeter settings captured into the drop-in.
5. No system upgrade before a 282-package all-or-nothing transaction;
   failures warned and exit was always 0. **FIXED**: `pacman -Syu` first,
   core failure aborts, AUR/flatpak per-item, failure summary + non-zero exit.
6. Whole-machine snapshot forced on other hardware: kernels, limine,
   intel microcode/drivers, servers, tailscale/openssh. **FIXED**: split
   into `pacman-hardware-optional.txt` (never auto-installed) and
   `pacman-optional.txt` (`--with-optional` only).
7. Bloat removal: `plasma-discover` is not a package (real: `discover`);
   meta-packages could block the whole removal; `-Rns` cascade.
   **FIXED**: renamed, metas removed first, per-package removal + verify
   dolphin/discover/spectacle/klassy absent. `onlyoffice-bin` added.
8. Backup covered 11 paths; uninstall was merge-only and left the rice
   running; re-run overwrote the stock backup pointer. **FIXED**:
   manifest backup of every deploy destination + system files + dconf
   dump; first-backup pointer preserved; uninstall restores replaced and
   deletes added files, disables units. Packages/bloat not reversed
   (documented).
9. Shortcuts registered twice (kglobalshortcuts launchers + evdev daemon)
   cancelling panel toggles; overlapping chords multi-fired; GUI launches
   killed by 5s timeout; screenshots used ffmpeg x11grab on hardcoded
   `:1`; `flameshot -f` invalid. **FIXED**: exact-chord dispatch, daemon
   no longer handles kglobal-owned chords, detached GUI spawn, Flameshot
   gui/full, log capped at 1 MB, Super+Q close implemented.
10. No safe test mode: `--no-packages --no-system` still touched dconf,
    systemd, caches, bloat. **FIXED**: `--config-only --target-home DIR`.
    Simulated fresh deploy into fake HOME passed: 536 files, 89 symlinks,
    0 broken links, 0 placeholders, verify 12/12 config checks.

## Major found

11. Live-only rice files missing: uwsm env (cursor/qt6ct), `.gtkrc-2.0`,
    kwalletrc, kaccessrc, user-dirs.locale, flatpak overrides (Snapshot
    camera!), custom hicolor icons. **FIXED**: all bundled (uwsm BROWSER
    corrected firefox→google-chrome-stable; firefox was never installed).
12. Monitor-specific state: eDP-1/1920×1080 pins in settings.toml, tiling
    UUIDs, plasmashell geometries; `kwinoutputconfig.json` not bundled.
    **OPEN/VM-ONLY**: documented 1080p eDP-1 assumption; different
    hardware may need Noctalia/KWin regeneration. Brightness/scale default.
13. Wallpaper refs inconsistent: plasmashellrc still pointed at missing
    Unsplash file. **FIXED**: repointed to mywallpaper.jpg everywhere.
14. `apps/` gaps + false docs: no IntelliJ options, no VS Code snippets,
    empty mpv/nautilus config dirs claimed as bundled; `/usr/local/bin/code`
    wrapper missing so 48 extensions silently skipped. **FIXED**: code
    wrapper bundled+installed, extension install via flatpak export CLI
    with failure reporting, docs corrected. IntelliJ settings do not
    reproduce (no options dir exists live) — **OPEN**, documented.
15. KWin ghost: kwinrc enabled unbundled `windowized-shortcuts`;
    `noctalia-launcher` used Plasma 5 metadata, not enabled;
    `hypr-calculator.desktop` referenced but missing. **FIXED**: ghost
    entries removed, launcher script removed, calculator launcher created.
16. Full Plasma shell override (69 files) shadowed upstream fixes.
    **FIXED**: trimmed to the 2 changed lockscreen QML + earth.jpg +
    clock.ttf + glass.frag.qsb + metadata. **VM-ONLY**: confirm KPackage
    overlay still loads with only changed files on Plasma 6.8.4.
17. Rounded-corners is an unpinned AUR `-git` KWin ABI plugin.
    **OPEN**: rebuild after every KWin update; pin known-good commit
    (live r19) in a future pass; VM-test.
18. AUR list installed makedep leftovers (sdx/tclkit/ucl) and unused
    python-retry/timeout-decorator as explicit. **FIXED**: trimmed to
    ani-cli, google-chrome, kwin-effect-rounded-corners-git, xampp.
    xampp AUR is old (2024) — security note, **NEEDS-NAOL** keep/drop.
19. Dormant pieces implied active: xsettingsd (not running), qt6ct (not
    installed, `__HOME__` placeholder), starship (no init), fontreal env
    (package absent; source in ~/fontreal-build, MIT, not bundled),
    waypaper backend hyprpaper (absent). **FIXED/DOCUMENTED**: exact
    current behaviour preserved (dormant stays dormant), qt6ct placeholder
    fixed, waypaper backend=none + plasma-apply-wallpaperimage post
    command, xsettingsd added to explicit list. fontreal effect would
    need pinned upstream package + VM test — **NEEDS-NAOL**.
20. Dependency-only chains invisible: fish, flatpak, dconf, qt6-tools,
    ffmpeg, portals, adwaita fonts/icons. **FIXED**: added to explicit
    list, plus wl-clipboard, gnome-calculator. Inter duplicated
    (package + bundled TTFs; package wins live) — kept, harmless.
21. Local opencode binary shadowed packaged one via fish PATH.
    **FIXED**: `~/.opencode/bin` removed from bundled fish config;
    packaged opencode is source of truth fresh.
22. Deploy into running Plasma may be rewritten on logout; panel verify
    was file-exists false positive. **FIXED**: TTY/reboot guidance,
    verify greps for panel containment. **VM-ONLY** first-login sequence.
23. Flatpak system-scope polkit prompts; sudo re-prompts; no EUID guard.
    **FIXED**: `--user` flatpak, sudo keepalive, root-run refusal.
24. Privacy/state leaks: okular/dolphin/kate/gwenview/spectacle rc for
    removed apps, Telegram bookmark, ksmserver VLC session + userId,
    dconf calculator history, `__pycache__`. **FIXED**: removed/scrubbed.
25. SDDM theme copied with user ownership into /usr/share. **FIXED**:
    chown root, drop-ins `install -m644 -o root`.
26. Noctalia settings: max_length 35 below minimum, firefox pin.
    **FIXED**: 40, pin removed. eDP-1 pins remain (see 12).

## Minor / documented

27. QML import symlinks dereferenced in quickshell-lockscreen (history
    only now). Cursor index.theme newline. `/usr/sbin` vs `/usr/bin`
    unit paths (works on Arch). Plasma override StartLimit section
    **FIXED** to [Unit]. Hypr remnants (`~/.config/hypr`, start-hyprland)
    deployed broken — archive, documented. Micro syntax tree duplicates
    stock. Locale/timezone/keyboard not set by installer (stock assumed;
    Naol is Africa/Addis_Ababa — **NEEDS-NAOL** whether to set).
28. Groups: installer adds input/video/audio/storage/network;
    nopasswdlogin deliberately not added (security). Locale, portals.conf,
    kwallet/PAM, power-profiles state are stock-default dependent.
29. Rolling packages, no version pinning: fresh install gets current
    CachyOS, not the 2026-12-25 snapshot. x86-64-v3 CPU required.
    Plasma version check warns if not 6.8.

## Licences (public-release blockers)

30. Almost no licence texts bundled. **OPEN**: add LICENSES/ with
    OFL (Google Sans — now OFL per Google Fonts FAQ, but exact bundled
    files unverified; replace with official downloads), Bibata GPL-3.0
    notice+source, KDE/Qt QML SPDX, SDDM theme MIT text, palettes/micro.
31. Wallpaper provenance unknown: mywallpaper.jpg, earth.jpg, bg.png,
    clock.ttf (Poppins-derived). **NEEDS-NAOL**: source/licence or replace
    before public. CachyOS SVG trademark-sensitive: nominative use note
    or replace. EXIF stripping does not grant rights.

## Verified OK

- Bundle fidelity: 643 paths byte-identical to live after templating,
  modes and cursor symlinks correct, zero naolmid/home/hostname leaks.
- Noctalia 5.8.0 is a CachyOS repo package; settings validate; all
  `noctalia msg` commands used exist. hotkeys evdev dep explicit.
  Earthrise imports/assets satisfied on Plasma 6.8.4, no quickshell.
  Dodge/hypr-keys KWin scripts correct Plasma 6 API. Aurorae theme
  complete. Flatpak list exact. Package lists exist in repos/AUR today
  (285/291 explicit in repos, rest AUR) before Phase 3 trims.
- `pacman -Qkk` scoped (plasma-workspace, kwin, sddm, noctalia,
  kdecoration, kscreenlocker, plasma-desktop): 0 altered files.
  Full-system Qkk still owed (slow). /etc rice paths root-owned, clean.
- Tests this phase: bash -n OK, dry-run exit 0, config-only fake-HOME
  deploy + verify 12/12, TOML/JSON parse OK, py_compile hotkeys OK,
  verify-only on live correctly FAILs mime/drop-in/klassy (not yet
  deployed there — expected).

## Remaining before public

1. Fresh stock CachyOS KDE VM install test (host-passthrough CPU):
   packages, bloat+metas, DM, first login, panel, dodge, hyprbars,
   Earthrise lock, shortcuts single-fire, rollback.
2. Licence texts + wallpaper/font provenance (30/31).
3. Naol decisions: xampp keep/drop, fontreal effect or dormant,
   timezone/locale setting, Klassy removal from his own PC,
   rounded-corners pin.
4. Full pacman -Qkk scan.

## First real install (Nesr, 2026-12-26) — fixed in installer

Real-hardware install from CachyOS Hyprland, KDE added, rice deployed,
verify 23/23, Hyprland/GNOME/greetd removed after. Bugs found live:

- Packages dropped from repos (`python-retry`, `python-timeout-decorator`)
  abort the whole core transaction. Moved to AUR list; installer now
  pre-checks resolution with `pacman -S --print` before installing.
- Stock `yay-bin`/`paru-bin` conflict with source helpers; `--noconfirm`
  defaults to keeping them. Installer removes `-bin` first.
- `--needed` does not mark pre-installed deps explicit, so recursive
  `plasma-meta` removal cascaded and deleted Plasma. Installer marks core
  explicit and removes metas non-recursively.
- Flatpak/AUR loops reading lists from stdin: the child eats the rest of
  the list. All loop children get `</dev/null`.
- Deploy writing through pre-existing symlinks (quickshell QML imports
  pointing at root-owned /usr/lib) = permission denied. Installer replaces
  destination symlinks instead.
- Plasma shell override only carries lockscreen but its `metadata.json`
  shadows the system shell package: "problem loading QUrl("")" + stock
  panel returns. Installer fills contents/ from the system copy.
- `hotkeys.py` used `KEY_KP_HOME` etc, absent in python-evdev 2.0; daemon
  crashed on keypress. Now KEY_KP7/9/1/3.
- Appletsrc activity UUID is machine-specific; mismatch recreates stock
  panel. Installer rewrites it from kactivitymanagerdrc.
- Stock scale can be 1.35; rice is captured at scale 1. Installer sets
  eDP-1 scale 1 when a Wayland session is present.
- `cachyos-hypr-noctalia` meta depends on Dolphin; bloat removal must
  remove that meta first.
- `plasma-fallback-session-restore` autostart races Wayland and crashes;
  disabled via Hidden autostart override in home/.
- Big Flatpaks (IntelliJ/Spotify/OnlyOffice/VS Code) made install crawl on
  slow networks. Removed from flatpak list and dock pins; VS Code is the
  pacman `visual-studio-code-bin` (`com.microsoft.VSCode` pin). Only
  Snapshot remains as Flatpak.
- Automation: `--yes` runs prompt-free after sudo, `--remove-old-desktops`
  removes Hyprland/GNOME/greetd after verify, `--skip-extensions` skips
  VS Code extensions, preflight warns on AC/disk, banner + step progress.
