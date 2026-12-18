# shmulvim

Neovim configuration module for the cabanashmul ecosystem — editor setup as code, consistent across environments.

-> Full docs: [cabanashmul.dev](https://cabanashmul.dev)
## Tree position: shmulvim > djinn

shmulvim is the parent of [djinn.nvim](https://github.com/shmul95/djinn.nvim): it owns the `djinn` flake input and imports the djinn Home Manager module unconditionally, so `programs.djinn.*` always exists.

```nix
programs.shmulvim.djinn.enable = true;   # default false; bridges to programs.djinn.enable (lib.mkDefault)
```

- The bridge is `programs.djinn.enable = lib.mkDefault (programs.shmulvim.enable && programs.shmulvim.djinn.enable)`; `programs.djinn.enable = lib.mkForce false` is the escape hatch.
- Old spelling `programs.djinn.enable = true` and every `programs.djinn.*` option keep working. Cascade: with `programs.shmulvim.enable = false` djinn is inert (no extraConfig, no packages).
- `nix build .#checks.<system>.djinn-tree` pins this; `bash tests/mutate-check.sh` proves the check turns red when the bridge is broken.
- Importing both this module and djinn's module separately from another flake is a duplicate declaration of `programs.djinn.*`; import only shmulvim's.
