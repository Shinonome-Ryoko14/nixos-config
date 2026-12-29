import QtQuick
import Quickshell.Services.UPower

// Single-body true morphing Dynamic Island (inspired by Clavis KeystoneSurface & Mandara).
// Morphs smoothly in place between:
//   1) Compact resting pill (clock + media pulse + status dots)
//   2) Hover-intent peek (subtle organic swell with preview info, anti-flicker delay)
//   3) Liquid OSD pill (animated volume/brightness bar or mode toast)
//   4) Full expanded hub (media controls with morphing play/pause + 2x3 expressive tiles)
FocusScope {
    id: root

    property bool expanded: false
    property bool barFocused: false
    property bool keyboardNavActive: false
    property int cardFocusIndex: 4
    property bool hoverPreview: false
    property bool pulseActive: false

    // Expose live visual surface bounds for PanelWindow Region click-through mask
    readonly property alias surfaceItem: islandBody
    readonly property bool isOsdMode: !expanded && SystemState.osdActive
    readonly property bool isGaugeOsd: isOsdMode && (SystemState.osdMode === "volume" || SystemState.osdMode === "brightness")
    readonly property bool isToastOsd: isOsdMode && !isGaugeOsd
    readonly property bool isMediaPlaying: SystemState.hasMedia && SystemState.mediaPlaying
    readonly property bool isPeekMode: !expanded && !isOsdMode && hoverPreview

    signal requestToggleExpand()
    signal requestClose(bool keepBarFocus)

    function triggerPulse() {
        compactRipple.startAt(islandBody.width / 2, islandBody.height / 2);
        pulseActive = true;
        pulseTimer.restart();
    }

    // --- 3x3 logical keyboard grid when expanded ---
    // Row 0 (media):  0 prev, 1 play/pause, 2 next
    // Row 1 (tools):  3 wallpaper, 4 screenshot, 5 clipboard
    // Row 2 (system): 6 idle inhibit, 7 power profile, 8 control center
    readonly property int gridCols: 3
    readonly property int gridCount: 9

    function tileForIndex(idx) {
        const list = [mediaPrevBtn, mediaPlayBtn, mediaNextBtn, tileWall, tileShot, tileClip, tileIdle, tilePower, tileCenter];
        return list[idx] || null;
    }

    function activateCardItem(secondary) {
        const idx = cardFocusIndex;
        const t = tileForIndex(idx);
        if (t && t.triggerPulse)
            t.triggerPulse();

        if (idx === 0) {
            SystemState.mediaPrevious();
        } else if (idx === 1) {
            SystemState.mediaTogglePlay();
        } else if (idx === 2) {
            SystemState.mediaNext();
        } else if (idx === 3) {
            if (secondary)
                SystemState.randomWallpaper();
            else {
                SystemState.openWallpaperPanel();
                requestClose(false);
            }
        } else if (idx === 4) {
            requestClose(false);
            SystemState.takeScreenshot(secondary);
        } else if (idx === 5) {
            if (secondary)
                SystemState.clearClipboard();
            else {
                SystemState.openClipboard();
                requestClose(false);
            }
        } else if (idx === 6) {
            SystemState.toggleIdleInhibit();
        } else if (idx === 7) {
            SystemState.cyclePowerProfile();
        } else if (idx === 8) {
            if (secondary)
                SystemState.openNoctaliaSettings();
            else
                SystemState.openControlCenter("");
            requestClose(false);
        }
    }

    Keys.onPressed: event => {
        if (!root.expanded)
            return;
        root.keyboardNavActive = true;

        if (event.key === Qt.Key_Escape) {
            requestClose(true);
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
            cardFocusIndex = (cardFocusIndex - 1 + gridCount) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_Tab) {
            cardFocusIndex = (cardFocusIndex + 1) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Backtab) {
            cardFocusIndex = (cardFocusIndex - 1 + gridCount) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
            cardFocusIndex = (cardFocusIndex - gridCols + gridCount) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
            cardFocusIndex = (cardFocusIndex + gridCols) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            activateCardItem((event.modifiers & Qt.ShiftModifier) !== 0);
            event.accepted = true;
        } else if (event.key === Qt.Key_R) {
            activateCardItem(true);
            event.accepted = true;
        }
    }

    onExpandedChanged: {
        hoverOpenTimer.stop();
        hoverCloseTimer.stop();
        if (expanded) {
            hoverPreview = false;
            cardFocusIndex = SystemState.hasMedia ? 1 : 3;
            forceActiveFocus();
        }
    }

    // Clavis KeystoneHoverController-style anti-flicker hover intent
    readonly property bool anyHovered: islandHover.hovered
    onAnyHoveredChanged: {
        if (expanded || isOsdMode) {
            hoverOpenTimer.stop();
            hoverCloseTimer.stop();
            return;
        }
        if (anyHovered) {
            hoverCloseTimer.stop();
            if (!hoverPreview)
                hoverOpenTimer.restart();
        } else {
            hoverOpenTimer.stop();
            if (hoverPreview)
                hoverCloseTimer.restart();
        }
    }

    Timer {
        id: hoverOpenTimer
        interval: 210
        repeat: false
        onTriggered: {
            if (root.anyHovered && !root.expanded && !root.isOsdMode)
                root.hoverPreview = true;
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: 280
        repeat: false
        onTriggered: {
            if (!root.anyHovered)
                root.hoverPreview = false;
        }
    }

    Timer {
        id: pulseTimer
        interval: 150
        repeat: false
        onTriggered: root.pulseActive = false
    }

    // Target geometry across all 4 morphing modes (driven by stable clock target width)
    readonly property real mediaExtraWidth: root.isMediaPlaying
        ? (22 + (SystemState.mediaTitle.length > 0 ? Math.min(root.isPeekMode ? 168 : 124, mediaMarquee.implicitWidth) + 8 : 0))
        : 0
    readonly property real dotsExtraWidth: (SystemState.idleInhibited || SystemState.dndEnabled || SystemState.powerProfile === PowerProfile.Performance) ? 26 : 0
    readonly property real compactTargetW: compactClock.targetClockWidth + mediaExtraWidth + dotsExtraWidth + 32
    readonly property real restingWidth: Math.min(372, Math.max(176, compactTargetW))
    readonly property real targetW: {
        if (expanded)
            return 456;
        if (isGaugeOsd)
            return 284;
        if (isToastOsd)
            return Math.min(320, Math.max(156, toastRow.implicitWidth + 36));
        if (isPeekMode)
            return Math.min(416, Math.max(restingWidth + 14, compactTargetW + 14));
        return restingWidth;
    }
    readonly property real targetH: {
        if (expanded)
            return expandedContent.implicitHeight + 26;
        if (isGaugeOsd)
            return 48;
        if (isToastOsd)
            return 42;
        if (isPeekMode)
            return 44;
        return Theme.barHeight;
    }
    readonly property real targetR: {
        if (expanded)
            return Theme.islandExpandedRadius;
        if (isGaugeOsd)
            return 22;
        if (isToastOsd)
            return 21;
        if (isPeekMode)
            return 20;
        return Theme.pillRadius;
    }

    // Dynamic asymmetric curves: subtle overshoot when expanding, critically damped on shrink
    property int wDuration: Motion.islandExpandMs
    property var wCurve: Motion.islandExpand
    property int hDuration: Motion.islandExpandMs
    property var hCurve: Motion.islandExpand

    onTargetWChanged: {
        const delta = targetW - islandBody.width;
        if (!expanded && !isOsdMode && Math.abs(delta) <= 44) {
            wDuration = Motion.islandHoverMs;
            wCurve = Motion.islandHover;
        } else if (delta > 0) {
            wDuration = Motion.islandExpandMs;
            wCurve = Motion.islandExpand;
        } else {
            wDuration = Motion.islandShrinkMs;
            wCurve = Motion.islandShrink;
        }
    }

    onTargetHChanged: {
        const delta = targetH - islandBody.height;
        if (!expanded && !isOsdMode && Math.abs(delta) <= 14) {
            hDuration = Motion.islandHoverMs;
            hCurve = Motion.islandHover;
        } else if (delta > 0) {
            hDuration = Motion.islandExpandMs;
            hCurve = Motion.islandExpand;
        } else {
            hDuration = Motion.islandShrinkMs;
            hCurve = Motion.islandShrink;
        }
    }

    implicitWidth: islandBody.width
    implicitHeight: islandBody.height
    width: implicitWidth
    height: implicitHeight

    // Soft layered depth aura (pure QtQuick, zero Qt5Compat dependency)
    Rectangle {
        visible: root.expanded || root.isOsdMode || root.isPeekMode
        anchors.centerIn: islandBody
        anchors.verticalCenterOffset: root.expanded ? 6 : 3
        width: islandBody.width + (root.expanded ? 16 : 8)
        height: islandBody.height + (root.expanded ? 14 : 6)
        radius: islandBody.radius + 6
        color: Qt.rgba(0, 0, 0, root.expanded ? 0.28 : 0.16)
        z: 0

        Behavior on opacity { NumberAnimation { duration: Motion.defaultEffectsMs } }
    }

    // ══════════ THE SINGLE MORPHING BODY ══════════
    Rectangle {
        id: islandBody
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.targetW
        height: root.targetH
        radius: root.targetR
        clip: true
        z: 1

        color: root.expanded ? Theme.islandExpandedBg : Theme.islandBg
        border.width: (root.barFocused || root.expanded || root.isOsdMode) ? 1.5 : 1
        border.color: {
            if (root.barFocused || root.expanded)
                return Theme.primary;
            if (root.isOsdMode)
                return Theme.borderHover;
            if (root.anyHovered)
                return Theme.borderHover;
            return Theme.borderSubtle;
        }

        scale: root.pulseActive ? 0.965 : 1.0

        Behavior on width {
            NumberAnimation {
                duration: root.wDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.wCurve
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: root.hDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.hCurve
            }
        }
        Behavior on radius {
            NumberAnimation {
                duration: Motion.islandRadiusMs
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Motion.islandShrink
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
            ColorAnimation { duration: Motion.defaultEffectsMs }
        }
        Behavior on border.color {
            ColorAnimation { duration: Motion.fastEffectsMs }
        }

        HoverHandler {
            id: islandHover
        }

        // Top specular glass rim
        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: Math.min(20, islandBody.radius)
                rightMargin: Math.min(20, islandBody.radius)
                topMargin: 1
            }
            height: 1
            color: Theme.glassRim
            z: 20
        }

        RippleEffect {
            id: compactRipple
            anchors.fill: parent
            color: Theme.primary
            shapeRadius: islandBody.radius
            z: 15
        }

        // Click/wheel area active only when not in full expanded hub
        MouseArea {
            anchors.fill: parent
            enabled: !root.expanded
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            z: 10

            onPressed: mouse => {
                if (mouse.button === Qt.LeftButton)
                    compactRipple.startAt(mouse.x, mouse.y);
            }
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton)
                    SystemState.mediaTogglePlay();
                else
                    root.requestToggleExpand();
            }
            onWheel: wheel => {
                if (wheel.angleDelta.y > 0)
                    SystemState.mediaPrevious();
                else if (wheel.angleDelta.y < 0)
                    SystemState.mediaNext();
            }
        }

        // ─── MODE 1 & 2: Resting Compact Pill / Hover Peek ───
        Item {
            id: compactLayer
            anchors.fill: parent
            opacity: (!root.expanded && !root.isOsdMode) ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: (!root.expanded && !root.isOsdMode) ? Motion.contentEnterMs : Motion.contentExitMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.expressiveFastEffects
                }
            }

            Row {
                id: compactRow
                anchors.centerIn: parent
                spacing: 8

                StandbyClock {
                    id: compactClock
                    showDate: !root.isMediaPlaying
                    showSeconds: root.isPeekMode
                    playfulTilt: true
                    digitSize: 16
                    dateSize: 12
                    anchors.verticalCenter: parent.verticalCenter
                }

                // Pure QtQuick smooth equalizer bars while playing
                Row {
                    visible: root.isMediaPlaying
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
                                running: root.isMediaPlaying && compactLayer.visible
                                loops: Animation.Infinite
                                PauseAnimation { duration: index * 115 }
                                NumberAnimation { to: 13 - index * 1.4; duration: 290 + index * 45; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 4 + index; duration: 250 + index * 40; easing.type: Easing.InOutSine }
                            }
                        }
                    }
                }

                // Scrolling marquee title when media is active
                ScrollingLabel {
                    id: mediaMarquee
                    visible: root.isMediaPlaying && SystemState.mediaTitle.length > 0
                    text: SystemState.mediaTitle
                    color: Theme.textOnSurfaceVariant
                    pixelSize: 12
                    maxWidth: root.isPeekMode ? 168 : 124
                    active: compactLayer.visible && root.isMediaPlaying
                    anchors.verticalCenter: parent.verticalCenter
                }

                // Subtle active-toggle indicator dots
                Row {
                    visible: SystemState.idleInhibited || SystemState.dndEnabled || SystemState.powerProfile === PowerProfile.Performance
                    spacing: 4
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle { visible: SystemState.idleInhibited; width: 6; height: 6; radius: 3; color: Theme.tertiary }
                    Rectangle { visible: SystemState.dndEnabled; width: 6; height: 6; radius: 3; color: Theme.secondary }
                    Rectangle { visible: SystemState.powerProfile === PowerProfile.Performance; width: 6; height: 6; radius: 3; color: Theme.error }
                }
            }
        }

        // ─── MODE 3A: Liquid Gauge OSD (Volume / Brightness) ───
        Item {
            id: gaugeOsdLayer
            anchors.fill: parent
            opacity: root.isGaugeOsd ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: root.isGaugeOsd ? Motion.contentEnterMs : Motion.contentExitMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.expressiveFastEffects
                }
            }

            Row {
                anchors {
                    fill: parent
                    leftMargin: 16
                    rightMargin: 16
                }
                spacing: 11

                Text {
                    text: SystemState.osdIcon
                    color: SystemState.osdMode === "brightness" ? Theme.tertiary : Theme.primary
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                    width: parent.width - 78
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Text {
                        text: SystemState.osdLabel
                        color: Theme.textOnSurfaceVariant
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }

                    // Liquid progress bar
                    Rectangle {
                        id: osdTrack
                        width: parent.width
                        height: 7
                        radius: 3.5
                        color: Theme.trackColor
                        clip: true

                        Rectangle {
                            height: parent.height
                            radius: parent.radius
                            width: Math.max(height, parent.width * SystemState.osdValue)
                            color: SystemState.osdMode === "brightness" ? Theme.tertiary : Theme.primary

                            Behavior on width {
                                NumberAnimation {
                                    duration: Motion.gaugeMs
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.expressiveFastEffects
                                }
                            }
                        }
                    }
                }

                Text {
                    width: 38
                    horizontalAlignment: Text.AlignRight
                    text: SystemState.osdValueText
                    color: Theme.textOnSurface
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // ─── MODE 3B: Compact Status Toast OSD ───
        Item {
            id: toastOsdLayer
            anchors.fill: parent
            opacity: root.isToastOsd ? 1.0 : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: root.isToastOsd ? Motion.contentEnterMs : Motion.contentExitMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.expressiveFastEffects
                }
            }

            Row {
                id: toastRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: SystemState.osdIcon
                    color: Theme.primary
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    anchors.verticalCenter: parent.verticalCenter
                }
                Text {
                    text: SystemState.osdLabel
                    color: Theme.textOnSurface
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        // ─── MODE 4: Full Expanded Interactive Hub (Staggered Reveal) ───
        Item {
            id: expandedLayer
            anchors.fill: parent
            opacity: root.expanded ? 1.0 : 0.0
            y: root.expanded ? 0 : -8
            visible: opacity > 0.01
            enabled: root.expanded

            Behavior on opacity {
                NumberAnimation {
                    duration: root.expanded ? Motion.contentEnterMs : Motion.contentExitMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.expressiveDefaultEffects
                }
            }
            Behavior on y {
                NumberAnimation {
                    duration: root.expanded ? Motion.fastSpatialMs : Motion.contentExitMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.expressiveFastEffects
                }
            }

            Column {
                id: expandedContent
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 13
                }
                spacing: 10

                // Header bar: Standby Rolling Clock (with seconds) + Close pill
                Item {
                    width: parent.width
                    height: 28

                    StandbyClock {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        showDate: true
                        showSeconds: true
                        playfulTilt: true
                        digitSize: 19
                        dateSize: 12
                    }

                    BarPill {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        height: 24
                        horizontalPadding: 0
                        verticalPadding: 0
                        onClicked: root.requestClose(false)
                        Text {
                            text: "󰅖"
                            color: Theme.textOnSurfaceVariant
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }
                    }
                }

                // Media Control Card with MorphPlayButton
                Rectangle {
                    width: parent.width
                    height: 62
                    radius: 16
                    color: Theme.tileBg
                    border.width: 1
                    border.color: Theme.borderSubtle

                    Row {
                        anchors {
                            fill: parent
                            leftMargin: 13
                            rightMargin: 11
                        }
                        spacing: 10

                        Column {
                            width: parent.width - mediaControlsRow.implicitWidth - 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            ScrollingLabel {
                                text: SystemState.hasMedia && SystemState.mediaTitle.length > 0
                                    ? SystemState.mediaTitle
                                    : "当前无播放媒体"
                                color: Theme.textOnSurface
                                pixelSize: 13
                                fontWeight: Font.DemiBold
                                maxWidth: parent.width
                                active: root.expanded && SystemState.hasMedia
                            }

                            Text {
                                text: SystemState.hasMedia && SystemState.mediaArtist.length > 0
                                    ? SystemState.mediaArtist
                                    : "滚轮切歌 · 右键灵动岛快速播放/暂停"
                                color: Theme.textOnSurfaceVariant
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                width: parent.width
                            }
                        }

                        Row {
                            id: mediaControlsRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4

                            BarPill {
                                id: mediaPrevBtn
                                horizontalPadding: 8
                                verticalPadding: 6
                                focused: root.keyboardNavActive && root.cardFocusIndex === 0
                                onClicked: { root.cardFocusIndex = 0; SystemState.mediaPrevious(); }
                                Text { text: "󰒮"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 15 }
                            }

                            MorphPlayButton {
                                id: mediaPlayBtn
                                isPlaying: SystemState.mediaPlaying
                                focused: root.keyboardNavActive && root.cardFocusIndex === 1
                                onClicked: { root.cardFocusIndex = 1; SystemState.mediaTogglePlay(); }
                            }

                            BarPill {
                                id: mediaNextBtn
                                horizontalPadding: 8
                                verticalPadding: 6
                                focused: root.keyboardNavActive && root.cardFocusIndex === 2
                                onClicked: { root.cardFocusIndex = 2; SystemState.mediaNext(); }
                                Text { text: "󰒭"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 15 }
                            }
                        }
                    }
                }

                // 2x3 Expressive Quick Action Tiles
                Grid {
                    width: parent.width
                    columns: 3
                    columnSpacing: 8
                    rowSpacing: 8
                    readonly property real tileW: (width - columnSpacing * 2) / 3

                    BarPill {
                        id: tileWall
                        width: parent.tileW
                        height: 44
                        containerColor: Theme.tileBg
                        focused: root.keyboardNavActive && root.cardFocusIndex === 3
                        onClicked: { root.cardFocusIndex = 3; root.activateCardItem(false); }
                        onRightClicked: { root.cardFocusIndex = 3; root.activateCardItem(true); }
                        Text { text: "󰸉"; color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: 15 }
                        Text { text: "壁纸"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 12 }
                    }

                    BarPill {
                        id: tileShot
                        width: parent.tileW
                        height: 44
                        containerColor: Theme.tileBg
                        focused: root.keyboardNavActive && root.cardFocusIndex === 4
                        onClicked: { root.cardFocusIndex = 4; root.activateCardItem(false); }
                        onRightClicked: { root.cardFocusIndex = 4; root.activateCardItem(true); }
                        Text { text: "󰹑"; color: Theme.secondary; font.family: Theme.fontFamily; font.pixelSize: 15 }
                        Text { text: "截图"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 12 }
                    }

                    BarPill {
                        id: tileClip
                        width: parent.tileW
                        height: 44
                        containerColor: Theme.tileBg
                        focused: root.keyboardNavActive && root.cardFocusIndex === 5
                        onClicked: { root.cardFocusIndex = 5; root.activateCardItem(false); }
                        onRightClicked: { root.cardFocusIndex = 5; root.activateCardItem(true); }
                        Text { text: "󰅍"; color: Theme.tertiary; font.family: Theme.fontFamily; font.pixelSize: 15 }
                        Text { text: "剪贴板"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 12 }
                    }

                    BarPill {
                        id: tileIdle
                        width: parent.tileW
                        height: 44
                        containerColor: Theme.tileBg
                        activeHighlight: SystemState.idleInhibited
                        highlightColor: Theme.tertiary
                        focused: root.keyboardNavActive && root.cardFocusIndex === 6
                        onClicked: { root.cardFocusIndex = 6; root.activateCardItem(false); }
                        Text {
                            text: SystemState.idleInhibited ? "" : ""
                            color: SystemState.idleInhibited ? Theme.tertiary : Theme.textOnSurfaceVariant
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                        }
                        Text {
                            text: SystemState.idleInhibited ? "防息屏 开" : "防息屏 关"
                            color: Theme.textOnSurface
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }
                    }

                    BarPill {
                        id: tilePower
                        width: parent.tileW
                        height: 44
                        containerColor: Theme.tileBg
                        activeHighlight: SystemState.powerProfile === PowerProfile.Performance
                        highlightColor: SystemState.powerProfile === PowerProfile.Performance ? Theme.error : Theme.primary
                        focused: root.keyboardNavActive && root.cardFocusIndex === 7
                        onClicked: { root.cardFocusIndex = 7; root.activateCardItem(false); }
                        Text {
                            text: SystemState.powerProfileIcon()
                            color: SystemState.powerProfile === PowerProfile.Performance ? Theme.error : Theme.primary
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                        }
                        Text {
                            text: SystemState.powerProfileLabel()
                            color: Theme.textOnSurface
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }
                    }

                    BarPill {
                        id: tileCenter
                        width: parent.tileW
                        height: 44
                        containerColor: Theme.tileBg
                        focused: root.keyboardNavActive && root.cardFocusIndex === 8
                        onClicked: { root.cardFocusIndex = 8; root.activateCardItem(false); }
                        onRightClicked: { root.cardFocusIndex = 8; root.activateCardItem(true); }
                        Text { text: ""; color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: 15 }
                        Text { text: "控制中心"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 12 }
                    }
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "HJKL 移动 · Enter 执行 · Shift+Enter 副操作 · Esc 收起"
                    color: Theme.textOnSurfaceVariant
                    opacity: root.keyboardNavActive ? 0.85 : 0.50
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                }
            }
        }
    }
}
