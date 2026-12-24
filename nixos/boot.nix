{
  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "usb_storage"
    "uas"
    "sd_mod"
    "usbhid"
    "hid_generic"
    "nvme"
  ];
  boot.loader = {
    systemd-boot = {
      enable = true;
      configurationLimit = 5;
      editor = false;
    };

    timeout = 3;

    efi = {
      efiSysMountPoint = "/boot";
      canTouchEfiVariables = false;
    };
  };
}
