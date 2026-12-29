import QtQuick

// Material 3 layered state overlay (hover / focus / pressed / selected).
Item {
    id: root

    property bool hovered: false
    property bool focused: false
    property bool pressed: false
    property bool selected: false
    property color color: Theme.textOnSurface
    property color selectedColor: Theme.primary
    property real layerRadius: 0

    readonly property bool active: enabled && (pressed || hovered || focused || selected)
    readonly property color targetColor: selected ? selectedColor : color
    readonly property real targetOpacity: {
        if (!active)
            return 0.0;
        if (pressed)
            return 0.19;
        if (focused)
            return 0.16;
        if (hovered)
            return 0.11;
        return 0.15;
    }

    Rectangle {
        anchors.fill: parent
        radius: root.layerRadius
        color: root.targetColor
        opacity: root.targetOpacity

        Behavior on opacity {
            NumberAnimation {
                duration: Motion.fastEffectsMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.expressiveFastEffects
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: Motion.fastEffectsMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.expressiveFastEffects
            }
        }
    }
}
