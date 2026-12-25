# Source scripts archive (~/Downloads)

These are the original `.sh` scripts Naol used (many written with Claude)
to build pieces of this rice, archived 2026-12-25 exactly as found in
`~/Downloads`, filenames preserved, after a secrets/personal scan
(clean: only QML password-field code and one public git-clone URL).

**You do not need to run these.** The installer already deploys the
installed result of the final versions. These are source/history: how
each piece was made, and every iteration Naol tried. Do not run them
blindly on a live system — several overwrite Plasma shell overlays,
lockscreen files, KWin config or SDDM wiring, and older iterations
were superseded for a reason. Read first, run as your user (not sudo)
only if you know which final version you want.

## Families and final versions

| Family | Files | Latest / final | What it built |
|---|---|---|---|
| earthrise-lockscreen | 12 | `earthrise-lockscreen-clock-adjusted.sh` (2026-12-24) | **The klockscreen globe effect.** Plasma 6 lockscreen overlay: globe wallpaper (`earth.jpg` embedded), planet layer in front of the clock (`depth: true`), clock rises out from behind the globe, Material You password input, `clock.ttf` embedded. Installed result bundled in `home/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/`. |
| claude-material-lockscreen-plasma68 | 2 | `claude-material-lockscreen-plasma68 (1).sh` | Material lock screen for Plasma 6.8, native auth preserved. |
| material-lockscreen | 5 | `material-lockscreen (4).sh` | Material-style KDE lock screen overlay iterations. |
| qylock-material-you | 5 | `qylock-material-you-plasma-6.8.sh` | Qylock-inspired Material You styling for native KScreenLocker. |
| material-you-kde-lock | 1 | `material-you-kde-lock.sh` | Material You SDDM artwork + PAM locker + Noctalia actions. |
| sddm-everywhere | 1 | `sddm-everywhere.sh` | SDDM greeter handoff wired to lock actions (qylock greeter pieces). |
| kde-hyprbars | 4 | `kde-hyprbars-v3.sh` | WindowizedBars hyprbars titlebar port for KDE. |
| kde-bars-everywhere / kde-universal / kde-fix-chrome-corners | 3 | `kde-universal.sh` etc. | Bar on every window/dialog, KWin shadow/corner stripping, Chrome corner fix. |
| kde-fonts / kde-fontfix | 2 | `kde-fonts.sh` | Font sizes/optimisation. |
| hypr-keys-kde | 1 | `hypr-keys-kde.sh` | Hyprland-style shortcuts on KDE. |
| noctalia dodge (install-noctalia-dodge v1-v4, noctalia-dock-dodge, noctalia-dodge-all, fix-noctalia-dock-overlap) | 10 | `noctalia-dodge-all.sh` | Dodge-windows for Noctalia bar + dock (KWin script + systemd units). |
| noctalia-bar / noctalia-colors | 2 | `noctalia-bar.sh` | Noctalia top bar look/colours from windowized-hyprland. |
| fix-noctalia-logout-super-l | 1 | `fix-noctalia-logout-super-l.sh` | Noctalia session actions repair, Meta+L to KScreenLocker. |
| opencode-better-habits | 1 | `opencode-better-habits.sh` | OpenCode global AGENTS.md working rules. |

## All archived files

- `downloads/claude-material-lockscreen-plasma68 (1).sh`
- `downloads/claude-material-lockscreen-plasma68.sh`
- `downloads/earthrise-lockscreen (1).sh`
- `downloads/earthrise-lockscreen (2).sh`
- `downloads/earthrise-lockscreen (3).sh`
- `downloads/earthrise-lockscreen (4).sh`
- `downloads/earthrise-lockscreen (5).sh`
- `downloads/earthrise-lockscreen-10percent-up.sh`
- `downloads/earthrise-lockscreen-2percent-up.sh`
- `downloads/earthrise-lockscreen-clock-20-percent-smaller.sh`
- `downloads/earthrise-lockscreen-clock-adjusted.sh`
- `downloads/earthrise-lockscreen-final.sh`
- `downloads/earthrise-lockscreen-modified.sh`
- `downloads/earthrise-lockscreen.sh`
- `downloads/fix-noctalia-dock-overlap.sh`
- `downloads/fix-noctalia-logout-super-l.sh`
- `downloads/hypr-keys-kde.sh`
- `downloads/install-noctalia-dodge-v2.sh`
- `downloads/install-noctalia-dodge-v3.sh`
- `downloads/install-noctalia-dodge-v4 (2).sh`
- `downloads/install-noctalia-dodge-v4 (3).sh`
- `downloads/install-noctalia-dodge-v4.sh`
- `downloads/install-noctalia-dodge.sh`
- `downloads/kde-bars-everywhere.sh`
- `downloads/kde-fix-chrome-corners.sh`
- `downloads/kde-fontfix.sh`
- `downloads/kde-fonts.sh`
- `downloads/kde-hyprbars (1).sh`
- `downloads/kde-hyprbars-v2.sh`
- `downloads/kde-hyprbars-v3.sh`
- `downloads/kde-hyprbars.sh`
- `downloads/kde-universal.sh`
- `downloads/material-lockscreen (1).sh`
- `downloads/material-lockscreen (2).sh`
- `downloads/material-lockscreen (3).sh`
- `downloads/material-lockscreen (4).sh`
- `downloads/material-lockscreen.sh`
- `downloads/material-you-kde-lock.sh`
- `downloads/noctalia-bar.sh`
- `downloads/noctalia-colors.sh`
- `downloads/noctalia-dock-dodge (2).sh`
- `downloads/noctalia-dock-dodge.sh`
- `downloads/noctalia-dodge-all.sh`
- `downloads/opencode-better-habits.sh`
- `downloads/qylock-material-you-plasma-6.8.sh`
- `downloads/qylock-material-you-plasma-lockscreen-fixed.sh`
- `downloads/qylock-material-you-plasma-lockscreen-v3.sh`
- `downloads/qylock-material-you-plasma-lockscreen.sh`
- `downloads/qylock-material-you.sh`
- `downloads/sddm-everywhere.sh`
