-- fold: https://www.jackfranklin.co.uk/blog/code-folding-in-vim-neovim/
vim.o.autoindent = true
vim.o.breakindent = true
vim.o.confirm = true
vim.o.cursorline = true
vim.o.expandtab = true
vim.o.foldcolumn = '0'
vim.o.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
vim.o.foldlevel = 99 -- fold all by default: 1
vim.o.foldlevelstart = 0 -- top level folds are opened
vim.o.foldmethod = 'expr'
vim.o.foldnestmax = 20
vim.o.foldtext = ''
vim.o.ignorecase = true
vim.o.inccommand = 'split'
vim.o.linebreak = true
vim.o.list = true
vim.o.mouse = 'a'
vim.o.number = true
vim.o.scrolloff = 10
vim.o.shiftwidth = 2
vim.o.showmode = false
vim.o.signcolumn = 'yes'
vim.o.smartcase = true
vim.o.smarttab = true
vim.o.softtabstop = 2
vim.o.splitbelow = true
vim.o.splitright = true
vim.o.tabstop = 2
vim.o.timeoutlen = 300
vim.o.undofile = true
vim.o.updatetime = 250
vim.o.winborder = 'rounded'
vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }

-- WSL: Windows interop is unavailable here, so .exe clipboard tools (win32yank)
-- fail with "exec format error". Copy with OSC 52 instead. Windows Terminal does
-- not answer OSC 52 clipboard reads, and the built-in provider blocks for a
-- second before timing out, so paste is served from the last copy in this
-- session. Text copied outside Neovim must be pasted with the terminal shortcut.
if vim.fn.has 'wsl' == 1 then
  local osc52 = require 'vim.ui.clipboard.osc52'
  local cached = {}
  local function copy(reg)
    local send = osc52.copy(reg)
    return function(lines)
      cached = lines
      send(lines)
    end
  end
  local function paste()
    return cached
  end
  vim.g.clipboard = {
    name = 'OSC 52 (WSL)',
    copy = { ['+'] = copy '+', ['*'] = copy '*' },
    paste = { ['+'] = paste, ['*'] = paste },
  }
end

vim.schedule(function()
  -- Sync clipboard between OS and Neovim.
  vim.o.clipboard = 'unnamedplus'
end)
