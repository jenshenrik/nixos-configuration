{
  nixos.modules.filebrowser-quantum = { config, lib, pkgs, ... }:
    let
      port = 8086;
      settings = (pkgs.formats.yaml { }).generate "filebrowser-quantum.yaml" {
        server = {
          listen = "127.0.0.1";
          inherit port;
          database = "/var/lib/filebrowser-quantum/database.db";
          cacheDir = "/var/lib/filebrowser-quantum/cache";
          sources = [
            {
              path = "/mnt/data";
              name = "Files";
            }
          ];
        };
        auth.methods = {
          noauth = false;
          password = {
            enabled = true;
            signup = false;
          };
        };
        userDefaults.listing.deleteAfterArchive = false;
      };
    in
    {
      users.groups.filebrowser-quantum = { };
      users.users.filebrowser-quantum = {
        isSystemUser = true;
        group = "filebrowser-quantum";
      };

      systemd.services.filebrowser-quantum = {
        description = "FileBrowser Quantum";
        wantedBy = [ "multi-user.target" ];
        after = [ "network.target" ];
        unitConfig = {
          RequiresMountsFor = [ "/mnt/data" ];
          ConditionPathIsMountPoint = "/mnt/data";
        };
        environment.FILEBROWSER_CONFIG = settings;
        serviceConfig = {
          User = "filebrowser-quantum";
          Group = "filebrowser-quantum";
          StateDirectory = "filebrowser-quantum";
          StateDirectoryMode = "0700";
          WorkingDirectory = "/var/lib/filebrowser-quantum";
          UMask = "0077";
          Restart = "on-failure";
          RestartSec = 5;
          NoNewPrivileges = true;
          PrivateTmp = true;
          ProtectHome = true;
          ProtectSystem = "strict";
          ReadWritePaths = [ "/mnt/data" ];
        };
        script = ''
          # Only supply the bootstrap password for a new database; otherwise it
          # would overwrite password changes made through the UI on every start.
          if [ ! -s database.db ]; then
            if [ ! -s initial-admin-password ]; then
              ${pkgs.openssl}/bin/openssl rand -hex 24 > initial-admin-password
            fi
            read -r FILEBROWSER_ADMIN_PASSWORD < initial-admin-password
            export FILEBROWSER_ADMIN_PASSWORD
          fi
          exec ${lib.getExe pkgs.filebrowser-quantum}
        '';
      };

      myModules.features.services.reverseProxy.routes.files = "127.0.0.1:${toString port}";
      myModules.features.services.homepage.entries.filebrowser-quantum = {
        group = "Home";
        order = 30;
        item."FileBrowser Quantum" = {
          icon = "filebrowser.png";
          href = config.myModules.features.services.reverseProxy.hostnames.files;
          description = "Private file storage";
        };
      };
    };
}
