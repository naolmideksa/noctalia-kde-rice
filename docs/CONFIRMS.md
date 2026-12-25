# Confirms needed from Naol (nothing silently decided)

Decision already made by Naol (2026-12-25): **include ALL apps/scripts,
exclude personal stuff only, everything AS IS.**

Still needing his word — current behaviour was preserved as-is meanwhile:

1. **Super+Up / Super+Down** — you said disable maximize/minimize snap.
   Your hotkeys.py maps Super+Up→maximize/restore, Super+Down→minimize,
   and kglobalshortcutsrc has Meta+Up/Down = Quick Tile. Preserved
   exactly as-is. Confirm: kill KDE Quick Tile only, keep Hypr actions?
2. **qylock vs material-you-dark** — active SDDM theme is
   material-you-dark (hand-installed). qylock greeter pieces +
   quickshell-lockscreen (klockscreen) are bundled as-is; quickshell
   itself is not installed on your PC, so qylock looks dormant.
   Confirm intended login/lock look. Installer preserves active SDDM
   theme and bundles qylock pieces without switching your login.
3. **Wallpaper file missing** — Noctalia lockscreen/wallpaper and
   kscreenlocker pointed at `~/Pictures/vimal-s-GBg3jyGS-Ug-unsplash.jpg`,
   which does not exist on your PC. Plasma desktop uses
   `mywallpaper.jpg` (bundled, EXIF stripped). Bundled configs point
   at mywallpaper.jpg. Confirm, or supply the Unsplash file.
4. ~~**Globe wallpaper effect**~~ RESOLVED 2026-12-25 by Naol: it is
   his Earthrise Plasma lockscreen (script-built with Claude, latest
   `earthrise-lockscreen-clock-adjusted.sh`, archived in
   `scripts/downloads/`). Globe wallpaper, planet in front of the
   clock, clock rises out from behind the globe, Material You input.
   Installed result already bundled and verified identical to live.
   No floatingwallpaper plugin involved.
5. **Klassy role** — installed with macOS circle buttons, but active
   decoration is WindowizedBars. Both bundled as-is.
6. **Cursor Inherits typo** — `~/.icons/default/index.theme` said
   `Inherits=Bibata-Modern-IceBibata-Modern-Ice` (concatenated).
   Bundled copy corrected to `Bibata-Modern-Ice` (your intended
   cursor, size 24). Confirm cursor actually showed as Bibata.
7. **fontreal** — environment.d/fontreal.conf points at
   `/usr/lib/fontreal`, which does not exist; no package owns it.
   Env file bundled as-is (dormant). Where did fontreal come from?
8. **Dodge bar height** — script uses 26, settings.toml thickness 25.
   Both preserved as-is.
9. **Spectacle references** — spectacle is deleted but Hypr launchers/
   hotkeys referenced it. Bundled copies rewired spectacle→flameshot.
   Confirm flameshot is the intended screenshot tool.
10. **Duplicate Noctalia launch** — systemd unit + autostart both
    launched it. Installer keeps the unit only.
11. **ONLYOFFICE duplicate** — pacman onlyoffice-bin AND flatpak.
    Both in package lists as-is; flatpak config bundled.
12. **Hinting conflicts** — fontconfig hintnone vs GTK hintfull,
    fonts.conf rgba=none vs conf.d rgba=rgb. All preserved as-is.
13. **xsettingsd DecorationLayout** still advertises
    minimize,maximize,close — preserved as-is, confirm stale.
14. **Wallpaper/font licences** — see LICENCES.md before going public.
