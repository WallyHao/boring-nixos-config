{ pkgs, ... }:
let
  inherit ((import ../config/proxy.nix).nix) url bypass;
  wrap =
    name: target:
    pkgs.writeShellScriptBin name ''
      export HTTP_PROXY='${url}' HTTPS_PROXY='${url}' NO_PROXY='${bypass}'
      export http_proxy='${url}' https_proxy='${url}' no_proxy='${bypass}'
      exec ${target} "$@"
    '';
in
{
  home.packages = [
    (wrap "nix" "/run/current-system/sw/bin/nix")
    (wrap "nixos" "/run/current-system/sw/bin/nixos")
  ];
}
