#!/usr/bin/env bash
# Editores y apps de IA. Ejecutar como tu usuario: bash ~/instalar-editores.sh
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "No lo ejecutes con sudo."; exit 1; }

echo "== 1/3 Repositorios: Antigravity (agentes), Claude Desktop, Zed y Neovim"
sudo pacman -Syu --needed \
  antigravity claude-desktop zed neovim \
  ripgrep fd lazygit tree-sitter-cli wl-clipboard unzip base-devel

echo "== 2/3 AUR: VS Code y Antigravity IDE"
# En las preguntas de yay, Enter para continuar.
yay -S --needed visual-studio-code-bin antigravity-ide

echo "== 3/3 Plugins de Neovim (tarda un poco la primera vez)"
nvim --headless "+Lazy! sync" +qa || echo "Se completaran al abrir nvim."

echo
pacman -Q antigravity antigravity-ide claude-desktop visual-studio-code-bin zed neovim
echo "Listo. Comandos: code, zeditor, nvim. Los demas estan en el menu de aplicaciones."
