{ config, lib, ... }:
lib.mkIf config.my.virtualisation.docker.enable {
  virtualisation.docker.rootless = {
    enable = true;
    setSocketVariable = true;
  };
}
