#!/usr/bin/env bash
# Material-style KDE lock screen. Run as your user, NOT with sudo.
# Undo: rm -rf ~/.local/share/plasma/shells/org.kde.plasma.desktop
set -euo pipefail

SRC=/usr/share/plasma/shells/org.kde.plasma.desktop
DST="$HOME/.local/share/plasma/shells/org.kde.plasma.desktop"

if [[ -z $(fc-list "Adwaita Sans") ]]; then
  echo "Adwaita Sans is missing. Install it: sudo pacman -S adwaita-fonts"; exit 1
fi

# user overlay: a real copy (no symlinks) of the system shell, only LockScreen.qml is ours
[[ -d $DST ]] && mv "$DST" "$HOME/plasma-shell-backup-$(date +%s)"
mkdir -p "$DST"
cp -rL "$SRC/." "$DST/"
rm "$DST/contents/lockscreen/LockScreen.qml"

cat > "$DST/contents/lockscreen/LockScreen.qml" <<'EOF'
import QtQuick

Item {
    id: root
    property bool debug: false
    property string notification
    property bool viewVisible: false      // set by kscreenlocker
    property bool unlockedNoPrompt: false
    signal clearPassword()
    signal notificationRepeated()

    // ---- change these ----
    readonly property color accent: "#d0bcff"
    readonly property color accentText: "#381e72"
    readonly property color surface: "#29ffffff"
    readonly property color textColor: "#ffffff"
    readonly property string face: "Adwaita Sans"
    readonly property string hourFormat: "HH"   // "hh AP" for 12h

    // Material Symbols (rounded), drawn from their SVG paths
    function icon(d, color) {
        return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 -960 960 960'><path fill='"
            + color.replace("#", "%23") + "' d='" + d + "'/></svg>"
    }
    implicitWidth: 800
    implicitHeight: 600
    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }

    function submit() {
        if (unlockedNoPrompt) Qt.quit()
        else if (!retry.running) authenticator.respond(field.text)
    }
    function wake() {
        field.forceActiveFocus()
        authenticator.startAuthenticating()
    }
    Component.onCompleted: wake()
    // Plasma's login worker may not be ready on the first try: keep asking (same as KDE's own screen)
    Timer { interval: 1000; running: true; repeat: true; onTriggered: authenticator.startAuthenticating() }
    onViewVisibleChanged: if (viewVisible) wake()
    onClearPassword: field.text = ""

    Connections {
        target: authenticator
        function onSucceeded() {
            authenticator.stopAuthenticating()
            if (authenticator.hadPrompt) Qt.quit()
            else { root.unlockedNoPrompt = true; root.notification = "Press Enter to unlock" }
        }
        function onFailed(kind) {
            if (kind != 0) return
            root.notification = "Wrong password"
            shake.start()
            retry.restart()
        }
        function onInfoMessageChanged() { root.notification = authenticator.infoMessage }
        function onErrorMessageChanged() { root.notification = authenticator.errorMessage }
        function onPromptForSecretChanged() { field.forceActiveFocus() }
    }
    Timer {
        id: retry
        interval: 3000
        onTriggered: { field.text = ""; root.notification = ""; root.wake() }
    }

    MouseArea { anchors.fill: parent; onClicked: root.wake() }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.08
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, root.hourFormat).split(" ")[0]
            color: root.textColor
            font { family: root.face; pixelSize: root.height * 0.24; weight: Font.Black; variableAxes: ({ "wght": 900 }) }
            height: root.height * 0.21; verticalAlignment: Text.AlignVCenter
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "mm")
            color: root.textColor
            font { family: root.face; pixelSize: root.height * 0.24; weight: Font.Black; variableAxes: ({ "wght": 900 }) }
            height: root.height * 0.21; verticalAlignment: Text.AlignVCenter
        }
        Item { width: 1; height: 22 }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: dateRow.width + 36; height: 40; radius: 20
            color: root.surface
            Row {
                id: dateRow
                anchors.centerIn: parent
                spacing: 8
                Image { anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; sourceSize: Qt.size(40, 40); source: root.icon("M180-80q-24 0-42-18t-18-42v-620q0-24 18-42t42-18h65v-28q0-13.6 9-22.8 9-9.2 23.02-9.2t23.5 9.2Q310-861.6 310-848v28h340v-28q0-13.6 9-22.8 9-9.2 23.02-9.2t23.5 9.2Q715-861.6 715-848v28h65q24 0 42 18t18 42v620q0 24-18 42t-42 18H180Zm0-60h600v-430H180v430Z", "#d0bcff") }
                Text {
                    text: Qt.formatDate(root.now, "dddd, d MMMM")
                    color: root.textColor
                    font { family: root.face; pixelSize: 18; weight: Font.Black; variableAxes: ({ "wght": 900 }) }
                }
            }
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: parent.height * 0.08
        spacing: 14
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.notification
            color: "#f2b8b5"
            font { family: root.face; pixelSize: 16; weight: Font.Black; variableAxes: ({ "wght": 900 }) }
        }
        Rectangle {
            id: pill
            width: 340; height: 58; radius: 29
            color: root.surface
            border { width: 2; color: field.activeFocus ? root.accent : "transparent" }
            transform: Translate { id: slide }
            Image { x: 20; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; sourceSize: Qt.size(44, 44); source: root.icon("M220-80q-24.75 0-42.37-17.63Q160-115.25 160-140v-434q0-24.75 17.63-42.38Q195.25-634 220-634h70v-96q0-78.85 55.61-134.42Q401.21-920 480.11-920q78.89 0 134.39 55.58Q670-808.85 670-730v96h70q24.75 0 42.38 17.62Q800-598.75 800-574v434q0 24.75-17.62 42.37Q764.75-80 740-80H220Zm314.5-222.03Q557-324.06 557-355q0-30-22.67-54.5t-54.5-24.5q-31.83 0-54.33 24.5t-22.5 55q0 30.5 22.67 52.5t54.5 22q31.83 0 54.33-22.03ZM350-634h260v-96q0-54.17-37.88-92.08-37.88-37.92-92-37.92T388-822.08q-38 37.91-38 92.08v96Z", "#cac4d0") }
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: 54; rightMargin: 62 }
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: root.textColor
                clip: true
                readOnly: retry.running
                font { family: root.face; pixelSize: 20; weight: Font.Black; variableAxes: ({ "wght": 900 }) }
                onAccepted: root.submit()
                Keys.onEscapePressed: text = ""
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !field.text
                    text: "Password"
                    color: "#cac4d0"
                    font: field.font
                }
            }
            Rectangle {
                width: 46; height: 46; radius: 23
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                color: root.accent
                Image { anchors.centerIn: parent; width: 24; height: 24; sourceSize: Qt.size(48, 48); source: root.icon("M686-450H190q-13 0-21.5-8.5T160-480q0-13 8.5-21.5T190-510h496L459-737q-9-9-9-21t9-21q9-9 21-9t21 9l278 278q5 5 7 10t2 11q0 6-2 11t-7 10L501-181q-9 9-21 9t-21-9q-9-9-9-21t9-21l227-227Z", "#381e72") }
                MouseArea { anchors.fill: parent; onClicked: root.submit() }
            }
            SequentialAnimation {
                id: shake
                loops: 3
                NumberAnimation { target: slide; property: "x"; to: 10; duration: 40 }
                NumberAnimation { target: slide; property: "x"; to: -10; duration: 80 }
                NumberAnimation { target: slide; property: "x"; to: 0; duration: 40 }
            }
        }
    }
}
EOF

echo "Installed. Opening a preview: type your password to close it (or Ctrl+C here)."
/usr/lib/kscreenlocker_greet --testing
