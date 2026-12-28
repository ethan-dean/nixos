{
  description = "Dendritic Nix configuration for NixOS, Home Manager, and future nix-darwin hosts";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";

    flake-parts.url = "github:hercules-ci/flake-parts";
    import-tree.url = "github:vic/import-tree";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Uncomment when adding a macOS host:
    # nix-darwin = {
    #   url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
    #   inputs.nixpkgs.follows = "nixpkgs";
    # };

    # Dotfiles shared with my other machines (ghostty, git, herdr-app)
    dotfiles = {
      url = "github:ethan-dean/dotfiles";
      flake = false;
    };

    # External Packages
    pkg-ardia = {
      url = "github:ardia-browser/ardia";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pkg-claude-code = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; }
      (inputs.import-tree ./modules);
}
