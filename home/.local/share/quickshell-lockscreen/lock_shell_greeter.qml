import QtQuick
import Quickshell
import Quickshell.Wayland
import QtMultimedia

ShellRoot {
    id: shellRoot

    property string activeTheme: Quickshell.env("QS_THEME") || "material-you-dark"
    property string themePath: Quickshell.env("QS_THEME_PATH") || (Quickshell.shellDir + "/themes/" + activeTheme)
    property string passwordFile: Quickshell.env("QYLOCK_PASSWORD_FILE") || "/tmp/qylock-password.txt"
    property string responseFile: Quickshell.env("QYLOCK_RESPONSE_FILE") || "/tmp/qylock-password-response.txt"
    property string resultFile: Quickshell.env("QYLOCK_RESULT_FILE") || "/tmp/qylock-auth-result.txt"
    property string username: Quickshell.env("QYLOCK_USERNAME") || "@USER@"

    property bool authenticated: false
    property bool isWayland: Quickshell.env("XDG_SESSION_TYPE") === "wayland"
    property bool isTesting: Quickshell.env("QS_TESTING") === "1"
    property string statusText: "Enter password"

    // Fake SDDM interface that the theme expects
    // Provides sddm.login() which writes password to file for Python greeter
    QtObject {
        id: fakeSddm
        property string hostName: "qylock-greeter"
        property var config: {}
        signal loginSucceeded
        signal loginFailed(string message)

        function login(userName, password, sessionIndex) {
            statusText = "Authenticating...";
            var file = new File(responseFile);
            if (file.open(QIODevice.WriteOnly | QIODevice.Text)) {
                var stream = new TextStream(file);
                stream << JSON.stringify({type: "password", value: password});
                file.close();
            }
        }
    }

    // Make fakeSddm available as "sddm" to the theme
    property var sddm: fakeSddm

    // File watcher for auth result from Python greeter
    Timer {
        id: resultWatcher
        interval: 200
        running: true
        repeat: true
        onTriggered: {
            if (authenticated) return;
            var file = new File(resultFile);
            if (file.exists) {
                try {
                    var content = file.read(0);
                    var data = JSON.parse(content);
                    if (data.success) {
                        authenticated = true;
                        file.remove();
                        fakeSddm.loginSucceeded();
                        quitTimer.start();
                    } else {
                        statusText = data.message || "Authentication failed";
                        file.remove();
                    }
                } catch (e) {
                    // ignore parse errors, file may be being written
                }
            }
        }
    }

    Timer {
        id: quitTimer
        interval: 300
        running: false
        repeat: false
        onTriggered: {
            Qt.quit()
        }
    }

    Connections {
        target: fakeSddm
        function onLoginSucceeded() {
            authenticated = true;
            quitTimer.start();
        }
        function onLoginFailed(message) {
            statusText = message || "Authentication failed";
        }
    }

    Component {
        id: themeComponent
        Loader {
            anchors.fill: parent
            source: "file://" + shellRoot.themePath + "/Main.qml"
            onLoaded: {
                item.forceActiveFocus()
                // Expose sddm to theme (it looks for sddmShim.sddm)
                if (item.sddm === undefined) {
                    item.sddm = shellRoot.sddm;
                }
                if (item.username === undefined) {
                    item.username = shellRoot.username;
                }
                if (item.statusText === undefined) {
                    item.statusText = shellRoot.statusText;
                }
            }
        }
    }

    Loader {
        id: waylandLoader
        active: shellRoot.isWayland
        sourceComponent: Component {
            WlSessionLock {
                id: lock
                locked: !shellRoot.authenticated
                surface: Component {
                    WlSessionLockSurface {
                        color: "black"
                        PinchHandler { target: null }
                        WheelHandler { target: null }
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.AllButtons
                            hoverEnabled: true
                            onWheel: (wheel) => { wheel.accepted = true }
                        }
                        Loader {
                            anchors.fill: parent
                            sourceComponent: themeComponent
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: x11Loader
        active: !shellRoot.isWayland
        sourceComponent: Component {
            Variants {
                model: Quickshell.screens
                delegate: Window {
                    id: window
                    required property var modelData
                    screen: modelData
                    width: isTesting ? 1280 : screen.width
                    height: isTesting ? 720 : screen.height
                    visible: !shellRoot.authenticated
                    visibility: isTesting ? Window.Windowed : Window.FullScreen
                    onClosing: (close) => {
                        close.accepted = shellRoot.authenticated || shellRoot.isTesting;
                    }
                    flags: Qt.WindowStaysOnTopHint | Qt.FramelessWindowHint | Qt.MaximizeUsingFullscreenGeometryHint
                    color: "black"
                    Loader {
                        anchors.fill: parent
                        sourceComponent: themeComponent
                    }
                }
            }
        }
    }
}
