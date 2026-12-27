{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";

    # External Packages
    pkg-helium = {
      url = "github:oxcl/nix-flake-helium-browser";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs: {
    nixosConfigurations.ethan = inputs.nixpkgs.lib.nixosSystem {
      specialArgs = { inherit inputs; };
      modules = [
        { nix.settings.experimental-features = [ "nix-command" "flakes" ]; }
        ./configuration.nix
        ./external-packages.nix
      ];
    };
  };
}

