import QtQuick

// Material 3 Expressive interactive bar control:
// - Full-pill corner radius morphing to squircle on press
// - Layered StateLayer + click-origin radial RippleEffect
// - Subtle organic press recoil (no rubbery overscale jitter)
// - Exposes tooltipText + hoverEntered/hoverExited for magnetic pill & tooltip sync
Rectangle {
    id: root

    property bool focused: false
    property bool activeHighlight: false
    property color highlightColor: Theme.primary
    property color containerColor: "transparent"
    property int horizontalPadding: 7
    property int verticalPadding: 3
    property bool interactive: true
    property bool pulseActive: false
    property string tooltipText: ""
    property bool suppressOwnHoverBg: false // Set true when a magnetic parent glide draws hover fill

    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool isPressed: mouseArea.pressed || pulseActive

    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal wheeled(int deltaY)
    signal hoverStateChanged(var pillItem, bool isHovered)

    default property alias content: innerRow.data

    function triggerPulse() {
        ripple.startAt(width / 2, height / 2);
        pulseActive = true;
        pulseTimer.restart();
    }

    implicitWidth: Math.max(28, innerRow.implicitWidth + horizontalPadding * 2)
    implicitHeight: Math.max(28, innerRow.implicitHeight + verticalPadding * 2)

    // M3 Expressive corner morph: full pill at rest -> squircle when pressed
    readonly property real restingRadius: Math.min(Theme.itemRadius, height / 2)
    radius: isPressed ? Math.min(Theme.pressedRadius, height / 2) : restingRadius

    color: activeHighlight
        ? Qt.rgba(highlightColor.r, highlightColor.g, highlightColor.b, 0.18)
        : containerColor

    border.width: activeHighlight ? 1 : 0
    border.color: activeHighlight
        ? Qt.rgba(highlightColor.r, highlightColor.g, highlightColor.b, 0.45)
        : "transparent"

    scale: {
        if (!interactive)
            return 1.0;
        if (isPressed)
            return 0.94;
        return 1.0;
    }

    Behavior on radius {
        NumberAnimation {
            duration: Motion.fastSpatialMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.expressiveFastSpatial
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Motion.fastSpatialMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.expressiveFastSpatial
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Motion.fastEffectsMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.expressiveFastEffects
        }
    }

    StateLayer {
        anchors.fill: parent
        enabled: root.interactive
        hovered: root.hovered && !root.suppressOwnHoverBg
        focused: root.focused && !root.suppressOwnHoverBg
        pressed: root.isPressed
        selected: root.activeHighlight
        color: Theme.textOnSurface
        selectedColor: root.highlightColor
        layerRadius: root.radius
    }

    RippleEffect {
        id: ripple
        anchors.fill: parent
        color: root.highlightColor
        shapeRadius: root.radius
    }

    Row {
        id: innerRow
        anchors.centerIn: parent
        spacing: 5
    }

    Timer {
        id: pulseTimer
        interval: 150
        repeat: false
        onTriggered: root.pulseActive = false
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onContainsMouseChanged: root.hoverStateChanged(root, containsMouse)

        onPressed: mouse => {
            if (mouse.button === Qt.LeftButton)
                ripple.startAt(mouse.x, mouse.y);
            else if (mouse.button === Qt.RightButton)
                ripple.startAt(mouse.x, mouse.y);
        }

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.rightClicked();
            else if (mouse.button === Qt.MiddleButton)
                root.middleClicked();
            else
                root.clicked();
        }

        onWheel: wheel => {
            if (wheel.angleDelta.y !== 0)
                root.wheeled(wheel.angleDelta.y);
        }
    }
}
