import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property bool debug: false
    property string notification
    property bool viewVisible: false
    property bool unlockedNoPrompt: false
    signal clearPassword()
    signal notificationRepeated()

    readonly property bool depth: true          // false = clock in front of the planet
    readonly property string face: Qt.fontFamilies().indexOf("Google Sans Flex") >= 0 ? "Google Sans Flex" : "Adwaita Sans"
    readonly property real k: 1.25 * u          // one Material dp
    readonly property color primary: "#a8c8ff"  // Material 3, picked from the Earth
    readonly property color primaryInk: "#06305f"
    readonly property real u: height / 1080
    readonly property real zoom: Math.max(width / 2576, height / 1449)
    property date now: new Date()

    implicitWidth: 1920
    implicitHeight: 1080

    function submit() {
        if (unlockedNoPrompt) Qt.quit()
        else if (!retry.running) authenticator.respond(field.text)
    }
    function wake() { field.forceActiveFocus(); authenticator.startAuthenticating() }
    Component.onCompleted: { wake(); rise.start() }
    onViewVisibleChanged: if (viewVisible) { wake(); rise.restart() }
    onClearPassword: field.text = ""

    Timer { interval: 1000; running: true; repeat: true
        onTriggered: { root.now = new Date(); authenticator.startAuthenticating() } }
    Timer { id: retry; interval: 3000
        onTriggered: { field.text = ""; root.notification = ""; root.wake() } }
    Connections {
        target: authenticator
        function onSucceeded() {
            if (authenticator.hadPrompt) Qt.quit()
            else { root.unlockedNoPrompt = true; root.notification = "Press Enter to unlock" }
        }
        function onFailed(kind) {
            if (kind != 0) return
            root.notification = "Wrong password"; shake.start(); retry.restart()
        }
        function onInfoMessageChanged() { root.notification = authenticator.infoMessage }
        function onErrorMessageChanged() { root.notification = authenticator.errorMessage }
        function onPromptForSecretChanged() { field.forceActiveFocus() }
    }

    FontLoader { id: clockFont; source: Qt.resolvedUrl("clock.ttf") }

    component Icon: Item {
        property string d
        property color tint: "white"
        property real size: 24
        width: size; height: size
        Shape {
            preferredRendererType: Shape.CurveRenderer
            transform: [ Translate { y: 960 }, Scale { xScale: size / 960; yScale: size / 960 } ]
            ShapePath { fillColor: tint; strokeColor: "transparent"; PathSvg { path: d } }
        }
    }
    Image { id: earth; anchors.fill: parent; source: Qt.resolvedUrl("earth.jpg"); fillMode: Image.PreserveAspectCrop }
    ShaderEffectSource { id: backdrop; sourceItem: earth; visible: false }

    Text {
        id: clock
        property real lift: 0
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.height * 0.315 - baselineOffset + lift   // the planet covers the lower part
        text: Qt.formatTime(root.now, "hh:mm AP").substring(0, 5)
        color: "white"
        renderType: Text.NativeRendering   // sharp edges at huge sizes
        font { family: clockFont.name; pixelSize: root.height * 0.2624; letterSpacing: -root.height * 0.014 }
    }
    NumberAnimation { id: rise; target: clock; property: "lift"; from: root.height * 0.35; to: 0
        duration: 1400; easing.type: Easing.OutExpo }

    ShaderEffect {   // planet in front of the clock
        anchors.fill: parent
        visible: root.depth
        property var src: backdrop
        property vector4d box
        property size screen: Qt.size(width, height)
        property vector3d planet: Qt.vector3d(width / 2 + 20 * root.zoom, height / 2 + 847.5 * root.zoom, 1019 * root.zoom)
        property real radius: 0
        property real mode: 1
        fragmentShader: Qt.resolvedUrl("glass.frag.qsb")
    }
    MouseArea { anchors.fill: parent; onClicked: root.wake() }

    Text {   // date
        anchors.horizontalCenter: parent.horizontalCenter
        y: bar.y - height - 16 * root.k
        text: Qt.formatDate(root.now, "dddd, d MMMM")
        color: "#e2e2e9"; renderType: Text.NativeRendering
        style: Text.Raised; styleColor: "#99000000"
        font { family: root.face; pixelSize: Math.round(18 * root.k); weight: Font.Medium }
    }

    Row {   // Material 3: full-round field + separate filled icon button
        id: bar
        property real nudge: 0
        x: (root.width - width) / 2 + nudge; y: root.height * 0.89
        spacing: 8 * root.k

        Rectangle {
            width: 340 * root.k; height: 56 * root.k; radius: height / 2
            color: "#282a2f"
            Icon { x: 20 * root.k; anchors.verticalCenter: parent.verticalCenter; size: 24 * root.k
                   d: "M220-80q-24.75 0-42.37-17.63Q160-115.25 160-140v-434q0-24.75 17.63-42.38Q195.25-634 220-634h70v-96q0-78.85 55.61-134.42Q401.21-920 480.11-920q78.89 0 134.39 55.58Q670-808.85 670-730v96h70q24.75 0 42.38 17.62Q800-598.75 800-574v434q0 24.75-17.62 42.37Q764.75-80 740-80H220Zm314.5-222.03Q557-324.06 557-355q0-30-22.67-54.5t-54.5-24.5q-31.83 0-54.33 24.5t-22.5 55q0 30.5 22.67 52.5t54.5 22q31.83 0 54.33-22.03ZM350-634h260v-96q0-54.17-37.88-92.08-37.88-37.92-92-37.92T388-822.08q-38 37.91-38 92.08v96Z"; tint: retry.running ? "#ffb4ab" : "#c4c6d0" }
            TextInput {
                id: field
                anchors.fill: parent
                opacity: 0
                echoMode: TextInput.Password
                readOnly: retry.running
                onAccepted: root.submit()
                Keys.onEscapePressed: text = ""
            }
            Text {
                x: 60 * root.k; anchors.verticalCenter: parent.verticalCenter
                visible: !field.length
                text: "Enter password"; color: "#c4c6d0"; renderType: Text.NativeRendering
                font { family: root.face; pixelSize: Math.round(16 * root.k) }
            }
            Row {
                x: 60 * root.k; anchors.verticalCenter: parent.verticalCenter
                spacing: 6 * root.k
                Repeater {
                    model: Math.min(field.length, 18)
                    Rectangle {
                        width: 9 * root.k; height: width; radius: width / 2; color: "#e2e2e9"
                        NumberAnimation on scale { from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
        Rectangle {
            width: 56 * root.k; height: width
            radius: press.pressed ? 16 * root.k : width / 2
            color: "#aac7ff"
            Behavior on radius { NumberAnimation { duration: 150 } }
            Icon { anchors.centerIn: parent; size: 24 * root.k; tint: "#0a305f"; d: "M686-450H190q-13 0-21.5-8.5T160-480q0-13 8.5-21.5T190-510h496L459-737q-9-9-9-21t9-21q9-9 21-9t21 9l278 278q5 5 7 10t2 11q0 6-2 11t-7 10L501-181q-9 9-21 9t-21-9q-9-9-9-21t9-21l227-227Z" }
            MouseArea { id: press; anchors.fill: parent; onClicked: root.submit() }
        }
        SequentialAnimation {
            id: shake
            loops: 3
            NumberAnimation { target: bar; property: "nudge"; to: 12; duration: 45 }
            NumberAnimation { target: bar; property: "nudge"; to: -12; duration: 90 }
            NumberAnimation { target: bar; property: "nudge"; to: 0; duration: 45 }
        }
    }

    Text {   // error / info, under the field
        anchors.horizontalCenter: parent.horizontalCenter
        y: bar.y + bar.height + 10 * root.k
        text: root.notification; color: "#ffb4ab"; renderType: Text.NativeRendering
        font { family: root.face; pixelSize: Math.round(14 * root.k); weight: Font.Medium }
    }
}
