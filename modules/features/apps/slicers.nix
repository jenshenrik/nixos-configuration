{
  nixos.modules.fabrication = { pkgs, ... }:

  let
    lycheeDesktop = pkgs.makeDesktopItem {
      name = "lychee-slicer";
      desktopName = "Lychee Slicer";
      exec = "${pkgs.lycheeslicer}/bin/lycheeslicer %u";
      mimeTypes = [ "x-scheme-handler/lycheeslicer" ];
      icon = "printer";
      comment = "All-in-one 3D slicer for Resin and Filament";
      categories = [ "Graphics" ];
    };
  in
  {
    xdg.mime.defaultApplications."x-scheme-handler/lycheeslicer" = "lychee-slicer.desktop";

    environment.systemPackages = [
      pkgs.prusa-slicer
      pkgs.orca-slicer
      pkgs.lycheeslicer
      lycheeDesktop
    ];
  };
}
