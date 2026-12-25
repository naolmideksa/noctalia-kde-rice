#!/usr/bin/env python3
# Hyprland (windowized-hyprland) shortcuts on KDE Plasma 6.
# Apply:   bash hypr-keys-kde.sh
# Restore: bash hypr-keys-kde.sh restore
""":"
exec python3 "$0" "$@"
":"""
import json, os, shutil, subprocess, sys, time
from pathlib import Path

HOME = Path.home()
BACKUP = HOME / ".local/share/hypr-keys-backup.json"
APPS = HOME / ".local/share/applications"
KWS = HOME / ".local/share/kwin/scripts/hypr-keys"

def bus(*a):
    r = subprocess.run(["busctl", "--user", "--json=short", "call", *a],
                       capture_output=True, text=True, check=True)
    return json.loads(r.stdout)["data"] if r.stdout.strip() else []

def accel(method, *a):
    return bus("org.kde.kglobalaccel", "/kglobalaccel", "org.kde.KGlobalAccel", method, *a)

def strs(l):
    return [str(len(l)), *l]

def all_actions():
    out = []
    for comp in accel("allMainComponents")[0]:
        out += accel("allActionsForComponent", "as", *strs(comp))[0]
    return out

def get_keys(aid):   # list of 4-int key sequences
    return [s[0] for s in accel("shortcutKeys", "as", *strs(aid))[0]]

def set_keys(aid, seqs):
    args = [*strs(aid), str(len(seqs))]
    for s in seqs:
        args += [str(len(s)), *map(str, s)]
    accel("setForeignShortcutKeys", "asa(ai)", *args)

MODS = {"Shift": 0x02000000, "Ctrl": 0x04000000, "Alt": 0x08000000,
        "Meta": 0x10000000, "Num": 0x20000000}
NAMES = {"Esc": 0x01000000, "Tab": 0x01000001, "Backtab": 0x01000002,
    "Backspace": 0x01000003, "Return": 0x01000004, "Del": 0x01000007, "Print": 0x01000009,
    "Home": 0x01000010, "Left": 0x01000012, "Up": 0x01000013, "Right": 0x01000014,
    "Down": 0x01000015, "PgUp": 0x01000016, "PgDown": 0x01000017, "End": 0x01000011,
    "Space": 0x20, "Period": 0x2e, "Minus": 0x2d, "Plus": 0x2b, "Equal": 0x3d,
    "VolDown": 0x01000070, "VolMute": 0x01000071, "VolUp": 0x01000072,
    "Play": 0x01000080, "Prev": 0x01000082, "Next": 0x01000083, "Pause": 0x01000085,
    "MicMute": 0x01000113, "BrightUp": 0x010000b2, "BrightDown": 0x010000b3,
    "Calc": 0x010000cb}
NAMES.update({f"F{i}": 0x01000030 + i - 1 for i in range(1, 13)})

def key(text):
    *mods, k = text.split("+")
    code = NAMES[k] if k in NAMES else ord(k.upper())
    for m in mods:
        code |= MODS[m]
    return [code, 0, 0, 0]

