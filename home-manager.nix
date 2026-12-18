{ nvf, djinnModule }:

{ config, lib, pkgs, options, ... }:

let
  inherit (lib) mkEnableOption mkIf mkMerge mkOption types optional optionalString;

  cfg = config.programs.shmulvim;

  # ── nvf module definitions (built from cfg values) ───────────────────

  coreModule = {
    vim = {
      lsp.enable = true;
      lazy.enable = true;

      options = {
        scrolloff = cfg.scrolloff;
      };

      globals = {
        mapleader = cfg.leader;
        shiftwidth = cfg.shiftwidth;
        shmulvim_clipboard_provider = cfg.clipboard.provider;
        shmulvim_clipboard_register = cfg.clipboard.register;
      };

      extraLuaFiles =
        optional cfg.clipboard.enable ./nix/lua/clipboard.lua
        ++ [ ./nix/lua/keymap.lua ];
    };
  };

  themeModule = {
    vim.theme = {
      enable = true;
      name   = cfg.theme.name;
      extraConfig = optionalString (cfg.theme.name == "dracula") ''
        vim.g.dracula_colorterm = ${if cfg.theme.enableColorterm then "1" else "0"}
        vim.g.dracula_italic = ${if cfg.theme.enableItalic then "true" else "false"}
      '';
    };
  };

  lazygitModule = {
    vim.terminal.toggleterm = {
      enable = true;
      lazygit = {
        enable          = true;
        package         = pkgs.lazygit;
        mappings.open   = cfg.lazygit.keymap;
        direction       = cfg.lazygit.direction;
      };
    };
  };

  harpoonModule = {
    vim.navigation.harpoon = {
      enable   = true;
      mappings = {
        listMarks  = cfg.harpoon.keymaps.listMarks;
        markFile   = cfg.harpoon.keymaps.markFile;
        clearMarks = cfg.harpoon.keymaps.clearMarks;
        file1      = cfg.harpoon.keymaps.file1;
        file2      = cfg.harpoon.keymaps.file2;
        file3      = cfg.harpoon.keymaps.file3;
        file4      = cfg.harpoon.keymaps.file4;
      };
    };
  };

  # Inlined from nix/harpoon-extension.nix — must stay a function so nvf's
  # module system resolves lib.nvim.binds correctly.
  harpoonExtensionModule = { config, lib, ... }: {
    options.vim.navigation.harpoon.mappings = {
      # nvf's mkMappingOption now takes the plugin name first
      # (pluginName: description: default: ...). The old two-argument call
      # returns a partially applied function instead of an option, which
      # surfaces as "trying to define a value of type string rather than an
      # attribute set for vim.navigation.harpoon.mappings.clearMarks".
      clearMarks = lib.nvim.binds.mkMappingOption
        "Harpoon"
        "Clear all marks [Harpoon]"
        cfg.harpoon.keymaps.clearMarks;
    };
    config = lib.mkIf config.vim.navigation.harpoon.enable {
      vim.lazy.plugins.harpoon = {
        keys = [
          (lib.nvim.binds.mkKeymap "n"
            config.vim.navigation.harpoon.mappings.clearMarks
            # harpoon2 API — the old `require('harpoon.mark').clear_all()`
            # targets harpoon v1, whose submodules don't exist here.
            "<Cmd>lua require('harpoon'):list():clear()<CR>"
            { desc = "Clear Marks [Harpoon]"; })
        ];
      };
    };
  };

  telescopeModule = {
    vim.telescope = {
      enable   = true;
      mappings = {
        findFiles  = cfg.telescope.keymaps.findFiles;
        liveGrep   = cfg.telescope.keymaps.liveGrep;
        buffers    = cfg.telescope.keymaps.buffers;
        # Explicitly disable all other built-in telescope mappings
        findProjects         = null;
        helpTags             = null;
        open                 = null;
        resume               = null;
        gitFiles             = null;
        gitCommits           = null;
        gitBufferCommits     = null;
        gitBranches          = null;
        gitStatus            = null;
        gitStash             = null;
        lspDocumentSymbols   = null;
        lspWorkspaceSymbols  = null;
        lspReferences        = null;
        lspImplementations   = null;
        lspDefinitions       = null;
        lspTypeDefinitions   = null;
        diagnostics          = null;
        treesitter           = null;
      };
    };
  };

  treesitterModule = {
    vim.languages = {
      enableTreesitter = cfg.languages.enableTreesitter;
      nix.enable       = builtins.elem "nix"      cfg.languages.list;
      python.enable    = builtins.elem "python"   cfg.languages.list;
      clang.enable     = builtins.elem "clang"    cfg.languages.list;
      rust.enable      = builtins.elem "rust"     cfg.languages.list;
      bash.enable      = builtins.elem "bash"     cfg.languages.list;
      assembly.enable  = builtins.elem "assembly" cfg.languages.list;
      haskell.enable   = builtins.elem "haskell"  cfg.languages.list;
    };
  };

  gitsignsModule = {
    vim.git = {
      enable         = true;
      gitsigns = {
        enable = true;
        mappings = {
          stageHunk = null;
          resetHunk = null;
          undoStageHunk = null;
          stageBuffer = null;
          resetBuffer = null;
          previewHunk = null;
          blameLine = null;
          diffThis = null;
          diffProject = null;
        };
      };
    };
  };

  explorerModule = {
    vim.extraPlugins = {
      snacks-nvim = {
        package = pkgs.vimPlugins.snacks-nvim;
        setup   = /* lua */ ''
          require('snacks').setup({
            explorer = { enabled = true },
            picker   = {
              enabled = true,
              sources = {
                explorer = {
                  auto_close = true,
                  jump = { close = true },
                },
              },
            },
          })

          vim.keymap.set("n", "${cfg.explorer.keymap}", function()
            Snacks.explorer()
          end, { desc = "Toggle file explorer" })
        '';
      };
    };
  };

  extraConfigModule = {
    vim.luaConfigRC.shmulvim-extra = cfg.extraConfig;
  };

  nvfModules =
    [ coreModule themeModule treesitterModule ./nix/smart-splits.nix ]
    ++ optional cfg.lazygit.enable  lazygitModule
    ++ optional cfg.harpoon.enable  harpoonModule
    ++ optional cfg.harpoon.enable  harpoonExtensionModule
    ++ optional cfg.telescope.enable telescopeModule
    ++ optional cfg.gitsigns.enable  gitsignsModule
    ++ optional cfg.explorer.enable  explorerModule
    ++ optional (cfg.extraConfig != "") extraConfigModule;

  shmulvimPackage =
    (nvf.lib.neovimConfiguration {
      pkgs = pkgs.extend (import ./nix/asm-lsp-overlay.nix);
      modules = nvfModules;
    }).neovim;

