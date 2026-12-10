{ config, pkgs, ... }:
let
  projects = "${config.home.homeDirectory}/Developer";
  log = "${config.home.homeDirectory}/Library/Logs/turbo-cache-trim.log";
  keepDays = 7;
  trim = pkgs.writeShellApplication {
    name = "turbo-cache-trim";
    runtimeInputs = [ pkgs.findutils pkgs.coreutils ];
    text = ''
      shopt -s lastpipe
      failed=0
      find "${projects}" \( -name node_modules -o -name .git \) -prune -o -type d -path '*/.turbo/cache' -print0 -prune |
        while IFS= read -r -d "" cache; do
          if removed=$(find "$cache" -ignore_readdir_race -type f -mtime +${toString keepDays} -delete -print | wc -l); then
            echo "$(date -u +%FT%TZ) removed $removed files written more than ${toString keepDays} days ago from $cache"
          else
            echo "$(date -u +%FT%TZ) removed $removed files from $cache, then stopped on the error above"
            failed=1
          fi
        done
      exit "$failed"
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
