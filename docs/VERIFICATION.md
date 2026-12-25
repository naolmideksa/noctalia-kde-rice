# AS-IS verification — Phase 2 (2026-12-25)

Checked against CHECKLIST.md + Naol's must-include list. Status:
B = bundled as-is · B* = bundled with documented fix/scrub ·
C = confirm needed (CONFIRMS.md) · S = skipped with reason (SKIPPED.md)

| Item | Status | Where |
|---|---|---|
| Dodge windows (script + 4 units + kwinrc flag) | B | home/.local/share/kwin/scripts/noctalia-dodge, home/.config/systemd/user/noctalia-dodge-* |
| Hyprbars universally (WindowizedBars 28px, 14px dots, FIAX) | B | home/.local/share/aurorae/themes/WindowizedBars, kwinrc, kwinrulesrc |
| windowizedbars-lock.sh quirk (Breeze switch-and-back) | B | home/.config/old-autostart-scripts + autostart |
| Min/max/close hidden, CSD off env | B | environment.d/gtk-csd+90-no-csd, fish GTK_CSD=0 |
| Super+Up/Down snap | B | RESOLVED: exact current behaviour (hotkeys.py + Quick Tile) preserved |
| Right-click disabled desktop + titlebar | B | plasmashellrc, kwinrc |
| No KDE bars/taskbar (no panel containment) | B | plasma appletsrc + plasmashellrc |
| Noctalia look exact (bar 25/radius 25, dock 75, Ayu/Osaka jade) | B* | settings.toml, location scrubbed, wallpaper path templated |
| Noctalia single launch | B* | unit kept, autostart duplicate dropped |
| Lockscreen + widgets + grace 10s | B | settings.toml [lockscreen], kscreenlockerrc |
| klockscreen (Earthrise Plasma lockscreen + quickshell-lockscreen + qylock history) | B | home/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen (Earthrise installed result), home/.local/share/quickshell-lockscreen, home/.local/bin/qylock-*; source scripts in scripts/downloads/ |
| Globe wallpaper effect | B | RESOLVED: Earthrise lockscreen — globe wallpaper, planet in front of clock (depth:true), clock rises out from behind globe; latest source scripts/downloads/earthrise-lockscreen-clock-adjusted.sh, installed result bundled as above. No floatingwallpaper plugin involved. |
| Desktop/lockscreen wallpaper | B* | RESOLVED: mywallpaper.jpg confirmed by Naol, EXIF-stripped |
| SDDM theme material-you-dark + conf | B | system/sddm/ |
| qylock greeter (system helpers) | B | RESOLVED: history only; intended login is SDDM material-you-dark |
| Cursor Bibata-Modern-Ice size 24 | B* | Inherits typo corrected; Naol confirmed ("yeah whatever") |
| Fonts exact sizes (Inter 10.5, Adwaita Mono 10.5, GTK Inter 11) | B | kdeglobals, gtk-3.0/4.0, home/.local/share/fonts |
| Font optimisation (fontconfig hintnone, rgba rgb) | B* | home/.config/fontconfig; rgba made rgb per Naol |
| fontreal env | B | RESOLVED: preserved exactly as current (dormant /usr/lib/fontreal), Naol wants the setup he has |
| Icons Adwaita everywhere | B | kdeglobals, gtk, qt6ct, xsettingsd configs |
| Colour scheme CachyDark, qt6ct Fusion/AdwaitaDark | B | color-schemes, qt6ct |
| Rounded corners radius 10 | B | kwinrc + AUR package list |
| Touchpad/desktops/tiling/focus settings | B | kwinrc, kcminputrc |
| Shortcuts all (hotkeys.py 429 lines, hypr-keys, launcher, 332 globals, 22 Hypr launchers) | B | windowized-hotkeys, kwin/scripts, kglobalshortcutsrc, applications/hypr-* |
| Lid close no sleep | B | system/systemd/logind-lid.conf |
| Fish + starship present, kitty/alacritty configs | B | home/.config/fish, kitty, alacritty |
| All apps in package lists (explicit/AUR/flatpak, minus Klassy mistake + ONLYOFFICE pacman duplicate) | B* | packages/; ONLYOFFICE Flatpak only (mime default + live config evidence) |
| App configs settings-only (micro, vlc, flameshot, waypaper, btop, eog, VS Code, ONLYOFFICE; mpv/nautilus/IntelliJ have no settings live; Klassy config removed as mistake) | B* | home/.config/*, apps/ |
| Chrome/Telegram/Thunderbird/Spotify/Proton profiles | S | personal sessions; apps installed, see SKIPPED |
| GNOME alternatives + dconf settings | B | packages + home/.config/dconf/gnome-settings.ini |
| KDE bloat deletion list (incl. spectacle + klassy) | B | packages/kde-bloat-remove.txt, installer removes; zero spectacle refs in bundled configs, shortcuts rewired to Flameshot |
| Debug scripts (window-move-logger, tracker, watcher, log, start-hyprland) | B | kwin/scripts, home/bin |
| Plasma shell local override (lockscreen/logout QML) | B | home/.local/share/plasma/shells |
| Installer backup/packages/bloat/deploy/system/verify/rollback, dry-run | B | install.sh, uninstall.sh |
| Fresh stock CachyOS KDE VM test | ⏳ | NEXT PHASE — not done, do not claim "absolutely same" yet |
| Secrets scan before push | B | grep scan clean (see commit notes) |
| Licence check before public | ⏳ | LICENCES.md; repo stays private |
