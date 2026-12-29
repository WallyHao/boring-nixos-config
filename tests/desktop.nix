{ home-manager, homeModules, sops-nix, agents, rscode }:
{
  name = "boring-desktop";
  # The desktop module sets a narrow license allowlist for Steam.
  node.pkgsReadOnly = false;
  nodes.machine = { pkgs, ... }: {
    _module.args.machine = import ../hosts/boring/machine.nix;
    imports = [
      home-manager.nixosModules.home-manager
      ../nixos/desktop.nix
      ../nixos/terminal.nix
      ../nixos/input.nix
      ../nixos/fonts.nix
      ../nixos/networking.nix
    ];
    virtualisation = {
      memorySize = 4096;
      cores = 4;
    };
    hardware.graphics.enable = true;
    # niri rejects software DRM renderers. Use a nested Wayland display only in the VM.
    systemd.user.services.weston = {
      serviceConfig = {
        Type = "notify";
        ExecStart = "${pkgs.weston}/bin/weston --backend=headless --renderer=pixman --socket=virtual-display --width=1600 --height=900 --modules=systemd-notify.so";
      };
    };
    systemd.user.services.niri = {
      requires = [ "weston.service" ];
      after = [ "weston.service" ];
      environment.WAYLAND_DISPLAY = "virtual-display";
      # v26.04 preserves the parent display in --session mode only with this flag.
      environment.WSL_DISTRO_NAME = "nested-test";
    };
    services.pipewire.enable = true;
    security.rtkit.enable = true;
    users.users.wallyhao = {
      uid = 1000;
      isNormalUser = true;
      initialPassword = "test-only";
    };
    home-manager = {
      sharedModules = homeModules ++ [ sops-nix.homeManagerModules.sops ];
      extraSpecialArgs = { inherit agents rscode; personal = true; };
      users.wallyhao = import ../home/home.nix;
    };
    environment.sessionVariables.LIBGL_ALWAYS_SOFTWARE = "1";
    system.stateVersion = "26.11";
  };
  testScript = builtins.readFile ./desktop.py;
}
