pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var workspaces: []
    property int focusedWorkspaceIdx: 1
    property string activeWindowTitle: ""
    property string activeAppId: ""
    property var _rawWorkspaces: []
    property var _windowsById: ({})
    property var _focusedWindowId: null

    function _rebuildWorkspaces() {
        const counts = {};
        for (const key in _windowsById) {
            const w = _windowsById[key];
            if (w && w.workspace_id !== null && w.workspace_id !== undefined) {
                const k = String(w.workspace_id);
                counts[k] = (counts[k] || 0) + 1;
            }
        }
        const sorted = _rawWorkspaces.slice().sort(function(a, b) {
            if (a.output !== b.output)
                return String(a.output || "").localeCompare(String(b.output || ""));
            return (a.idx || 0) - (b.idx || 0);
        });
        const list = [];
        let focusedIdx = root.focusedWorkspaceIdx;
        for (let i = 0; i < sorted.length; i++) {
            const ws = sorted[i];
            if (ws.is_focused)
                focusedIdx = ws.idx;
            const winCount = counts[String(ws.id)] || 0;
            list.push({
                id: ws.id,
                idx: ws.idx,
                name: ws.name || String(ws.idx),
                output: ws.output || "",
                isActive: !!ws.is_active,
                isFocused: !!ws.is_focused,
                windowCount: winCount,
                hasWindows: winCount > 0 || (ws.active_window_id !== null && ws.active_window_id !== undefined)
            });
        }
        root.focusedWorkspaceIdx = focusedIdx;
        root.workspaces = list;
    }

    function _syncActiveWindow() {
        if (_focusedWindowId === null || _focusedWindowId === undefined) {
            root.activeWindowTitle = "";
            root.activeAppId = "";
            return;
        }
        const win = _windowsById[String(_focusedWindowId)];
        if (!win) {
            root.activeWindowTitle = "";
            root.activeAppId = "";
            return;
        }
        root.activeWindowTitle = win.title || win.app_id || "";
        root.activeAppId = win.app_id || "";
    }

    function handleLine(line) {
        if (!line || line.trim().length === 0)
            return;
        let ev;
        try {
            ev = JSON.parse(line);
        } catch (err) {
            return;
        }

        if (ev.WorkspacesChanged && ev.WorkspacesChanged.workspaces) {
            _rawWorkspaces = ev.WorkspacesChanged.workspaces;
            _rebuildWorkspaces();
        } else if (ev.WorkspaceActivated) {
            const act = ev.WorkspaceActivated;
            const target = _rawWorkspaces.find(w => w.id === act.id);
            const targetOutput = target ? target.output : null;
            _rawWorkspaces = _rawWorkspaces.map(function(w) {
                const copy = Object.assign({}, w);
                if (w.id === act.id) {
                    copy.is_active = true;
                    if (act.focused)
                        copy.is_focused = true;
                } else {
                    if (targetOutput !== null && w.output === targetOutput)
                        copy.is_active = false;
                    if (act.focused)
                        copy.is_focused = false;
                }
                return copy;
            });
            _rebuildWorkspaces();
        } else if (ev.WorkspaceActiveWindowChanged) {
            const ch = ev.WorkspaceActiveWindowChanged;
            _rawWorkspaces = _rawWorkspaces.map(function(w) {
                if (w.id !== ch.workspace_id)
                    return w;
                const copy = Object.assign({}, w);
                copy.active_window_id = ch.active_window_id;
                return copy;
            });
            _rebuildWorkspaces();
        } else if (ev.WindowsChanged && ev.WindowsChanged.windows) {
            const nextMap = {};
            let focusedId = null;
            for (let i = 0; i < ev.WindowsChanged.windows.length; i++) {
                const w = ev.WindowsChanged.windows[i];
                nextMap[String(w.id)] = w;
                if (w.is_focused)
                    focusedId = w.id;
            }
            _windowsById = nextMap;
            _focusedWindowId = focusedId;
            _syncActiveWindow();
            _rebuildWorkspaces();
        } else if (ev.WindowOpenedOrChanged && ev.WindowOpenedOrChanged.window) {
            const w = ev.WindowOpenedOrChanged.window;
            const nextMap = Object.assign({}, _windowsById);
            nextMap[String(w.id)] = w;
            _windowsById = nextMap;
            if (w.is_focused)
                _focusedWindowId = w.id;
            _syncActiveWindow();
            _rebuildWorkspaces();
        } else if (ev.WindowClosed) {
            const nextMap = Object.assign({}, _windowsById);
            delete nextMap[String(ev.WindowClosed.id)];
            _windowsById = nextMap;
            if (_focusedWindowId === ev.WindowClosed.id)
                _focusedWindowId = null;
            _syncActiveWindow();
            _rebuildWorkspaces();
        } else if (ev.WindowFocusChanged) {
            _focusedWindowId = ev.WindowFocusChanged.id;
            _syncActiveWindow();
        }
    }

    function focusWorkspace(idx) {
        Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(idx)]);
    }

    function focusWorkspaceDelta(delta) {
        if (delta > 0)
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-down"]);
        else if (delta < 0)
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace-up"]);
    }

    function toggleOverview() {
        Quickshell.execDetached(["niri", "msg", "action", "toggle-overview"]);
    }

    Process {
        id: streamProc
        command: ["niri", "msg", "--json", "event-stream"]
        running: true
        stdout: SplitParser {
            onRead: line => root.handleLine(line)
        }
        onExited: reconnectTimer.restart()
    }

    Timer {
        id: reconnectTimer
        interval: 2000
        repeat: false
        onTriggered: streamProc.running = true
    }
}
