# noctalia-kde-rice

Naol's KDE Plasma + Noctalia rice for **CachyOS** — the whole
transformation, as-is: Noctalia bar/dock/launcher/lockscreen, dodge
windows, WindowizedBars hyprbars titlebars on every window, no KDE
panel/taskbar, right-click disabled, all shortcuts (hotkeys daemon +
KWin scripts), klockscreen (Earthrise), SDDM material-you-dark (the intended login; qylock pieces archived as history only),
exact fonts/sizes/icons/cursor, GNOME alternatives, KDE bloat
removed, and every app + config (personal data excluded).

> **Status: proven on real hardware (2026-12-26).** Installed from
> CachyOS Hyprland on a second laptop: KDE staged, rice deployed,
> verify 23/23, Hyprland/GNOME/greetd removed after. Every bug found
> live is fixed in the installer and logged in docs/PROBLEMS.md.

## Install (CachyOS KDE or Hyprland, Plasma 6.8 Wayland)

From Hyprland the installer stages KDE first, then tells you to reboot,
login Plasma, and re-run it. Hyprland stays as escape hatch until the
rice verifies, then `--remove-old-desktops` removes it.

```bash
git clone https://github.com/naolmideksa/noctalia-kde-rice.git
cd noctalia-kde-rice
./install.sh --dry-run   # see everything it would do
./install.sh             # backup, packages, bloat removal, configs,
                         # system pieces (sudo), services, verify
```

Then log out and back in (SDDM theme, lid-close, input group for the
shortcuts daemon, environment variables).

Options: `--yes`, `--no-packages`, `--no-system`, `--keep-bloat`,
`--verify-only`, `--remove-old-desktops`, `--skip-extensions`. Rollback: `./uninstall.sh` restores the timestamped
backup install.sh made (packages are not auto-removed).

## Layout

- `home/` — mirrors `$HOME` (configs, scripts, themes, fonts, cursor,
  wallpaper); `@HOME@`/`@USER@` templated at install time.
- `system/` — SDDM material-you-dark theme + conf, logind lid-close drop-in, code wrapper; qylock helpers archived, NOT installed.
- `packages/` — pacman explicit, AUR, flatpak lists + KDE bloat removal list.
- `apps/` — VS Code settings/extensions.
- `docs/` — AUDIT, CHECKLIST, EXCLUSIONS, VERIFICATION, CONFIRMS,
  SKIPPED, LICENCES.

Personal stuff is never bundled: no logins, tokens, history,
documents, account or location data. App settings ship as-is,
sanitised. Chrome/Telegram/Thunderbird/Proton profiles are
skipped for that reason (apps still install) — see docs/SKIPPED.md.

## Automated install

```bash
./install.sh --yes --remove-old-desktops
```

Prompt-free after sudo password. Removes Hyprland/GNOME/greetd sessions
after verification. Big Flatpaks (IntelliJ/Spotify/OnlyOffice) are not
installed; only GNOME Snapshot. Add `--skip-extensions` to skip VS Code
extensions.
