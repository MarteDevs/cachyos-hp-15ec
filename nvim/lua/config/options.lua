-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

local opt = vim.opt
opt.scrolloff = 8 -- líneas de margen alrededor del cursor
opt.colorcolumn = "100" -- guía de longitud de línea
opt.swapfile = false
opt.undofile = true -- deshacer incluso tras cerrar el archivo
opt.clipboard = "unnamedplus" -- portapapeles del sistema
