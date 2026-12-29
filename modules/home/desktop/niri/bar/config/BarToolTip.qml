import QtQuick

// Smoothly expanding glass tooltip rendered inside the non-masked overlay strip
// (zero popup flicker, click-through by construction, follows hover & keyboard focus).
Item {
    id: root

    property string text: ""
    property bool shown: false
    property real anchorCenterX: 0
    property real minX: 12
    property real maxRight: 1900

    readonly property real boxW: label.implicitWidth + 22
    readonly property real boxH: label.implicitHeight + 12
    readonly property real clampedX: Math.max(minX, Math.min(maxRight - boxW, anchorCenterX - boxW / 2))

    x: clampedX
    width: boxW
    height: boxH
    visible: bg.opacity > 0.01

    Behavior on x {
        enabled: root.shown && bg.opacity > 0.25
        NumberAnimation {
            duration: Motion.fastSpatialMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Motion.expressiveFastEffects
        }
    }

    Rectangle {
        id: bg
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.shown ? root.boxW : Math.max(24, root.boxW * 0.78)
        height: root.shown ? root.boxH : 0
        radius: 10
        color: Theme.tooltipBg
        border.width: 1
        border.color: Theme.borderSubtle
        opacity: root.shown ? 1.0 : 0.0
        clip: true

        Behavior on width {
            NumberAnimation {
                duration: Motion.defaultEffectsMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.expressiveDefaultEffects
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: Motion.defaultEffectsMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.expressiveDefaultEffects
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.fastEffectsMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.expressiveFastEffects
            }
        }

        // Subtle top glass rim highlight
        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 8; rightMargin: 8; topMargin: 1 }
            height: 1
            color: Theme.glassRim
        }

        Text {
            id: label
            anchors.centerIn: parent
            text: root.text
            color: Theme.textOnSurface
            font.family: Theme.fontFamily
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            lineHeight: 1.25
        }
    }
}
