{ lib, pkgs, osConfig, ... }:
{
  imports = [ ./bar ./dms ./keybinds.nix ./scratchpad.nix ./wlogout.nix ./fake-fullscreen.nix ./noctalia.nix ];

  config = lib.mkIf osConfig.my.desktop.enable {
    home.file.".background/wallpaper.jpg".source = ./wallpaper.jpg;
    home.file.".face.icon".source = lib.mkDefault ./.face.icon;

    xresources.properties = {
      "Xcursor.size" = lib.mkDefault 16;
      "Xft.dpi" = lib.mkDefault 172;
    };

    # Modern Niri spawns xwayland-satellite on demand and manages DISPLAY itself.
    home.packages = [ pkgs.xwayland-satellite ];
  };
}
