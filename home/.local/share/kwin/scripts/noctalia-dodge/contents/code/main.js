const BAR_HEIGHT = 26, POSITION = "bottom";
const THICKNESS = 72, LENGTH = 0;
const state = {};   // "bar:<output>" or "dock" -> currently hidden?

function isRealWindow(w) {
    if (!w || w.deleted || w.minimized || w.hidden || w.skipTaskbar || w.opacity === 0) return false;
    const id = (w.resourceClass + " " + w.resourceName).toLowerCase();
    if (id.indexOf("noctalia") >= 0 || !w.closeable) return false;
    if (!(w.normalWindow || w.dialog || w.utility)) return false;
    if (w.activities.length && w.activities.indexOf(workspace.currentActivity) < 0) return false;
    return w.onAllDesktops || w.desktops.some(d => d.id === workspace.currentDesktop.id);
}

function intersects(a, b) {
    return a.x < b.x + b.width && a.x + a.width > b.x &&
           a.y < b.y + b.height && a.y + a.height > b.y;
}

function barRect(s) {
    return { x: s.x, y: s.y, width: s.width, height: BAR_HEIGHT };
}

function dockRect(s) {
    const side = POSITION !== "bottom";
    const full = side ? s.height : s.width;
    const len = LENGTH > 0 ? LENGTH : full;
    const off = (full - len) / 2;
    if (!side)
        return { x: s.x + off, y: s.y + s.height - THICKNESS, width: len, height: THICKNESS };
    const x = POSITION === "left" ? s.x : s.x + s.width - THICKNESS;
    return { x: x, y: s.y + off, width: THICKNESS, height: len };
}

function apply(key, hide, unit) {
    if (state[key] === hide) return;
    state[key] = hide;
    console.warn("noctalia-dodge:", key, hide ? "hide" : "show");
    callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1",
             "org.freedesktop.systemd1.Manager", "StartUnit", unit, "replace");
}

function update() {
    const windows = workspace.windowList().filter(isRealWindow);
    let dockHide = false;
    for (const screen of workspace.screens) {
        const g = screen.geometry;
        const hide = windows.some(w => intersects(w.frameGeometry, barRect(g)));
        apply("bar:" + screen.name, hide,
              "noctalia-dodge-bar-" + (hide ? "hide" : "show") + "@" + screen.name + ".service");
        if (windows.some(w => intersects(w.frameGeometry, dockRect(g)))) dockHide = true;
    }
    apply("dock", dockHide, "noctalia-dodge-dock-" + (dockHide ? "hide" : "show") + ".service");
}

function watch(w) {
    w.frameGeometryChanged.connect(update);
    w.minimizedChanged.connect(update);
    w.desktopsChanged.connect(update);
    w.activitiesChanged.connect(update);
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(w => { watch(w); update(); });
workspace.windowRemoved.connect(update);
workspace.currentDesktopChanged.connect(update);
workspace.currentActivityChanged.connect(update);
workspace.screensChanged.connect(update);
update();
