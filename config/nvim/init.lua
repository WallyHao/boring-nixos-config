vim.opt.background = "dark"
vim.opt.number = true
vim.opt.undofile = true
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.tabstop = 2
vim.g.mapleader = " "
vim.opt.termguicolors = true
for name, fg in pairs({
  Normal = "#bbbbbb", NormalFloat = "#bbbbbb", Comment = "#999595",
  String = "#92a77e", Function = "#86a1b7", Statement = "#b990ad",
  Type = "#84b2b5", Constant = "#d99473", Error = "#de7983",
  LineNr = "#999595", Identifier = "#bbbbbb", Special = "#e3ad8b",
}) do
  vim.api.nvim_set_hl(0, name, {fg = fg, bg = "#191919"})
end
vim.api.nvim_set_hl(0, "Visual", {bg = "#3d3839"})
