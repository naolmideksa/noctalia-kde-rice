#!/usr/bin/env python3
"""Windowized Hyprland shortcuts for KDE Plasma via Noctalia level.
Listens for keyboard events WITHOUT grabbing (so KDE still works)
and dispatches actions via QDBus (KWin) and noctalia msg.
"""

import evdev
from evdev import ecodes
import subprocess
import os
import glob
import select
import time
import threading

STATE_DIR = os.path.expanduser("~/.config/windowized-hotkeys")
os.makedirs(STATE_DIR, exist_ok=True)

LOG_FILE = os.path.join(STATE_DIR, "hotkeys.log")

# ── Key codes ── #
KMETA_L = ecodes.KEY_LEFTMETA
KMETA_R = ecodes.KEY_RIGHTMETA
KMETA_KEYS = {KMETA_L, KMETA_R}

# Modifier keys we track
MODIFIER_KEYS = {
    ecodes.KEY_LEFTSHIFT, ecodes.KEY_RIGHTSHIFT,
    ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT,
    ecodes.KEY_LEFTCTRL, ecodes.KEY_RIGHTCTRL,
    KMETA_L, KMETA_R,
}

pressed_modifiers = set()
pressed_keys = set()
last_trigger = {}

def log(msg):
    try:
        if os.path.getsize(LOG_FILE) > 1_000_000:
            os.replace(LOG_FILE, LOG_FILE + ".old")
    except OSError:
        pass
    with open(LOG_FILE, "a") as f:
        f.write(f"{time.strftime('%H:%M:%S')} {msg}\n")

def debounce(name, delay=0.3):
    global last_trigger
    now = time.time()
    if name in last_trigger and now - last_trigger[name] < delay:
        return False
    last_trigger[name] = now
    return True

def run_cmd(cmd):
    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=5)
        log(f"CMD: {' '.join(cmd)} -> {result.stdout.strip()} {result.stderr.strip()}")
        return result
    except Exception as e:
        log(f"CMD ERROR: {' '.join(cmd)} -> {e}")
        return None

# ── KWin actions via QDBus ── #

def kwin_close_window():
    run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.closeActiveWindow"])

def kwin_minimize():
    run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.minimizeActiveWindow"])

def kwin_toggle_maximize():
    run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.toggleActiveWindowMaximize"])

def kwin_restore_last_minimized():
    run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.restoreLastMinimizedWindow"])

def kwin_show_desktop():
    run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.showDesktop", "true"])

def kwin_toggle_overview():
    run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.toggleOverview"])

def kwin_toggle_fullscreen():
    run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.toggleFullscreenActiveWindow"])

def kwin_toggle_keep_on_top():
    run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.toggleKeepAboveActiveWindow"])

# ── Noctalia actions ── #

def noctalia_toggle_launcher():
    state_file = os.path.join(STATE_DIR, "launcher_state.txt")
    try:
        with open(state_file, "r") as f:
            is_open = f.read().strip() == "open"
    except FileNotFoundError:
        is_open = False

    if is_open:
        run_cmd(["noctalia", "msg", "panel-toggle", "launcher"])
        with open(state_file, "w") as f:
            f.write("closed")
    else:
        run_cmd(["noctalia", "msg", "panel-toggle", "launcher"])
        with open(state_file, "w") as f:
            f.write("open")

def noctalia_open_launcher():
    run_cmd(["noctalia", "msg", "panel-toggle", "launcher"])

def noctalia_emoji_picker():
    run_cmd(["noctalia", "msg", "panel-toggle", "launcher", "/emo"])

def noctalia_clipboard():
    run_cmd(["noctalia", "msg", "panel-toggle", "clipboard"])

def noctalia_notifications():
    run_cmd(["noctalia", "msg", "panel-toggle", "notifications"])

def noctalia_control_center():
    run_cmd(["noctalia", "msg", "panel-toggle", "control-center"])

def noctalia_wallpaper_selector():
    run_cmd(["noctalia", "msg", "panel-toggle", "wallpaper"])

def noctalia_toggle_top_bar():
    run_cmd(["noctalia", "msg", "bar-toggle"])

def noctalia_session_menu():
    run_cmd(["noctalia", "msg", "panel-toggle", "session"])

# ── App launches ── #

