{ config, lib, pkgs, ... }:
let
  proxy = import ../config/proxy.nix;
  controller = config.sops.placeholder.mihomo-controller;
  # Keep only ciphertext across boots. A changed SOPS file starts a new cache.
  cacheId = builtins.hashFile "sha256" ../secrets/mihomo.yaml;
  paths = ''
    set -eu
    umask 077
    export PATH=${lib.makeBinPath [ pkgs.coreutils pkgs.age pkgs.curl ]}
    live="$XDG_RUNTIME_DIR/mihomo/providers/subscription.yaml"
    cache="$HOME/.cache/boring-mihomo/${cacheId}.age"
  '';
  restore = pkgs.writeShellScript "mihomo-restore" (paths + ''
    test -s "$cache" || exit 0
    mkdir -p "$(dirname "$live")"
    tmp=$(mktemp "$live.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    if age -d -i "${config.sops.age.keyFile}" "$cache" > "$tmp" && test -s "$tmp"; then
      # Keep the original age of the download for Mihomo's update interval.
      touch -r "$cache" "$tmp"
      mv "$tmp" "$live"
    fi
  '');
  refresh = pkgs.writeShellScript "mihomo-refresh" (paths + ''
    if ! test -s "$live"; then
      # Never pass the controller token as a command argument or log the reply.
      printf 'Authorization: Bearer %s\n' "$(cat "$XDG_RUNTIME_DIR/secrets/mihomo-controller")" |
        curl -q --noproxy '*' -fs --max-time 25 --header @- -X PUT -o /dev/null \
          '${proxy.dashboard}/providers/proxies/Subscription'
      test -s "$live"
    fi
    test "$live" -nt "$cache" || exit 0
    mkdir -p "$(dirname "$cache")"
    tmp=$(mktemp "$cache.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    age -R ${../identities/recipient.txt} "$live" > "$tmp"
    touch -r "$live" "$tmp"
    mv "$tmp" "$cache"
  '');
  shared = ''
    mixed-port: ${toString proxy.mixedPort}
    allow-lan: false
    external-controller: ${proxy.controller}
    secret: "${controller}"
    dns:
      enable: true
      use-hosts: true
      default-nameserver:
        - 223.5.5.5
        - 119.29.29.29
      nameserver:
        - system
      # Subscription nodes use provider-internal hostnames resolved by its own DNS.
      nameserver-policy:
        +.v51124-3.qpon: tcp://39af9d0e2823915e8a8b160fbfdf9bcdb5b4720c.9fe06a.fyi:8080
        +.v51124-3a.qpon: tcp://39af9d0e2823915e8a8b160fbfdf9bcdb5b4720c.9fe06a.fyi:8080
    tun:
      enable: false
      stack: mixed
  '';
in
{
  imports = [ ./metacubexd.nix ];
  home.packages = [ pkgs.mihomo ];

  # Keep the API token out of the Nix store and the generated core profile in tmpfs.
  sops = {
    secrets.mihomo-controller = {
      sopsFile = ../secrets/mihomo.yaml;
      key = "controller";
    };
    secrets.mihomo-subscription = {
      sopsFile = ../secrets/mihomo.yaml;
      key = "subscription";
    };
    templates."mihomo-initial.yaml".content = shared + ''
      mode: rule
      log-level: warning
      profile:
        store-selected: false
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
          # Mihomo evaluates backtick-separated filters in order and removes duplicates.
          filter: '香港Y05\b`.*'
      rules:
        # SUSTech common systems, including Rain Classroom and the CAS callback.
        - DOMAIN-SUFFIX,sustech.edu.cn,DIRECT
        - DOMAIN,sustc.yuketang.cn,DIRECT
        - DOMAIN,www.rjmart.cn,DIRECT
        # WeChat File Transfer Assistant uses regional login and transfer hosts.
        - DOMAIN,filehelper.weixin.qq.com,DIRECT
        - DOMAIN,szfilehelper.weixin.qq.com,DIRECT
        - DOMAIN,cmfilehelper.weixin.qq.com,DIRECT
        - DOMAIN,wenjian.weixin.qq.com,DIRECT
        - DOMAIN,login.weixin.qq.com,DIRECT
        - DOMAIN,login.wx.qq.com,DIRECT
        - DOMAIN,login.wx2.qq.com,DIRECT
        - DOMAIN,login.wx8.qq.com,DIRECT
        - DOMAIN,file.wx.qq.com,DIRECT
        - DOMAIN,file.wx2.qq.com,DIRECT
        - DOMAIN,file.wx8.qq.com,DIRECT
        - DOMAIN,res.wx.qq.com,DIRECT
        - DOMAIN,res.wxqcloud.qq.com.cn,DIRECT
        - DOMAIN-SUFFIX,local,DIRECT
        - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve
        - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
        - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve
        - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve
        - MATCH,Proxy
    '';
  };

  systemd.user = {
    timers.mihomo-refresh = {
      Unit.PartOf = [ "mihomo.service" ];
      Install.WantedBy = [ "mihomo.service" ];
      Timer = {
        OnActiveSec = "20s";
        OnUnitInactiveSec = "30min";
        AccuracySec = "5s";
      };
    };

    services.mihomo-refresh = {
      Unit = {
        Description = "Retry missing Mihomo subscriptions and encrypt refreshed nodes";
        After = [ "mihomo.service" ];
        PartOf = [ "mihomo.service" ];
        Requisite = [ "mihomo.service" ];
      };
      Service = {
        Type = "oneshot";
        ExecStart = refresh;
        Restart = "on-failure";
        RestartSec = "2min";
        LimitCORE = 0;
        StandardOutput = "null";
        StandardError = "null";
      };
    };

    services.mihomo = {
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
        ExecStartPre = [
          "${pkgs.coreutils}/bin/install -m 0600 %t/secrets/rendered/mihomo-initial.yaml %t/mihomo/config.yaml"
          "${restore}"
        ];
        ExecStart = "${lib.getExe pkgs.mihomo} -d %t/mihomo -f %t/mihomo/config.yaml -ext-ui ${pkgs.metacubexd}";
        Restart = "on-failure";
        RestartSec = 3;
      };
    };
  };
}
