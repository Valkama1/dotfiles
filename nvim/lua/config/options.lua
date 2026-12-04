-- Leader keys (configured here and also ensured before lazy loads)
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

local opt = vim.opt

-----------------------------------------------------------
-- Line Numbers (Hybrid Line Numbers)
-----------------------------------------------------------
-- Shows absolute line number on the active line and relative numbers elsewhere
opt.number = true
opt.relativenumber = true

-----------------------------------------------------------
-- Terminal Colors & Colorscheme
-----------------------------------------------------------
-- 24-bit RGB colors in the TUI
opt.termguicolors = true

-- Use default colorscheme which inherits base colors
vim.cmd.colorscheme("default")

-- Ensure background and key UI elements remain transparent / follow terminal background
local function apply_transparency()
  local highlights = {
    "Normal",
    "NormalNC",
    "NormalFloat",
    "FloatBorder",
    "SignColumn",
    "LineNr",
    "CursorLineNr",
    "EndOfBuffer",
  }
  for _, group in ipairs(highlights) do
    vim.api.nvim_set_hl(0, group, { bg = "none", ctermbg = "none" })
  end
end

apply_transparency()

-----------------------------------------------------------
-- Tabs & Indentation
-----------------------------------------------------------
opt.tabstop = 4
opt.softtabstop = 4
opt.shiftwidth = 4
opt.expandtab = true
opt.smartindent = true
opt.autoindent = true

-----------------------------------------------------------
-- Search Behavior
-----------------------------------------------------------
opt.ignorecase = true      -- Ignore case when searching...
opt.smartcase = true       -- ...unless capital letters are used
opt.hlsearch = true        -- Highlight search results
opt.incsearch = true       -- Incremental search previews matches as you type

-----------------------------------------------------------
-- Appearance & Ergonomics
-----------------------------------------------------------
opt.cursorline = true      -- Highlight current cursor line
opt.signcolumn = "yes"     -- Always draw signcolumn to avoid layout shift
opt.wrap = false           -- Do not wrap long lines by default
opt.scrolloff = 8          -- Minimum screen lines to keep above/below cursor
opt.sidescrolloff = 8      -- Minimum screen columns to keep left/right of cursor
opt.showmode = false       -- Mode shown in statusline instead of command line

-----------------------------------------------------------
-- Window Splitting
-----------------------------------------------------------
opt.splitright = true      -- Vertical splits open to the right
opt.splitbelow = true      -- Horizontal splits open below

-----------------------------------------------------------
-- System & Performance
-----------------------------------------------------------
opt.clipboard = "unnamedplus" -- Sync clipboard with system clipboard
opt.mouse = "a"               -- Enable mouse support in all modes
opt.undofile = true           -- Persistent undo across sessions
opt.swapfile = false          -- Disable swap files
opt.backup = false            -- Disable backup files
opt.updatetime = 250          -- Faster completion / CursorHold events (ms)
opt.timeoutlen = 300          -- Key sequence timeout (ms)
