const BAR_HEIGHT = 26;
const DOCK_HEIGHT = 64;
const DOCK_MARGIN = 0;

const OUTPUT_FILE = "/tmp/window-tracker-output.json";

function onCurrentDesktop(w) {
    return w.onAllDesktops ||
        w.desktops.some(d => d.id === workspace.currentDesktop.id);
}

function isRelevantWindow(w) {
    if (!w || w.deleted || w.minimized || w.hidden)
        return false;
    if (w.skipTaskbar || w.opacity === 0)
        return false;
    if (!(w.normalWindow || w.dialog || w.utility))
        return false;
    return onCurrentDesktop(w);
}

function overlapsRect(g, r) {
    return g.x < r.x + r.width &&
           g.x + g.width > r.x &&
           g.y < r.y + r.height &&
           g.y + g.height > r.y;
}

function touchesBar(w, screen) {
    if (!isRelevantWindow(w))
        return false;
    const g = w.frameGeometry;
    const s = screen.geometry;
    const barRect = { x: s.x, y: s.y, width: s.width, height: BAR_HEIGHT };
    return overlapsRect(g, barRect);
}

function touchesBottomDockZone(w, screen) {
    if (!isRelevantWindow(w))
        return false;
    const g = w.frameGeometry;
    const s = screen.geometry;
    const dockTop = s.y + s.height - DOCK_MARGIN - DOCK_HEIGHT;
    const dockRect = { x: s.x, y: dockTop, width: s.width, height: DOCK_HEIGHT };
    return overlapsRect(g, dockRect);
}

function writeOutput() {
    const windows = workspace.windowList();
    const screens = workspace.screens;
    const currentDesktopId = workspace.currentDesktop.id;

    const output = {
        timestamp: Date.now(),
        currentDesktop: currentDesktopId,
        screens: screens.map(s => ({
            name: s.name,
            x: s.geometry.x,
            y: s.geometry.y,
            width: s.geometry.width,
            height: s.geometry.height,
            scale: s.scale
        })),
        windows: windows.map(w => ({
            uuid: w.internalId,
            caption: w.caption,
            resourceClass: w.resourceClass,
            resourceName: w.resourceName,
            x: w.frameGeometry.x,
            y: w.frameGeometry.y,
            width: w.frameGeometry.width,
            height: w.frameGeometry.height,
            minimized: w.minimized,
            skipTaskbar: w.skipTaskbar,
            hidden: w.hidden,
            opacity: w.opacity,
            normalWindow: w.normalWindow,
            dialog: w.dialog,
            utility: w.utility,
            onAllDesktops: w.onAllDesktops,
            desktops: w.desktops.map(d => d.id),
            layer: w.layer,
            pid: w.pid,
            relevant: isRelevantWindow(w),
            onCurrentDesktop: onCurrentDesktop(w),
            barHit: screens.some(s => touchesBar(w, s)),
            dockHit: screens.some(s => touchesBottomDockZone(w, s))
        }))
    };

    // Write to file
    const file = new File(OUTPUT_FILE);
    if (file.open(IO.WriteOnly | IO.Text)) {
        const stream = new TextStream(file);
        stream.write(JSON.stringify(output, null, 2));
        file.close();
    }
}

function update() {
    writeOutput();
}

function watch(w) {
    if (!w || w.__watched)
        return;
    w.__watched = true;
    w.frameGeometryChanged.connect(update);
    w.minimizedChanged.connect(update);
    w.desktopsChanged.connect(update);
    w.deleted.connect(update);
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(w => { watch(w); update(); });
workspace.windowRemoved.connect(update);
workspace.currentDesktopChanged.connect(update);
workspace.screensChanged.connect(update);
update();