import QtQuick
import Quickshell.Services.UPower

Rectangle {
    id: root

    property bool focused: false
    property bool expanded: false
    property bool pulseActive: false
    property string timeText: Qt.formatDateTime(new Date(), "HH:mm")

    readonly property bool hovered: islandMouse.containsMouse
    readonly property bool isPressed: islandMouse.pressed || pulseActive
    readonly property bool showToast: SystemState.toastVisible
    readonly property bool showMedia: !showToast && SystemState.hasMedia && SystemState.mediaPlaying

    signal toggled()
    signal mediaToggleRequested()
    signal wheeled(int deltaY)

    function triggerPulse() {
        pulseActive = true;
        pulseTimer.restart();
    }

    height: Theme.barHeight
    radius: Theme.pillRadius
    implicitWidth: Math.min(360, Math.max(96, contentRow.implicitWidth + 28 + ((hovered || focused || expanded) ? 10 : 0)))

    color: {
        if (showToast)
            return Theme.primaryContainer;
        if (expanded || focused)
            return Theme.pillBgElevated;
        if (hovered)
            return Theme.pillBgElevated;
        return Theme.pillBg;
    }

    border.width: (focused || expanded) ? 1.5 : 1
    border.color: {
        if (focused || expanded)
            return Theme.primary;
        if (showToast)
            return Theme.primary;
        if (hovered)
            return Theme.borderHover;
        return Theme.borderSubtle;
    }

    scale: {
        if (isPressed)
            return 0.96;
        if (expanded)
            return 1.03;
        if (focused)
            return 1.04;
        if (hovered)
            return 1.025;
        return 1.0;
    }

    Behavior on implicitWidth {
        SpringAnimation {
            spring: 4.8
            damping: 0.62
            mass: 0.8
        }
    }

    Behavior on scale {
        SpringAnimation {
            spring: 6.0
            damping: 0.48
            mass: 0.65
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Behavior on border.color {
        ColorAnimation {
            duration: 180
            easing.type: Easing.OutCubic
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.timeText = Qt.formatDateTime(new Date(), "HH:mm")
    }

    Timer {
        id: pulseTimer
        interval: 120
        repeat: false
        onTriggered: root.pulseActive = false
    }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 8

        // Live toast feedback takes temporary priority
        Row {
            visible: root.showToast
            spacing: 6
            anchors.verticalCenter: parent.verticalCenter

            Text {
                text: SystemState.toastIcon
                color: Theme.primary
                font.family: Theme.fontFamily
                font.pixelSize: 14
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: SystemState.toastText
                color: Theme.textOnPrimaryContainer
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // Normal clock + optional media pulse & active status dots
        Row {
            visible: !root.showToast
            spacing: 8
            anchors.verticalCenter: parent.verticalCenter

            Text {
                text: root.timeText
                color: Theme.textOnSurface
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter

                Behavior on color {
                    ColorAnimation { duration: 200 }
                }
            }

            // Minimal native QtQuick audio bars when MPRIS is playing (zero external cava cost)
            Row {
                visible: root.showMedia
                spacing: 2
                height: 14
                anchors.verticalCenter: parent.verticalCenter

                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: 2.5
                        radius: 1.5
                        color: Theme.primary
                        anchors.bottom: parent.bottom
                        height: 5

                        SequentialAnimation on height {
                            running: root.showMedia
                            loops: Animation.Infinite
                            PauseAnimation { duration: index * 110 }
                            NumberAnimation { to: 13 - index * 1.5; duration: 280 + index * 50; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 4 + index; duration: 260 + index * 40; easing.type: Easing.InOutSine }
                        }
                    }
                }
            }

            Text {
                visible: root.showMedia && SystemState.mediaTitle.length > 0
                text: SystemState.mediaTitle
                color: Theme.textOnSurfaceVariant
                font.family: Theme.fontFamily
                font.pixelSize: 12
                elide: Text.ElideRight
                maximumLineCount: 1
                width: Math.min(implicitWidth, 150)
                anchors.verticalCenter: parent.verticalCenter
            }

            // Compact glowing status dots for active toggles
            Row {
                visible: SystemState.idleInhibited || SystemState.dndEnabled || SystemState.powerProfile === PowerProfile.Performance
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Rectangle {
                    visible: SystemState.idleInhibited
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.tertiary
                }
                Rectangle {
                    visible: SystemState.dndEnabled
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.secondary
                }
                Rectangle {
                    visible: SystemState.powerProfile === PowerProfile.Performance
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.error
                }
            }

            Text {
                text: root.expanded ? "󰅃" : "󰅀"
                color: (root.hovered || root.focused || root.expanded) ? Theme.primary : Theme.textOnSurfaceVariant
                font.family: Theme.fontFamily
                font.pixelSize: 12
                anchors.verticalCenter: parent.verticalCenter

                Behavior on color {
                    ColorAnimation { duration: 150 }
                }
            }
        }
    }

    MouseArea {
        id: islandMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton)
                root.mediaToggleRequested();
            else
                root.toggled();
        }

        onWheel: wheel => {
            if (wheel.angleDelta.y !== 0)
                root.wheeled(wheel.angleDelta.y);
        }
    }
}
