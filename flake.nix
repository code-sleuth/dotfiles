{
  description = "My Darwin system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-darwin.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # Bleeding-edge master for packages whose fixes haven't reached a channel
    # yet (currently: herdr's darwin build fix).
    nixpkgs-master.url = "github:NixOS/nixpkgs";

    nix-darwin.url = "github:LnL7/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs-darwin";

    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs-darwin";

    rex.url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
    rex.inputs.nixpkgs.follows = "nixpkgs-unstable";
  };

  outputs = { ... }@inputs:
    with inputs;
    let
      inherit (self) outputs;
      system = "aarch64-darwin";
      stateVersion = "24.05";
      libx = import ./lib { inherit inputs outputs stateVersion; };
      linuxPkgs = import nixpkgs-unstable {
        system = "x86_64-linux";
        config.allowUnfreePredicate = pkg: builtins.elem (nixpkgs-unstable.lib.getName pkg) [ "terraform" ];
      };


    in
    {
      darwinConfigurations = {
        Ibrahims-Thanos = libx.mkDarwin { hostname = "Ibrahims-Thanos"; };
        Ibrahims-MBP = libx.mkDarwin { hostname = "Ibrahims-MBP"; };
      };

      homeConfigurations."code@dev-1" = home-manager.lib.homeManagerConfiguration {
        pkgs = linuxPkgs;
        extraSpecialArgs = {
          inherit inputs;
          unstablePkgs = linuxPkgs;
        };
        modules = [
          inputs.rex.homeManagerModules.default
          ./hosts/linux/dev-1/home.nix
        ];
      };

      # Expose the package set, including overlays, for convenience.
      darwinPackages = self.darwinConfigurations.Ibrahims-Thanos.pkgs;
    };
}
