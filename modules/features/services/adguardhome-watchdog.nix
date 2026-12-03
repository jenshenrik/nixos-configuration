{ config, ... }:

let
  localNetwork = config.localNetwork;
in
{
  nixos.modules.server-web = { config, lib, pkgs, ... }: {
    options.myModules.features.services.adguardhome.watchdog.enable =
      lib.mkEnableOption "local DNS health checks and automatic AdGuard Home recovery" // {
        default = true;
      };

    config = lib.mkIf (
      config.services.adguardhome.enable
      && config.myModules.features.services.adguardhome.watchdog.enable
    ) {
      systemd.services.adguardhome-watchdog = {
        description = "Check AdGuard Home DNS health and recover unresponsive DNS";
        after = [ "adguardhome.service" ];
        environment = {
          DNS_NAME = "${config.networking.hostName}.${localNetwork.domain}";
          DNS_ADDRESS = localNetwork.serverAddress;
        };
        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe (pkgs.writeShellApplication {
            name = "adguardhome-watchdog";
            runtimeInputs = [ pkgs.bind.dnsutils pkgs.coreutils pkgs.iproute2 pkgs.procps pkgs.systemd ];
            text = builtins.readFile ./adguardhome-watchdog.sh;
          });
          RuntimeDirectory = "adguardhome-watchdog";
          RuntimeDirectoryPreserve = true;
          LogsDirectory = "adguardhome-watchdog";
          LogsDirectoryMode = "0700";
          UMask = "0077";
          TimeoutStartSec = "180s";
          NoNewPrivileges = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          PrivateTmp = true;
        };
      };

      systemd.timers.adguardhome-watchdog = {
        description = "Check AdGuard Home DNS every minute";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnBootSec = "2min";
          OnUnitInactiveSec = "1min";
          AccuracySec = "5s";
        };
      };
    };
  };
}
