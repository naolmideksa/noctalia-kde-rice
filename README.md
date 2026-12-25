# noctalia-kde-rice

Naol's KDE Plasma + Noctalia rice, being turned into a repo that transforms
a normal KDE (CachyOS first) into his exact setup — every small tweak, fix
and quirk included, not just dotfiles.

**Status: WORK IN PROGRESS — Phase 1 (deep audit) done, installer NOT done.**
This repo is private until the audit, exclusion choices, secrets scan and
licence checks are finished. Do not install from it yet.

## What this rice is

- KDE Plasma 6.8.4 on CachyOS (Wayland), with Noctalia 5.8.0 as the shell:
  top bar + dock, launcher, control center, notifications, wallpaper,
  lockscreen — no KDE panel/taskbar.
- Hyprland-style window behaviour on KWin: universal hyprbars-like
  titlebars (custom WindowizedBars Aurorae theme), dodge windows
  (bar/dock auto-hide when a window touches them), Hyprland shortcuts
  via a custom evdev hotkey daemon + KWin scripts.
- KDE bloat removed (Dolphin, Konsole, Kate, Ark, Discover, …) and
  replaced with GNOME alternatives (Nautilus, Eye of GNOME, Evince,
  File Roller, GNOME Calculator/Text Editor/…).
- Right-click menus disabled (desktop containment actions off,
  decoration right-click menu off), no sleep on lid close,
  SDDM + qylock greeter pieces, exact fonts/icons/cursor.

## Docs

- [docs/AUDIT.md](docs/AUDIT.md) — Phase 1 X-ray findings and the
  behaviour → config/script/package/service dependency map.
- [docs/EXCLUSIONS.md](docs/EXCLUSIONS.md) — app/script choice list.
  Everything is included except what Naol marks exclude.
- [docs/CHECKLIST.md](docs/CHECKLIST.md) — must-include checklist with
  found / not-found status. Nothing ships until every item is signed off.

## Roadmap

1. ✅ Deep audit (this phase)
2. ⏳ Naol marks app/script exclusions
3. Bundle configs/scripts/assets (secrets + licence scan first)
4. Installer: backup, install/remove packages, apply in order,
   system-level pieces (SDDM, lid-close, fonts/icons/cursor),
   rollback/uninstall
5. Test on fresh stock CachyOS KDE (VM), then go public
