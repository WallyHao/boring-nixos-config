# Opt in per application. Chromium and CLI clients use different bypass syntax.
let
  host = "127.0.0.1";
  mixedPort = 7890;
  controllerPort = 9090;
  controller = "${host}:${toString controllerPort}";
  url = "http://${host}:${toString mixedPort}";
  cli = {
    inherit url;
    bypass = "localhost,${host},::1";
  };
in
{
  inherit host mixedPort controller;
  dashboard = "http://${controller}";
  chromium = {
    inherit url;
    bypass = "<local>;localhost;*.localhost;*.local;*.home.arpa;127.0.0.0/8;10.0.0.0/8;172.16.0.0/12;192.168.0.0/16;169.254.0.0/16;[::1];fc00::/7;fe80::/10";
  };
  codex = cli;
  omp = cli;
  nix = cli;
  steam = {
    inherit url;
    bypass = "localhost,${host},::1,steamcontent.com,steamserver.net";
  };
}
