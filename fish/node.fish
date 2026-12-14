# Paquetes globales de npm y pnpm en la carpeta del usuario (sin sudo)
set -gx PNPM_HOME $HOME/.local/share/pnpm
fish_add_path -g $HOME/.local/bin $PNPM_HOME/bin
