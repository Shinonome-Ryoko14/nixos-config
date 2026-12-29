import QtQuick
import Quickshell.Services.UPower

FocusScope {
    id: root

    property bool open: false
    property bool keyboardMode: false
    property int focusIndex: 4 // Start near center (Screenshot / primary actions)
    property string dateText: Qt.formatDateTime(new Date(), "yyyy/MM/dd dddd")

    signal requestClose(bool keepBarFocus)

    // 3x3 logical keyboard grid:
    // Row 0 (media):   0 prev, 1 play/pause, 2 next
    // Row 1 (tools):   3 wallpaper, 4 screenshot, 5 clipboard
    // Row 2 (system):  6 idle inhibit, 7 power profile, 8 control center
    readonly property int gridCols: 3
    readonly property int gridCount: 9

    function resetFocus() {
        focusIndex = SystemState.hasMedia ? 1 : 3;
    }

    function activateCurrent(secondary) {
        const idx = focusIndex;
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
        if (!root.open)
            return;
        root.keyboardMode = true;

        if (event.key === Qt.Key_Escape) {
            requestClose(true);
            event.accepted = true;
            return;
        }
        if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
            focusIndex = (focusIndex - 1 + gridCount) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L || event.key === Qt.Key_Tab) {
            focusIndex = (focusIndex + 1) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Backtab) {
            focusIndex = (focusIndex - 1 + gridCount) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
            focusIndex = (focusIndex - gridCols + gridCount) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
            focusIndex = (focusIndex + gridCols) % gridCount;
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            const secondary = (event.modifiers & Qt.ShiftModifier) !== 0;
            activateCurrent(secondary);
            event.accepted = true;
        } else if (event.key === Qt.Key_R) {
            activateCurrent(true);
            event.accepted = true;
        }
    }

    Timer {
        interval: 30000
        running: root.open
        repeat: true
        onTriggered: root.dateText = Qt.formatDateTime(new Date(), "yyyy/MM/dd dddd")
    }

    onOpenChanged: {
        if (open) {
            dateText = Qt.formatDateTime(new Date(), "yyyy/MM/dd dddd");
            resetFocus();
            forceActiveFocus();
        }
    }

    implicitWidth: 432
    implicitHeight: cardRect.implicitHeight

    Rectangle {
        id: cardRect
        anchors.horizontalCenter: parent.horizontalCenter
        width: 432
        implicitHeight: layoutCol.implicitHeight + 24
        radius: Theme.cardRadius
        color: Theme.cardBg
        border.width: 1.5
        border.color: Theme.borderHover

        y: root.open ? 0 : -16
        scale: root.open ? 1.0 : 0.93
        opacity: root.open ? 1.0 : 0.0

        Behavior on y {
            SpringAnimation {
                spring: 5.2
                damping: 0.62
                mass: 0.8
            }
        }
        Behavior on scale {
            SpringAnimation {
                spring: 5.8
                damping: 0.60
                mass: 0.75
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }
        Behavior on color {
            ColorAnimation { duration: 200 }
        }

        Column {
            id: layoutCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 12
            }
            spacing: 10

            // Header: Date + Media Info & Controls
            Rectangle {
                width: parent.width
                height: 58
                radius: 13
                color: Qt.rgba(Theme.surfaceContainerHigh.r, Theme.surfaceContainerHigh.g, Theme.surfaceContainerHigh.b, 0.72)
                border.width: 1
                border.color: Theme.borderSubtle

                Row {
                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 10
                    }
                    spacing: 10

                    Column {
                        width: parent.width - mediaBtnRow.width - 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: SystemState.hasMedia && SystemState.mediaTitle.length > 0
                                ? SystemState.mediaTitle
                                : root.dateText
                            color: Theme.textOnSurface
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            width: parent.width
                        }

                        Text {
                            text: SystemState.hasMedia
                                ? (SystemState.mediaArtist.length > 0 ? SystemState.mediaArtist : root.dateText)
                                : "无正在播放的媒体 · 点右侧控制中心查看更多"
                            color: Theme.textOnSurfaceVariant
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }

                    Row {
                        id: mediaBtnRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        BarPill {
                            horizontalPadding: 8
                            verticalPadding: 6
                            focused: root.keyboardMode && root.focusIndex === 0
                            onClicked: {
                                root.focusIndex = 0;
                                SystemState.mediaPrevious();
                            }
                            Text {
                                text: "󰒮"
                                color: Theme.textOnSurface
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                            }
                        }

                        BarPill {
                            horizontalPadding: 10
                            verticalPadding: 6
                            activeHighlight: SystemState.mediaPlaying
                            focused: root.keyboardMode && root.focusIndex === 1
                            onClicked: {
                                root.focusIndex = 1;
                                SystemState.mediaTogglePlay();
                            }
                            Text {
                                text: SystemState.mediaPlaying ? "󰏤" : "󰐊"
                                color: SystemState.mediaPlaying ? Theme.primary : Theme.textOnSurface
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                            }
                        }

                        BarPill {
                            horizontalPadding: 8
                            verticalPadding: 6
                            focused: root.keyboardMode && root.focusIndex === 2
                            onClicked: {
                                root.focusIndex = 2;
                                SystemState.mediaNext();
                            }
                            Text {
                                text: "󰒭"
                                color: Theme.textOnSurface
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                            }
                        }
                    }
                }
            }

            // 2x3 Quick Action Grid
            Grid {
                width: parent.width
                columns: 3
                columnSpacing: 8
                rowSpacing: 8

                readonly property real cellWidth: (width - columnSpacing * 2) / 3

                // 3: Wallpaper
                BarPill {
                    width: parent.cellWidth
                    height: 44
                    focused: root.keyboardMode && root.focusIndex === 3
                    onClicked: {
                        root.focusIndex = 3;
                        root.activateCurrent(false);
                    }
                    onRightClicked: {
                        root.focusIndex = 3;
                        root.activateCurrent(true);
                    }
                    Text { text: "󰸉"; color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: 15 }
                    Text { text: "壁纸"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 12 }
                }

                // 4: Screenshot
                BarPill {
                    width: parent.cellWidth
                    height: 44
                    focused: root.keyboardMode && root.focusIndex === 4
                    onClicked: {
                        root.focusIndex = 4;
                        root.activateCurrent(false);
                    }
                    onRightClicked: {
                        root.focusIndex = 4;
                        root.activateCurrent(true);
                    }
                    Text { text: "󰹑"; color: Theme.secondary; font.family: Theme.fontFamily; font.pixelSize: 15 }
                    Text { text: "截图"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 12 }
                }

                // 5: Clipboard
                BarPill {
                    width: parent.cellWidth
                    height: 44
                    focused: root.keyboardMode && root.focusIndex === 5
                    onClicked: {
                        root.focusIndex = 5;
                        root.activateCurrent(false);
                    }
                    onRightClicked: {
                        root.focusIndex = 5;
                        root.activateCurrent(true);
                    }
                    Text { text: "󰅍"; color: Theme.tertiary; font.family: Theme.fontFamily; font.pixelSize: 15 }
                    Text { text: "剪贴板"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 12 }
                }

                // 6: Idle Inhibitor
                BarPill {
                    width: parent.cellWidth
                    height: 44
                    activeHighlight: SystemState.idleInhibited
                    highlightColor: Theme.tertiary
                    focused: root.keyboardMode && root.focusIndex === 6
                    onClicked: {
                        root.focusIndex = 6;
                        root.activateCurrent(false);
                    }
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

                // 7: Power Profile
                BarPill {
                    width: parent.cellWidth
                    height: 44
                    activeHighlight: SystemState.powerProfile === PowerProfile.Performance
                    highlightColor: SystemState.powerProfile === PowerProfile.Performance ? Theme.error : Theme.primary
                    focused: root.keyboardMode && root.focusIndex === 7
                    onClicked: {
                        root.focusIndex = 7;
                        root.activateCurrent(false);
                    }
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

                // 8: Control Center / Settings
                BarPill {
                    width: parent.cellWidth
                    height: 44
                    focused: root.keyboardMode && root.focusIndex === 8
                    onClicked: {
                        root.focusIndex = 8;
                        root.activateCurrent(false);
                    }
                    onRightClicked: {
                        root.focusIndex = 8;
                        root.activateCurrent(true);
                    }
                    Text { text: ""; color: Theme.primary; font.family: Theme.fontFamily; font.pixelSize: 15 }
                    Text { text: "控制中心"; color: Theme.textOnSurface; font.family: Theme.fontFamily; font.pixelSize: 12 }
                }
            }

            // Keyboard shortcut hint footer
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "HJKL 移动 · Enter 执行 · Shift+Enter 副操作 · Esc 收起"
                color: Theme.textOnSurfaceVariant
                opacity: root.keyboardMode ? 0.85 : 0.55
                font.family: Theme.fontFamily
                font.pixelSize: 10
            }
        }
    }
}