# KDE's own window actions
KWIN = {
 "Window Close": ["Alt+F4", "Meta+Q"],
 "Kill Window": ["Ctrl+Alt+Esc"],
 "Window Maximize": ["Meta+Up", "Meta+PgUp"],
 "Window Minimize": ["Meta+M", "Meta+PgDown"],
 "Show Desktop": ["Meta+D"],
 "Window Above Other Windows": ["Meta+Alt+P"],
 "Window Fullscreen": ["F11", "Meta+F"],
 "Window Quick Tile Left": ["Meta+Left"],
 "Window Quick Tile Right": ["Meta+Right"],
 "Window Quick Tile Top Left": ["Meta+Alt+Up", "Meta+Num+Home"],
 "Window Quick Tile Top Right": ["Meta+Alt+Right", "Meta+Num+PgUp"],
 "Window Quick Tile Bottom Left": ["Meta+Alt+Left", "Meta+Num+End"],
 "Window Quick Tile Bottom Right": ["Meta+Alt+Down", "Meta+Num+PgDown"],
 "Walk Through Windows": ["Alt+Tab", "Meta+Tab"],
 "Walk Through Windows (Reverse)": ["Alt+Shift+Tab", "Alt+Shift+Backtab"],
 "Overview": ["Meta+W"],
 "Window One Desktop to the Right": ["Meta+Ctrl+Shift+Right"],
 "Window One Desktop to the Left": ["Meta+Ctrl+Shift+Left"],
 "Switch One Desktop to the Right": ["Meta+Ctrl+Right"],
 "Switch One Desktop to the Left": ["Meta+Ctrl+Left"],
 "view_zoom_in": ["Meta+Plus", "Meta+Equal"],
 "view_zoom_out": ["Meta+Minus"],
 # from the small KWin script below
 "Hypr Restore or Minimize": ["Meta+Down"],
 "Hypr Restore Last Minimized": ["Meta+Shift+M"],
 "Hypr Isolate Window": ["Meta+Backspace"],
}
for i in range(1, 11):
    d = i % 10
    KWIN[f"Switch to Desktop {i}"] = [f"Meta+Alt+{d}", f"Meta+Ctrl+{d}"] + ([f"Ctrl+F{i}"] if i <= 4 else [])
    KWIN[f"Window to Desktop {i}"] = [f"Meta+Ctrl+Shift+{d}", f"Meta+Alt+Shift+{d}"]
for i in range(3):
    KWIN[f"Switch to Screen {i}"] = [f"Meta+{i+1}"]
    KWIN[f"Window to Screen {i}"] = [f"Meta+Shift+{i+1}"]

def first(*cmds):
    return next((c for c in cmds if shutil.which(c)), cmds[-1])

N = "noctalia msg "
TERM = first("kitty", "konsole")
COMMANDS = {
 "launcher": (N+"panel-toggle launcher", ["Meta+Space", "Alt+Space", "Alt+F1"]),
 "emoji": (N+"panel-toggle launcher /emo", ["Meta+Period"]),
 "terminal": (TERM, ["Ctrl+Alt+T", "Meta+Return"]),
 "files": (first("nautilus", "dolphin"), ["Meta+E"]),
 "btop": (TERM+" -e btop", ["Ctrl+Shift+Esc"]),
 "settings": (N+"settings-toggle", ["Meta+I"]),
 "session": (N+"panel-toggle session", ["Ctrl+Alt+Del"]),
 "clipboard": (N+"panel-toggle clipboard", ["Meta+V"]),
 "notifications": (N+"panel-toggle control-center notifications", ["Meta+N"]),
 "control": (N+"panel-toggle control-center", ["Meta+A"]),
 "wallpaper": (N+"panel-toggle wallpaper", ["Meta+Shift+W"]),
 "bar": (N+"bar-toggle", ["Meta+B"]),
 "shot-region": ("spectacle -r", ["Print", "Shift+Print", "Meta+Shift+S"]),
 "shot-full": ("spectacle -f", ["Meta+Print", "Ctrl+Print"]),
 "calculator": ("kcalc", ["Calc"]),
 "vol-up": (N+"volume-up", ["VolUp"]), "vol-down": (N+"volume-down", ["VolDown"]),
 "vol-mute": (N+"volume-mute", ["VolMute"]), "mic-mute": (N+"mic-mute", ["MicMute"]),
 "play": (N+"media toggle", ["Play", "Pause"]),
 "next": (N+"media next", ["Next"]), "prev": (N+"media previous", ["Prev"]),
 "bright-up": (N+"brightness-up", ["BrightUp"]),
 "bright-down": (N+"brightness-down", ["BrightDown"]),
}

