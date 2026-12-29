import QtQuick

// Live circular arc gauge with animated sweep + handle pointer (inspired by Clavis ArcGauge).
Item {
    id: root

    required property real value // 0.0 .. 1.0
    required property string icon
    property color progressColor: Theme.primary
    property color trackColor: Theme.trackColor
    property color handleColor: Theme.textOnSurface
    property color iconColor: Theme.textOnSurface
    property real iconSize: 11
    property real arcRadius: 9.5
    property real lineWidth: 2.6
    property real gapAngle: 44
    property real handleSpacing: 3.5
    property bool showHandle: true

    implicitWidth: 26
    implicitHeight: 26

    readonly property real clampedValue: Math.max(0.0, Math.min(1.0, isNaN(value) ? 0.0 : value))
    property real animAngle: clampedValue * (360 - 2 * gapAngle)

    Behavior on animAngle {
        NumberAnimation {
            duration: Motion.gaugeMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.expressiveFastEffects
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);

            const cx = width / 2;
            const cy = height / 2;
            const r = root.arcRadius;
            const lw = root.lineWidth;
            ctx.lineCap = "round";

            const baseStart = (Math.PI / 2) + (root.gapAngle * Math.PI / 180);
            const progRad = root.animAngle * Math.PI / 180;
            const totalRad = (360 - 2 * root.gapAngle) * Math.PI / 180;
            const segGap = (lw + root.handleSpacing) / r;

            // Progress arc
            if (root.animAngle > 1.0) {
                ctx.strokeStyle = String(root.progressColor);
                ctx.lineWidth = lw;
                ctx.beginPath();
                ctx.arc(cx, cy, r, baseStart, baseStart + progRad, false);
                ctx.stroke();
            }

            // Sweeping handle tick
            if (root.showHandle) {
                const a = baseStart + progRad;
                ctx.strokeStyle = String(root.handleColor);
                ctx.lineWidth = lw;
                ctx.beginPath();
                ctx.moveTo(cx + (r - 1.3) * Math.cos(a), cy + (r - 1.3) * Math.sin(a));
                ctx.lineTo(cx + (r + 2.4) * Math.cos(a), cy + (r + 2.4) * Math.sin(a));
                ctx.stroke();
            }

            // Remaining track arc
            const remStart = baseStart + progRad + segGap;
            const remEnd = baseStart + totalRad;
            if (remStart < remEnd) {
                ctx.strokeStyle = String(root.trackColor);
                ctx.lineWidth = lw;
                ctx.beginPath();
                ctx.arc(cx, cy, r, remStart, remEnd, false);
                ctx.stroke();
            }
        }
    }

    Text {
        anchors.centerIn: parent
        text: root.icon
        font.family: Theme.fontFamily
        font.pixelSize: root.iconSize
        color: root.iconColor

        Behavior on color {
            ColorAnimation { duration: Motion.fastEffectsMs }
        }
    }

    onAnimAngleChanged: canvas.requestPaint()
    onProgressColorChanged: canvas.requestPaint()
    onTrackColorChanged: canvas.requestPaint()
    onHandleColorChanged: canvas.requestPaint()
}
