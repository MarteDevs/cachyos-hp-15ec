#!/usr/bin/env bash
# Herramientas de desarrollo y apps. Ejecutar como tu usuario: bash ~/instalar-dev.sh
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "No lo ejecutes con sudo."; exit 1; }

echo "== 1/4 Paquetes de los repositorios"
# Los lib32-* son los controladores 32 bits que Steam necesita para tus dos GPU.
sudo pacman -Syu --needed \
  git python python-pip python-pipx uv \
  nodejs-lts-krypton npm pnpm \
  docker docker-compose docker-buildx \
  antigravity-cli \
  brave-bin \
  steam lib32-nvidia-utils lib32-vulkan-radeon \
  android-tools google-cloud-cli

echo "== 2/4 Paquetes del AUR (Chrome Dev y Android Studio)"
# yay puede mostrar preguntas sobre los PKGBUILD: Enter para continuar.
yay -S --needed google-chrome-dev android-studio

echo "== 3/4 Activar Docker"
# Arranca solo cuando se usa, sin gastar RAM al encender.
sudo systemctl enable --now docker.socket
# Permite usar docker sin sudo (equivale a dar permisos de administrador).
sudo usermod -aG docker "$USER"

echo "== 4/4 Rutas de Android para fish"
mkdir -p "$HOME/.config/fish/conf.d"
cat >"$HOME/.config/fish/conf.d/android.fish" <<'EOF'
set -gx ANDROID_HOME $HOME/Android/Sdk
fish_add_path -g $ANDROID_HOME/platform-tools $ANDROID_HOME/emulator
EOF

echo
echo "== Versiones"
git --version; python --version; node --version; npm --version; docker --version; docker compose version
pacman -Q antigravity-cli brave-bin steam google-chrome-dev android-studio google-cloud-cli
echo
echo "Listo. Cierra la sesión y vuelve a entrar para usar docker sin sudo."