SCRIPT = '''
const minimized = [];
function watch(w) {
    w.minimizedChanged.connect(() => { if (w.minimized) minimized.push(w); });
}
workspace.windowList().forEach(watch);
workspace.windowAdded.connect(watch);

registerShortcut("Hypr Restore or Minimize", "Hypr Restore or Minimize", "", () => {
    const w = workspace.activeWindow;
    if (!w || !w.normalWindow) return;
    const a = workspace.clientArea(KWin.MaximizeArea, w), g = w.frameGeometry;
    if (Math.abs(g.width - a.width) < 2 && Math.abs(g.height - a.height) < 2)
        w.setMaximize(false, false);
    else
        w.minimized = true;
});
registerShortcut("Hypr Restore Last Minimized", "Hypr Restore Last Minimized", "", () => {
    while (minimized.length) {
        const w = minimized.pop();
        if (!w.deleted && w.minimized) {
            w.minimized = false;
            workspace.activeWindow = w;
            return;
        }
    }
});
let isolated = [];
registerShortcut("Hypr Isolate Window", "Hypr Isolate Window", "", () => {
    if (isolated.length) {
        isolated.forEach(w => { if (!w.deleted) w.minimized = false; });
        isolated = [];
        return;
    }
    const active = workspace.activeWindow;
    isolated = workspace.windowList().filter(w => w !== active && w.normalWindow && !w.minimized);
    isolated.forEach(w => w.minimized = true);
});
'''

def load_script():
    (KWS / "contents/code").mkdir(parents=True, exist_ok=True)
    (KWS / "contents/code/main.js").write_text(SCRIPT)
    (KWS / "metadata.json").write_text(json.dumps({"KPackageStructure": "KWin/Script",
        "KPlugin": {"Id": "hypr-keys", "Name": "Hypr Keys"},
        "X-Plasma-API": "javascript", "X-Plasma-MainScript": "code/main.js"}))
    subprocess.run(["kwriteconfig6", "--file", "kwinrc", "--group", "Plugins",
                    "--key", "hypr-keysEnabled", "true"], check=True)
    try:
        bus("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting", "unloadScript", "s", "hypr-keys")
    except subprocess.CalledProcessError:
        pass
    bus("org.kde.KWin", "/KWin", "org.kde.KWin", "reconfigure")

def apply():
    if not BACKUP.exists():   # never overwrite the original backup
        BACKUP.parent.mkdir(parents=True, exist_ok=True)
        BACKUP.write_text(json.dumps([[a, get_keys(a)] for a in all_actions()]))
    print("Backup:", BACKUP)

    load_script()
    APPS.mkdir(parents=True, exist_ok=True)
    for name, (cmd, _) in COMMANDS.items():
        (APPS / f"hypr-{name}.desktop").write_text(
            f"[Desktop Entry]\nType=Application\nName=Hypr {name}\nExec={cmd}\nNoDisplay=true\n")
    subprocess.run(["kbuildsycoca6"], capture_output=True, check=True)
    time.sleep(2)

    for aid in all_actions():
        set_keys(aid, [])

    ids = {a[1]: a for a in all_actions() if a[0] == "kwin"}
    wanted = [(n, ids.get(n), k) for n, k in KWIN.items()]
    for name, (_, keys) in COMMANDS.items():
        aid = [f"hypr-{name}.desktop", "_launch", f"Hypr {name}", f"Hypr {name}"]
        accel("doRegister", "as", *strs(aid))
        wanted.append((name, aid, keys))

    failed = []
    for name, aid, keys in wanted:
        if aid is None:
            failed.append(name + " (no such action)")
            continue
        set_keys(aid, [key(k) for k in keys])
        if not get_keys(aid):
            failed.append(name)
    print(f"Applied {len(wanted) - len(failed)} of {len(wanted)} actions.")
    if failed:
        print("Not applied:", ", ".join(failed))

def restore():
    saved = json.loads(BACKUP.read_text())
    for aid in all_actions():
        set_keys(aid, [])
    for aid, keys in saved:
        if keys:
            set_keys(aid, keys)
    subprocess.run(["kwriteconfig6", "--file", "kwinrc", "--group", "Plugins",
                    "--key", "hypr-keysEnabled", "false"], check=True)
    bus("org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting", "unloadScript", "s", "hypr-keys")
    for f in APPS.glob("hypr-*.desktop"):
        if f.stem[5:] in COMMANDS:
            f.unlink()
    print("Old shortcuts restored.")

restore() if sys.argv[1:] == ["restore"] else apply()
