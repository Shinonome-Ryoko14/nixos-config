{ lib, pkgs, osConfig, ... }:
let
  cfg = osConfig.my.desktop;
  enabled = cfg.enable && cfg.bar == "quickshell";

  # Keep colors.json outside the read-only store tree so Noctalia's user
  # template can rewrite it live while Quickshell watches it via FileView.
  barConfig = pkgs.runCommand "ryoko-bar-config" { } ''
    mkdir -p $out
    cp -a ${./config}/. $out/
    chmod -R u+w $out
    rm -f $out/colors.json
  '';
in
{
  config = lib.mkIf enabled {
    home.packages = with pkgs; [
      quickshell
      brightnessctl
      ddcutil
    ];

    xdg.configFile."quickshell/ryoko-bar" = {
      source = barConfig;
      recursive = true;
    };

    home.activation.ryokoBarSeed = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p "$HOME/.config/quickshell/ryoko-bar"
      if [ ! -e "$HOME/.config/quickshell/ryoko-bar/colors.json" ]; then
        run install -m 0644 ${./config/colors.json} "$HOME/.config/quickshell/ryoko-bar/colors.json"
      fi
    '';

    systemd.user.services.ryoko-bar = {
      Unit = {
        Description = "Ryoko Quickshell dynamic status bar";
        PartOf = [ "graphical-session.target" ];
        After = [ "niri.service" "graphical-session.target" ];
        Requisite = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${pkgs.quickshell}/bin/quickshell -c ryoko-bar";
        Environment = [
          "QT_QPA_PLATFORM=wayland"
          "QT_QPA_PLATFORMTHEME=qt6ct"
        ];
        Restart = "on-failure";
        RestartSec = 2;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
