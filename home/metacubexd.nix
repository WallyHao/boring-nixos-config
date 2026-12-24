{ config, lib, pkgs, ... }:
let
  proxy = import ../config/proxy.nix;
  theme = import ../config/theme.nix;
  c = theme.colors;
  manifest = pkgs.writeText "manifest.json" (builtins.toJSON {
    manifest_version = 3;
    name = "Boring MetaCubeXD";
    version = "1.0";
    content_scripts = [{
      matches = [ "http://${proxy.host}/ui/*" ];
      run_at = "document_start";
      js = [ "settings.js" ];
    }];
  });
  css = ''
    :root, [data-theme] {
      --color-base-100: #${c.base00} !important;
      --color-base-200: #${c.base01} !important;
      --color-base-300: #${c.selection} !important;
      --color-base-content: #${c.base05} !important;
      --color-primary: #${c.base0A} !important;
      --color-primary-content: #${c.base00} !important;
      --color-secondary: #${c.base0D} !important;
      --color-accent: #${c.base0C} !important;
      --color-info: #${c.base0C} !important;
      --color-success: #${c.base0B} !important;
      --color-error: #${c.base08} !important;
      --color-warning: #${c.base09} !important;
      --color-neutral: #${c.base02} !important;
      --color-neutral-content: #${c.base07} !important;
      --radius-box: 12px !important;
      --radius-field: 8px !important;
    }
    body, button, input, select, textarea {
      font-family: "${theme.font.family}", monospace !important;
    }
    .menu-active, .tab-active, [aria-current="page"] {
      background: #${c.selection} !important;
      color: #${c.base0A} !important;
    }
  '';
in
{
  # Only the dedicated browser profile loads this extension. The public UI
  # directory contains no credentials. SOPS renders the script in tmpfs.
  sops.templates."metacubexd.js".content = ''
    if (location.origin === "${proxy.dashboard}" && location.pathname.startsWith("/ui/")) {
      const endpoint = {
        id: "boring",
        url: location.origin,
        secret: "${config.sops.placeholder.mihomo-controller}"
      };
      localStorage.setItem("endpointList", JSON.stringify([endpoint]));
      localStorage.setItem("selectedEndpoint", endpoint.id);
      localStorage.setItem("onboardingDismissed", "true");
      localStorage.setItem("enableDataUsageTracking", "false");
      localStorage.setItem("theme", "dark");
      const style = document.createElement("style");
      style.textContent = ${builtins.toJSON css};
      document.documentElement.appendChild(style);
    }
  '';

  systemd.user.services.metacubexd = {
    Unit = {
      Description = "MetaCubeXD dashboard";
      After = [ "mihomo.service" ];
      BindsTo = [ "mihomo.service" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      UMask = "0077";
      LimitCORE = 0;
      RuntimeDirectory = "metacubexd";
      RuntimeDirectoryMode = "0700";
      ExecStartPre = [
        "${pkgs.coreutils}/bin/install -Dm600 ${manifest} %t/metacubexd/extension/manifest.json"
        "${pkgs.coreutils}/bin/install -m600 %t/secrets/rendered/metacubexd.js %t/metacubexd/extension/settings.js"
        "${pkgs.curl}/bin/curl -sS --retry 10 --retry-connrefused --retry-delay 1 --max-time 2 -o /dev/null ${proxy.dashboard}/ui/"
      ];
      ExecStart = lib.concatStringsSep " " [
        "${pkgs.chromium}/bin/chromium"
        "--user-data-dir=%t/metacubexd/profile"
        "--load-extension=%t/metacubexd/extension"
        "--no-first-run" "--no-default-browser-check" "--disable-background-networking"
        "--ozone-platform=wayland" "--force-dark-mode" "--lang=en-US"
        "--app=${proxy.dashboard}/ui/"
      ];
    };
  };
}
