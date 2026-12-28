import QtQuick

Rectangle {
    id: root

    property bool focused: false
    property bool activeHighlight: false
    property color highlightColor: Theme.primary
    property int horizontalPadding: 8
    property int verticalPadding: 4
    property bool interactive: true
    property bool pulseActive: false

    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool isPressed: mouseArea.pressed || pulseActive

    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal wheeled(int deltaY)

    default property alias content: innerRow.data

    function triggerPulse() {
        pulseActive = true;
        pulseTimer.restart();
    }

    implicitWidth: innerRow.implicitWidth + horizontalPadding * 2
    implicitHeight: Math.max(26, innerRow.implicitHeight + verticalPadding * 2)
    radius: Theme.itemRadius

    color: {
        if (isPressed)
            return Qt.rgba(highlightColor.r, highlightColor.g, highlightColor.b, 0.30);
        if (focused)
            return Theme.focusFill;
        if (activeHighlight)
            return Qt.rgba(highlightColor.r, highlightColor.g, highlightColor.b, 0.20);
        if (hovered && interactive)
            return Theme.hoverFill;
        return "transparent";
    }

    border.width: (focused || (hovered && interactive) || activeHighlight) ? 1 : 0
    border.color: {
        if (focused)
            return Theme.primary;
        if (activeHighlight)
            return Qt.rgba(highlightColor.r, highlightColor.g, highlightColor.b, 0.55);
        if (hovered && interactive)
            return Theme.borderHover;
        return "transparent";
    }

    scale: {
        if (!interactive)
            return 1.0;
        if (isPressed)
            return 0.92;
        if (focused)
            return 1.05;
        if (hovered)
            return 1.04;
        return 1.0;
    }

    Behavior on scale {
        SpringAnimation {
            spring: 6.2
            damping: 0.46
            mass: 0.6
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: 150
            easing.type: Easing.OutCubic
        }
    }

    Behavior on border.color {
        ColorAnimation {
            duration: 150
            easing.type: Easing.OutCubic
        }
    }

    Row {
        id: innerRow
        anchors.centerIn: parent
        spacing: 5
    }

    Timer {
        id: pulseTimer
        interval: 120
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
