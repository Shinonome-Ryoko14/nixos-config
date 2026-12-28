{ lib, osConfig, ... }:
let
  cfg = osConfig.my.desktop;
  noctalia = cfg.noctalia.enable;
  zek = cfg.zekNiri.enable;
  quickshellBar = cfg.bar == "quickshell";
in
{
  # Single source of truth for Niri keybindings (Mod = Super) shared across
  # both ZEKniri and standard DMS/Noctalia layouts to prevent hotkey collisions.
  config = lib.mkIf cfg.enable {
    xdg.configFile."niri/keybinds.kdl".text = ''
      binds {
          // ────────────── Overlay & Emergency ──────────────
          Mod+Shift+Escape                     { show-hotkey-overlay; }
          Mod+Escape                           allow-inhibiting=false { toggle-keyboard-shortcuts-inhibit; }

          // ────────────── Applications ──────────────
          Mod+Return                           hotkey-overlay-title="Open Terminal: Kitty" { spawn "kitty"; }
          Mod+B                                hotkey-overlay-title="Open Browser: Firefox" { spawn "firefox"; }
          Mod+E                                hotkey-overlay-title="File Manager: Nautilus" { spawn "nautilus"; }
          ${if noctalia then ''
          Mod+Space                            hotkey-overlay-title="App Launcher: Noctalia" { spawn-sh "noctalia msg panel-toggle launcher"; }
          '' else ''
          Mod+Space                            hotkey-overlay-title="App Launcher: DMS Spotlight" { spawn "dms" "ipc" "call" "spotlight" "toggle"; }
          ''}${lib.optionalString zek ''
          Ctrl+MouseMiddle                     hotkey-overlay-title="Open ZEKniri menu" { spawn-sh "exec ZEK-menu --middle"; }
          ''}${lib.optionalString noctalia ''

          // ────────────── Noctalia Shell ──────────────
          Mod+Shift+Return                     hotkey-overlay-title="Open Wallpaper Carousel" { spawn-sh "noctalia msg plugin yngwe/wallpaperCarousel:service all toggle"; }
          Mod+Alt+Left                         hotkey-overlay-title="Previous Wallpaper: carousel" { spawn-sh "noctalia msg plugin yngwe/wallpaperCarousel:service all prev"; }
          Mod+Alt+Right                        hotkey-overlay-title="Next Wallpaper: carousel" { spawn-sh "noctalia msg plugin yngwe/wallpaperCarousel:service all next"; }
          Mod+S                                hotkey-overlay-title="Open Control Center: Noctalia" { spawn-sh "noctalia msg panel-toggle control-center"; }
          Mod+Shift+S                          hotkey-overlay-title="Open Settings: Noctalia" { spawn-sh "noctalia msg settings-toggle"; }
          ''}${lib.optionalString quickshellBar ''

          // ────────────── Dynamic Top Bar (Quickshell) ──────────────
          Mod+G                                hotkey-overlay-title="Focus Top Bar (Keyboard Nav)" { spawn "quickshell" "-c" "ryoko-bar" "ipc" "call" "bar" "toggleFocus"; }
          Mod+I                                hotkey-overlay-title="Toggle Dynamic Island" { spawn "quickshell" "-c" "ryoko-bar" "ipc" "call" "bar" "toggleIsland"; }
          Mod+Shift+I                          hotkey-overlay-title="Toggle Idle Inhibitor" { spawn "quickshell" "-c" "ryoko-bar" "ipc" "call" "bar" "toggleIdleInhibit"; }
          Mod+Alt+P                            hotkey-overlay-title="Cycle Power Profile" { spawn "quickshell" "-c" "ryoko-bar" "ipc" "call" "bar" "cyclePowerProfile"; }
          Mod+Shift+N                          hotkey-overlay-title="Toggle Do Not Disturb" { spawn "quickshell" "-c" "ryoko-bar" "ipc" "call" "bar" "toggleDnd"; }
          ''}
          // ────────────── DMS Services & Xiaohe (xhup) ──────────────
          Mod+Alt+L                            hotkey-overlay-title="Lock Screen: DMS" { spawn "dms" "ipc" "call" "lock" "lock"; }
          Mod+Shift+Q                          hotkey-overlay-title="Session Menu: DMS" { spawn "dms" "ipc" "call" "powermenu" "toggle"; }
          Mod+V                                hotkey-overlay-title="DMS Clipboard" { spawn "dms" "ipc" "call" "clipboard" "toggle"; }
          Mod+N                                hotkey-overlay-title="DMS 便签" { spawn "dms" "ipc" "call" "notepad" "toggle"; }
          Ctrl+Alt+N                           hotkey-overlay-title="DMS Notifications" { spawn "dms" "ipc" "call" "notifications" "toggle"; }
          Ctrl+Alt+M                           hotkey-overlay-title="DMS System Monitor" { spawn "dms" "ipc" "call" "processlist" "focusOrToggle"; }
          Ctrl+Alt+Comma                       hotkey-overlay-title="DMS Settings" { spawn "dms" "ipc" "call" "settings" "focusOrToggle"; }
          Mod+X                                hotkey-overlay-title="小鹤音形字根图" { spawn "dms" "ipc" "call" "flypyXhup" "roots"; }
          Mod+Shift+X                          hotkey-overlay-title="小鹤音形反查" { spawn "dms" "ipc" "call" "flypyXhup" "lookup"; }
          Mod+Ctrl+X                           hotkey-overlay-title="小鹤快速加词" { spawn "dms" "ipc" "call" "flypyXhup" "add"; }

          // ────────────── Screenshots (Niri Native) ──────────────
          Print                                { screenshot; }
          Ctrl+Print                           { screenshot-screen; }
          Alt+Print                            { screenshot-window; }

          // ────────────── Media & Brightness ──────────────
          ${if noctalia then ''
          XF86AudioRaiseVolume                 allow-when-locked=true { spawn-sh "noctalia msg volume-up"; }
          XF86AudioLowerVolume                 allow-when-locked=true { spawn-sh "noctalia msg volume-down"; }
          XF86AudioMute                        allow-when-locked=true { spawn-sh "noctalia msg volume-mute"; }
          XF86AudioMicMute                     allow-when-locked=true { spawn-sh "noctalia msg mic-mute"; }
          XF86AudioNext                        allow-when-locked=true { spawn-sh "noctalia msg media next"; }
          XF86AudioPrev                        allow-when-locked=true { spawn-sh "noctalia msg media previous"; }
          XF86AudioPlay                        allow-when-locked=true { spawn-sh "noctalia msg media play"; }
          XF86AudioPause                       allow-when-locked=true { spawn-sh "noctalia msg media stop"; }
          XF86MonBrightnessUp                  allow-when-locked=true { spawn-sh "noctalia msg brightness-up"; }
          XF86MonBrightnessDown                allow-when-locked=true { spawn-sh "noctalia msg brightness-down"; }
          '' else ''
          XF86AudioRaiseVolume                 allow-when-locked=true { spawn-sh "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.1+"; }
          XF86AudioLowerVolume                 allow-when-locked=true { spawn-sh "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.1-"; }
          XF86AudioMute                        allow-when-locked=true { spawn-sh "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"; }
          XF86AudioMicMute                     allow-when-locked=true { spawn-sh "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"; }
          XF86MonBrightnessUp                  allow-when-locked=true { spawn "brightnessctl" "--class=backlight" "set" "+10%"; }
          XF86MonBrightnessDown                allow-when-locked=true { spawn "brightnessctl" "--class=backlight" "set" "10%-"; }
          ''}
          // ────────────── Window Focus & Movement ──────────────
          Mod+Q                                { close-window; }

          Mod+Left                             { focus-column-left; }
          Mod+H                                { focus-column-left; }
          Mod+Right                            { focus-column-right; }
          Mod+L                                { focus-column-right; }
          Mod+Up                               { focus-window-up; }
          Mod+K                                { focus-window-up; }
          Mod+Down                             { focus-window-down; }
          Mod+J                                { focus-window-down; }

          Mod+Ctrl+Left                        { move-column-left; }
          Mod+Ctrl+H                           { move-column-left; }
          Mod+Ctrl+Right                       { move-column-right; }
          Mod+Ctrl+L                           { move-column-right; }
          Mod+Ctrl+Up                          { move-window-up; }
          Mod+Ctrl+K                           { move-window-up; }
          Mod+Ctrl+Down                        { move-window-down; }
          Mod+Ctrl+J                           { move-window-down; }

          Mod+Shift+H                          { swap-window-left; }
          Mod+Shift+L                          { swap-window-right; }

          Mod+Home                             { focus-column-first; }
          Mod+End                              { focus-column-last; }
          Mod+Ctrl+Home                        { move-column-to-first; }
          Mod+Ctrl+End                         { move-column-to-last; }

          Mod+Shift+Left                       { focus-monitor-left; }
          Mod+Shift+Right                      { focus-monitor-right; }
          Mod+Shift+Up                         { focus-monitor-up; }
          Mod+Shift+Down                       { focus-monitor-down; }

          Mod+Shift+Ctrl+Left                  { move-column-to-monitor-left; }
          Mod+Shift+Ctrl+Right                 { move-column-to-monitor-right; }
          Mod+Shift+Ctrl+Up                    { move-column-to-monitor-up; }
          Mod+Shift+Ctrl+Down                  { move-column-to-monitor-down; }

          Mod+BracketLeft                      { consume-or-expel-window-left; }
          Mod+BracketRight                     { consume-or-expel-window-right; }
          Mod+Comma                            { consume-window-into-column; }
          Mod+Period                           { expel-window-from-column; }

          // ────────────── Workspaces ──────────────
          Mod+WheelScrollDown                  cooldown-ms=150 { focus-workspace-down; }
          Mod+WheelScrollUp                    cooldown-ms=150 { focus-workspace-up; }
          Mod+Ctrl+WheelScrollDown             cooldown-ms=150 { move-column-to-workspace-down; }
          Mod+Ctrl+WheelScrollUp               cooldown-ms=150 { move-column-to-workspace-up; }

          Mod+WheelScrollRight                 { focus-column-right; }
          Mod+WheelScrollLeft                  { focus-column-left; }
          Mod+Ctrl+WheelScrollRight            { move-column-right; }
          Mod+Ctrl+WheelScrollLeft             { move-column-left; }

          Mod+Shift+WheelScrollDown            { focus-column-right; }
          Mod+Shift+WheelScrollUp              { focus-column-left; }
          Mod+Ctrl+Shift+WheelScrollDown       { move-column-right; }
          Mod+Ctrl+Shift+WheelScrollUp         { move-column-left; }

          Mod+1                                { focus-workspace 1; }
          Mod+2                                { focus-workspace 2; }
          Mod+3                                { focus-workspace 3; }
          Mod+4                                { focus-workspace 4; }
          Mod+5                                { focus-workspace 5; }
          Mod+6                                { focus-workspace 6; }
          Mod+7                                { focus-workspace 7; }
          Mod+8                                { focus-workspace 8; }
          Mod+9                                { focus-workspace 9; }

          Mod+Ctrl+1                           { move-column-to-workspace 1; }
          Mod+Ctrl+2                           { move-column-to-workspace 2; }
          Mod+Ctrl+3                           { move-column-to-workspace 3; }
          Mod+Ctrl+4                           { move-column-to-workspace 4; }
          Mod+Ctrl+5                           { move-column-to-workspace 5; }
          Mod+Ctrl+6                           { move-column-to-workspace 6; }
          Mod+Ctrl+7                           { move-column-to-workspace 7; }
          Mod+Ctrl+8                           { move-column-to-workspace 8; }
          Mod+Ctrl+9                           { move-column-to-workspace 9; }

          Mod+Tab                              { focus-workspace-previous; }

          // ────────────── Layout & Modes ──────────────
          Mod+R                                { switch-preset-column-width; }
          Mod+Shift+R                          { switch-preset-column-width-back; }
          Mod+Ctrl+Shift+R                     { switch-preset-window-height; }
          Mod+Ctrl+R                           { reset-window-height; }

          Mod+Ctrl+F                           { expand-column-to-available-width; }
          Mod+C                                { center-column; }
          Mod+Ctrl+C                           { center-visible-columns; }
          Mod+Minus                            { set-column-width "-10%"; }
          Mod+Equal                            { set-column-width "+10%"; }
          Mod+Shift+Minus                      { set-window-height "-10%"; }
          Mod+Shift+Equal                      { set-window-height "+10%"; }

          Mod+T                                { toggle-window-floating; }
          Mod+Shift+V                          { switch-focus-between-floating-and-tiling; }
          Mod+F                                { maximize-column; }
          Mod+Shift+F                          { fullscreen-window; }
          Mod+W                                { toggle-column-tabbed-display; }
          ${if zek then ''
          Mod+M                                { maximize-window-to-edges; }
          '' else ''
          Mod+M                                repeat=false hotkey-overlay-title="透明全屏" { spawn-sh "niri-fake-fullscreen"; }
          ''}
          Mod+O                                repeat=false { toggle-overview; }

          // ────────────── Power & Session ──────────────
          Ctrl+Alt+Delete                      { quit; }
          Mod+Shift+P                          { power-off-monitors; }
      }
    '';
  };
}
