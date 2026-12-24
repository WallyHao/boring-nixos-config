{ pkgs, lib, ... }:
let
  session = "${pkgs.niri}/bin/niri-session";
  steamProxy = (import ../config/proxy.nix).steam;
in
{
  programs.niri = {
    enable = true;
    useNautilus = true;
  };
  environment.systemPackages = [ pkgs.nautilus ];
  xdg.portal.config.niri."org.freedesktop.impl.portal.FileChooser" = "gnome";
  services.gvfs.enable = true;
  services.gnome.gnome-keyring.enable = false;
  xdg.portal.config.niri."org.freedesktop.impl.portal.Secret" = lib.mkForce [ "none" ];
  programs.chromium = {
    enable = true;
    extraOpts.PasswordManagerEnabled = false;
  };
  programs.steam = {
    enable = true;
    package = pkgs.steam.override {
      extraEnv = {
        http_proxy = steamProxy.url;
        https_proxy = steamProxy.url;
        no_proxy = steamProxy.bypass;
      };
    };
  };
  nixpkgs.config.allowUnfreePackages = [ "steam" "steam-unwrapped" "steam-run" ];
  programs.dconf.enable = true;
  security.polkit.enable = true;
  security.pam.services.swaylock = { };
  services.greetd = {
    enable = true;
    useTextGreeter = true;
    restart = false;
    settings = {
      initial_session = {
        user = "wallyhao";
        command = session;
      };
      default_session.command = "${pkgs.greetd}/bin/agreety --cmd ${session}";
    };
  };
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend";
    HandleLidSwitchDocked = "suspend";
    HandleLidSwitchExternalPower = "suspend";
  };
  systemd.user.services.polkit-agent = {
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "niri.service" ];
    serviceConfig.ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
  };
}
