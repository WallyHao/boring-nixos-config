{
  description = "boring-nixos-config";

  inputs = {
    rscode = {
      url = "github:rokartur/rscode";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-cli = {
      url = "https://github.com/nix-community/nixos-cli/archive/c271826e6cc755268b56269837e05c0ff9de5101.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    preservation.url = "github:nix-community/preservation";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      rscode,
      nixpkgs,
      disko,
      preservation,
      home-manager,
      sops-nix,
      nixos-cli,
      ...
    }:
    {

      checks.x86_64-linux.portable = import ./tests/portable.nix {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        system = self.nixosConfigurations.boring.config.system.build.toplevel;
      };

      checks.x86_64-linux.desktop = nixpkgs.legacyPackages.x86_64-linux.testers.runNixOSTest (
        import ./tests/desktop.nix { inherit home-manager sops-nix rscode; }
      );

      checks.x86_64-linux.accounts = nixpkgs.legacyPackages.x86_64-linux.testers.runNixOSTest (
        import ./tests/accounts.nix { inherit home-manager preservation; }
      );

      nixosConfigurations.boring = nixpkgs.lib.nixosSystem {
        modules = [
          nixos-cli.nixosModules.nixos-cli
          disko.nixosModules.disko
          preservation.nixosModules.default
          home-manager.nixosModules.home-manager
          {
            home-manager.sharedModules = [ sops-nix.homeManagerModules.sops ];
            home-manager.extraSpecialArgs = { inherit rscode; };
          }
          ./hosts/boring/configuration.nix
        ];
      };
    };
}
