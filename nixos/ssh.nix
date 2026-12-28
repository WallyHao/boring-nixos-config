{ machine, ... }:
{
  services.openssh = {
    enable = true;
    openFirewall = true;
    hostKeys = [
      {
        path = "/persist/ssh/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PubkeyAuthentication = true;
      AuthenticationMethods = "publickey";
      AllowUsers = [ machine.username ];
      AllowAgentForwarding = false;
      X11Forwarding = false;
    };
  };
  users.users.${machine.username}.openssh.authorizedKeys.keyFiles = [ ./laptop.pub ];
  systemd.services.sshd-keygen.unitConfig.RequiresMountsFor = [ "/persist" ];

  # Advertise the address on the LAN without publishing the workstation or services.
  services.avahi = {
    enable = true;
    openFirewall = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
      publish-workstation = false;
    };
  };
}
