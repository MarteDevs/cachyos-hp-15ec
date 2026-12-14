#!/usr/bin/env bash
# Discord, Roblox (Sober) y Bottles para juegos .exe. Ejecutar: bash ~/instalar-juegos.sh
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "No lo ejecutes con sudo."; exit 1; }

echo "== 1/3 Discord y Flatpak"
sudo pacman -Syu --needed discord flatpak

echo "== 2/3 Sober (Roblox) y Bottles (programas de Windows)"
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y flathub org.vinegarhq.Sober com.usebottles.bottles

echo "== 3/3 Bottles solo podra leer la carpeta ~/Juegos"
mkdir -p "$HOME/Juegos"
flatpak override --user --filesystem="$HOME/Juegos" com.usebottles.bottles

echo
pacman -Q discord flatpak
flatpak list --app --columns=name,version
echo "Listo. Cierra sesion y vuelve a entrar para ver las apps en el menu."
