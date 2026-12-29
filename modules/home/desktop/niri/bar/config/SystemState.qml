pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Singleton {
    id: root

    // --- Idle inhibitor state (bound to PanelWindow IdleInhibitor) ---
    property bool idleInhibited: false

    // --- Live morphing OSD / Toast state rendered natively inside MorphingIsland ---
    property bool osdActive: false
    property string osdMode: "toast" // "volume" | "brightness" | "toast"
    property real osdValue: 0.0      // 0.0 .. 1.0 for liquid progress bar
    property string osdIcon: ""
    property string osdLabel: ""
    property string osdValueText: ""
    property bool _audioBootstrapped: false

    function showToast(icon, text) {
        root.osdMode = "toast";
        root.osdIcon = icon;
        root.osdLabel = text;
        root.osdValueText = "";
        root.osdActive = true;
        osdHideTimer.restart();
    }

    function showGaugeOsd(mode, icon, label, value01, valueText) {
        root.osdMode = mode;
        root.osdIcon = icon;
        root.osdLabel = label;
        root.osdValue = Math.max(0.0, Math.min(1.0, value01));
        root.osdValueText = valueText;
        root.osdActive = true;
        osdHideTimer.restart();
    }

    Timer {
        id: osdHideTimer
        interval: 1850
        repeat: false
        onTriggered: root.osdActive = false
    }

    // --- PipeWire audio (auto-triggers island OSD even on hardware media keys) ---
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property int volumePercent: {
        if (!audioSink || !audioSink.audio)
            return 0;
        const v = audioSink.audio.volume;
        return isNaN(v) ? 0 : Math.round(v * 100);
    }
    readonly property bool audioMuted: !!(audioSink && audioSink.audio && audioSink.audio.muted)

    onVolumePercentChanged: {
        if (!_audioBootstrapped || !audioSink)
            return;
        showGaugeOsd("volume", volumeIcon(), audioMuted ? "已静音" : "音量", Math.min(1.0, volumePercent / 100.0), audioMuted ? "静音" : (volumePercent + "%"));
    }

    onAudioMutedChanged: {
        if (!_audioBootstrapped || !audioSink)
            return;
        showGaugeOsd("volume", volumeIcon(), audioMuted ? "已静音" : "音量", audioMuted ? 0.0 : Math.min(1.0, volumePercent / 100.0), audioMuted ? "静音" : (volumePercent + "%"));
    }

    Timer {
        interval: 1500
        running: true
        repeat: false
        onTriggered: root._audioBootstrapped = true
    }

    function volumeIcon() {
        if (audioMuted || volumePercent <= 0)
            return "󰝟";
        if (volumePercent < 35)
            return "󰕿";
        if (volumePercent < 70)
            return "󰖀";
        return "󰕾";
    }

    function adjustVolume(deltaPercent) {
        if (audioSink && audioSink.audio) {
            const next = Math.max(0.0, Math.min(1.5, audioSink.audio.volume + deltaPercent / 100.0));
            audioSink.audio.muted = false;
            audioSink.audio.volume = next;
            const pct = Math.round(next * 100);
            showGaugeOsd("volume", volumeIcon(), "音量", Math.min(1.0, pct / 100.0), pct + "%");
            return;
        }
        const arg = deltaPercent >= 0 ? (Math.abs(deltaPercent) + "%+") : (Math.abs(deltaPercent) + "%-");
        Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.5", "@DEFAULT_AUDIO_SINK@", arg]);
        showToast("󰕾", (deltaPercent >= 0 ? "+" : "") + deltaPercent + "%");
    }

    function toggleMute() {
        if (audioSink && audioSink.audio) {
            audioSink.audio.muted = !audioSink.audio.muted;
            const m = audioSink.audio.muted;
            showGaugeOsd("volume", volumeIcon(), m ? "已静音" : "音量", m ? 0.0 : Math.min(1.0, volumePercent / 100.0), m ? "静音" : (volumePercent + "%"));
            return;
        }
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        showToast("󰝟", "切换静音");
    }

    // --- Battery & PowerProfiles (UPower native) ---
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: !!(battery && battery.ready && battery.isLaptopBattery)
    readonly property int batteryPercent: battery && battery.ready ? Math.round(battery.percentage * 100) : 0
    readonly property bool batteryCharging: !!(battery && battery.ready && (
        battery.state === UPowerDeviceState.Charging ||
        battery.state === UPowerDeviceState.FullyCharged ||
        battery.state === UPowerDeviceState.PendingCharge
    ))

    function batteryIcon() {
        if (batteryCharging)
            return "󰂄";
        const icons = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂂", "󰁹"];
        const idx = Math.max(0, Math.min(icons.length - 1, Math.floor(batteryPercent / 10)));
        return icons[idx];
    }

    readonly property int powerProfile: PowerProfiles.profile

    function powerProfileIcon() {
        if (powerProfile === PowerProfile.Performance)
            return "󰓅";
        if (powerProfile === PowerProfile.PowerSaver)
            return "󰌪";
        return "󰾅";
    }

    function powerProfileLabel() {
        if (powerProfile === PowerProfile.Performance)
            return "性能";
        if (powerProfile === PowerProfile.PowerSaver)
            return "省电";
        return "均衡";
    }

    function cyclePowerProfile() {
        if (powerProfile === PowerProfile.PowerSaver) {
            PowerProfiles.profile = PowerProfile.Balanced;
            showToast("󰾅", "均衡模式");
        } else if (powerProfile === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile) {
            PowerProfiles.profile = PowerProfile.Performance;
            showToast("󰓅", "性能模式");
        } else {
            PowerProfiles.profile = PowerProfile.PowerSaver;
            showToast("󰌪", "省电模式");
        }
    }

    // --- Media (MPRIS native) ---
    readonly property var activePlayer: {
        const players = Mpris.players.values;
        if (!players || players.length === 0)
            return null;
        for (let i = 0; i < players.length; i++) {
            if (players[i] && players[i].playbackState === MprisPlaybackState.Playing)
                return players[i];
        }
        return players[0] || null;
    }
    readonly property bool hasMedia: activePlayer !== null
    readonly property bool mediaPlaying: !!(activePlayer && activePlayer.playbackState === MprisPlaybackState.Playing)
    readonly property string mediaTitle: {
        if (!activePlayer)
            return "";
        return activePlayer.trackTitle || activePlayer.identity || "";
    }
    readonly property string mediaArtist: activePlayer ? (activePlayer.trackArtist || "") : ""

    function mediaTogglePlay() {
        if (activePlayer) {
            activePlayer.togglePlaying();
            showToast(mediaPlaying ? "󰏤" : "󰐊", mediaPlaying ? "已暂停" : "继续播放");
        } else {
            Quickshell.execDetached(["noctalia", "msg", "media", "toggle"]);
        }
    }

    function mediaNext() {
        if (activePlayer && activePlayer.canGoNext)
            activePlayer.next();
        else
            Quickshell.execDetached(["noctalia", "msg", "media", "next"]);
        showToast("󰒭", "下一曲");
    }

    function mediaPrevious() {
        if (activePlayer && activePlayer.canGoPrevious)
            activePlayer.previous();
        else
            Quickshell.execDetached(["noctalia", "msg", "media", "previous"]);
        showToast("󰒮", "上一曲");
    }

    // --- Brightness (internal backlight + external ddcutil presets) ---
    property int brightnessPercent: -1
    property int externalPresetIdx: 0
    readonly property var externalPresets: [
        { value: 100, label: "外屏 100%", icon: "󰃠" },
        { value: 65, label: "外屏 65%", icon: "󰃟" },
        { value: 5, label: "外屏 5%", icon: "󰃞" }
    ]

    function brightnessIcon() {
        const p = brightnessPercent < 0 ? 70 : brightnessPercent;
        if (p < 25)
            return "󰃞";
        if (p < 65)
            return "󰃟";
        return "󰃠";
    }

    function refreshBrightness() {
        if (!brightnessReadProc.running)
            brightnessReadProc.running = true;
    }

    function adjustBrightness(deltaPercent) {
        const arg = deltaPercent >= 0 ? ("+" + Math.abs(deltaPercent) + "%") : (Math.abs(deltaPercent) + "%-");
        Quickshell.execDetached(["brightnessctl", "--class=backlight", "set", arg]);
        if (brightnessPercent >= 0) {
            const est = Math.max(5, Math.min(100, brightnessPercent + deltaPercent));
            brightnessPercent = est;
            showGaugeOsd("brightness", brightnessIcon(), "屏幕亮度", est / 100.0, est + "%");
        } else {
            showToast("󰃠", "亮度 " + arg);
        }
        quickRefreshTimer.restart();
    }

    function cycleExternalBrightness() {
        externalPresetIdx = (externalPresetIdx + 1) % externalPresets.length;
        const preset = externalPresets[externalPresetIdx];
        Quickshell.execDetached(["ddcutil", "--display", "1", "setvcp", "10", String(preset.value)]);
        showGaugeOsd("brightness", preset.icon, "外接屏亮度", preset.value / 100.0, preset.value + "%");
    }

    Process {
        id: brightnessReadProc
        command: ["brightnessctl", "--class=backlight", "-m"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split(",");
                if (parts.length >= 4) {
                    const parsed = parseInt(parts[3].replace("%", ""), 10);
                    if (!isNaN(parsed))
                        root.brightnessPercent = parsed;
                }
            }
        }
    }

    // --- Network / Bluetooth / DMS Do-Not-Disturb (lightweight polling) ---
    property string networkType: "disconnected" // wifi | ethernet | disconnected
    property string networkName: ""
    property bool bluetoothOn: false
    property bool dndEnabled: false

    function networkIcon() {
        if (networkType === "ethernet")
            return "󰈀";
        if (networkType === "wifi")
            return "󰤨";
        return "󰤮";
    }

    function refreshSystemStatus() {
        if (!netProc.running)
            netProc.running = true;
        if (!btProc.running)
            btProc.running = true;
        if (!dndProc.running)
            dndProc.running = true;
    }

    Process {
        id: netProc
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "dev"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                let type = "disconnected";
                let name = "";
                for (let i = 0; i < lines.length; i++) {
                    const cols = lines[i].split(":");
                    if (cols.length >= 3 && cols[1] === "connected") {
                        if (cols[0] === "ethernet") {
                            type = "ethernet";
                            name = cols[2];
                            break;
                        }
                        if (cols[0] === "wifi") {
                            type = "wifi";
                            name = cols[2];
                        }
                    }
                }
                root.networkType = type;
                root.networkName = name;
            }
        }
    }

    Process {
        id: btProc
        command: ["bluetoothctl", "show"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.bluetoothOn = this.text.indexOf("Powered: yes") !== -1;
            }
        }
    }

    Process {
        id: dndProc
        command: ["dms", "ipc", "call", "notifications", "getDoNotDisturb"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const s = this.text.trim().toLowerCase();
                root.dndEnabled = (s.indexOf("true") !== -1 || s.indexOf("on") !== -1 || s.indexOf("enable") !== -1);
            }
        }
    }

    Timer {
        id: slowPollTimer
        interval: 8000
        running: true
        repeat: true
        onTriggered: {
            root.refreshSystemStatus();
            root.refreshBrightness();
        }
    }

    Timer {
        id: quickRefreshTimer
        interval: 450
        repeat: false
        onTriggered: {
            root.refreshSystemStatus();
            root.refreshBrightness();
        }
    }

    // --- Desktop actions bridged to Noctalia / DMS / Niri ---
    function toggleIdleInhibit() {
        root.idleInhibited = !root.idleInhibited;
        showToast(root.idleInhibited ? "" : "", root.idleInhibited ? "已禁止自动熄屏" : "已恢复自动熄屏");
    }

    function toggleDnd() {
        Quickshell.execDetached(["dms", "ipc", "call", "notifications", "toggleDoNotDisturb"]);
        root.dndEnabled = !root.dndEnabled;
        showToast(root.dndEnabled ? "󰂛" : "󰂚", root.dndEnabled ? "勿扰已开启" : "勿扰已关闭");
        quickRefreshTimer.restart();
    }

    function openNotifications() {
        Quickshell.execDetached(["dms", "ipc", "call", "notifications", "toggle"]);
    }

    function openPowerMenu() {
        Quickshell.execDetached(["dms", "ipc", "call", "powermenu", "toggle"]);
    }

    function openClipboard() {
        Quickshell.execDetached(["dms", "ipc", "call", "clipboard", "toggle"]);
    }

    function clearClipboard() {
        Quickshell.execDetached(["dms", "clipboard", "clear"]);
        showToast("󰅍", "剪贴板已清空");
    }

    function openLauncher() {
        Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "launcher"]);
    }

    function openControlCenter(tab) {
        if (tab && tab.length > 0)
            Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "control-center", tab]);
        else
            Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "control-center"]);
    }

    function openNoctaliaSettings() {
        Quickshell.execDetached(["noctalia", "msg", "settings-toggle"]);
    }

    function openWallpaperPanel() {
        Quickshell.execDetached(["noctalia", "msg", "panel-toggle", "wallpaper"]);
    }

    function randomWallpaper() {
        Quickshell.execDetached(["noctalia", "msg", "wallpaper-random"]);
        showToast("󰸉", "随机壁纸");
    }

    function toggleNightlight() {
        Quickshell.execDetached(["noctalia", "msg", "nightlight-toggle"]);
        showToast("󰖔", "切换夜间模式");
    }

    function toggleNetwork() {
        Quickshell.execDetached(["noctalia", "msg", "network-toggle"]);
        quickRefreshTimer.restart();
    }

    function toggleBluetooth() {
        Quickshell.execDetached(["noctalia", "msg", "bluetooth-toggle"]);
        quickRefreshTimer.restart();
    }

    function takeScreenshot(fullScreen) {
        if (fullScreen)
            Quickshell.execDetached(["niri", "msg", "action", "screenshot-screen"]);
        else
            Quickshell.execDetached(["niri", "msg", "action", "screenshot"]);
    }
}
