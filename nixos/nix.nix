{
  programs.nixos-cli = {
    enable = true;
    option-cache.enable = false;
    preserve-env = [
      "HTTP_PROXY"
      "HTTPS_PROXY"
      "NO_PROXY"
      "http_proxy"
      "https_proxy"
      "no_proxy"
    ];
    settings = {
      config_location = "/home/wallyhao/Workspace/boring-nixos-config#boring";
      apply.reexec_as_root = true;
      root.command = "sudo";
    };
  };

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
    max-jobs = 2;
    cores = 4;
  };
}
