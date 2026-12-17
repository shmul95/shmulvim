{
  description = "Nix flake for developing and testing the shmulvim Neovim config";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    nvf.url = "github:notashelf/nvf";
  };

  outputs = { self, nixpkgs, flake-utils, nvf, ... }:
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
      in { packages.default = shmulvim; }
    )
    // {
      homeManagerModules.default = import ./home-manager.nix { inherit nvf; };
    };
}
