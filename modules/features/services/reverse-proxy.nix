{ config, ... }:

let
  domain = config.localNetwork.domain;
in
{
  nixos.modules.server-web = { config, lib, ... }:

  let
    cfg = config.myModules.features.services.reverseProxy;

    routes = cfg.routes;
    hostname = name: if name == "" then domain else "${name}.${domain}";
  in
  {
    options.myModules.features.services.reverseProxy = {
      routes = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        default = { };
        description = "Service-contributed proxy names and upstream host:port addresses. An empty name serves the root domain.";
      };

      openFirewall = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Open port 80 in the firewall.";
      };

      hostnames = lib.mkOption {
        type = lib.types.attrsOf lib.types.str;
        readOnly = true;
        default = lib.mapAttrs (name: _: "http://${hostname name}") routes;
        description = "Generated URL per service name (used by Homepage links).";
      };
    };

    config = {
      services.caddy = {
        enable = true;
        # Plain HTTP only: local names can't get public certificates, and the
        # explicit http:// prefix stops Caddy from trying.
        virtualHosts = lib.mapAttrs' (name: upstream:
          lib.nameValuePair "http://${hostname name}" {
            extraConfig = "reverse_proxy ${upstream}";
          }) routes;
      };

      networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ 80 ];
    };
  };
}
