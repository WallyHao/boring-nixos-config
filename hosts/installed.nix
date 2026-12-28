{ lib, machine, ... }:
{
  imports = lib.optional machine.personal ./boring/hardware.nix;
  # The root is tmpfs. Keep the editable system flake on the persistent volume.
  programs.nixos-cli.settings.config_location = "/persist/boring#${machine.hostname}";
  boot.initrd.availableKernelModules = [ "ahci" "virtio_pci" "virtio_blk" "virtio_scsi" "sdhci_pci" ];
}
