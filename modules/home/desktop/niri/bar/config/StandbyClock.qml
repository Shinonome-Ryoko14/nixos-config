import QtQuick

// Clavis-inspired Standby mechanical rolling-digit clock:
// - Compact Chinese date ("12月29日周二") + rounded vertical divider (auto-collapses smoothly when media plays)
// - Individual 0-9 vertical drum reels with damped SpringAnimation recoil
// - Subtle Standby playful tilt & dual-tone primary/secondary color hierarchy
// - Smoothly reveals rolling ":ss" seconds on hover peek or expanded island
Item {
    id: root

    property bool showDate: true
    property bool showSeconds: false
    property bool playfulTilt: true
    property real digitSize: 16
    property real dateSize: 12

    property int h0: 0
    property int h1: 0
    property int m0: 0
    property int m1: 0
    property int s0: 0
    property int s1: 0
    property string dateStr: ""
    property bool clockReady: false
    property bool colonDim: false

    readonly property var zhWeekdays: ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    function syncNow() {
        const d = new Date();
        const mo = String(d.getMonth() + 1).padStart(2, "0");
        const da = String(d.getDate()).padStart(2, "0");
        root.dateStr = mo + "月" + da + "日" + zhWeekdays[d.getDay()];

        const hh = String(d.getHours()).padStart(2, "0");
        const mm = String(d.getMinutes()).padStart(2, "0");
        const ss = String(d.getSeconds()).padStart(2, "0");
        root.h0 = parseInt(hh[0], 10);
        root.h1 = parseInt(hh[1], 10);
        root.m0 = parseInt(mm[0], 10);
        root.m1 = parseInt(mm[1], 10);
        root.s0 = parseInt(ss[0], 10);
        root.s1 = parseInt(ss[1], 10);
        root.colonDim = (d.getSeconds() % 2) === 1;
    }

    Component.onCompleted: {
        syncNow();
        Qt.callLater(() => { root.clockReady = true; });
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.syncNow()
    }

    // Stable target width (unaffected by in-flight width animations) so parent island
    // morphs cleanly in a single continuous curve without retargeting every frame.
    readonly property real targetClockWidth: (showDate ? (dateInner.implicitWidth + 12) : 0)
        + mainTimeRow.implicitWidth
        + (showSeconds ? (secondsInner.implicitWidth + 3) : 0)

    implicitWidth: clockRow.implicitWidth
    implicitHeight: Math.max(22, digitSize + 6)
    width: implicitWidth
    height: implicitHeight

    Row {
        id: clockRow
        anchors.centerIn: parent
        spacing: 0

        // Collapsible Chinese date + rounded vertical divider
        Item {
            id: dateSlot
            height: root.implicitHeight
            width: root.showDate ? (dateInner.implicitWidth + 12) : 0
            opacity: root.showDate ? 1.0 : 0.0
            clip: true
            anchors.verticalCenter: parent.verticalCenter

            Behavior on width {
                enabled: root.clockReady
                NumberAnimation {
                    duration: Motion.fastSpatialMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.expressiveFastSpatial
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Motion.fastEffectsMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.expressiveFastEffects
                }
            }

            Row {
                id: dateInner
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                spacing: 8

                Text {
                    text: root.dateStr
                    color: Theme.primary
                    font.family: Theme.fontFamily
                    font.pixelSize: root.dateSize
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter

                    Behavior on color { ColorAnimation { duration: Motion.defaultEffectsMs } }
                }

                Rectangle {
                    width: 2
                    height: Math.round(root.digitSize * 0.78)
                    radius: 1
                    color: Theme.outlineVariant
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // Rolling HH:mm drums with subtle Standby tilt & two-tone accent
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Row {
                id: mainTimeRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                Row {
                    spacing: -0.5
                    anchors.verticalCenter: parent.verticalCenter

                    RollingDigit {
                        targetDigit: root.h0
                        digitColor: Theme.primary
                        tiltAngle: root.playfulTilt ? -4.5 : 0
                        yNudge: root.playfulTilt ? -0.6 : 0
                    }
                    RollingDigit {
                        targetDigit: root.h1
                        digitColor: Theme.textOnSurface
                        tiltAngle: root.playfulTilt ? 3.2 : 0
                        yNudge: root.playfulTilt ? 0.6 : 0
                    }
                }

                Text {
                    text: ":"
                    color: Theme.tertiary
                    opacity: root.colonDim ? 0.45 : 1.0
                    font.family: Theme.fontFamily
                    font.pixelSize: root.digitSize
                    font.weight: Font.Bold
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -1

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 420
                            easing.type: Easing.InOutSine
                        }
                    }
                }

                Row {
                    spacing: -0.5
                    anchors.verticalCenter: parent.verticalCenter

                    RollingDigit {
                        targetDigit: root.m0
                        digitColor: Theme.secondary
                        tiltAngle: root.playfulTilt ? -3.2 : 0
                        yNudge: root.playfulTilt ? 0.5 : 0
                    }
                    RollingDigit {
                        targetDigit: root.m1
                        digitColor: Theme.textOnSurface
                        tiltAngle: root.playfulTilt ? 4.2 : 0
                        yNudge: root.playfulTilt ? -0.5 : 0
                    }
                }
            }

            // Smoothly sliding rolling seconds ":ss" on hover peek or expanded hub
            Item {
                id: secondsSlot
                height: root.implicitHeight
                width: root.showSeconds ? (secondsInner.implicitWidth + 3) : 0
                opacity: root.showSeconds ? 1.0 : 0.0
                clip: true
                anchors.verticalCenter: parent.verticalCenter

                Behavior on width {
                    enabled: root.clockReady
                    NumberAnimation {
                        duration: Motion.fastSpatialMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.expressiveFastSpatial
                    }
                }
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.fastEffectsMs
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Motion.expressiveFastEffects
                    }
                }

                Row {
                    id: secondsInner
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    spacing: 0

                    Text {
                        text: ":"
                        color: Theme.textOnSurfaceVariant
                        font.family: Theme.fontFamily
                        font.pixelSize: Math.max(12, root.digitSize - 2)
                        font.weight: Font.Medium
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -0.5
                    }

                    RollingDigit {
                        targetDigit: root.s0
                        digitColor: Theme.textOnSurfaceVariant
                        sizeOverride: Math.max(12, root.digitSize - 2)
                        tiltAngle: root.playfulTilt ? -2.0 : 0
                    }
                    RollingDigit {
                        targetDigit: root.s1
                        digitColor: Theme.tertiary
                        sizeOverride: Math.max(12, root.digitSize - 2)
                        tiltAngle: root.playfulTilt ? 2.5 : 0
                    }
                }
            }
        }
    }

    // Inline Qt 6 mechanical drum component (0-9 strip animated by damped SpringAnimation)
    component RollingDigit: Item {
        id: drum

        property int targetDigit: 0
        property color digitColor: Theme.textOnSurface
        property real tiltAngle: 0
        property real yNudge: 0
        property real sizeOverride: -1

        readonly property real pxSize: sizeOverride > 0 ? sizeOverride : root.digitSize
        readonly property real cellH: Math.round(pxSize + 5)

        width: Math.ceil(metrics.advanceWidth) + 1
        height: cellH
        clip: true
        anchors.verticalCenter: parent.verticalCenter

        transform: [
            Translate { y: drum.yNudge },
            Rotation {
                angle: drum.tiltAngle
                origin.x: drum.width / 2
                origin.y: drum.height / 2
            }
        ]

        TextMetrics {
            id: metrics
            font: stripText.font
            text: "8"
        }

        Text {
            id: stripText
            width: drum.width
            horizontalAlignment: Text.AlignHCenter
            text: "0\n1\n2\n3\n4\n5\n6\n7\n8\n9"
            color: drum.digitColor
            font.family: Theme.fontFamily
            font.pixelSize: drum.pxSize
            font.weight: Font.Bold
            lineHeight: drum.cellH
            lineHeightMode: Text.FixedHeight
            y: -drum.targetDigit * drum.cellH

            Behavior on y {
                enabled: root.clockReady
                SpringAnimation {
                    spring: 3.6
                    damping: 0.72
                    mass: 1.0
                }
            }
            Behavior on color {
                ColorAnimation { duration: Motion.defaultEffectsMs }
            }
        }
    }
}
