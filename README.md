# noctalia-kde-rice

Naol's KDE Plasma + Noctalia rice for **CachyOS** — the whole
transformation, as-is: Noctalia bar/dock/launcher/lockscreen, dodge
windows, WindowizedBars hyprbars titlebars on every window, no KDE
panel/taskbar, right-click disabled, all shortcuts (hotkeys daemon +
KWin scripts), klockscreen (Earthrise), SDDM material-you-dark (the intended login; qylock pieces archived as history only),
exact fonts/sizes/icons/cursor, GNOME alternatives, KDE bloat
removed, and every app + config (personal data excluded).

> **Status: work in progress, private.** Phase 1 audit + Phase 2
> bundle/installer done. NOT yet tested on a fresh stock CachyOS KDE
> install — that VM test is the next phase. Do not treat as proven
> "absolutely same" until then. See docs/VERIFICATION.md,
> docs/CONFIRMS.md, docs/SKIPPED.md, docs/LICENCES.md.

## Install (stock CachyOS KDE, Plasma 6.8 Wayland)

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
`--verify-only`. Rollback: `./uninstall.sh` restores the timestamped
backup install.sh made (packages are not auto-removed).

## Layout

- `home/` — mirrors `$HOME` (configs, scripts, themes, fonts, cursor,
  wallpaper); `@HOME@`/`@USER@` templated at install time.
- `system/` — SDDM material-you-dark theme + conf, logind lid-close drop-in, code wrapper; qylock helpers archived, NOT installed.
- `packages/` — pacman explicit, AUR, flatpak lists + KDE bloat removal list.
- `apps/` — VS Code settings/extensions, ONLYOFFICE conf (IntelliJ: no options exist live, not bundled).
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
