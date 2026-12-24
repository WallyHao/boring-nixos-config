{ pkgs, ... }:
{
  users.mutableUsers = true;
  services.userborn = {
    enable = true;
    passwordFilesLocation = "/var/lib/nixos";
    importLegacyState = false;
  };

  users.users.wallyhao = {
    isNormalUser = true;
    uid = 1000;
    extraGroups = [ "wheel" ];
  };

  security.pam.package = pkgs.pam.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./pam-unix-password-symlink.patch ];
  });

  security.sudo.wheelNeedsPassword = true;
}
