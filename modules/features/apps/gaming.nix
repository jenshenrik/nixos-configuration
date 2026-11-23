{
  nixos.modules.gaming = { pkgs, ... }: let
    curseforge = pkgs.appimageTools.wrapType2 rec {
      pname = "curseforge";
      version = "1.325.0-41594";
      src = pkgs.fetchurl {
        url = "https://curseforge.overwolf.com/downloads/curseforge-latest-linux.AppImage";
        hash = "sha256-vJpsXJabVyp6Ge+NPRwoy7yNUtlsO5xG7I1MrqUW7zc=";
      };
      extraInstallCommands = let
        contents = pkgs.appimageTools.extractType2 { inherit pname version src; };
      in ''
        install -Dm644 ${contents}/curseforge.desktop $out/share/applications/curseforge.desktop
        substituteInPlace $out/share/applications/curseforge.desktop \
          --replace-fail "Exec=AppRun" "Exec=curseforge"
        install -Dm644 ${contents}/curseforge.png $out/share/icons/hicolor/256x256/apps/curseforge.png
      '';
      meta = {
        description = "Manage game mods and addons";
        homepage = "https://www.curseforge.com/download/app";
        license = pkgs.lib.licenses.unfree;
        platforms = [ "x86_64-linux" ];
        mainProgram = "curseforge";
      };
    };
  in {
    # Steam
    programs.steam = {
      enable = true;
      remotePlay.openFirewall = true;
      dedicatedServer.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;
    };

    # Game performance tools
    programs.gamemode.enable = true;
    users.users.jenshenrik.extraGroups = [ "gamemode" ];
    programs.gamescope.enable = true;

    # Useful gaming packages
    environment.systemPackages = with pkgs; [
      curseforge
      (faugus-launcher.overrideAttrs (old: {
        # Avoid mismatched runtime metadata from Steam's CDN until UMU is updated.
        makeWrapperArgs = (old.makeWrapperArgs or []) ++ [
          "--set UMU_RUNTIME_UPDATE 0"
        ];
      }))
      heroic
      mangohud
      goverlay
      protonup-qt
    ];
  };
}
