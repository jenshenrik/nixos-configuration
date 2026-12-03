{ config, ... }:

let
  domain = config.localNetwork.domain;
in
{
  nixos.modules.usenet = { config, lib, pkgs, ... }:
    let
      mediaGroup = "media";
      downloadDir = "/mnt/data/usenet";
      mediaDir = config.myModules.features.services.jellyfin.mediaDir;
      frontends = {
        sabnzbd = {
          name = "SABnzbd";
          port = config.services.sabnzbd.settings.misc.port;
          description = "Usenet downloads";
          order = 40;
        };
        sonarr = {
          name = "Sonarr";
          port = config.services.sonarr.settings.server.port;
          description = "TV series";
          order = 50;
        };
        radarr = {
          name = "Radarr";
          port = config.services.radarr.settings.server.port;
          description = "Movies";
          order = 60;
        };
        prowlarr = {
          name = "Prowlarr";
          port = config.services.prowlarr.settings.server.port;
          description = "Usenet and torrent indexers";
          order = 70;
        };
      };
    in
    {
      users.groups.${mediaGroup} = { };

      services = {
        sabnzbd = {
          enable = true;
          group = mediaGroup;
          # Keep provider credentials and API keys entered through the web UI.
          allowConfigWrite = true;
          settings = {
            misc = {
              host = "127.0.0.1";
              port = 8080;
              host_whitelist = "sabnzbd.${domain}";
              download_dir = "${downloadDir}/incomplete";
              complete_dir = "${downloadDir}/complete";
              permissions = "775";
            };
            categories = {
              tv = { name = "tv"; dir = "tv"; pp = 3; };
              movies = { name = "movies"; dir = "movies"; pp = 3; };
            };
          };
        };
        sonarr = {
          enable = true;
          group = mediaGroup;
          settings.server.bindaddress = "127.0.0.1";
        };
        radarr = {
          enable = true;
          group = mediaGroup;
          settings.server.bindaddress = "127.0.0.1";
        };
        prowlarr = {
          enable = true;
          settings.server.bindaddress = "127.0.0.1";
        };
      };

      # Create data directories only after the actual data disk is mounted.
      # A separate unit avoids creating them on the root disk through tmpfiles
      # when the host's nofail /mnt/data mount is unavailable.
      systemd.services = lib.genAttrs [ "sabnzbd" "sonarr" "radarr" ] (_: {
        requires = [ "usenet-directories.service" ];
        after = [ "usenet-directories.service" ];
        unitConfig = {
          RequiresMountsFor = [ "/mnt/data" ];
          ConditionPathIsMountPoint = "/mnt/data";
        };
        serviceConfig.UMask = lib.mkForce "0002";
      }) // {
        usenet-directories = {
          description = "Create shared Usenet download and media directories";
          unitConfig = {
            RequiresMountsFor = [ "/mnt/data" ];
            ConditionPathIsMountPoint = "/mnt/data";
          };
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            install -d -m 2775 -o root -g ${mediaGroup} ${lib.escapeShellArg downloadDir}
            install -d -m 2775 -o sabnzbd -g ${mediaGroup} \
              ${lib.escapeShellArg "${downloadDir}/incomplete"} \
              ${lib.escapeShellArg "${downloadDir}/complete"} \
              ${lib.escapeShellArg "${downloadDir}/complete/tv"} \
              ${lib.escapeShellArg "${downloadDir}/complete/movies"}
            install -d -m 2775 -o jellyfin -g ${mediaGroup} ${lib.escapeShellArg mediaDir}
            install -d -m 2775 -o sonarr -g ${mediaGroup} ${lib.escapeShellArg "${mediaDir}/tv"}
            install -d -m 2775 -o radarr -g ${mediaGroup} ${lib.escapeShellArg "${mediaDir}/movies"}
          '';
          path = [ pkgs.coreutils ];
        };
      };

      myModules.features.services = {
        reverseProxy.routes = lib.mapAttrs (_: service: "127.0.0.1:${toString service.port}") frontends;
        homepage.entries = lib.mapAttrs (name: service: {
          group = "Downloads";
          inherit (service) order;
          item.${service.name} = {
            icon = "${name}.png";
            href = config.myModules.features.services.reverseProxy.hostnames.${name};
            inherit (service) description;
          };
        }) frontends;
      };
    };
}
