# Skipped — with plain reasons (no silent drops)

Rule: include everything, exclude personal stuff only. These were
skipped because they are personal data or cannot be sanitised safely.
The apps themselves ARE in the package lists; only their private
profile/session data is out. Friends log in with their own accounts.

- **Google Chrome profile** (`~/.config/google-chrome`) — cookies,
  history, saved logins, session. Not sanitised settings-only.
- **Telegram** (`~/.local/share/TelegramDesktop`) — account session.
- **Thunderbird profile** — mail, account credentials.
- **Spotify** (flatpak data, 248M) — account session/cache.
- **Proton VPN** config (`~/.config/Proton`) — account/session data.
- **gh / GitHub CLI** config — auth token host config.
- **Noctalia private state** — clipboard history, notification
  history (encrypted), recently_used, usage_counts, state.toml.
  settings.toml IS bundled (location scrubbed).
- **fish_variables** — machine/session variables; config.fish bundled.
- **Backups/caches/logs** — *.bak, *.backup-*, *.log, intent.cache,
  mimeinfo.cache, recently-used.xbel, user-places.xbel.
- **muse / muse-bin** in ~/.local/bin — Muse's own binaries, not rice.
- **SDDM session logs** (~/.local/share/sddm/*.log) — logs, not config.
- **IntelliJ workspace/caches** — no options dir exists live, nothing bundled.
- **VS Code History/workspaceStorage/globalStorage** — settings.json,
  snippets and extension list bundled instead.
- **opencode service/cli json** — may hold account state; AGENTS.md bundled.
- **boliviainteligente-…-unsplash.jpg, picture_2026-…jpg, Camera/,
  Screenshots/, Exports/** in ~/Pictures — personal/unreferenced
  photos. Only referenced wallpaper + dock image bundled.
- **Downloads dodge installer scripts** — not verified present;
  the installed dodge script + units they produced ARE bundled.
- **pacman -Qkk patched-file scan** — still owed (too slow over SSH);
  known hand-installed system pieces are bundled (SDDM theme,
  /usr/local/bin/qylock-*, logind lid, sddm theme conf).
