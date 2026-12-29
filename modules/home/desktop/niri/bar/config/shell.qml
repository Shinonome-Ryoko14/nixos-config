import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets

ShellRoot {
    id: shellRoot

    property bool barFocusActive: false
    property bool islandOpen: false
    property int focusIndex: 2 // Default focus on center MorphingIsland

    function toggleBarFocus() {
        if (islandOpen) {
            islandOpen = false;
            barFocusActive = false;
            return;
        }
        barFocusActive = !barFocusActive;
        if (barFocusActive)
            focusIndex = 2;
    }

    function toggleIslandOverlay() {
        islandOpen = !islandOpen;
        if (!islandOpen)
            barFocusActive = false;
    }

    IpcHandler {
        target: "bar"

        function toggleFocus(): void {
            shellRoot.toggleBarFocus();
        }

        function toggleIsland(): void {
            shellRoot.toggleIslandOverlay();
        }

        function cyclePowerProfile(): void {
            SystemState.cyclePowerProfile();
        }

        function toggleIdleInhibit(): void {
            SystemState.toggleIdleInhibit();
        }

        function toggleDnd(): void {
            SystemState.toggleDnd();
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData

            // 1) Invisible reservation strip: owns exclusiveZone permanently so
            // expanding the island or showing tooltips never resizes Niri tiles.
            PanelWindow {
                id: reservationWindow
                screen: screenScope.modelData
                color: "transparent"
                anchors {
                    top: true
                    left: true
                    right: true
                }
                implicitHeight: Theme.barHeight + Theme.barMarginTop
                exclusiveZone: Theme.barHeight + Theme.barMarginTop
                WlrLayershell.namespace: "ryoko-bar-reservation"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.exclusionMode: ExclusionMode.Normal
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                mask: Region {}
            }

            // Native Wayland idle inhibitor bound to the interactive bar window
            IdleInhibitor {
                window: barWindow
                enabled: SystemState.idleInhibited
            }

            // 2) Single interactive presentation surface with precise click-through Region mask
            PanelWindow {
                id: barWindow
                screen: screenScope.modelData
                color: "transparent"

                WlrLayershell.namespace: "ryoko-bar"
                WlrLayershell.layer: shellRoot.islandOpen ? WlrLayer.Overlay : WlrLayer.Top
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                WlrLayershell.keyboardFocus: (shellRoot.barFocusActive || shellRoot.islandOpen)
                    ? WlrKeyboardFocus.Exclusive
                    : WlrKeyboardFocus.None

                anchors {
                    top: true
                    left: true
                    right: true
                }

                // Tall enough to host the expanded MorphingIsland + shadow + floating tooltip;
                // every pixel outside the three live items passes clicks through to Niri.
                implicitHeight: 336
                exclusiveZone: -1

                mask: Region {
                    Region { item: leftPill }
                    Region { item: island.surfaceItem }
                    Region { item: rightPill }
                }

                // ─── Live tooltip state (shared by hover & keyboard roam) ───
                property string pendingTipText: ""
                property real pendingTipX: 0
                property bool hoverTipOpen: false
                property string hoverTipText: ""
                property real hoverTipX: 0

                function requestHoverTip(targetItem, text) {
                    if (!targetItem || !text || text.length === 0 || shellRoot.islandOpen) {
                        clearHoverTip();
                        return;
                    }
                    const pt = targetItem.mapToItem(overlayRoot, targetItem.width / 2, 0);
                    pendingTipText = text;
                    pendingTipX = pt.x;
                    if (hoverTipOpen) {
                        // Already showing: glide smoothly to the next hovered item without delay
                        hoverTipText = text;
                        hoverTipX = pt.x;
                        tipHideTimer.stop();
                    } else {
                        tipHideTimer.stop();
                        tipShowTimer.restart();
                    }
                }

                function clearHoverTip() {
                    tipShowTimer.stop();
                    if (hoverTipOpen)
                        tipHideTimer.restart();
                }

                Timer {
                    id: tipShowTimer
                    interval: 260
                    repeat: false
                    onTriggered: {
                        if (!shellRoot.islandOpen && barWindow.pendingTipText.length > 0) {
                            barWindow.hoverTipText = barWindow.pendingTipText;
                            barWindow.hoverTipX = barWindow.pendingTipX;
                            barWindow.hoverTipOpen = true;
                        }
                    }
                }

                Timer {
                    id: tipHideTimer
                    interval: 120
                    repeat: false
                    onTriggered: barWindow.hoverTipOpen = false
                }

                // ─── Magnetic hover glide inside Right Pill ───
                property var activeRightHoverItem: null

                function onRightItemHover(pillItem, isHovered, tipText) {
                    if (isHovered) {
                        const wasActive = rightHoverGlide.active && rightHoverGlide.opacity > 0.1;
                        activeRightHoverItem = pillItem;
                        rightGlideHideTimer.stop();
                        rightHoverGlide.glideEnabled = wasActive;
                        const pt = pillItem.mapToItem(rightPill, 0, 0);
                        rightHoverGlide.targetX = pt.x;
                        rightHoverGlide.targetY = pt.y;
                        rightHoverGlide.targetW = pillItem.width;
                        rightHoverGlide.targetH = pillItem.height;
                        rightHoverGlide.active = true;
                        if (!wasActive)
                            Qt.callLater(() => { rightHoverGlide.glideEnabled = true; });
                        requestHoverTip(pillItem, tipText);
                    } else {
                        if (activeRightHoverItem === pillItem) {
                            activeRightHoverItem = null;
                            rightGlideHideTimer.restart();
                            clearHoverTip();
                        }
                    }
                }

                Timer {
                    id: rightGlideHideTimer
                    interval: 90
                    repeat: false
                    onTriggered: {
                        if (!barWindow.activeRightHoverItem)
                            rightHoverGlide.active = false;
                    }
                }

                // ─── Ordered keyboard navigation registry ───
                function activeNavList() {
                    const list = [
                        { id: "workspaces", group: 0, item: workspacesPill, tip: "工作区 · JK/1-9 切换 · Enter 概览视图" },
                        { id: "window", group: 0, item: windowPill, tip: (NiriState.activeWindowTitle || "桌面") + "\nEnter 打开应用启动器" },
                        { id: "island", group: 1, item: island.surfaceItem, tip: "灵动岛 · Enter 展开卡片 · JK 切歌 · Shift+Enter 播放/暂停" },
                        { id: "brightness", group: 2, item: brightnessPill, tip: "亮度 " + (SystemState.brightnessPercent >= 0 ? SystemState.brightnessPercent + "%" : "—") + "\nJK 调内屏 · Enter 外屏档位 · Shift+Enter 夜间模式" },
                        { id: "volume", group: 2, item: volumePill, tip: "音量 " + (SystemState.audioMuted ? "静音" : SystemState.volumePercent + "%") + "\nJK 调节 · Enter 静音 · Shift+Enter 音频面板" },
                        { id: "network", group: 2, item: networkPill, tip: "网络: " + (SystemState.networkName || SystemState.networkType) + "\nEnter 网络面板 · Shift+Enter 开关" },
                        { id: "bluetooth", group: 2, item: bluetoothPill, tip: "蓝牙: " + (SystemState.bluetoothOn ? "已开启" : "已关闭") + "\nEnter 蓝牙面板 · Shift+Enter 开关" }
                    ];
                    if (SystemState.hasBattery) {
                        list.push({
                            id: "battery",
                            group: 2,
                            item: batteryPill,
                            tip: "电量 " + SystemState.batteryPercent + "%" + (SystemState.batteryCharging ? " (充电中)" : "") + " · " + SystemState.powerProfileLabel() + "\nEnter 电源面板 · Shift+Enter 切换性能模式"
                        });
                    }
                    list.push({ id: "notifications", group: 2, item: notifPill, tip: "通知" + (SystemState.dndEnabled ? " (勿扰已开)" : "") + "\nEnter 通知中心 · Shift+Enter 切换勿扰" });
                    list.push({ id: "power", group: 2, item: powerPill, tip: "电源与会话菜单 · Enter 打开" });
                    return list;
                }

                function clampedFocusIndex() {
                    const list = activeNavList();
                    if (list.length === 0)
                        return 0;
                    return Math.max(0, Math.min(list.length - 1, shellRoot.focusIndex));
                }

                function currentNavEntry() {
                    const list = activeNavList();
                    return list[clampedFocusIndex()] || null;
                }

                function currentNavId() {
                    const entry = currentNavEntry();
                    return entry ? entry.id : "";
                }

                function moveFocus(step) {
                    const list = activeNavList();
                    if (list.length === 0)
                        return;
                    shellRoot.focusIndex = (clampedFocusIndex() + step + list.length) % list.length;
                    syncFocusVisuals();
                }

                function jumpGroup(forward) {
                    const list = activeNavList();
                    const cur = currentNavEntry();
                    if (!cur || list.length === 0)
                        return;
                    const nextGroup = (cur.group + (forward ? 1 : 2)) % 3;
                    for (let i = 0; i < list.length; i++) {
                        if (list[i].group === nextGroup) {
                            shellRoot.focusIndex = i;
                            syncFocusVisuals();
                            return;
                        }
                    }
                }

                property string kbTipText: ""
                property real kbTipX: 0

                function syncFocusVisuals() {
                    if (!shellRoot.barFocusActive || shellRoot.islandOpen)
                        return;
                    const entry = currentNavEntry();
                    if (!entry || !entry.item)
                        return;
                    const alreadyVisible = focusHalo.opacity > 0.15;
                    focusHalo.glideEnabled = alreadyVisible;
                    const pt = entry.item.mapToItem(overlayRoot, 0, 0);
                    focusHalo.targetX = pt.x - 2;
                    focusHalo.targetY = pt.y - 2;
                    focusHalo.targetW = entry.item.width + 4;
                    focusHalo.targetH = entry.item.height + 4;
                    if (!alreadyVisible)
                        Qt.callLater(() => { focusHalo.glideEnabled = true; });
                    kbTipText = entry.tip;
                    kbTipX = pt.x + entry.item.width / 2;
                }

                function triggerCurrent(secondary) {
                    const entry = currentNavEntry();
                    if (!entry)
                        return;
                    if (entry.id === "island")
                        island.triggerPulse();
                    else if (entry.item && entry.item.triggerPulse)
                        entry.item.triggerPulse();

                    const id = entry.id;
                    if (id === "workspaces") {
                        shellRoot.barFocusActive = false;
                        NiriState.toggleOverview();
                    } else if (id === "window") {
                        shellRoot.barFocusActive = false;
                        SystemState.openLauncher();
                    } else if (id === "island") {
                        if (secondary)
                            SystemState.mediaTogglePlay();
                        else
                            shellRoot.islandOpen = true;
                    } else if (id === "brightness") {
                        if (secondary)
                            SystemState.toggleNightlight();
                        else
                            SystemState.cycleExternalBrightness();
                    } else if (id === "volume") {
                        if (secondary) {
                            shellRoot.barFocusActive = false;
                            SystemState.openControlCenter("audio");
                        } else {
                            SystemState.toggleMute();
                        }
                    } else if (id === "network") {
                        if (secondary)
                            SystemState.toggleNetwork();
                        else {
                            shellRoot.barFocusActive = false;
                            SystemState.openControlCenter("network");
                        }
                    } else if (id === "bluetooth") {
                        if (secondary)
                            SystemState.toggleBluetooth();
                        else {
                            shellRoot.barFocusActive = false;
                            SystemState.openControlCenter("bluetooth");
                        }
                    } else if (id === "battery") {
                        if (secondary)
                            SystemState.cyclePowerProfile();
                        else {
                            shellRoot.barFocusActive = false;
                            SystemState.openControlCenter("power");
                        }
                    } else if (id === "notifications") {
                        if (secondary)
                            SystemState.toggleDnd();
                        else {
                            shellRoot.barFocusActive = false;
                            SystemState.openNotifications();
                        }
                    } else if (id === "power") {
                        shellRoot.barFocusActive = false;
                        SystemState.openPowerMenu();
                    }
                    Qt.callLater(syncFocusVisuals);
                }

                function adjustCurrent(delta) {
                    const id = currentNavId();
                    if (id === "workspaces") {
                        NiriState.focusWorkspaceDelta(delta > 0 ? -1 : 1);
                    } else if (id === "island") {
                        if (delta > 0)
                            SystemState.mediaNext();
                        else
                            SystemState.mediaPrevious();
                    } else if (id === "brightness") {
                        SystemState.adjustBrightness(delta > 0 ? 5 : -5);
                    } else if (id === "volume") {
                        SystemState.adjustVolume(delta > 0 ? 5 : -5);
                    }
                    Qt.callLater(syncFocusVisuals);
                }

                Connections {
                    target: shellRoot
                    function onBarFocusActiveChanged() {
                        if (shellRoot.barFocusActive && !shellRoot.islandOpen) {
                            barKeyRoot.forceActiveFocus();
                            Qt.callLater(barWindow.syncFocusVisuals);
                        }
                    }
                    function onIslandOpenChanged() {
                        if (shellRoot.islandOpen) {
                            barWindow.hoverTipOpen = false;
                            tipShowTimer.stop();
                        } else if (shellRoot.barFocusActive) {
                            barKeyRoot.forceActiveFocus();
                            Qt.callLater(barWindow.syncFocusVisuals);
                        }
                    }
                    function onFocusIndexChanged() {
                        Qt.callLater(barWindow.syncFocusVisuals);
                    }
                }

                FocusScope {
                    id: barKeyRoot
                    anchors.fill: parent
                    focus: shellRoot.barFocusActive && !shellRoot.islandOpen

                    Keys.onPressed: event => {
                        if (!shellRoot.barFocusActive || shellRoot.islandOpen)
                            return;

                        if (event.key === Qt.Key_Escape) {
                            shellRoot.barFocusActive = false;
                            event.accepted = true;
                            return;
                        }
                        if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                            barWindow.moveFocus(-1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                            barWindow.moveFocus(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Tab) {
                            barWindow.jumpGroup(true);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Backtab) {
                            barWindow.jumpGroup(false);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K || event.key === Qt.Key_Plus || event.key === Qt.Key_Equal) {
                            barWindow.adjustCurrent(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J || event.key === Qt.Key_Minus) {
                            barWindow.adjustCurrent(-1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            barWindow.triggerCurrent((event.modifiers & Qt.ShiftModifier) !== 0);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_R) {
                            barWindow.triggerCurrent(true);
                            event.accepted = true;
                        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                            NiriState.focusWorkspace(event.key - Qt.Key_0);
                            shellRoot.barFocusActive = false;
                            event.accepted = true;
                        }
                    }

                    Item {
                        id: overlayRoot
                        anchors.fill: parent

                        // ══════════ LEFT FLOATING PILL: Water-Drop Workspaces + Window ══════════
                        Rectangle {
                            id: leftPill
                            x: Theme.barMarginSide
                            y: Theme.barMarginTop
                            height: Theme.barHeight
                            width: Math.min(overlayRoot.width * 0.34, leftRow.implicitWidth + 16)
                            radius: Theme.pillRadius
                            color: Theme.pillBg
                            border.width: 1
                            border.color: Theme.borderSubtle
                            clip: true

                            // Pause outer width animation while a workspace droplet is animating
                            // (Clavis TopBarPill anti-jitter technique)
                            property bool wsAnimating: false

                            Behavior on width {
                                enabled: !leftPill.wsAnimating
                                NumberAnimation {
                                    duration: Motion.workspaceMs
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.standard
                                }
                            }
                            Behavior on color { ColorAnimation { duration: Motion.defaultEffectsMs } }
                            Behavior on border.color { ColorAnimation { duration: Motion.defaultEffectsMs } }

                            // Top specular glass rim
                            Rectangle {
                                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14; topMargin: 1 }
                                height: 1
                                color: Theme.glassRim
                            }

                            Row {
                                id: leftRow
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                spacing: 6

                                BarPill {
                                    id: workspacesPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 6
                                    verticalPadding: 4
                                    suppressOwnHoverBg: true
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "workspaces"
                                    onClicked: NiriState.toggleOverview()
                                    onWheeled: dy => NiriState.focusWorkspaceDelta(dy > 0 ? -1 : 1)

                                    Row {
                                        spacing: 6
                                        anchors.verticalCenter: parent.verticalCenter

                                        Repeater {
                                            id: wsRepeater
                                            model: {
                                                const outName = screenScope.modelData ? screenScope.modelData.name : "";
                                                const scoped = NiriState.workspaces.filter(w => !outName || w.output === outName);
                                                if (scoped.length > 0)
                                                    return scoped;
                                                if (NiriState.workspaces.length > 0)
                                                    return NiriState.workspaces;
                                                return [{ idx: 1, isActive: true, isFocused: true, hasWindows: false, windowCount: 0 }];
                                            }

                                            // Clavis-inspired water-drop workspace indicator:
                                            // idle dot (9/12px) -> hover droplet (24px) -> active pill (32px)
                                            Item {
                                                id: wsSlot
                                                required property var modelData
                                                readonly property bool isHovered: wsMouse.containsMouse
                                                readonly property bool isActive: !!modelData.isActive
                                                readonly property bool hasWins: !!modelData.hasWindows

                                                implicitWidth: isActive ? 32 : (isHovered ? 24 : (hasWins ? 12 : 9))
                                                implicitHeight: 20
                                                anchors.verticalCenter: parent.verticalCenter

                                                Behavior on implicitWidth {
                                                    NumberAnimation {
                                                        duration: Motion.workspaceMs
                                                        easing.type: Easing.BezierSpline
                                                        easing.bezierCurve: Motion.expressiveDefaultSpatial
                                                        onRunningChanged: leftPill.wsAnimating = running
                                                    }
                                                }

                                                Rectangle {
                                                    id: wsBubble
                                                    anchors.centerIn: parent
                                                    width: parent.implicitWidth
                                                    height: (wsSlot.isActive || wsSlot.isHovered) ? 18 : (wsSlot.hasWins ? 12 : 9)
                                                    radius: height / 2
                                                    color: {
                                                        if (wsSlot.isActive)
                                                            return Theme.primary;
                                                        if (wsSlot.isHovered)
                                                            return Theme.primaryContainer;
                                                        if (wsSlot.hasWins)
                                                            return Theme.occupiedWorkspace;
                                                        return Theme.emptyWorkspace;
                                                    }

                                                    Behavior on height {
                                                        NumberAnimation {
                                                            duration: Motion.workspaceMs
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

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: String(wsSlot.modelData.idx)
                                                        opacity: (wsSlot.isActive || wsSlot.isHovered) ? 1.0 : 0.0
                                                        color: wsSlot.isActive ? Theme.textOnPrimary : Theme.textOnPrimaryContainer
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: 10
                                                        font.weight: Font.Bold

                                                        Behavior on opacity {
                                                            NumberAnimation { duration: Motion.fastEffectsMs }
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    id: wsMouse
                                                    anchors.fill: parent
                                                    anchors.margins: -3
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onContainsMouseChanged: {
                                                        if (containsMouse) {
                                                            const wc = wsSlot.modelData.windowCount || 0;
                                                            const txt = "工作区 " + wsSlot.modelData.idx + (wc > 0 ? (" · " + wc + " 个窗口") : " · 空闲");
                                                            barWindow.requestHoverTip(wsSlot, txt);
                                                        } else {
                                                            barWindow.clearHoverTip();
                                                        }
                                                    }
                                                    onClicked: NiriState.focusWorkspace(wsSlot.modelData.idx)
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    width: 1
                                    height: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: Theme.borderSubtle
                                }

                                BarPill {
                                    id: windowPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 9
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "window"
                                    onClicked: SystemState.openLauncher()
                                    onHoverStateChanged: (item, hov) => {
                                        if (hov)
                                            barWindow.requestHoverTip(item, (NiriState.activeWindowTitle || "桌面") + "\n左键：打开应用启动器");
                                        else
                                            barWindow.clearHoverTip();
                                    }

                                    ScrollingLabel {
                                        text: NiriState.activeWindowTitle.length > 0 ? NiriState.activeWindowTitle : "Desktop"
                                        color: NiriState.activeWindowTitle.length > 0 ? Theme.textOnSurface : Theme.textOnSurfaceVariant
                                        pixelSize: 12
                                        maxWidth: Math.max(88, overlayRoot.width * 0.19)
                                        active: windowPill.hovered
                                    }
                                }
                            }
                        }

                        // ══════════ CENTER: SINGLE-BODY TRUE MORPHING ISLAND ══════════
                        MorphingIsland {
                            id: island
                            anchors.top: parent.top
                            anchors.topMargin: Theme.barMarginTop
                            anchors.horizontalCenter: parent.horizontalCenter
                            expanded: shellRoot.islandOpen
                            barFocused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "island"
                            keyboardNavActive: shellRoot.barFocusActive
                            z: 30

                            onRequestToggleExpand: shellRoot.toggleIslandOverlay()
                            onRequestClose: keepBarFocus => {
                                shellRoot.islandOpen = false;
                                if (!keepBarFocus)
                                    shellRoot.barFocusActive = false;
                            }
                            onWidthChanged: Qt.callLater(barWindow.syncFocusVisuals)
                            onHeightChanged: Qt.callLater(barWindow.syncFocusVisuals)
                        }

                        // ══════════ RIGHT FLOATING PILL: Magnetic Glide + ArcGauges ══════════
                        Rectangle {
                            id: rightPill
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.barMarginSide
                            y: Theme.barMarginTop
                            height: Theme.barHeight
                            width: rightRow.implicitWidth + 14
                            radius: Theme.pillRadius
                            color: Theme.pillBg
                            border.width: 1
                            border.color: Theme.borderSubtle
                            clip: true

                            Behavior on width {
                                NumberAnimation {
                                    duration: Motion.workspaceMs
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.standard
                                }
                            }
                            Behavior on color { ColorAnimation { duration: Motion.defaultEffectsMs } }
                            Behavior on border.color { ColorAnimation { duration: Motion.defaultEffectsMs } }

                            // Top specular glass rim
                            Rectangle {
                                anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14; topMargin: 1 }
                                height: 1
                                color: Theme.glassRim
                                z: 20
                            }

                            // Magnetic sliding hover backdrop shared across right-pill items
                            Rectangle {
                                id: rightHoverGlide
                                property bool active: false
                                property bool glideEnabled: false
                                property real targetX: 0
                                property real targetY: 0
                                property real targetW: 0
                                property real targetH: 0

                                x: targetX
                                y: targetY
                                width: targetW
                                height: targetH
                                radius: Math.min(Theme.itemRadius, height / 2)
                                color: Theme.glideFill
                                border.width: 1
                                border.color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.28)
                                opacity: (active && targetW > 0) ? 1.0 : 0.0
                                z: 0

                                Behavior on x {
                                    enabled: rightHoverGlide.glideEnabled
                                    NumberAnimation {
                                        duration: Motion.fastSpatialMs
                                        easing.type: Easing.BezierSpline
                                        easing.bezierCurve: Motion.expressiveFastSpatial
                                    }
                                }
                                Behavior on width {
                                    enabled: rightHoverGlide.glideEnabled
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
                            }

                            Row {
                                id: rightRow
                                anchors.centerIn: parent
                                spacing: 2
                                z: 2

                                // System Tray (native Quickshell.Services.SystemTray)
                                Row {
                                    visible: SystemTray.items.values.length > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Repeater {
                                        model: SystemTray.items

                                        BarPill {
                                            id: trayBtn
                                            required property var modelData
                                            horizontalPadding: 5
                                            verticalPadding: 4
                                            suppressOwnHoverBg: true
                                            onHoverStateChanged: (item, hov) => barWindow.onRightItemHover(item, hov, trayBtn.modelData.title || "托盘应用")
                                            onClicked: modelData.activate()
                                            onRightClicked: {
                                                if (modelData.hasMenu) {
                                                    const pos = trayBtn.mapToItem(null, 0, trayBtn.height);
                                                    modelData.display(barWindow, pos.x, pos.y);
                                                } else {
                                                    modelData.secondaryActivate();
                                                }
                                            }

                                            IconImage {
                                                width: 16
                                                height: 16
                                                source: trayBtn.modelData.icon
                                                anchors.verticalCenter: parent.verticalCenter
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: 1
                                        height: 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Theme.borderSubtle
                                    }
                                }

                                // Brightness with live ArcGauge
                                BarPill {
                                    id: brightnessPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 6
                                    verticalPadding: 2
                                    suppressOwnHoverBg: true
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "brightness"
                                    onHoverStateChanged: (item, hov) => barWindow.onRightItemHover(
                                        item,
                                        hov,
                                        "屏幕亮度: " + (SystemState.brightnessPercent >= 0 ? SystemState.brightnessPercent + "%" : "—")
                                        + "\n滚轮：内屏亮度 · 左键：外屏 ddcutil · 右键：夜间模式"
                                    )
                                    onClicked: SystemState.cycleExternalBrightness()
                                    onRightClicked: SystemState.toggleNightlight()
                                    onWheeled: dy => SystemState.adjustBrightness(dy > 0 ? 5 : -5)

                                    ArcGauge {
                                        value: SystemState.brightnessPercent >= 0 ? SystemState.brightnessPercent / 100.0 : 0.7
                                        icon: SystemState.brightnessIcon()
                                        progressColor: Theme.tertiary
                                        iconColor: Theme.tertiary
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        visible: SystemState.brightnessPercent >= 0
                                        text: SystemState.brightnessPercent + "%"
                                        color: Theme.textOnSurface
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                // Volume with live PipeWire ArcGauge
                                BarPill {
                                    id: volumePill
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 6
                                    verticalPadding: 2
                                    suppressOwnHoverBg: true
                                    activeHighlight: SystemState.audioMuted
                                    highlightColor: Theme.error
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "volume"
                                    onHoverStateChanged: (item, hov) => barWindow.onRightItemHover(
                                        item,
                                        hov,
                                        "音量: " + (SystemState.audioMuted ? "已静音" : SystemState.volumePercent + "%")
                                        + "\n滚轮：调节音量 · 左键：静音 · 右键：音频面板"
                                    )
                                    onClicked: SystemState.toggleMute()
                                    onRightClicked: SystemState.openControlCenter("audio")
                                    onWheeled: dy => SystemState.adjustVolume(dy > 0 ? 5 : -5)

                                    ArcGauge {
                                        value: SystemState.audioMuted ? 0.0 : Math.min(1.0, SystemState.volumePercent / 100.0)
                                        icon: SystemState.volumeIcon()
                                        progressColor: SystemState.audioMuted ? Theme.error : Theme.primary
                                        iconColor: SystemState.audioMuted ? Theme.error : Theme.textOnSurface
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: SystemState.audioMuted ? "静音" : (SystemState.volumePercent + "%")
                                        color: SystemState.audioMuted ? Theme.error : Theme.textOnSurface
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                // Network
                                BarPill {
                                    id: networkPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 7
                                    suppressOwnHoverBg: true
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "network"
                                    onHoverStateChanged: (item, hov) => barWindow.onRightItemHover(
                                        item,
                                        hov,
                                        (SystemState.networkType === "disconnected" ? "网络未连接" : ("网络: " + SystemState.networkName))
                                        + "\n左键：网络面板 · 右键：开关网络"
                                    )
                                    onClicked: SystemState.openControlCenter("network")
                                    onRightClicked: SystemState.toggleNetwork()

                                    Text {
                                        text: SystemState.networkIcon()
                                        color: SystemState.networkType === "disconnected" ? Theme.textOnSurfaceVariant : Theme.secondary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                    }
                                }

                                // Bluetooth
                                BarPill {
                                    id: bluetoothPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 7
                                    suppressOwnHoverBg: true
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "bluetooth"
                                    onHoverStateChanged: (item, hov) => barWindow.onRightItemHover(
                                        item,
                                        hov,
                                        "蓝牙: " + (SystemState.bluetoothOn ? "已开启" : "已关闭")
                                        + "\n左键：蓝牙面板 · 右键：开关蓝牙"
                                    )
                                    onClicked: SystemState.openControlCenter("bluetooth")
                                    onRightClicked: SystemState.toggleBluetooth()

                                    Text {
                                        text: SystemState.bluetoothOn ? "󰂯" : "󰂲"
                                        color: SystemState.bluetoothOn ? Theme.primary : Theme.textOnSurfaceVariant
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                    }
                                }

                                // Battery with live UPower ArcGauge
                                BarPill {
                                    id: batteryPill
                                    visible: SystemState.hasBattery
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 6
                                    verticalPadding: 2
                                    suppressOwnHoverBg: true
                                    activeHighlight: !SystemState.batteryCharging && SystemState.batteryPercent <= 20
                                    highlightColor: Theme.error
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "battery"
                                    onHoverStateChanged: (item, hov) => barWindow.onRightItemHover(
                                        item,
                                        hov,
                                        "电量: " + SystemState.batteryPercent + "%" + (SystemState.batteryCharging ? " (充电中)" : "")
                                        + " · " + SystemState.powerProfileLabel()
                                        + "\n左键：电源面板 · 右键：切换性能模式"
                                    )
                                    onClicked: SystemState.openControlCenter("power")
                                    onRightClicked: SystemState.cyclePowerProfile()

                                    ArcGauge {
                                        value: SystemState.batteryPercent / 100.0
                                        icon: SystemState.batteryIcon()
                                        progressColor: (!SystemState.batteryCharging && SystemState.batteryPercent <= 20)
                                            ? Theme.error
                                            : (SystemState.batteryCharging ? Theme.tertiary : Theme.secondary)
                                        iconColor: (!SystemState.batteryCharging && SystemState.batteryPercent <= 20)
                                            ? Theme.error
                                            : (SystemState.batteryCharging ? Theme.tertiary : Theme.textOnSurface)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: SystemState.batteryPercent + "%"
                                        color: (!SystemState.batteryCharging && SystemState.batteryPercent <= 20) ? Theme.error : Theme.textOnSurface
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                // DMS Notifications / Do-Not-Disturb
                                BarPill {
                                    id: notifPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 7
                                    suppressOwnHoverBg: true
                                    activeHighlight: SystemState.dndEnabled
                                    highlightColor: Theme.secondary
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "notifications"
                                    onHoverStateChanged: (item, hov) => barWindow.onRightItemHover(
                                        item,
                                        hov,
                                        "通知中心" + (SystemState.dndEnabled ? " (勿扰已开)" : "")
                                        + "\n左键：打开通知 · 右键：切换勿扰"
                                    )
                                    onClicked: SystemState.openNotifications()
                                    onRightClicked: SystemState.toggleDnd()

                                    Text {
                                        text: SystemState.dndEnabled ? "󰂛" : "󰂚"
                                        color: SystemState.dndEnabled ? Theme.secondary : Theme.textOnSurface
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                    }
                                }

                                // DMS Power Menu
                                BarPill {
                                    id: powerPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    horizontalPadding: 7
                                    suppressOwnHoverBg: true
                                    highlightColor: Theme.error
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "power"
                                    onHoverStateChanged: (item, hov) => barWindow.onRightItemHover(item, hov, "会话与电源菜单")
                                    onClicked: SystemState.openPowerMenu()

                                    Text {
                                        text: "󰐥"
                                        color: Theme.error
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                    }
                                }
                            }
                        }

                        // ══════════ GLOBAL EXPRESSIVE KEYBOARD FOCUS HALO ══════════
                        Rectangle {
                            id: focusHalo
                            property bool glideEnabled: false
                            property real targetX: 0
                            property real targetY: 0
                            property real targetW: 0
                            property real targetH: 0

                            x: targetX
                            y: targetY
                            width: targetW
                            height: targetH
                            radius: Math.min(Theme.pillRadius, height / 2)
                            color: Qt.rgba(Theme.primary.r, Theme.primary.g, Theme.primary.b, 0.14)
                            border.width: 2
                            border.color: Theme.primary
                            opacity: (shellRoot.barFocusActive && !shellRoot.islandOpen && targetW > 0) ? 1.0 : 0.0
                            z: 50

                            Behavior on x {
                                enabled: focusHalo.glideEnabled
                                NumberAnimation {
                                    duration: Motion.fastSpatialMs
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.expressiveFastSpatial
                                }
                            }
                            Behavior on y {
                                enabled: focusHalo.glideEnabled
                                NumberAnimation {
                                    duration: Motion.fastSpatialMs
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.expressiveFastSpatial
                                }
                            }
                            Behavior on width {
                                enabled: focusHalo.glideEnabled
                                NumberAnimation {
                                    duration: Motion.fastSpatialMs
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: Motion.expressiveFastSpatial
                                }
                            }
                            Behavior on height {
                                enabled: focusHalo.glideEnabled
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
                        }

                        // ══════════ FLOATING GLASS TOOLTIP (Hover + Keyboard Roam) ══════════
                        BarToolTip {
                            id: floatingTip
                            y: Theme.barMarginTop + Theme.barHeight + 8
                            maxRight: overlayRoot.width - 12
                            shown: !shellRoot.islandOpen && (
                                (shellRoot.barFocusActive && barWindow.kbTipText.length > 0)
                                || barWindow.hoverTipOpen
                            )
                            text: shellRoot.barFocusActive ? barWindow.kbTipText : barWindow.hoverTipText
                            anchorCenterX: shellRoot.barFocusActive ? barWindow.kbTipX : barWindow.hoverTipX
                            z: 45
                        }
                    }
                }
            }
        }
    }
}
