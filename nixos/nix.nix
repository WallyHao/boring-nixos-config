{
  programs.nixos-cli = {
    enable = true;
    option-cache.enable = false;
    preserve-env = [ ];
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