def spawn_detached(cmd):
    # GUI apps must not be killed by run_cmd's timeout.
    try:
        subprocess.Popen(cmd, start_new_session=True,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        log(f"SPAWN: {' '.join(cmd)}")
    except Exception as e:
        log(f"SPAWN ERROR: {' '.join(cmd)} -> {e}")

def open_terminal():
    spawn_detached(["kitty"])

def open_file_manager():
    spawn_detached(["nautilus"])

# ── Screenshots (Flameshot, Wayland portal) ── #

SCREENSHOT_DIR = os.path.expanduser("~/Pictures")
os.makedirs(SCREENSHOT_DIR, exist_ok=True)

def _screenshot_path():
    stamp = time.strftime("%Y%m%d-%H%M%S")
    return os.path.join(SCREENSHOT_DIR, f"Screenshot-{stamp}.png")

def screenshot_region():
    spawn_detached(["flameshot", "gui"])

def screenshot_fullscreen():
    spawn_detached(["flameshot", "full"])

# ── Shortcut checker ── #

def is_mod_pressed(mod_keys):
    return any(m in pressed_modifiers for m in mod_keys)

def _mods():
    m = set()
    if any(k in pressed_modifiers for k in KMETA_KEYS): m.add("meta")
    if is_mod_pressed({ecodes.KEY_LEFTSHIFT, ecodes.KEY_RIGHTSHIFT}): m.add("shift")
    if is_mod_pressed({ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT}): m.add("alt")
    if is_mod_pressed({ecodes.KEY_LEFTCTRL, ecodes.KEY_RIGHTCTRL}): m.add("ctrl")
    return m

def check_shortcuts():
    # Exact-chord dispatch. Chords owned by kglobalshortcutsrc launchers
    # (Meta+B/V/A/./E/N/Space/Return/Shift+S/Shift+W/W/Tab/L, Print,
    # Alt+Space/Tab/F4) are NOT handled here — handling them in both
    # places made panel toggles fire twice and cancel themselves.
    mods = _mods()
    def chord(want, key, name, fn):
        if mods == want and key in pressed_keys and debounce(name):
            fn()
    M, MS, MA = {"meta"}, {"meta", "shift"}, {"meta", "alt"}
    chord(M, ecodes.KEY_Q, "meta_q", kwin_close_window)
    chord(M, ecodes.KEY_UP, "meta_up", kwin_toggle_maximize)
    chord(M, ecodes.KEY_PAGEUP, "meta_pageup", kwin_toggle_maximize)
    chord(M, ecodes.KEY_DOWN, "meta_down", kwin_minimize)
    chord(M, ecodes.KEY_PAGEDOWN, "meta_pagedown", kwin_minimize)
    chord(M, ecodes.KEY_M, "meta_m", kwin_minimize)
    chord(MS, ecodes.KEY_M, "meta_shift_m", kwin_restore_last_minimized)
    chord(M, ecodes.KEY_D, "meta_d", kwin_show_desktop)
    chord(M, ecodes.KEY_BACKSPACE, "meta_backspace",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.isolateActiveWindow"]))
    chord(MS, ecodes.KEY_P, "meta_shift_p", lambda: log("PiP: no native KWin equivalent"))
    chord(MA, ecodes.KEY_P, "meta_alt_p", kwin_toggle_keep_on_top)
    chord(M, ecodes.KEY_F, "meta_f", kwin_toggle_fullscreen)
    chord(M, ecodes.KEY_LEFT, "meta_left",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowLeft"]))
    chord(M, ecodes.KEY_RIGHT, "meta_right",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowRight"]))
    chord(MA, ecodes.KEY_UP, "meta_alt_up",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowTopLeft"]))
    chord(MA, ecodes.KEY_RIGHT, "meta_alt_right",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowTopRight"]))
    # Preserved as-is: bottom-left is Meta+Shift+Down on Naol's PC.
    chord(MS, ecodes.KEY_DOWN, "meta_shift_down",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowBottomLeft"]))
    chord(MA, ecodes.KEY_LEFT, "meta_alt_left",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowBottomRight"]))
    chord(M, ecodes.KEY_KP_HOME, "meta_kp_home",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowTopLeft"]))
    chord(M, ecodes.KEY_KP_PRIOR, "meta_kp_prior",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowTopRight"]))
    chord(M, ecodes.KEY_KP_END, "meta_kp_end",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowBottomLeft"]))
    chord(M, ecodes.KEY_KP_NEXT, "meta_kp_next",
          lambda: run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowBottomRight"]))

def on_key(keycode, pressed):
    global pressed_modifiers, pressed_keys

    if keycode in KMETA_KEYS:
        if pressed:
            pressed_modifiers.add(keycode)
        else:
            pressed_modifiers.discard(keycode)
            pressed_keys.discard(keycode)
    elif keycode in MODIFIER_KEYS:
        if pressed:
            pressed_modifiers.add(keycode)
        else:
            pressed_modifiers.discard(keycode)
            pressed_keys.discard(keycode)
    else:
        if pressed:
            pressed_keys.add(keycode)
            check_shortcuts()
        else:
            pressed_keys.discard(keycode)

def find_keyboards():
    keyboards = {}
    for path in sorted(glob.glob("/dev/input/event*")):
        try:
            d = evdev.InputDevice(path)
            caps = d.capabilities()
            if ecodes.EV_KEY in caps:
                keys = caps[ecodes.EV_KEY]
                if ecodes.KEY_SPACE in keys or ecodes.KEY_LEFTMETA in keys:
                    keyboards[path] = d
        except Exception:
            pass
    return keyboards

def main():
    log("=== Starting windowized-hotkeys daemon ===")
    keyboards = find_keyboards()
    if not keyboards:
        log("No keyboard devices found")
        return

    for path, k in keyboards.items():
        log(f"Listening on: {path} {k.name}")

    fds = {k.fd: k for k in keyboards.values()}

    while True:
        try:
            readable, _, _ = select.select(list(fds.keys()), [], [], 1.0)
        except (ValueError, OSError):
            keyboards = find_keyboards()
            fds = {k.fd: k for k in keyboards.values()}
            continue

        for fd in readable:
            k = fds.get(fd)
            if k is None:
                continue
            try:
                for event in k.read():
                    if event.type == ecodes.EV_KEY:
                        on_key(event.code, event.value == 1)
            except OSError:
                del fds[fd]
                if not fds:
                    keyboards = find_keyboards()
                    fds = {k.fd: k for k in keyboards.values()}

if __name__ == "__main__":
    main()
