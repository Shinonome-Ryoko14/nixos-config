import QtQuick

// Smooth marquee label for overflowing media track titles (zero choppiness).
Item {
    id: root

    property string text: ""
    property color color: Theme.textOnSurfaceVariant
    property int pixelSize: 12
    property int fontWeight: Font.Normal
    property real maxWidth: 148
    property bool active: true
    property real gap: 32

    readonly property bool overflowing: primaryText.implicitWidth > maxWidth
    implicitWidth: Math.min(maxWidth, primaryText.implicitWidth)
    implicitHeight: Math.max(18, primaryText.implicitHeight)
    clip: true

    function restartScroll() {
        marqueeAnim.stop();
        strip.x = 0;
        if (root.overflowing && root.active && root.visible)
            marqueeAnim.start();
    }

    onTextChanged: Qt.callLater(restartScroll)
    onActiveChanged: Qt.callLater(restartScroll)
    onVisibleChanged: Qt.callLater(restartScroll)
    onWidthChanged: Qt.callLater(restartScroll)
    Component.onCompleted: Qt.callLater(restartScroll)

    Item {
        id: strip
        height: parent.height
        width: primaryText.implicitWidth

        Text {
            id: primaryText
            anchors.verticalCenter: parent.verticalCenter
            text: root.text
            textFormat: Text.PlainText
            color: root.color
            font.family: Theme.fontFamily
            font.pixelSize: root.pixelSize
            font.weight: root.fontWeight
            onImplicitWidthChanged: Qt.callLater(root.restartScroll)
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: primaryText.implicitWidth + root.gap
            visible: root.overflowing
            text: root.text
            textFormat: Text.PlainText
            color: root.color
            font: primaryText.font
        }
    }

    SequentialAnimation {
        id: marqueeAnim
        loops: Animation.Infinite
        PropertyAction { target: strip; property: "x"; value: 0 }
        PauseAnimation { duration: 1300 }
        NumberAnimation {
            target: strip
            property: "x"
            from: 0
            to: -(primaryText.implicitWidth + root.gap)
            duration: Math.max(1800, Math.round((primaryText.implicitWidth + root.gap) * 34))
            easing.type: Easing.Linear
        }
    }
}
