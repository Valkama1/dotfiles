return {
  "lervag/vimtex",
  lazy = false, -- VimTeX recommends not lazy loading
  init = function()
    -- VimTeX configuration
    vim.g.vimtex_view_method = "zathura_simple"
  end,
}
