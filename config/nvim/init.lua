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
  Normal = "#@{base05}", NormalFloat = "#@{base05}", Comment = "#@{base03}",
  String = "#@{base0B}", Function = "#@{base0D}", Statement = "#@{base0E}",
  Type = "#@{base0C}", Constant = "#@{base09}", Error = "#@{base08}",
  LineNr = "#@{base03}", Identifier = "#@{base05}", Special = "#@{base0A}",
}) do
  vim.api.nvim_set_hl(0, name, {fg = fg, bg = "#@{base00}"})
end
vim.api.nvim_set_hl(0, "Visual", {bg = "#@{base02}"})
