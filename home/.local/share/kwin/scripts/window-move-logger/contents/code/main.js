const LOG_FILE = "/tmp/window-moves.log";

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

function logWindow(w, event) {
    if (!isRelevantWindow(w)) return;

    const g = w.frameGeometry;
    const line = `${Date.now()} | ${event} | ${w.resourceClass} | "${w.caption}" | ${g.x},${g.y} ${g.width}x${g.height} | desk:${w.desktops.map(d=>d.id).join(",")}`;

    const file = new File(LOG_FILE);
    if (file.open(IO.Append | IO.Text)) {
        const stream = new TextStream(file);
        stream.write(line + "\n");
        file.close();
    }
}

function watch(w) {
    if (!w || w.__moveLogged)
        return;
    w.__moveLogged = true;

    w.frameGeometryChanged.connect(() => logWindow(w, "MOVE"));
    w.minimizedChanged.connect(() => logWindow(w, w.minimized ? "MINIMIZE" : "RESTORE"));
    w.desktopsChanged.connect(() => logWindow(w, "DESKTOP_CHANGE"));
    w.maximizeChanged.connect(() => logWindow(w, "MAXIMIZE_CHANGE"));
}

workspace.windowList().forEach(w => {
    watch(w);
    logWindow(w, "EXISTING");
});
workspace.windowAdded.connect(w => {
    watch(w);
    logWindow(w, "ADDED");
});
workspace.windowRemoved.connect(w => logWindow(w, "REMOVED"));
workspace.currentDesktopChanged.connect(() => {
    workspace.windowList().forEach(w => logWindow(w, "DESKTOP_SWITCH"));
});