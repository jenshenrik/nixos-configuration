{ ... }:

{
  imports = [
    ./local-network.nix
    ./filebrowser-quantum.nix
    ./fluidd.nix
    ./adguardhome.nix
    ./adguardhome-watchdog.nix
    ./home-assistant.nix
    ./homepage.nix
    ./jellyfin.nix
    ./reverse-proxy.nix
    ./romm.nix
    ./spoolman.nix
    ./transmission.nix
    ./usenet.nix
    ./vpn-namespace.nix
  ];
}
