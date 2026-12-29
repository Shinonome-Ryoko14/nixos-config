import QtQuick

// Material 3 Expressive morphing play/pause button (inspired by Clavis PlayPauseButton).
// Circle when paused -> wider squircle when playing -> elastic press morph on click/key.
Item {
    id: root

    required property bool isPlaying
    property bool focused: false
    property real baseSize: 34
    property real playingExtraWidth: 10
    property real pressedExtraWidth: 14
    property bool pulseActive: false

    readonly property bool hovered: ma.containsMouse
    readonly property bool isPressed: ma.pressed || pulseActive

    signal clicked()

    function triggerPulse() {
        ripple.startAt(btnRect.width / 2, btnRect.height / 2);
        pulseActive = true;
        pulseTimer.restart();
    }

    implicitWidth: baseSize + pressedExtraWidth
    implicitHeight: baseSize

    Rectangle {
        id: btnRect
        anchors.centerIn: parent
        height: root.baseSize
        width: root.baseSize + (root.isPressed ? root.pressedExtraWidth : (root.isPlaying ? root.playingExtraWidth : 0))
        radius: root.isPressed ? 9 : (root.isPlaying ? 12 : root.baseSize / 2)
        color: root.isPlaying ? Theme.primary : Theme.secondaryContainer
        border.width: root.focused ? 2 : 0
        border.color: Theme.tertiary
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: Motion.fastSpatialMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.expressiveFastSpatial
            }
        }
        Behavior on radius {
            NumberAnimation {
                duration: Motion.fastSpatialMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.expressiveFastSpatial
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: Motion.defaultEffectsMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.standard
            }
        }

        StateLayer {
            anchors.fill: parent
            hovered: root.hovered
            focused: root.focused
            pressed: root.isPressed
            color: root.isPlaying ? Theme.textOnPrimary : Theme.textOnSecondaryContainer
            layerRadius: btnRect.radius
        }

        RippleEffect {
            id: ripple
            anchors.fill: parent
            color: root.isPlaying ? Theme.textOnPrimary : Theme.textOnSecondaryContainer
            shapeRadius: btnRect.radius
        }

        Text {
            anchors.centerIn: parent
            text: root.isPlaying ? "󰏤" : "󰐊"
            color: root.isPlaying ? Theme.textOnPrimary : Theme.textOnSecondaryContainer
            font.family: Theme.fontFamily
            font.pixelSize: 16

            Behavior on color {
                ColorAnimation { duration: Motion.fastEffectsMs }
            }
        }
    }

    Timer {
        id: pulseTimer
        interval: 150
        repeat: false
        onTriggered: root.pulseActive = false
    }

    MouseArea {
        id: ma
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => {
            const pt = ma.mapToItem(btnRect, mouse.x, mouse.y);
            ripple.startAt(pt.x, pt.y);
        }
        onClicked: root.clicked()
    }
}
