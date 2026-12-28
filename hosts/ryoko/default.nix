{ config, lib, pkgs, ... }:
let
  catalog = import ../../modules/app-catalog.nix;
  enabledApps = import ./enabled-apps.nix;
in
{
  my = {
    user.name = "ryoko";
    configPath = "/home/ryoko/nixos-config";
    home.imports = [ ./home.nix ];

    cli.extra.enable = true;

    apps = lib.genAttrs enabledApps (_: { enable = true; });

    desktop = {
      enable = true;
      utilities.enable = true;
      noctalia.enable = true;
      zekNiri.enable = true;
      bar = "quickshell";
      # 本机沿用带中文目录名的壁纸目录。
      wallpaperDir = "/home/ryoko/图片/wallpaper";
      defaultWallpaper = "${config.my.desktop.wallpaperDir}/Image_1788066106777_803.jpg";
      outputs."eDP-1" = {
        mode = "1920x1080@60.000";
        scale = 1;
      };
    };

    fonts.extra.enable = true;
    hardware.bluetooth.enable = true;

    programs = {
      appimage.enable = true;
      nixLd.enable = true;
      steam.enable = true;
    };

    # Distributed-Seckill 本地依赖 MySQL/Redis
    virtualisation.docker.enable = true;
  };

  boot.loader = {
    grub.enable = false;
    systemd-boot = {
      enable = true;
      configurationLimit = 15;
      editor = false;
    };
  };

  users.defaultUserShell = pkgs.zsh;
  programs.zsh = {
    enable = true;
    # Home Manager owns compinit; skip /etc/zshrc global compinit for faster startup.
    enableGlobalCompInit = false;
  };

  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };
  console.keyMap = "us";

  services.printing.enable = true;
  programs.clash-verge = {
    enable = true;
    serviceMode = true;
    tunMode = true;
    group = "users";
  };

  programs.appimage.package = pkgs.appimage-run.override {
    extraPkgs = pkgs: [ pkgs.libepoxy pkgs.libffi_3_3 ];
  };

  system.stateVersion = "26.05";

  assertions = [
    {
      assertion = builtins.all (name: builtins.hasAttr name catalog) enabledApps;
      message = "hosts/ryoko/enabled-apps.nix 含有未知应用；可选值: ${lib.concatStringsSep ", " (builtins.attrNames catalog)}";
    }
  ];
}
