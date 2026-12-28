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
    let
      mkSystem = machine: host: nixpkgs.lib.nixosSystem {
        specialArgs = { inherit machine; };
        modules = [
          nixos-cli.nixosModules.nixos-cli
          disko.nixosModules.disko
          preservation.nixosModules.default
          home-manager.nixosModules.home-manager
          {
            home-manager.sharedModules = nixpkgs.lib.optional machine.personal sops-nix.homeManagerModules.sops;
            home-manager.extraSpecialArgs = { inherit rscode; inherit (machine) personal; };
          }
          ./hosts/configuration.nix
          host
        ];
      };
    in
    if builtins.pathExists ./machine.nix then
      let machine = import ./machine.nix;
      in { nixosConfigurations.${machine.hostname} = mkSystem machine ./hosts/installed.nix; }
    else {
      nixosConfigurations.boring = mkSystem (import ./hosts/boring/machine.nix) ./hosts/boring/configuration.nix;

      checks.x86_64-linux =
        let
          pkgs = nixpkgs.legacyPackages.x86_64-linux;
          inherit (pkgs.testers) runNixOSTest;
        in
        {
          portable = import ./tests/portable.nix {
            inherit pkgs;
            system = self.nixosConfigurations.boring.config.system.build.toplevel;
          };
          desktop = runNixOSTest (import ./tests/desktop.nix { inherit home-manager sops-nix rscode; });
          installer = runNixOSTest (import ./tests/installer.nix { inherit nixpkgs preservation disko; });
          accounts = runNixOSTest (import ./tests/accounts.nix { inherit home-manager preservation; });
        };
    };
}
