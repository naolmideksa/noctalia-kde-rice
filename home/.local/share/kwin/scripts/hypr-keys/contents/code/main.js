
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
