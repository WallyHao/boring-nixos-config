{ pkgs, lib, machine, ... }:
let
  session = "${pkgs.niri}/bin/niri-session";
  steamProxy = (import ../config/proxy.nix).steam;
in
{
  programs = {
    niri = {
      enable = true;
      useNautilus = true;
    };
    chromium = {
      enable = true;
      extraOpts.PasswordManagerEnabled = false;
    };
    steam = {
      enable = true;
      package = lib.mkIf machine.personal (pkgs.steam.override {
        extraEnv = {
          http_proxy = steamProxy.url;
          https_proxy = steamProxy.url;
          no_proxy = steamProxy.bypass;
        };
      });
    };
    dconf.enable = true;
  };
  nixpkgs.config.allowUnfreePackages = [ "steam" "steam-unwrapped" "steam-run" ];

  environment.systemPackages = [ pkgs.nautilus ];
  xdg.portal.config.niri."org.freedesktop.impl.portal.FileChooser" = "gnome";
  xdg.portal.config.niri."org.freedesktop.impl.portal.Secret" = lib.mkForce [ "none" ];
  security.polkit.enable = true;
  security.pam.services.swaylock = { };

  services = {
    gvfs.enable = true;
    gnome.gnome-keyring.enable = false;
    greetd = {
      enable = true;
      useTextGreeter = true;
      restart = !machine.personal;
      settings = {
        initial_session = lib.mkIf machine.personal {
          user = machine.username;
          command = session;
        };
        default_session.command = "${pkgs.greetd}/bin/agreety --cmd ${session}";
      };
    };
    logind.settings.Login = {
      HandleLidSwitch = "suspend";
      HandleLidSwitchDocked = "suspend";
      HandleLidSwitchExternalPower = "suspend";
    };
  };

  systemd.user.services.polkit-agent = {
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "niri.service" ];
    serviceConfig.ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
  };
}
