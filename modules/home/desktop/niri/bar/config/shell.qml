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
    property int focusIndex: 2 // Default land on Dynamic Island (center)

    function toggleBarFocus() {
        if (islandOpen) {
            islandOpen = false;
            barFocusActive = false;
            return;
        }
        barFocusActive = !barFocusActive;
        if (barFocusActive)
            focusIndex = 2; // Start centered on Dynamic Island for instant reach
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

            // Native Wayland idle inhibitor attached to the top bar window
            IdleInhibitor {
                window: barWindow
                enabled: SystemState.idleInhibited
            }

            PanelWindow {
                id: barWindow
                screen: screenScope.modelData
                color: "transparent"

                WlrLayershell.namespace: "ryoko-bar"
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: (shellRoot.barFocusActive && !shellRoot.islandOpen)
                    ? WlrKeyboardFocus.Exclusive
                    : WlrKeyboardFocus.None

                anchors {
                    top: true
                    left: true
                    right: true
                }

                implicitHeight: Theme.barHeight + Theme.barMarginTop
                exclusiveZone: Theme.barHeight + Theme.barMarginTop

                // Ordered keyboard navigation items:
                // 0: workspaces, 1: window, 2: island, 3: brightness, 4: volume,
                // 5: network, 6: bluetooth, 7: battery (skipped if absent), 8: notifications, 9: power
                function activeNavList() {
                    const list = [
                        { id: "workspaces", group: 0, item: workspacesPill },
                        { id: "window", group: 0, item: windowPill },
                        { id: "island", group: 1, item: islandPill },
                        { id: "brightness", group: 2, item: brightnessPill },
                        { id: "volume", group: 2, item: volumePill },
                        { id: "network", group: 2, item: networkPill },
                        { id: "bluetooth", group: 2, item: bluetoothPill }
                    ];
                    if (SystemState.hasBattery)
                        list.push({ id: "battery", group: 2, item: batteryPill });
                    list.push({ id: "notifications", group: 2, item: notifPill });
                    list.push({ id: "power", group: 2, item: powerPill });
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
                    syncFocusHalo();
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
                            syncFocusHalo();
                            return;
                        }
                    }
                }

                function syncFocusHalo() {
                    if (!shellRoot.barFocusActive || shellRoot.islandOpen)
                        return;
                    const entry = currentNavEntry();
                    if (!entry || !entry.item)
                        return;
                    const pt = entry.item.mapToItem(barContainer, 0, 0);
                    focusHalo.targetX = pt.x - 2;
                    focusHalo.targetY = pt.y - 2;
                    focusHalo.targetW = entry.item.width + 4;
                    focusHalo.targetH = entry.item.height + 4;
                }

                function triggerCurrent(secondary) {
                    const entry = currentNavEntry();
                    if (!entry)
                        return;
                    if (entry.item && entry.item.triggerPulse)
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
                }

                Connections {
                    target: shellRoot
                    function onBarFocusActiveChanged() {
                        if (shellRoot.barFocusActive && !shellRoot.islandOpen) {
                            keyRoot.forceActiveFocus();
                            Qt.callLater(barWindow.syncFocusHalo);
                        }
                    }
                    function onIslandOpenChanged() {
                        if (!shellRoot.islandOpen && shellRoot.barFocusActive) {
                            keyRoot.forceActiveFocus();
                            Qt.callLater(barWindow.syncFocusHalo);
                        }
                    }
                    function onFocusIndexChanged() {
                        Qt.callLater(barWindow.syncFocusHalo);
                    }
                }

                FocusScope {
                    id: keyRoot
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
                            const secondary = (event.modifiers & Qt.ShiftModifier) !== 0;
                            barWindow.triggerCurrent(secondary);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_R) {
                            barWindow.triggerCurrent(true);
                            event.accepted = true;
                        } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                            const wsIdx = event.key - Qt.Key_0;
                            NiriState.focusWorkspace(wsIdx);
                            shellRoot.barFocusActive = false;
                            event.accepted = true;
                        }
                    }

                    Item {
                        id: barContainer
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            topMargin: Theme.barMarginTop
                            leftMargin: Theme.barMarginSide
                            rightMargin: Theme.barMarginSide
                        }
                        height: Theme.barHeight

                        // ───────── Left Floating Pill: Workspaces + Active Window ─────────
                        Rectangle {
                            id: leftPill
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            height: Theme.barHeight
                            width: Math.min(barContainer.width * 0.34, leftRow.implicitWidth + 16)
                            radius: Theme.pillRadius
                            color: Theme.pillBg
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Behavior on width {
                                SpringAnimation { spring: 5.0; damping: 0.65; mass: 0.8 }
                            }
                            Behavior on color { ColorAnimation { duration: 200 } }
                            Behavior on border.color { ColorAnimation { duration: 200 } }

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
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "workspaces"
                                    onClicked: NiriState.toggleOverview()
                                    onWheeled: dy => NiriState.focusWorkspaceDelta(dy > 0 ? -1 : 1)

                                    Row {
                                        spacing: 5
                                        anchors.verticalCenter: parent.verticalCenter

                                        Repeater {
                                            model: {
                                                const outName = screenScope.modelData ? screenScope.modelData.name : "";
                                                const scoped = NiriState.workspaces.filter(w => !outName || w.output === outName);
                                                if (scoped.length > 0)
                                                    return scoped;
                                                if (NiriState.workspaces.length > 0)
                                                    return NiriState.workspaces;
                                                return [{ idx: 1, isActive: true, isFocused: true, hasWindows: false }];
                                            }

                                            Rectangle {
                                                id: wsDot
                                                required property var modelData
                                                property bool hoveredWs: wsMouse.containsMouse

                                                height: 18
                                                width: modelData.isActive ? 28 : (hoveredWs ? 22 : 18)
                                                radius: 9
                                                color: {
                                                    if (modelData.isActive)
                                                        return Theme.primary;
                                                    if (hoveredWs)
                                                        return Theme.primaryContainer;
                                                    if (modelData.hasWindows)
                                                        return Qt.rgba(Theme.secondary.r, Theme.secondary.g, Theme.secondary.b, 0.32);
                                                    return Qt.rgba(Theme.textOnSurfaceVariant.r, Theme.textOnSurfaceVariant.g, Theme.textOnSurfaceVariant.b, 0.16);
                                                }

                                                Behavior on width {
                                                    SpringAnimation { spring: 6.2; damping: 0.56; mass: 0.7 }
                                                }
                                                Behavior on color {
                                                    ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: String(wsDot.modelData.idx)
                                                    color: wsDot.modelData.isActive ? Theme.textOnPrimary : Theme.textOnSurface
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    font.weight: wsDot.modelData.isActive ? Font.Bold : Font.Medium
                                                }

                                                MouseArea {
                                                    id: wsMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: NiriState.focusWorkspace(wsDot.modelData.idx)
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
                                    horizontalPadding: 8
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "window"
                                    onClicked: SystemState.openLauncher()

                                    Text {
                                        text: NiriState.activeWindowTitle.length > 0 ? NiriState.activeWindowTitle : "Desktop"
                                        color: NiriState.activeWindowTitle.length > 0 ? Theme.textOnSurface : Theme.textOnSurfaceVariant
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        width: Math.min(implicitWidth, Math.max(80, barContainer.width * 0.20))
                                    }
                                }
                            }
                        }

                        // ───────── Center Floating Pill: Dynamic Island ─────────
                        DynamicIsland {
                            id: islandPill
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            expanded: shellRoot.islandOpen
                            focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "island"
                            onToggled: shellRoot.toggleIslandOverlay()
                            onMediaToggleRequested: SystemState.mediaTogglePlay()
                            onWheeled: dy => {
                                if (dy > 0)
                                    SystemState.mediaPrevious();
                                else
                                    SystemState.mediaNext();
                            }
                            onWidthChanged: Qt.callLater(barWindow.syncFocusHalo)
                        }

                        // ───────── Right Floating Pill: Tray + Hardware + System ─────────
                        Rectangle {
                            id: rightPill
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            height: Theme.barHeight
                            width: rightRow.implicitWidth + 16
                            radius: Theme.pillRadius
                            color: Theme.pillBg
                            border.width: 1
                            border.color: Theme.borderSubtle

                            Behavior on width {
                                SpringAnimation { spring: 5.0; damping: 0.65; mass: 0.8 }
                            }
                            Behavior on color { ColorAnimation { duration: 200 } }
                            Behavior on border.color { ColorAnimation { duration: 200 } }

                            Row {
                                id: rightRow
                                anchors.centerIn: parent
                                spacing: 3

                                // System Tray (native Quickshell.Services.SystemTray)
                                Row {
                                    visible: SystemTray.items.values.length > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4

                                    Repeater {
                                        model: SystemTray.items

                                        BarPill {
                                            id: trayBtn
                                            required property var modelData
                                            horizontalPadding: 5
                                            verticalPadding: 4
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

                                // Brightness (wheel/jk = internal backlight, click = external ddcutil presets, right = nightlight)
                                BarPill {
                                    id: brightnessPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "brightness"
                                    onClicked: SystemState.cycleExternalBrightness()
                                    onRightClicked: SystemState.toggleNightlight()
                                    onWheeled: dy => SystemState.adjustBrightness(dy > 0 ? 5 : -5)

                                    Text {
                                        text: SystemState.brightnessIcon()
                                        color: Theme.tertiary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                    }
                                    Text {
                                        visible: SystemState.brightnessPercent >= 0
                                        text: SystemState.brightnessPercent + "%"
                                        color: Theme.textOnSurface
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                    }
                                }

                                // Volume (native PipeWire)
                                BarPill {
                                    id: volumePill
                                    anchors.verticalCenter: parent.verticalCenter
                                    activeHighlight: SystemState.audioMuted
                                    highlightColor: Theme.error
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "volume"
                                    onClicked: SystemState.toggleMute()
                                    onRightClicked: SystemState.openControlCenter("audio")
                                    onWheeled: dy => SystemState.adjustVolume(dy > 0 ? 5 : -5)

                                    Text {
                                        text: SystemState.volumeIcon()
                                        color: SystemState.audioMuted ? Theme.error : Theme.primary
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                    }
                                    Text {
                                        text: SystemState.audioMuted ? "静音" : (SystemState.volumePercent + "%")
                                        color: SystemState.audioMuted ? Theme.error : Theme.textOnSurface
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                    }
                                }

                                // Network
                                BarPill {
                                    id: networkPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "network"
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
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "bluetooth"
                                    onClicked: SystemState.openControlCenter("bluetooth")
                                    onRightClicked: SystemState.toggleBluetooth()

                                    Text {
                                        text: SystemState.bluetoothOn ? "󰂯" : "󰂲"
                                        color: SystemState.bluetoothOn ? Theme.primary : Theme.textOnSurfaceVariant
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                    }
                                }

                                // Battery (native UPower)
                                BarPill {
                                    id: batteryPill
                                    visible: SystemState.hasBattery
                                    anchors.verticalCenter: parent.verticalCenter
                                    activeHighlight: !SystemState.batteryCharging && SystemState.batteryPercent <= 20
                                    highlightColor: Theme.error
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "battery"
                                    onClicked: SystemState.openControlCenter("power")
                                    onRightClicked: SystemState.cyclePowerProfile()

                                    Text {
                                        text: SystemState.batteryIcon()
                                        color: (!SystemState.batteryCharging && SystemState.batteryPercent <= 20)
                                            ? Theme.error
                                            : (SystemState.batteryCharging ? Theme.tertiary : Theme.textOnSurface)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                    }
                                    Text {
                                        text: SystemState.batteryPercent + "%"
                                        color: (!SystemState.batteryCharging && SystemState.batteryPercent <= 20) ? Theme.error : Theme.textOnSurface
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                    }
                                }

                                // DMS Notifications / Do-Not-Disturb
                                BarPill {
                                    id: notifPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    activeHighlight: SystemState.dndEnabled
                                    highlightColor: Theme.secondary
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "notifications"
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
                                    highlightColor: Theme.error
                                    focused: shellRoot.barFocusActive && !shellRoot.islandOpen && barWindow.currentNavId() === "power"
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

                        // ───────── Flowing Spring Keyboard Focus Halo ─────────
                        Rectangle {
                            id: focusHalo
                            property real targetX: 0
                            property real targetY: 0
                            property real targetW: 0
                            property real targetH: 0

                            x: targetX
                            y: targetY
                            width: targetW
                            height: targetH
                            radius: Math.min(Theme.pillRadius, height / 2)
                            color: "transparent"
                            border.width: 2
                            border.color: Theme.primary
                            opacity: (shellRoot.barFocusActive && !shellRoot.islandOpen && targetW > 0) ? 0.95 : 0.0
                            z: 100

                            Behavior on x { SpringAnimation { spring: 6.8; damping: 0.62; mass: 0.65 } }
                            Behavior on y { SpringAnimation { spring: 6.8; damping: 0.62; mass: 0.65 } }
                            Behavior on width { SpringAnimation { spring: 6.8; damping: 0.62; mass: 0.65 } }
                            Behavior on height { SpringAnimation { spring: 6.8; damping: 0.62; mass: 0.65 } }
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                        }
                    }
                }
            }

            // ───────── Overlay Window for Expanded Dynamic Island Card ─────────
            PanelWindow {
                id: islandPopupWindow
                screen: screenScope.modelData
                color: "transparent"

                WlrLayershell.namespace: "ryoko-bar-island"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: shellRoot.islandOpen
                    ? WlrKeyboardFocus.Exclusive
                    : WlrKeyboardFocus.None

                anchors {
                    top: true
                }
                margins.top: Theme.barHeight + Theme.barMarginTop + 6
                exclusiveZone: 0

                implicitWidth: 448
                implicitHeight: Math.max(210, islandCard.implicitHeight + 12)
                visible: shellRoot.islandOpen || closeDelayTimer.running

                Connections {
                    target: shellRoot
                    function onIslandOpenChanged() {
                        if (!shellRoot.islandOpen)
                            closeDelayTimer.restart();
                        else
                            closeDelayTimer.stop();
                    }
                }

                Timer {
                    id: closeDelayTimer
                    interval: 220
                    repeat: false
                }

                IslandCard {
                    id: islandCard
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    open: shellRoot.islandOpen
                    keyboardMode: shellRoot.barFocusActive
                    onRequestClose: keepBarFocus => {
                        shellRoot.islandOpen = false;
                        if (!keepBarFocus)
                            shellRoot.barFocusActive = false;
                    }
                }
            }
        }
    }
}
