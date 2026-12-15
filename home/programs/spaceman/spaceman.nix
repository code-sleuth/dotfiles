{ config, pkgs, ... }:
let
  spaceman = "/Applications/Spaceman.app/Contents/MacOS/spaceman";
  profiles = "${config.home.homeDirectory}/dotfiles/spaceman";
  active = "${config.xdg.stateHome}/spaceman/config.toml";
  movedProfile = "${config.xdg.stateHome}/spaceman/moved-profile";
  pendingProfile = "${config.xdg.stateHome}/spaceman/pending-profile";
  profileSettle = 30;
  ultrawideDisplay = "LC49G95T";
  log = "${config.home.homeDirectory}/Library/Logs/spaceman-profile.log";
  workspaceState = "${config.home.homeDirectory}/Library/Application Support/Spaceman/workspace-state.json";
  arrangeBackup = "${config.xdg.stateHome}/spaceman/workspace-state.before-arrange.json";
  layouts = {
    ultrawide = {
      workspace = 1;
      columns = [
        [ "at.studio.AsideBrowser" "com.tinyspeck.slackmacgap" ]
        [ "dev.zed.Zed" ]
        [ "com.superlogical.rex" ]
        [ "app.zen-browser.zen" ]
      ];
    };
  };
  layoutsFile = pkgs.writeText "spaceman-layouts.json" (builtins.toJSON layouts);
  currentProfile = ''
    current_profile() {
      local displays
      displays=$("${spaceman}" displays) || return 1
      if jq -e --arg name "${ultrawideDisplay}" 'any(.[]; .name == $name)' <<<"$displays" >/dev/null; then
        echo ultrawide
      else
        echo laptop
      fi
    }
  '';
  selectProfile = pkgs.writeShellApplication {
    name = "spaceman-profile";
    runtimeInputs = [ pkgs.jq pkgs.coreutils ];
    text = ''
      ${currentProfile}

      if [[ ! -x "${spaceman}" ]]; then
        exit 0
      fi
      if [[ "$(/usr/sbin/ioreg -n Root -d1 -a | /usr/bin/plutil -extract IOConsoleLocked raw -o - -)" == true ]]; then
        rm -f "${pendingProfile}"
        exit 0
      fi

      profile=$(current_profile)

      target="${profiles}/$profile.toml"
      current=$(readlink "${active}" || true)
      pending=$(cat "${pendingProfile}" 2>/dev/null || true)
      if [[ "$current" == "$target" ]]; then
        if [[ -n "$pending" ]]; then
          rm -f "${pendingProfile}"
          echo "$(date -u +%FT%TZ) kept the $profile profile, the display change did not last ${toString profileSettle} s"
        fi
      else
        mkdir -p "$(dirname "${active}")"
        now=$(date +%s)
        if [[ "''${pending% *}" != "$profile" ]]; then
          echo "$profile $now" >"${pendingProfile}"
          echo "$(date -u +%FT%TZ) displays changed, switching to the $profile profile if it lasts ${toString profileSettle} s"
          exit 0
        fi
        if ((now - ''${pending#* } < ${toString profileSettle})); then
          exit 0
        fi
        rm -f "${pendingProfile}"
        ln -sfn "$target" "${active}.next"
        mv -fT "${active}.next" "${active}"
        touch "$target"
        echo "$(date -u +%FT%TZ) using the $profile profile"
      fi

      moved=$(cat "${movedProfile}" 2>/dev/null || true)
      if [[ "$moved" == "$profile" ]]; then
        exit 0
      fi

      status=$("${spaceman}" ctl status 2>/dev/null || true)
      if ! jq -e '.mode == "automatic"' <<<"$status" >/dev/null 2>&1; then
        exit 0
      fi

      SPACEMAN_CONFIG="$target" "${spaceman}" rules list --json \
        | jq -r '.rules[] | select(.action == "route" and .title == null and .title_contains == null) | "\(.bundle_id) \(.workspace)"' \
        | while read -r bundle workspace; do
            if [[ -z "$(lsappinfo find bundleid="$bundle")" ]]; then
              echo "$(date -u +%FT%TZ) skipped $bundle, it is not running"
              continue
            fi
            "${spaceman}" ctl move-app "$bundle" "$workspace" >/dev/null
            echo "$(date -u +%FT%TZ) moved $bundle to workspace $workspace"
          done
      echo "$profile" >"${movedProfile}"
    '';
  };
  arrange = pkgs.writeShellApplication {
    name = "spaceman-arrange";
    runtimeInputs = [ pkgs.jq pkgs.coreutils ];
    text = ''
      ${currentProfile}

      status_is() { "${spaceman}" ctl status 2>/dev/null | jq -e "$1" >/dev/null 2>&1; }
      agent_gone() { ! /usr/bin/pgrep -qf '/Applications/Spaceman.app/Contents/MacOS/spaceman-agent'; }
      wait_for() {
        local deadline=$((SECONDS + $1))
        shift
        until "$@"; do
          if ((SECONDS >= deadline)); then
            return 1
          fi
          sleep 0.5
        done
      }
      stage=tiling
      recover() {
        case $stage in
          paused)
            "${spaceman}" ctl resume >/dev/null 2>&1 || true
            ;;
          quitting)
            if wait_for 60 agent_gone; then
              /usr/bin/open -a /Applications/Spaceman.app
            else
              echo "Spaceman is still shutting down; open it once it exits" >&2
            fi
            ;;
        esac
      }

      if [[ ! -x "${spaceman}" ]]; then
        echo "Spaceman is not installed" >&2
        exit 1
      fi
      profile=$(current_profile)
      layout=$(jq -c --arg profile "$profile" '.[$profile] // empty' "${layoutsFile}")
      if [[ -z "$layout" ]]; then
        echo "no layout is declared for the $profile profile" >&2
        exit 1
      fi
      workspace=$(jq '.workspace' <<<"$layout")
      if ! status_is '.mode == "automatic"'; then
        echo "Spaceman is not tiling; resume it first" >&2
        exit 1
      fi

      jq -r '.columns[][]' <<<"$layout" | while read -r bundle; do
        if [[ -n "$(/usr/bin/lsappinfo find bundleid="$bundle")" ]]; then
          "${spaceman}" ctl move-app "$bundle" "$workspace" >/dev/null || echo "could not move $bundle to workspace $workspace"
        fi
      done
      wait_for 30 status_is '.busy | not' || true

      trap recover EXIT
      trap 'exit 130' INT TERM
      stage=paused
      "${spaceman}" ctl pause >/dev/null
      if ! wait_for 30 status_is '.mode == "paused" and (.busy | not)'; then
        echo "Spaceman did not pause" >&2
        exit 1
      fi
      stage=quitting
      "${spaceman}" ctl quit >/dev/null
      if ! wait_for 30 agent_gone; then
        echo "Spaceman did not quit within 30 s" >&2
        exit 1
      fi

      mkdir -p "$(dirname "${arrangeBackup}")"
      cp "${workspaceState}" "${arrangeBackup}"
      index=$((workspace - 1))
      bundles='{}'
      while read -r pid; do
        bundle=$(/usr/bin/lsappinfo info -only bundleid "$pid" | sed -n 's/.*bundleID="\(.*\)".*/\1/p')
        bundles=$(jq -c --arg pid "$pid" --arg bundle "$bundle" 'if $bundle == "" then . else .[$pid] = $bundle end' <<<"$bundles")
      done < <(jq -r --argjson index "$index" '.slots[$index][]? | .binding.app.pid // empty' "${workspaceState}" | sort -u)

      arranged=$(jq --argjson layout "$layout" --argjson bundles "$bundles" --argjson index "$index" '
        (.slots[$index] // error("workspace \($layout.workspace) has no saved tiles")) as $slots
        | ($slots | map({id, window: .binding.window_id, bundle: $bundles[(.binding.app.pid // "" | tostring)]})) as $tiles
        | [$layout.columns[] as $column
            | [$column[] as $bundle | $tiles | map(select(.bundle == $bundle)) | sort_by(.window) | .[].id]
            | select(length > 0)] as $columns
        | ($columns | add // []) as $placed
        | [$tiles[] | select(.id as $id | $placed | any(. == $id) | not)] as $extra
        | ($columns + ($extra | map([.id]))) as $all
        | if ($all | length) == 0 then error("workspace \($layout.workspace) has no tiles") else . end
        | {
            state: (
              .layouts[$index] = {root: {Split: {axis: "horizontal", auto_axis: false, children: [
                $all[] | if length == 1 then {weight: 1, node: {Leaf: .[0]}}
                  else {weight: 1, node: {Split: {axis: "vertical", auto_axis: false, children: map({weight: 1, node: {Leaf: .}})}}} end
              ]}}}
              | .slots[$index] |= map(.weight = 1)
            ),
            missing: [$layout.columns[][] as $bundle | select($tiles | all(.bundle != $bundle)) | $bundle],
            extra: [$extra[] | .bundle // "an unknown app"]
          }
      ' "${workspaceState}")
      jq '.state' <<<"$arranged" >"${workspaceState}.arranging"
      mv "${workspaceState}.arranging" "${workspaceState}"
      jq -r '.missing[] | "left out \(.): it has no tile on workspace '"$workspace"'"' <<<"$arranged"
      jq -r '.extra[] | "added \(.) as a column on the right: it is not in the layout"' <<<"$arranged"

      /usr/bin/open -a /Applications/Spaceman.app
      stage=reopened
      if ! wait_for 60 status_is '.mode == "automatic" and (.busy | not)'; then
        echo "Spaceman did not resume tiling; the previous state is in ${arrangeBackup}" >&2
        exit 1
      fi
      sleep 2
      "${spaceman}" ctl debug | jq -r --argjson bundles "$bundles" --argjson workspace "$workspace" '
        [.tiles[] | select(.workspace == $workspace)] | sort_by(.frame.x, .frame.y)[]
        | "\($bundles[.window.app.pid | tostring] // .window.app.pid) \(.frame.x),\(.frame.y) \(.frame.width)x\(.frame.height)"
      '
    '';
  };
in
{
  home.packages = [ arrange ];

  home.file."Library/Application Support/Spaceman/config.toml".source =
    config.lib.file.mkOutOfStoreSymlink active;

  launchd.agents.spaceman-profile = {
    enable = true;
    config = {
      ProgramArguments = [ "${selectProfile}/bin/spaceman-profile" ];
      StartInterval = 10;
      RunAtLoad = true;
      ProcessType = "Background";
      StandardOutPath = log;
      StandardErrorPath = log;
    };
  };
}
