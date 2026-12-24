{ home-manager, preservation }:
{
  name = "boring-accounts";
  nodes.machine = { pkgs, ... }: {
    imports = [
      home-manager.nixosModules.home-manager
      preservation.nixosModules.default
      ../nixos/users.nix
      ../nixos/ssh.nix
      ../nixos/persistence.nix
    ];
    virtualisation = {
      diskImage = null;
      emptyDiskImages = [ 512 ];
      fileSystems."/persist" = {
        device = "/dev/vda";
        fsType = "btrfs";
        neededForBoot = true;
        autoFormat = true;
      };
    };
    system.stateVersion = "26.11";
    networking.useDHCP = false;
    environment.systemPackages = [ pkgs.expect ];
    environment.etc."check-login.exp".source = ./login.exp;
    programs.bash.promptInit = "PS1=BORING-PROMPT";
    users.users.root.hashedPasswordFile = null;
    users.users.wallyhao.initialPassword = "VM-only-A1!boring";
  };
  testScript = builtins.readFile ./accounts.py;
}
