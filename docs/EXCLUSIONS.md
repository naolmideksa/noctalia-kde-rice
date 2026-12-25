# Exclusion choice list — Naol, mark what to EXCLUDE

Rule: **everything is included except what you mark exclude.**
Bundled apps ship with ALL their configurations as-is.
Reply with the numbers/names you want OUT (e.g. "exclude 12, 30, Spotify").
Anything you don't mark stays in. Core-rice items are listed so you can
see them, but excluding them will break the look/behaviour — say so
explicitly if you really want one out.

## A. Core rice (look/behaviour depends on these)

1. noctalia (bar, dock, launcher, lockscreen, settings.toml)
2. WindowizedBars Aurorae theme + windowizedbars-lock.sh autostart
3. noctalia-dodge KWin script + 4 dodge systemd units
4. windowized-hotkeys (hotkeys.py + unit) — all shortcuts
5. hypr-keys + noctalia-launcher KWin scripts
6. Hypr *.desktop hidden launchers (22)
7. klassy (AUR) + klassyrc — confirm role: fallback or leftover?
8. kwin-effect-rounded-corners-git (AUR)
9. Adwaita icon theme everywhere (papirus-icon-theme installed but unused — exclude papirus?)
10. Bibata-Modern-Ice cursor (local icons)
11. Inter font + Adwaita Mono + fontconfig + fontreal env
12. CachyDark colour scheme + qt6ct AdwaitaDark/Fusion
13. kitty (primary terminal) + its config
14. fish + starship + fish config
15. nautilus (file manager) + config
16. waypaper + config
17. flameshot + swappy (screenshots)
18. SDDM material-you-dark theme + sddm.conf settings
19. qylock greeter pieces + sddm-lock/logout scripts — confirm role
20. Wallpaper + lockscreen photo (~/Pictures) + floatingwallpaper plugin
21. Lid-close ignore (logind.conf), right-click off, CSD off env vars

## B. Daily apps

22. google-chrome (AUR)
23. telegram-desktop
24. thunderbird
25. vlc (+ vlc-plugin-ffmpeg)
26. mpv
27. eog (Eye of GNOME)
28. evince (document viewer)
29. file-roller
30. gnome-calculator
31. gnome-text-editor
32. gnome-control-center
33. gnome-photos
34. gnome-screenshot
35. gnome-characters
36. gnome-logs
37. baobab (disk usage)
38. pavucontrol
39. ONLYOFFICE — pacman onlyoffice-bin AND flatpak desktopeditors (pick one/both/none)
40. alacritty (second terminal)
41. micro (editor)
42. Proton VPN (proton-vpn-gtk-app + service)

## C. Dev

43. Visual Studio Code (flatpak)
44. IntelliJ IDEA Community (flatpak)
45. git + github-cli
46. nodejs + npm
47. php + php-fpm
48. xampp (AUR)
49. mariadb
50. postgresql
51. python + pip + python libs (boto3, pymongo, pyqt6, pytest, …)
52. opencode
53. antigravity-cli
54. meld
55. vim
56. bazelisk, cmake
57. paru + yay (AUR helpers — installer may need one; which?)

## D. Media / fun

58. Spotify (flatpak)
59. ani-cli (AUR)
60. GNOME Snapshot camera (flatpak)

## E. System tools

61. btop
62. glances
63. duf, fastfetch
64. ufw + ufw-extras
65. kup (backups)
66. cachyos-hello / kernel-manager / packageinstaller / wallpapers
67. plymouth + cachyos plymouth theme/bootanimation
68. print-manager, plasma-systemmonitor, kinfocenter, kmenuedit, milou
69. tailscale + openssh (added for this project — presumably exclude)
70. ly display manager (installed, unused — exclude?)

## F. Scripts (yours — mark any to exclude)

71. ~/.config/windowized-hotkeys/hotkeys.py (core, see A4)
72. KWin: noctalia-dodge, hypr-keys, noctalia-launcher (core)
73. KWin: windowized-shortcuts (contents look empty — keep or drop?)
74. KWin debug: window-move-logger, window-tracker-output
75. ~/bin/window-tracker, window-watcher, window-log
76. ~/bin/start-hyprland
77. ~/.local/bin/qylock-greeter, qylock-greeter-dm
78. ~/.local/bin/sddm-lock, sddm-lock-suspend, sddm-logout
79. Downloads dodge installers (install-noctalia-dodge*.sh,
    noctalia-dock-dodge*.sh, fix-noctalia-*.sh, noctalia-colors.sh,
    noctalia-bar.sh) — history/installers, bundle or leave out?
80. ~/.local/bin/muse + muse-bin (Muse's own — presumably exclude)

## G. KDE bloat the installer must DELETE (confirm list)

Already absent on your PC, so installer removes them on a stock KDE:
dolphin, konsole, kate, spectacle, ark, gwenview, okular,
plasma-discover, elisa, dragon, kmail, kontact, akregator, korganizer,
kaddressbook, kwalletmanager, partitionmanager, kdeconnect, kcalc,
kcharselect, kfind, kgpg, kmousetool, krename, kruler, ksystemlog,
ktimer, kwave, skanpage, yakuake, filelight, isoimagewriter, kbackup.
Add/remove any? Note: spectacle is still referenced by a Hypr launcher
and hotkeys — if spectacle stays deleted, those get rewired to
flameshot/gnome-screenshot. Your call.
