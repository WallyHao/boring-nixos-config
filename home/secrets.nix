{ config, lib, pkgs, render, ... }:
let
  wifi = "7bef643d-fa4a-441d-8157-8f8f2cbd99fe";
  nmcli = "${pkgs.networkmanager}/bin/nmcli";
  hasNetwork = builtins.pathExists ../secrets/network.yaml;
  prompt = pkgs.callPackage ../pkgs/age-prompt.nix { inherit render; };
  unlock = pkgs.writeShellScript "age-unlock" ''
    set -euo pipefail
    umask 077
    ulimit -c 0
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.systemd
        pkgs.gnugrep
      ]
    }
    cd "$HOME/.config/sops/age"
    if grep -q '^/swap/swapfile ' /proc/swaps; then
      echo 'Unencrypted disk swap is active. Reboot into the new generation before unlocking.'
      read -r
      exit 1
    fi
    dir="$XDG_RUNTIME_DIR/age"
    mkdir -p "$dir"
    chmod 700 "$dir"
    tmp=$(mktemp "$dir/identity.XXXXXXXX")
    trap 'rm -f "$tmp"' EXIT
    echo 'ଘ(੭ˊ꒳ˋ)੭✧  Unlock secrets  ·  Ctrl+C to skip'
    ${prompt}/libexec/age-prompt > "$tmp" || {
      status=$?
      if [ "$status" -eq 130 ]; then exit 0; fi
      echo 'Unlock failed. Press Enter to close.'
      read -r
      exit 1
    }
    mv "$tmp" "$dir/keys.txt"
    if ! systemctl --user restart sops-nix.service; then
      rm -f "$dir/keys.txt"
      echo 'Decryption failed. Check systemctl --user status sops-nix.service'
      read -r
      exit 1
    fi
  '';
  connect = pkgs.writeShellScript "wifi-after-unlock" ''
    set -eu
    # Leave existing connections alone, including the wired SSH connection.
    if ${nmcli} -t -f TYPE connection show --active | ${pkgs.gnugrep}/bin/grep -qx 802-11-wireless; then
      exit 0
    fi
    ${nmcli} connection show uuid ${wifi} >/dev/null 2>&1 || exit 0
    exec ${nmcli} --wait 35 connection up uuid ${wifi} passwd-file "$XDG_RUNTIME_DIR/secrets/wifi"
  '';
in
{
  home.sessionVariables = {
    SOPS_AGE_KEY_FILE = config.sops.age.keyFile;
    SOPS_EDITOR = "nvim -u NONE -i NONE -n -c 'set noswapfile noundofile nobackup nowritebackup'";
  };

  sops = {
    age.keyFile = "/run/user/${toString config.home.uid}/age/keys.txt";
    defaultSymlinkPath = "%r/secrets";
    defaultSecretsMountPoint = "%r/secrets.d";
    secrets.verification = {
      sopsFile = ../secrets/services.yaml;
      mode = "0400";
    };
    secrets.wifi = lib.mkIf hasNetwork {
      sopsFile = ../secrets/network.yaml;
      mode = "0400";
    };
  };

  systemd.user.services = {
    age-unlock = {
      Unit = {
        Description = "Unlock age identity in Foot";
        After = [ "niri.service" ];
        ConditionPathExists = "%h/.config/sops/age/keys.txt.age";
        # Match Waybar. Either missing file must allow a new unlock.
        ConditionFileNotEmpty = [ "|!%t/age/keys.txt" "|!%t/secrets/verification" ];
      };
      Service = {
        Type = "simple";
        UMask = "0077";
        LimitCORE = 0;
        ExecStart = "${pkgs.foot}/bin/foot --app-id=boring-secrets --title=Unlock ${unlock}";
      };
    };
    sops-nix = {
      Install.WantedBy = lib.mkForce [ ];
      Unit.ConditionPathExists = "%t/age/keys.txt";
      Service = {
        UMask = "0077";
        LimitCORE = 0;
        RemainAfterExit = true;
        ExecStartPost = [
          "-${pkgs.systemd}/bin/systemctl --user kill --kill-whom=main --signal=RTMIN+8 waybar.service"
        ] ++ lib.optional hasNetwork "-${pkgs.systemd}/bin/systemctl --user --no-block start wifi-after-unlock.service";
      };
    };
    wifi-after-unlock = lib.mkIf hasNetwork {
      Unit = {
        Description = "Connect saved Wi-Fi after secrets are available";
        After = [ "sops-nix.service" ];
        ConditionPathExists = "%t/secrets/wifi";
      };
      Service = {
        Type = "oneshot";
        ExecStart = connect;
        LimitCORE = 0;
      };
    };
  };
}
