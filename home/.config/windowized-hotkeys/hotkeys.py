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
    pass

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

def open_terminal():
    run_cmd(["kitty"])

def open_file_manager():
    run_cmd(["nautilus"])

# ── Screenshots (ffmpeg via XWayland) ── #

SCREENSHOT_DIR = os.path.expanduser("~/Pictures")
os.makedirs(SCREENSHOT_DIR, exist_ok=True)

def _screenshot_path():
    stamp = time.strftime("%Y%m%d-%H%M%S")
    return os.path.join(SCREENSHOT_DIR, f"Screenshot-{stamp}.png")

def screenshot_region():
    run_cmd(["ffmpeg", "-f", "x11grab", "-i", ":1", "-frames:v", "1", "-y", _screenshot_path()])

def screenshot_fullscreen():
    run_cmd(["ffmpeg", "-f", "x11grab", "-i", ":1", "-frames:v", "1", "-y", _screenshot_path()])

# ── Shortcut checker ── #

def is_mod_pressed(mod_keys):
    return any(m in pressed_modifiers for m in mod_keys)

def check_shortcuts():
    now = time.time()

    # ── Window Controls ── #

    # Alt + F4 → Close window
    if is_mod_pressed({ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT}) and ecodes.KEY_F4 in pressed_keys:
        if debounce("alt_f4"):
            kwin_close_window()

    # Super + Q → Close window
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_Q in pressed_keys:
        if debounce("meta_q"):
            kwin_close_window()

    # Super + Up / Page_Up → Maximize / Restore
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_UP in pressed_keys:
        if debounce("meta_up"):
            kwin_toggle_maximize()
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_PAGEUP in pressed_keys:
        if debounce("meta_pageup"):
            kwin_toggle_maximize()

    # Super + Down / Page_Down → Minimize
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_DOWN in pressed_keys:
        if debounce("meta_down"):
            kwin_minimize()
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_PAGEDOWN in pressed_keys:
        if debounce("meta_pagedown"):
            kwin_minimize()

    # Super + M → Toggle minimize
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_M in pressed_keys:
        if debounce("meta_m"):
            kwin_minimize()

    # Super + Shift + M → Restore last minimized
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_M in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTSHIFT, ecodes.KEY_RIGHTSHIFT}):
            if debounce("meta_shift_m"):
                kwin_restore_last_minimized()

    # Super + D → Show Desktop
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_D in pressed_keys:
        if debounce("meta_d"):
            kwin_show_desktop()

    # Super + Backspace → Aero Shake (isolate active)
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_BACKSPACE in pressed_keys:
        if debounce("meta_backspace"):
            run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.isolateActiveWindow"])

    # Super + Shift + P → Picture-in-Picture (log only)
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_P in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTSHIFT, ecodes.KEY_RIGHTSHIFT}):
            if debounce("meta_shift_p"):
                log("PiP: no native KWin equivalent")

    # Super + Alt + P → Toggle Keep On Top
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_P in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT}):
            if debounce("meta_alt_p"):
                kwin_toggle_keep_on_top()

    # Super + F → Fullscreen toggle
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_F in pressed_keys:
        if debounce("meta_f"):
            kwin_toggle_fullscreen()

    # ── Window Snapping ── #

    # Super + Left → Snap Left
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_LEFT in pressed_keys:
        if debounce("meta_left"):
            run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowLeft"])

    # Super + Right → Snap Right
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_RIGHT in pressed_keys:
        if debounce("meta_right"):
            run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowRight"])

    # Super + Alt + Up → Top-Left
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_UP in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT}):
            if debounce("meta_alt_up"):
                run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowTopLeft"])

    # Super + Alt + Right → Top-Right
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_RIGHT in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT}):
            if debounce("meta_alt_right"):
                run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowTopRight"])

    # Super + Alt + Down → Bottom-Left
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_DOWN in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTSHIFT, ecodes.KEY_RIGHTSHIFT}):
            if debounce("meta_shift_down"):
                run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowBottomLeft"])

    # Super + Alt + Left → Bottom-Right
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_LEFT in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT}):
            if debounce("meta_alt_left"):
                run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowBottomRight"])

    # Keypad corners
    if any(m in pressed_modifiers for m in KMETA_KEYS):
        if ecodes.KEY_KP_HOME in pressed_keys:
            if debounce("meta_kp_home"):
                run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowTopLeft"])
        if ecodes.KEY_KP_PRIOR in pressed_keys:
            if debounce("meta_kp_prior"):
                run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowTopRight"])
        if ecodes.KEY_KP_END in pressed_keys:
            if debounce("meta_kp_end"):
                run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowBottomLeft"])
        if ecodes.KEY_KP_NEXT in pressed_keys:
            if debounce("meta_kp_next"):
                run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.snapWindowBottomRight"])

    # ── Navigation & Apps ── #

    # Alt + Tab / Super + Tab → Window Switcher & Overview
    if is_mod_pressed({ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT}) and ecodes.KEY_TAB in pressed_keys:
        if debounce("alt_tab"):
            kwin_toggle_overview()
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_TAB in pressed_keys:
        if debounce("meta_tab"):
            kwin_toggle_overview()

    # Super + Space → Toggle Application Launcher
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_SPACE in pressed_keys:
        if debounce("meta_space"):
            noctalia_toggle_launcher()

    # Alt + Space → Application Launcher
    if is_mod_pressed({ecodes.KEY_LEFTALT, ecodes.KEY_RIGHTALT}) and ecodes.KEY_SPACE in pressed_keys:
        if debounce("alt_space"):
            noctalia_open_launcher()

    # Super + Period → Emoji Picker
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_DOT in pressed_keys:
        if debounce("meta_period"):
            noctalia_emoji_picker()

    # Super + W → Window Switcher / Overview
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_W in pressed_keys:
        if debounce("meta_w"):
            kwin_toggle_overview()

    # Super + Enter → Terminal (Kitty)
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_ENTER in pressed_keys:
        if debounce("meta_enter"):
            open_terminal()

    # Super + E → File Manager (Nautilus)
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_E in pressed_keys:
        if debounce("meta_e"):
            open_file_manager()

    # Super + V → Clipboard History
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_V in pressed_keys:
        if debounce("meta_v"):
            noctalia_clipboard()

    # Super + Shift + S → Snipping Tool (Area Screenshot)
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_S in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTSHIFT, ecodes.KEY_RIGHTSHIFT}):
            if debounce("meta_shift_s"):
                screenshot_region()

    # Print → Snipping Tool (Area Screenshot)
    if ecodes.KEY_PRINT in pressed_keys:
        if debounce("print"):
            screenshot_region()

    # Super + A → Quick Settings / Control Center
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_A in pressed_keys:
        if debounce("meta_a"):
            noctalia_control_center()

    # Super + N → Notification Center
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_N in pressed_keys:
        if debounce("meta_n"):
            noctalia_notifications()

    # Super + Shift + W → Wallpaper Selector
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_W in pressed_keys:
        if is_mod_pressed({ecodes.KEY_LEFTSHIFT, ecodes.KEY_RIGHTSHIFT}):
            if debounce("meta_shift_w"):
                noctalia_wallpaper_selector()

    # Super + B → Toggle Top Bar
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_B in pressed_keys:
        if debounce("meta_b"):
            noctalia_toggle_top_bar()

    # Super + L → Lock Screen
    if any(m in pressed_modifiers for m in KMETA_KEYS) and ecodes.KEY_L in pressed_keys:
        if debounce("meta_l"):
            run_cmd(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.kwin.lockScreen"])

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
