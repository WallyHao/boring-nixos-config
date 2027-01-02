{ config, lib, personal, ... }:
let
  session = {
    inherit (config.home.sessionVariables) GH_CONFIG_DIR SOPS_AGE_KEY_FILE SOPS_EDITOR;
  };
  render = import ../config/render.nix { inherit lib personal; };
in
{
  imports = [
    ./packages.nix
    ./terminal.nix
    ./input.nix
    ./chatgpt.nix
    ./omp.nix
    ./rscode.nix
    ./zathura.nix
    ./appearance.nix
    ./chromium.nix
    ./desktop.nix
  ] ++ lib.optionals personal [
    ./codex-shared.nix
    ./nix.nix
    ./mihomo.nix
    ./secrets.nix
    ./github.nix
    ./qq-mail.nix
  ];

  # All templates use the same installation profile, including package builds.
  _module.args.render = render;
  # Foot, SSH shells and desktop services get paths only. No global GH_TOKEN.
  systemd.user.sessionVariables = lib.mkIf personal session;

  home = {
    stateVersion = "26.11";
    sessionPath = lib.optionals personal [ "${config.home.homeDirectory}/.local/bin" ];
    file.".zshenv" = lib.mkIf personal {
      text = lib.concatStringsSep "\n"
        (lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") session);
    };
  };

  xdg.enable = true;
}
