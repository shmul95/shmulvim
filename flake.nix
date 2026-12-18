{
  description = "Nix flake for developing and testing the shmulvim Neovim config";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    nvf.url = "github:notashelf/nvf";
    djinn = {
      url = "github:shmul95/djinn.nvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Checks-only: evaluates the module in tests/djinn-tree.nix; not used by the module itself.
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, flake-utils, nvf, djinn, home-manager, ... }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system}.extend (import ./nix/asm-lsp-overlay.nix);
        shmulvim =
          (nvf.lib.neovimConfiguration {
            inherit pkgs;
            modules = [
              ./nix/config.nix
              ./nix/theme.nix

              ./nix/harpoon.nix
              ./nix/telescope.nix
              ./nix/treesitter.nix
              ./nix/gitsigns.nix
              ./nix/snacks.nix
              ./nix/smart-splits.nix

              # wanted to use it but can't figure out how
              # ./nix/monokai.nix 

              ./nix/harpoon-extension.nix
            ];
          }).neovim;
      in {
        packages.default = shmulvim;
        checks.djinn-tree = import ./tests/djinn-tree.nix { inherit self pkgs home-manager; };
      }
    )
    // {
      homeManagerModules.default = import ./home-manager.nix { inherit nvf; djinnModule = djinn.homeManagerModules.default; };
    };
}
