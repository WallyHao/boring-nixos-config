{ pkgs, ... }:
{
  nixpkgs.config.allowUnfreePackages = [ "nvidia-x11" ];
  hardware.nvidia = {
    open = true;
    nvidiaSettings = false;
    modesetting.enable = true;
  };

  # Both machines display through their integrated GPU.
  boot.initrd.kernelModules = [
    "i915"
    "amdgpu"
  ];
  boot.kernelModules = [ "nvidia_drm" ];
  services.xserver.videoDrivers = [
    "nvidia"
    "amdgpu"
    "modesetting"
  ];

  # The laptop uses i915 + RTX 4060, the desktop uses amdgpu + RTX 3090.
  # Only the integrated GPU claims this alias, regardless of enumeration order.
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="renderD[0-9]*", DRIVERS=="i915", SYMLINK+="dri/boring-render"
    SUBSYSTEM=="drm", KERNEL=="renderD[0-9]*", DRIVERS=="amdgpu", SYMLINK+="dri/boring-render"
  '';
  systemd.services.greetd.serviceConfig.ExecStartPre = [
    "-${pkgs.systemd}/bin/udevadm wait --timeout=10 /dev/dri/boring-render"
  ];
}
