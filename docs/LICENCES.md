# Licence / redistribution notes — check before going PUBLIC

Repo is PRIVATE. Bundling as-is for Naol's own restore/friends is one
thing; public redistribution needs these checked:

- **Wallpaper** mywallpaper.jpg — source/licence unknown. Confirm.
  (The missing vimal-s-…-unsplash.jpg would be Unsplash-licence.)
- **Fonts in home/.local/share/fonts** (65M): Google Sans / Google
  Sans Flex and SF Pro / SF Pro Display are proprietary (Google/Apple)
  — do NOT redistribute publicly without rights. Inter (OFL),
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
- **CachyDark colour scheme, Klassy config** — config only; Klassy
  itself via AUR.
- **Plasma shell local override**
  (home/.local/share/plasma/shells/org.kde.plasma.desktop) — KDE
  Plasma code, GPL/LGPL; keep SPDX headers (present).
- **cachyos-linux.svg** dock image — CachyOS artwork; check trademark.
