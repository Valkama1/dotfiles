local autocmd = vim.api.nvim_create_autocmd
local augroup = vim.api.nvim_create_augroup

local general = augroup("GeneralSettings", { clear = true })

-- Highlight yanked text briefly
autocmd("TextYankPost", {
  group = general,
  pattern = "*",
  callback = function()
    vim.highlight.on_yank({ higroup = "IncSearch", timeout = 150 })
  end,
  desc = "Highlight yanked text",
})

-- Return to last edit position when reopening a file
autocmd("BufReadPost", {
  group = general,
  callback = function(args)
    local valid_line = vim.fn.line([['"]]) >= 1 and vim.fn.line([['"]]) <= vim.fn.line("$")
    local not_commit = vim.b[args.buf].filetype ~= "gitcommit"
    if valid_line and not_commit then
      vim.cmd([[normal! g`"]])
    end
  end,
  desc = "Restore previous cursor position",
})

-- Auto-resize split windows when terminal window is resized
autocmd("VimResized", {
  group = general,
  pattern = "*",
  command = "tabdo wincmd =",
  desc = "Automatically resize splits on terminal resize",
})
