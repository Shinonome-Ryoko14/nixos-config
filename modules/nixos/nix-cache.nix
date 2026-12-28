{ config, lib, ... }:
let
  baseCaches = [
    "https://mirrors.cernet.edu.cn/nix-channels/store"
    "https://cache.nixos.org/"
  ];
  noctaliaCache = {
    url = "https://noctalia.cachix.org";
    key = "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4=";
  };
  noctaliaEnabled = config.my.desktop.enable && config.my.desktop.noctalia.enable;
  desktopCaches = lib.optional noctaliaEnabled noctaliaCache.url;
  desktopKeys = lib.optional noctaliaEnabled noctaliaCache.key;
in
{
  nix.settings = {
    substituters = lib.mkBefore baseCaches;
    extra-substituters = desktopCaches;
    extra-trusted-public-keys = desktopKeys;
  };
}
