#!/usr/bin/env bash
# Material-style KDE lock screen. Run as your user, NOT with sudo.
# Undo: rm -rf ~/.local/share/plasma/shells/org.kde.plasma.desktop
set -euo pipefail

SRC=/usr/share/plasma/shells/org.kde.plasma.desktop
DST="$HOME/.local/share/plasma/shells/org.kde.plasma.desktop"
FONT="$HOME/.local/share/fonts/Outfit.ttf"

if [[ ! -f $FONT ]]; then
  mkdir -p "${FONT%/*}"
  curl -fL -o "$FONT" 'https://raw.githubusercontent.com/google/fonts/main/ofl/outfit/Outfit%5Bwght%5D.ttf'
  fc-cache -f "${FONT%/*}"
fi

# user overlay: links to the system shell, only LockScreen.qml is ours
[[ -d $DST ]] && mv "$DST" "$HOME/plasma-shell-backup-$(date +%s)"
mkdir -p "$DST"
cp -rs "$SRC/." "$DST/"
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
    readonly property color surface: "#e61d1b20"
    readonly property color textColor: "#e6e0e9"
    readonly property string face: "Outfit"
    readonly property string hourFormat: "HH"   // "hh AP" for 12h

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
    onViewVisibleChanged: if (viewVisible) wake()
    onClearPassword: field.text = ""

    Connections {
        target: authenticator
        function onSucceeded() {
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

    Rectangle { anchors.fill: parent; color: "#000"; opacity: 0.45 }
    MouseArea { anchors.fill: parent; onClicked: root.wake() }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.08
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, root.hourFormat).split(" ")[0]
            color: root.textColor
            font { family: root.face; pixelSize: root.height * 0.24; weight: Font.Bold }
            height: root.height * 0.21; verticalAlignment: Text.AlignVCenter
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "mm")
            color: root.accent
            font { family: root.face; pixelSize: root.height * 0.24; weight: Font.Bold }
            height: root.height * 0.21; verticalAlignment: Text.AlignVCenter
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: day.width + 40; height: 40; radius: 20
            color: root.surface
            Text {
                id: day
                anchors.centerIn: parent
                text: Qt.formatDate(root.now, "dddd, d MMMM")
                color: root.textColor
                font { family: root.face; pixelSize: 18; weight: Font.Medium }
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
            color: root.textColor
            font { family: root.face; pixelSize: 16 }
        }
        Rectangle {
            id: pill
            width: 340; height: 58; radius: 29
            color: root.surface
            border { width: 2; color: field.activeFocus ? root.accent : "transparent" }
            transform: Translate { id: slide }
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: 24; rightMargin: 62 }
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: root.textColor
                clip: true
                readOnly: retry.running
                font { family: root.face; pixelSize: 20 }
                onAccepted: root.submit()
                Keys.onEscapePressed: text = ""
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !field.text
                    text: "Password"
                    color: "#938f99"
                    font: field.font
                }
            }
            Rectangle {
                width: 46; height: 46; radius: 23
                anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                color: root.accent
                Text { anchors.centerIn: parent; text: "→"; color: root.accentText; font.pixelSize: 24 }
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
