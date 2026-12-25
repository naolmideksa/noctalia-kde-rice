# Confirms — ALL RESOLVED by Naol (2026-12-25)

Governing principle (Naol): "I want the exact thing I have now on the
pc. Exactly what it does now... I did a lot of things to finally be
satisfied by the ones I have now and from what I installed I removed
a lot of stuff too... exact things I have now."

1. **Super+Up/Down** — exact current behaviour. hotkeys.py +
   Quick Tile preserved exactly as bundled. No change.
2. **SDDM login** — material-you-dark confirmed (Naol: "I said
   qylock but mybad. I meant sddm material you dark yes").
   Installer keeps material-you-dark; qylock pieces/scripts remain
   archived as history only, not the intended login.
3. **Wallpaper** — use mywallpaper.jpg. Done (bundled, EXIF
   stripped, configs point at it).
4. **Globe effect** — Earthrise lockscreen, resolved earlier.
5. **Klassy was a mistake** — REMOVED from installer package lists
   (pacman-explicit + AUR), bundled klassyrc deleted, `klassy`
   added to kde-bloat-remove.txt so the installer deletes it if
   present. WindowizedBars stays.
6. **Cursor** — "yeah whatever": corrected Bibata-Modern-Ice
   size 24 kept.
7. **Fonts/fontreal** — Naol doesn't know which tweak satisfied
   him; wants the one he has now. Exact current font configs,
   sizes and fontreal env preserved as bundled. No change.
8. **Dodge height** — "the one I have now, I don't know which":
   script 26 + settings 25 both preserved exactly (that is the
   current behaviour).
9. **Spectacle** — must be deleted by the repo ("spectacle is
   ugly"); all shortcuts rewired to Flameshot (his screenshot
   app). Verified: zero spectacle references in bundled
   configs/launchers/hotkeys; spectacle is in the removal list.
   (Docs + scripts/downloads archive mention it as history only.)
10. **Noctalia double launch** — "do what's better": single
    systemd user unit, autostart duplicate dropped.
11. **ONLYOFFICE once** — Flatpak kept, pacman onlyoffice-bin
    removed from installer list. Evidence: default document mime
    handler is org.onlyoffice.desktopeditors.desktop (Flatpak id);
    live config exists only under
    ~/.var/app/org.onlyoffice.desktopeditors/config/onlyoffice
    (~/.config/onlyoffice does not exist). Its config stays bundled.
12. **Font hinting** — rgba made rgb consistently
    (fonts.conf rgba none -> rgb, matching conf.d 10-subpixel-rgb
    and xsettingsd Xft/RGBA rgb). Other exact font settings
    untouched.
13. **Window buttons** — removed everywhere: xsettingsd
    Gtk/DecorationLayout ":minimize,maximize,close" -> ":".
14. **Licences** — Google Sans kept (Naol: open source); SF Pro /
    SF Pro Display fonts REMOVED from bundle (unused; the sf-pro
    dir only held an Inter.zip archive, Inter itself stays).
    See LICENCES.md. Wallpaper licence still to confirm before
    public.
