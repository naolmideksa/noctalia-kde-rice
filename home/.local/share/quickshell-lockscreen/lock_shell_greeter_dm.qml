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
    property bool isTesting: Quickshell.env("QS_TESTING") === "1"
    property string statusText: "Welcome to Qylock"
    property int screenWidth: 1920
    property int screenHeight: 1080

    // Fake SDDM interface for the theme
    QtObject {
        id: fakeSddm
        property string hostName: "qylock-dm"
        property var config: {}

        function login(userName, password, sessionIndex) {
            statusText = "Authenticating..."
            var file = new File(responseFile)
            if (file.open(QIODevice.WriteOnly | QIODevice.Text)) {
                var stream = new TextStream(file)
                stream << JSON.stringify({type: "password", value: password})
                file.close()
            }
        }
    }

    property var sddm: fakeSddm

    // File watcher for auth result from Python greeter
    Timer {
        id: resultWatcher
        interval: 200
        running: true
        repeat: true
        onTriggered: {
            if (authenticated) return
            var file = new File(resultFile)
            if (file.exists) {
                try {
                    var content = file.read(0)
                    var data = JSON.parse(content)
                    if (data.success) {
                        authenticated = true
                        file.remove()
                        fakeSddm.loginSucceeded()
                        quitTimer.start()
                    } else {
                        statusText = data.message || "Authentication failed"
                        file.remove()
                    }
                } catch (e) {
                    // ignore parse errors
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
            authenticated = true
            quitTimer.start()
        }
        function onLoginFailed(message) {
            statusText = message || "Authentication failed"
        }
    }

    Component {
        id: themeComponent
        Loader {
            anchors.fill: parent
            source: "file://" + shellRoot.themePath + "/Main.qml"
            onLoaded: {
                item.forceActiveFocus()
                if (item.sddm === undefined) item.sddm = shellRoot.sddm
                if (item.username === undefined) item.username = shellRoot.username
                if (item.statusText === undefined) item.statusText = shellRoot.statusText
                if (item.submitPassword === undefined) item.submitPassword = shellRoot.submitPassword
            }
        }
    }

    function submitPassword(password) {
        if (!password) {
            statusText = "Please enter a password"
            return
        }
        statusText = "Authenticating..."
        var file = new File(responseFile)
        if (file.open(QIODevice.WriteOnly | QIODevice.Text)) {
            var stream = new TextStream(file)
            stream << JSON.stringify({type: "password", value: password})
            file.close()
        }
    }

    // Plain fullscreen window (NOT WlSessionLock - runs standalone)
    Window {
        id: dmWindow
        width: screenWidth
        height: screenHeight
        visible: true
        flags: Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        color: "black"

        Loader {
            anchors.fill: parent
            sourceComponent: themeComponent
        }
    }
}
