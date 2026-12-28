{ config, lib, pkgs, inputs, ... }:
let
  user = config.my.user;
in
{
  boot.loader = {
    grub = {
      enable = lib.mkDefault true;
      device = lib.mkDefault "nodev";
      efiSupport = lib.mkDefault true;
      useOSProber = lib.mkDefault true;
    };
    efi = {
      canTouchEfiVariables = lib.mkDefault true;
      efiSysMountPoint = lib.mkDefault "/boot";
    };
  };
  networking.networkmanager.enable = true;
  time.timeZone = "Asia/Shanghai";
  i18n.defaultLocale = "zh_CN.UTF-8";

  nix = {
    channel.enable = false;
    registry.nixpkgs.flake = inputs.nixpkgs;
    nixPath = [ "nixpkgs=${inputs.nixpkgs}" ];
    settings = {
      experimental-features = [ "nix-command" "flakes" ];
      auto-optimise-store = true;
      trusted-users = [ "root" "@wheel" ];
      fallback = true;
    };
  };

  zramSwap.enable = lib.mkDefault true;
  services.fstrim.enable = lib.mkDefault true;
  environment.systemPackages = with pkgs; [
    vim
    git
    wget
    bind
  ];

  users.users.${user.name} = {
    isNormalUser = true;
    description = user.name;
    extraGroups = [ "networkmanager" "wheel" ];
  };

  networking.firewall.enable = true;

  programs.direnv = {
    enable = true;
    silent = false;
    loadInNixShell = true;

    nix-direnv.enable = true;
  };

  nixpkgs.config.allowUnfree = true;
}
