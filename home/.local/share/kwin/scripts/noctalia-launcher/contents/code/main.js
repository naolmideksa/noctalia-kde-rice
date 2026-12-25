// Noctalia Launcher - Open noctalia app launcher on Meta+Space

var shortcut = null;
var process = null;

function launchNoctalia() {
    if (process && process.running) return;
    process = new QProcess();
    process.start("noctalia", ["msg", "panel-toggle", "launcher"]);
}

try {
    shortcut = new QShortcut();
    shortcut.setKey(new QKeySequence("Meta+Space"));
    shortcut.setContext(Qt.ApplicationShortcut);
    shortcut.activated.connect(launchNoctalia);
    print("Noctalia launcher shortcut registered: Meta+Space");
} catch(e) {
    print("Failed to register shortcut: " + e);
}
