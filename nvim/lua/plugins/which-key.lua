return {
  "folke/which-key.nvim",
  event = "VeryLazy",
  opts = {
    preset = "modern",
    spec = {
      { "<leader>c", group = "code / lsp" },
      { "<leader>r", group = "rename / refactor" },
      { "<leader>w", desc = "Save file" },
      { "<leader>q", desc = "Quit window" },
      { "<leader>e", desc = "Oil File Manager" },
    },
  },
  keys = {
    {
      "<leader>?",
      function()
        require("which-key").show({ global = false })
      end,
      desc = "Buffer Local Keymaps",
    },
  },
}
