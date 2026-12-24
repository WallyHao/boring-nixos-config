{ pkgs, ... }:
{
  nixpkgs.hostPlatform = "x86_64-linux";
  nixpkgs.config.allowUnfreePackages = [ "nvidia-x11" ];

  hardware = {
    enableRedistributableFirmware = true;
    cpu.intel.updateMicrocode = true;
    cpu.amd.updateMicrocode = true;
    graphics.enable = true;

    nvidia = {
      open = true;
      nvidiaSettings = false;
      modesetting.enable = true;
    };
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

  # Huginn has i915 + RTX 4060. Mjolnir has amdgpu + RTX 3090.
  # Only the integrated GPU claims this alias, regardless of enumeration order.
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="renderD[0-9]*", DRIVERS=="i915", SYMLINK+="dri/boring-render"
    SUBSYSTEM=="drm", KERNEL=="renderD[0-9]*", DRIVERS=="amdgpu", SYMLINK+="dri/boring-render"
  '';
  systemd.services.greetd.serviceConfig.ExecStartPre = [
    "-${pkgs.systemd}/bin/udevadm wait --timeout=10 /dev/dri/boring-render"
  ];

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };
}
