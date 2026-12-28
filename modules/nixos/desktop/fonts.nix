{ config, lib, pkgs, ... }:
let
  cfg = config.my.fonts;
in
lib.mkIf config.my.desktop.enable {
  fonts = {
    packages = with pkgs; [
      material-design-icons
      noto-fonts
      noto-fonts-cjk-sans
      noto-fonts-cjk-serif
      noto-fonts-color-emoji
      nerd-fonts.fira-code
    ] ++ lib.optionals cfg.extra.enable [
      wqy_zenhei
      lxgw-wenkai
      cm_unicode
    ] ++ lib.optionals config.my.desktop.zekNiri.enable [
      nerd-fonts.jetbrains-mono
      lxgw-wenkai-screen
      font-awesome
    ];
    enableDefaultPackages = false;
    fontconfig.defaultFonts = {
      serif = [ "Noto Serif CJK SC" ];
      sansSerif = [ "Noto Sans CJK SC" ];
      monospace = [ "FiraCode Nerd Font" "Noto Sans CJK SC" ];
      emoji = [ "Noto Color Emoji" ];
    };
  };
}
