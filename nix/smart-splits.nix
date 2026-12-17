# Hyprmux: seamless Alt+hjkl focus across nvim splits <-> tmux panes.
# smart-splits v3 ships no multiplexer support in core; the tmux backend is a
# separate plugin. tmux-side bindings live in tshmux/tmux.conf (they branch on
# the `@pane-is-vim` pane option that this backend keeps up to date).
{ pkgs, ... }:
let
  backendTmux = pkgs.vimUtils.buildVimPlugin {
    pname = "smart-splits-backend-tmux";
    version = "2026-12-17";
    src = pkgs.fetchFromGitHub {
      owner = "smart-splits-nvim";
      repo = "backend-tmux";
      rev = "9e9e6aa9b3eb7a8d3896a993611622ac97abff52";
      hash = "sha256-RcJdM6wFHZOEOK+cXVIT10anktqGgIilPmojFpdY+4g=";
    };
  };
in
{
  vim.utility.smart-splits = {
    enable = true;
    setupOpts = {
      mux.backend = "smart-splits-backend-tmux";
      move.at_edge = "stop";
    };
    keymaps = {
      move_cursor_left  = "<A-h>";
      move_cursor_down  = "<A-j>";
      move_cursor_up    = "<A-k>";
      move_cursor_right = "<A-l>";
      # no resizing, no "previous", no <leader><leader> swaps (keeps Space unambiguous)
      move_cursor_previous = null;
      resize_left = null; resize_down = null; resize_up = null; resize_right = null;
      swap_buf_left = null; swap_buf_down = null; swap_buf_up = null; swap_buf_right = null;
    };
  };

  # Insert mode: Alt+hjkl leaves insert mode first, then moves (an unmapped
  # <M-x> would otherwise act as <Esc>x and only nudge the cursor).
  vim.keymaps = map (d: {
    mode = "i";
    key = "<A-${d.key}>";
    action = "<Esc><Cmd>lua require('smart-splits').move_cursor_${d.dir}()<CR>";
    silent = true;
    desc = "Leave insert mode, then focus ${d.dir} [smart-splits]";
  }) [
    { key = "h"; dir = "left"; }
    { key = "j"; dir = "down"; }
    { key = "k"; dir = "up"; }
    { key = "l"; dir = "right"; }
  ];

  # Must be on the runtimepath so `require("smart-splits-backend-tmux")` resolves.
  vim.extraPlugins.smart-splits-backend-tmux.package = backendTmux;
}
