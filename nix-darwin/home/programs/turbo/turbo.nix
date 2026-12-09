{ config, pkgs, ... }:
let
  projects = "${config.home.homeDirectory}/Developer";
  log = "${config.home.homeDirectory}/Library/Logs/turbo-cache-trim.log";
  keepDays = 7;
  trim = pkgs.writeShellApplication {
    name = "turbo-cache-trim";
    runtimeInputs = [ pkgs.findutils pkgs.coreutils ];
    text = ''
      find "${projects}" \( -name node_modules -o -name .git \) -prune -o -type d -path '*/.turbo/cache' -print -prune |
        while read -r cache; do
          removed=$(find "$cache" -ignore_readdir_race -type f -mtime +${toString keepDays} -print -delete | wc -l)
          echo "$(date -u +%FT%TZ) removed $removed files written more than ${toString keepDays} days ago from $cache"
        done
    '';
  };
in
{
  launchd.agents.turbo-cache-trim = {
    enable = true;
    config = {
      ProgramArguments = [ "${trim}/bin/turbo-cache-trim" ];
      StartCalendarInterval = [
        {
          Weekday = 1;
          Hour = 10;
          Minute = 0;
        }
      ];
      ProcessType = "Background";
      StandardOutPath = log;
      StandardErrorPath = log;
    };
  };
}
