{ pkgs, lib, ... }:
let
  proxy = import ../config/proxy.nix;
  wrap =
    name: target:
    pkgs.writeShellScriptBin name ''
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") (proxy.env proxy.nix))}
      exec ${target} "$@"
    '';
in
{
  home.packages = [
    (wrap "nix" "/run/current-system/sw/bin/nix")
    (wrap "nixos" "/run/current-system/sw/bin/nixos")
  ];
}
