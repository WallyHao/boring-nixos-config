let
  # These must be available before userborn reads or writes account state.
  accountState = [ "/var/lib/nixos" "/var/lib/userborn" ];
in
{
  preservation.enable = true;
  preservation.preserveAt."/persist" = {
    files = [
      {
        file = "/etc/machine-id";
        inInitrd = true;
      }
    ];
    directories = map (directory: { inherit directory; inInitrd = true; }) accountState ++ [
      {
        directory = "/var/lib/systemd";
        inInitrd = true;
      }
      {
        directory = "/etc/NetworkManager/system-connections";
        mode = "0700";
        configureParent = true;
      }
      {
        directory = "/var/lib/bluetooth";
        mode = "0700";
      }
      {
        directory = "/var/log/journal";
        group = "systemd-journal";
        mode = "2755";
      }
    ];
  };

  systemd = {
    suppressedSystemUnits = [ "systemd-machine-id-commit.service" ];

    # Keep the initrd mounts ahead of userborn and early tmpfiles in stage 2.
    mounts = map (path: {
      what = "/persist${path}";
      where = path;
      options = "bind";
      unitConfig.DefaultDependencies = false;
      before = [ "userborn.service" "umount.target" ];
      conflicts = [ "umount.target" ];
    }) accountState;

    units."persist.mount" = {
      overrideStrategy = "asDropin";
      text = ''
        [Unit]
        DefaultDependencies=no
        Before=umount.target
        Conflicts=umount.target
      '';
    };
    services.userborn.unitConfig.RequiresMountsFor = accountState;
  };
}
