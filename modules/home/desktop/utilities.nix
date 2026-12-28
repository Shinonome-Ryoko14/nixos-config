{ lib, pkgs, osConfig, ... }:
lib.mkIf osConfig.my.desktop.utilities.enable {
  home.packages = with pkgs; [
    neovide
    pavucontrol
    gnome-disk-utility
    baobab
    kdePackages.filelight
  ];
}