in {
  # Unconditional: programs.djinn.* always exists (same pattern as shmulcode/gsd).
  imports = [ djinnModule ];

  options.programs.shmulvim = {
    enable = mkEnableOption "shmulvim Neovim configuration" // { default = true; };

    installPackage = mkOption {
      type    = types.bool;
      default = false;
      description = "Install the shmulvim Neovim package into home.packages.";
    };

    clipboard = {
      enable = mkOption {
        type    = types.bool;
        default = true;
      };
      provider = mkOption {
        type    = types.enum [ "auto" "wl-copy" "xclip" "clip.exe" "win32yank.exe" ];
        default = "auto";
        description = "Clipboard provider. `auto` prefers Windows clipboard on WSL, then Wayland, then xclip.";
      };
      register = mkOption {
        type    = types.str;
        default = "unnamedplus";
      };
    };

    leader = mkOption {
      type    = types.str;
      default = " ";
      description = "The Neovim leader key.";
    };

    shiftwidth = mkOption {
      type    = types.int;
      default = 4;
    };

    scrolloff = mkOption {
      type    = types.int;
      default = 5;
    };

    theme = {
      name = mkOption {
        type    = types.str;
        default = "dracula";
      };
      enableItalic = mkOption {
        type    = types.bool;
        default = true;
        description = "Enable italic text in dracula theme.";
      };
      enableColorterm = mkOption {
        type    = types.bool;
        default = false;
        description = "Enable dracula_colorterm (set to false for most terminals).";
      };
    };

    languages = {
      list = mkOption {
        type    = types.listOf (types.enum [
          "nix" "python" "clang" "rust" "bash" "assembly" "haskell"
        ]);
        default = [ "nix" "python" "clang" "rust" "bash" ];
        description = ''
          Programming languages to enable (LSP + treesitter).
          Note: haskell pulls ~13 GB of HLS toolchain, and assembly (asm-lsp) is off by default; add either per host/project when needed.
        '';
      };
      enableTreesitter = mkOption {
        type    = types.bool;
        default = true;
      };
    };

    lazygit = {
      enable    = mkOption { type = types.bool; default = false; };
      keymap    = mkOption { type = types.str;  default = "<leader>g"; };
      direction = mkOption {
        type    = types.enum [ "float" "horizontal" "vertical" ];
        default = "float";
      };
    };

    harpoon = {
      enable  = mkOption { type = types.bool; default = true; };
      keymaps = mkOption {
        type    = types.attrsOf types.str;
        default = {
          listMarks  = "<leader>m";
          markFile   = "<leader>n";
          clearMarks = "<leader>c";
          file1      = "<leader>h";
          file2      = "<leader>j";
          file3      = "<leader>k";
          file4      = "<leader>l";
        };
      };
    };

    telescope = {
      enable  = mkOption { type = types.bool; default = true; };
      keymaps = mkOption {
        type    = types.attrsOf types.str;
        default = {
          findFiles = "<leader>f";
          liveGrep  = "<leader>r";
          buffers   = "<leader>b";
        };
      };
    };

    gitsigns = {
      enable = mkOption { type = types.bool; default = true; };
    };

    explorer = {
      enable = mkOption { type = types.bool; default = true; };
      keymap = mkOption { type = types.str;  default = "<leader>e"; };
    };

    djinn.enable = mkEnableOption "djinn.nvim AI function generation inside shmulvim";

    extraConfig = mkOption {
      type    = types.lines;
      default = "";
      description = "Extra Lua configuration appended after shmulvim setup.";
    };
  };

  config = mkMerge [
    (mkIf cfg.enable {
      home.packages = optional cfg.installPackage shmulvimPackage;
    })
    # Bridge (outside mkIf cfg.enable so a disabled parent resolves the child to false).
    # mkDefault keeps programs.djinn.enable writable by hosts (mkForce false is the escape hatch).
    (lib.optionalAttrs (options.programs ? djinn) {
      programs.djinn.enable = lib.mkDefault (cfg.enable && cfg.djinn.enable);
    })
  ];
}
