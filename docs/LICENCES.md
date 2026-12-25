# Licence / redistribution notes — check before going PUBLIC

Repo is PRIVATE. Bundling as-is for Naol's own restore/friends is one
thing; public redistribution needs these checked:

- **Wallpaper** mywallpaper.jpg — source/licence unknown. Confirm.
  (The missing vimal-s-…-unsplash.jpg would be Unsplash-licence.)
- **Fonts in home/.local/share/fonts**: SF Pro / SF Pro Display
  REMOVED 2026-12-25 (Naol doesn't use them). Google Sans is OFL per Google Fonts FAQ (2026), exact bundled files unverified — replace with official downloads + OFL.txt before public. Google Sans / Google
  Sans Flex kept per Naol (he says open source) — verify exact
  licence before public redistribution. Inter (OFL),
  Outfit (OFL), Font Awesome (free licences), Material Symbols
  (Apache-2.0) are generally redistributable with licence texts.
  Public option: fetch proprietary fonts at install time or drop them.
- **Bibata-Modern-Ice cursor** — GPL-3.0 (Bibata project); keep licence.
- **Adwaita icons** — installed via packages, not bundled. Good.
- **WindowizedBars Aurorae theme, KWin scripts, hotkeys.py,
  quickshell-lockscreen, qylock pieces, material-you-dark SDDM theme**
  — Naol's own/custom; confirm any upstream code + licence (SDDM
  theme QML may derive from upstream themes; quickshell-lockscreen
  imports include Qt/SddmComponents shims).
- **Noctalia** — installed via package, settings bundled only.
  Community palettes bundled (Osaka jade etc.) — check palette licences.
- **CachyDark colour scheme** — config only. (Klassy removed
  2026-12-25: it was a mistake, not part of the rice.)
- **Plasma shell local override**
  (home/.local/share/plasma/shells/org.kde.plasma.desktop) — KDE
  Plasma code, GPL/LGPL; keep SPDX headers (present).
- **cachyos-linux.svg** dock image — CachyOS artwork; check trademark.
