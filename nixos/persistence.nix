{
  preservation.enable = true;
  preservation.preserveAt."/persist" = {
    files = [
      {
        file = "/etc/machine-id";
        inInitrd = true;
      }
    ];
    directories = [
      {
        directory = "/var/lib/nixos";
        inInitrd = true;
      }
      {
        directory = "/var/lib/userborn";
        inInitrd = true;
      }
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

  systemd.suppressedSystemUnits = [ "systemd-machine-id-commit.service" ];

  # Keep the initrd mounts ahead of userborn and early tmpfiles in stage 2.
  systemd.mounts =
    map
      (path: {
        what = "/persist${path}";
        where = path;
        options = "bind";
        unitConfig.DefaultDependencies = false;
        before = [
          "userborn.service"
          "umount.target"
        ];
        conflicts = [ "umount.target" ];
      })
      [
        "/var/lib/nixos"
        "/var/lib/userborn"
      ];

  systemd.units."persist.mount" = {
    overrideStrategy = "asDropin";
    text = ''
      [Unit]
      DefaultDependencies=no
      Before=umount.target
      Conflicts=umount.target
    '';
  };

  systemd.services.userborn.unitConfig.RequiresMountsFor = [
    "/var/lib/nixos"
    "/var/lib/userborn"
  ];
}
