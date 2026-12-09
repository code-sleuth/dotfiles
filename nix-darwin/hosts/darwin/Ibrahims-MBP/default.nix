{ username, pkgs, ... }:
let
  keepGenerations = "14d";
  gcLog = "/var/log/nix-gc.log";
  collectGarbage = pkgs.writeShellApplication {
    name = "nix-gc";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      echo "$(date -u +%FT%TZ) deleting generations older than ${keepGenerations} and unreferenced store paths"
      NIX_REMOTE=daemon /nix/var/nix/profiles/default/bin/nix-collect-garbage --delete-older-than ${keepGenerations}
    '';
  };
in
{
  nix.enable = false;

  launchd.daemons.nix-gc.serviceConfig = {
    ProgramArguments = [ "${collectGarbage}/bin/nix-gc" ];
    StartCalendarInterval = [
      {
        Weekday = 1;
        Hour = 10;
        Minute = 0;
      }
    ];
    ProcessType = "Background";
    StandardOutPath = gcLog;
    StandardErrorPath = gcLog;
  };

  environment.systemPackages = with pkgs; [
    terraform
  ];

  home-manager.users.${username}.home.file.".config/git-identity".text = ''
    [user]
        email = dev.mbaziira@gmail.com
        signingkey = dev.mbaziira@gmail.com
  '';

  system.defaults = {
    WindowManager = {
      EnableStandardClickToShowDesktop = false;
      StandardHideDesktopIcons = false;
      HideDesktop = false;
      StageManagerHideWidgets = false;
      GloballyEnabled = false;
    };
  };
}
