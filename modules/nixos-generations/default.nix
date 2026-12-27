{ pkgs, ... }:
{
  environment.systemPackages = [
    (pkgs.writeShellScriptBin "nixos-generations-delete" ''
      #!/usr/bin/env bash
      set -euo pipefail

      profile="/nix/var/nix/profiles/system"

      if [ "$#" -ne 1 ]; then
        echo "Usage: nixos-generations-delete <generation|start-end>" >&2
        exit 2
      fi

      if [[ "$1" =~ ^([0-9]+)-([0-9]+)$ ]]; then
        start="''${BASH_REMATCH[1]}"
        end="''${BASH_REMATCH[2]}"
        start=$((10#$start))
        end=$((10#$end))

        if (( start > end )); then
          echo "Invalid range: start generation must not exceed end generation." >&2
          exit 2
        fi

        if ! listing="$(nix-env --profile "$profile" --list-generations)"; then
          echo "Could not list system generations. Run this command with sufficient privileges." >&2
          exit 1
        fi

        generations=()
        while read -r generation date time rest; do
          [[ "$generation" =~ ^[0-9]+$ ]] || continue
          number=$((10#$generation))
          (( number >= start && number <= end )) || continue

          if [[ "$rest" == *current* ]]; then
            echo "Range includes current system generation $generation; refusing to delete it." >&2
            exit 1
          fi
          generations+=("$generation")
        done <<< "$listing"

        if [ ''${#generations[@]} -eq 0 ]; then
          echo "No system generations found in range $start-$end." >&2
          exit 1
        fi

        exec nix-env --profile "$profile" --delete-generations "''${generations[@]}"
      fi

      exec nix-env --profile "$profile" --delete-generations "$1"
    '')

    (pkgs.writeShellScriptBin "nixos-generations-list" ''
      #!/usr/bin/env bash
      if [ -n "$SUDO_USER" ]; then
        user_home="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
      else
        user_home="$HOME"
      fi

      flake="$user_home/git/nixos-flake"

      printf '%-4s %-19s %-12s %-2s %s\n' \
        "GEN" "DATE" "REVISION" "" "COMMIT MESSAGE"
      printf '%-4s %-19s %-12s %-2s %s\n' \
        "----" "-------------------" "------------" "--" "------------------------------"

      sudo nixos-rebuild list-generations |
      while read -r gen date time rest; do
        [[ "$gen" =~ ^[0-9]+ ]] || continue

        revision="$(printf '%s\n' "$rest" | grep -oE '[0-9a-f]{40}(-dirty)?' | head -1)"

        if [[ "$revision" == *-dirty ]]; then
          dirty="D"
          revision="''${revision%-dirty}"
        else
          dirty=""
        fi

        short="''${revision:0:12}"

        message="$(
          git -C "$flake" log -1 --format='%s' "$revision" 2>/dev/null ||
          printf '%s' "-"
        )"

        printf '%-4s %-19s %-12s %-2s %s\n' \
          "$gen" "$date $time" "$short" "$dirty" "$message"
      done
      nixos-generations-type
    '')

    (pkgs.writeShellScriptBin "nixos-generations-delete-dirty" ''
      #!/usr/bin/env bash

      set -euo pipefail

      profile="/nix/var/nix/profiles/system"

      # Identify the current generation so it is never deleted.
      current="$(readlink "$profile")"
      current="''${current#system-}"
      current="''${current%-link}"

      echo "Current generation: $current"
      echo

      # List generations; request elevation only when needed.
      if [ "$EUID" -eq 0 ]; then
        listing="$(nixos-rebuild list-generations)"
      else
        listing="$(sudo nixos-rebuild list-generations)"
      fi

      generations=()
      while read -r gen date time rest; do
        [[ "$gen" =~ ^[0-9]+$ ]] || continue

        # Never delete the current generation.
        [[ "$gen" == "$current" ]] && continue

        # Only consider generations marked dirty.
        [[ "$rest" == *-dirty* ]] || continue

        generations+=("$gen")
        echo "Dirty generation: $gen ($date $time)"
      done <<< "$listing"

      if [ ''${#generations[@]} -eq 0 ]; then
        echo "No dirty generations to delete."
        exit 0
      fi

      echo "Deleting all listed dirty generations without confirmation."
      if [ "$EUID" -eq 0 ]; then
        nix-env --profile "$profile" --delete-generations "''${generations[@]}"
      else
        sudo nix-env --profile "$profile" --delete-generations "''${generations[@]}"
      fi
    '')

    (pkgs.writeShellScriptBin "nixos-generations-type" ''
      #!/usr/bin/env bash

      current=$(readlink -f /run/current-system)
      booted=$(readlink -f /run/booted-system)
      default=$(readlink -f /nix/var/nix/profiles/system)
      booted_found=false

      for link in /nix/var/nix/profiles/system-*-link; do
        [ -e "$link" ] || continue
        [ "$(readlink -f "$link")" = "$booted" ] && booted_found=true
      done

      for link in /nix/var/nix/profiles/system-*-link; do
        [ -e "$link" ] || continue
        target=$(readlink -f "$link")
        gen=''${link##*system-}
        gen=''${gen%-link}

        markers=""
        [ "$target" = "$current" ] && markers+=" CURRENT"
        [ "$target" = "$booted" ] && markers+=" BOOTED"
        [ "$target" = "$default" ] && markers+=" DEFAULT"

        [ -n "$markers" ] || continue
        printf "%-6s %s%s\n" "$gen" "$(stat -c '%y' "$link" | cut -d. -f1)" "$markers"
      done | sort -n

      [ "$booted_found" = true ] || echo "BOOTED has been removed"
    '')
  ];
}
