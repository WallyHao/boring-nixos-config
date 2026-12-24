{ config, lib, pkgs, ... }:
let
  proxy = import ../config/proxy.nix;
  controller = config.sops.placeholder.mihomo-controller;
  shared = ''
    mixed-port: ${toString proxy.mixedPort}
    allow-lan: false
    external-controller: ${proxy.controller}
    secret: "${controller}"
    tun:
      enable: false
      stack: mixed
  '';
in
{
  imports = [ ./metacubexd.nix ];
  home.packages = [ pkgs.mihomo ];

  # Keep the API token out of the Nix store and the generated core profile in tmpfs.
  sops.secrets.mihomo-controller = {
    sopsFile = ../secrets/mihomo.yaml;
    key = "controller";
  };
  sops.secrets.mihomo-subscription = {
    sopsFile = ../secrets/mihomo.yaml;
    key = "subscription";
  };
  sops.templates."mihomo-initial.yaml".content = shared + ''
    mode: rule
    log-level: warning
    proxy-providers:
      Subscription:
        type: http
        url: '${config.sops.placeholder.mihomo-subscription}'
        path: ./providers/subscription.yaml
        interval: 86400
    proxy-groups:
      - name: Proxy
        type: select
        use: [Subscription]
    rules:
      - DOMAIN-SUFFIX,local,DIRECT
      - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve
      - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
      - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve
      - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve
      - MATCH,Proxy
  '';

  systemd.user.services.mihomo = {
    Unit = {
      Description = "Mihomo local proxy and dashboard API";
      After = [ "sops-nix.service" ];
      PartOf = [ "sops-nix.service" ];
      ConditionPathExists = "%t/secrets/rendered/mihomo-initial.yaml";
    };
    Install.WantedBy = [ "sops-nix.service" ];
    Service = {
      RuntimeDirectory = "mihomo";
      RuntimeDirectoryMode = "0700";
      UMask = "0077";
      LimitCORE = 0;
      # Provider errors can include private URLs.
      StandardOutput = "null";
      StandardError = "null";
      NoNewPrivileges = true;
      ExecStartPre = "${pkgs.coreutils}/bin/install -m 0600 %t/secrets/rendered/mihomo-initial.yaml %t/mihomo/config.yaml";
      ExecStart = "${lib.getExe pkgs.mihomo} -d %t/mihomo -f %t/mihomo/config.yaml -ext-ui ${pkgs.metacubexd}";
      Restart = "on-failure";
      RestartSec = 3;
    };
  };
}
