-- ctxos-nvim: curated Neovim configuration.
-- Loads LazyVim when installed (ctxos-profile-dev), otherwise falls back to
-- a minimal colorscheme wired to the active CtxOS theme.

local lazvim = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if vim.fn.isdirectory(lazvim) == 1 then
  vim.opt.rtp:prepend(lazvim)
  require("lazy").setup({ import = "lazyvim.plugins" })
else
  vim.cmd.colorscheme("default")
end
