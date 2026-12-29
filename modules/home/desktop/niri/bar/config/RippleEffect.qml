import QtQuick

// Radial click-origin ripple clipped precisely to the button's live rounded rect.
Item {
    id: root

    property color color: Theme.primary
    property real effectOpacity: 0.24
    property int duration: Motion.rippleMs
    property real shapeRadius: 0
    property real targetDiameter: 0
    readonly property bool active: rippleAnim.running || ripple.progress > 0

    clip: true

    function clear() {
        rippleAnim.stop();
        ripple.progress = 0;
        root.targetDiameter = 0;
    }

    function startAt(x, y) {
        clear();
        ripple.centerX = x;
        ripple.centerY = y;
        root.targetDiameter = Math.sqrt(width * width + height * height) * 2.15;
        rippleAnim.restart();
    }

    onColorChanged: canvas.requestPaint()
    onShapeRadiusChanged: canvas.requestPaint()

    Item {
        id: ripple
        property real centerX: root.width / 2
        property real centerY: root.height / 2
        property real progress: 0
        readonly property real diameter: root.targetDiameter * progress
        readonly property real currentAlpha: root.effectOpacity * (1.0 - progress)
        visible: false
        onProgressChanged: canvas.requestPaint()
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        visible: root.active
        antialiasing: true
        onVisibleChanged: if (visible) requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            if (!root.active || width <= 0 || height <= 0)
                return;

            const r = Math.min(root.shapeRadius, width / 2, height / 2);
            ctx.beginPath();
            ctx.moveTo(r, 0);
            ctx.lineTo(width - r, 0);
            ctx.quadraticCurveTo(width, 0, width, r);
            ctx.lineTo(width, height - r);
            ctx.quadraticCurveTo(width, height, width - r, height);
            ctx.lineTo(r, height);
            ctx.quadraticCurveTo(0, height, 0, height - r);
            ctx.lineTo(0, r);
            ctx.quadraticCurveTo(0, 0, r, 0);
            ctx.closePath();
            ctx.clip();

            ctx.globalAlpha = Math.max(0, ripple.currentAlpha);
            ctx.fillStyle = String(root.color);
            ctx.beginPath();
            ctx.arc(ripple.centerX, ripple.centerY, ripple.diameter / 2, 0, Math.PI * 2);
            ctx.fill();
        }
    }

    NumberAnimation {
        id: rippleAnim
        target: ripple
        property: "progress"
        from: 0
        to: 1
        duration: root.duration
        easing.type: Easing.OutCubic
        onFinished: root.clear()
    }
}
