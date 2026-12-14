#!/usr/bin/env bash
# Instala illogical-impulse (dots-hyprland) y configura la GPU híbrida.
# Ejecutar como tu usuario (NO con sudo): bash ~/instalar-ii.sh
set -euo pipefail
[[ $EUID -ne 0 ]] || { echo "No lo ejecutes con sudo."; exit 1; }

sudo -v

echo "== 1/4 Snapshot del sistema"
sudo snapper -c root create -d "antes de illogical-impulse"

echo "== 2/4 Actualizar sistema e instalar yay"
sudo pacman -Syu --needed --noconfirm base-devel yay

echo "== 3/4 Instalar illogical-impulse"
cd "$HOME/dots-hyprland"
./setup install --force --skip-sysupdate

echo "== 4/4 GPU híbrida: Radeon principal, NVIDIA para el HDMI"
# Nombres fijos, porque card0/card1 pueden cambiar entre arranques.
sudo tee /etc/udev/rules.d/61-gpu-nombres.rules >/dev/null <<'EOF'
SUBSYSTEM=="drm", ENV{DEVTYPE}=="drm_minor", KERNEL=="card*", KERNELS=="0000:05:00.0", SYMLINK+="dri/amd-igpu"
SUBSYSTEM=="drm", ENV{DEVTYPE}=="drm_minor", KERNEL=="card*", KERNELS=="0000:01:00.0", SYMLINK+="dri/nvidia-dgpu"
EOF
sudo udevadm control --reload
sudo udevadm trigger --subsystem-match=drm
sudo udevadm settle

envfile="$HOME/.config/hypr/custom/env.lua"
if [[ -e /dev/dri/amd-igpu && -e /dev/dri/nvidia-dgpu ]]; then
  grep -qs AQ_DRM_DEVICES "$envfile" ||
    printf '\nhl.env("AQ_DRM_DEVICES", "/dev/dri/amd-igpu:/dev/dri/nvidia-dgpu")\n' >>"$envfile"
else
  echo "AVISO: no aparecieron los nombres de las GPU; no toco la configuración."
fi

echo
echo "Listo. Reinicia el equipo (en el login elige Hyprland, NO la opción UWSM)."
