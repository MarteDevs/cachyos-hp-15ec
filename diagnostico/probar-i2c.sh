#!/usr/bin/env bash
# Habla directamente con el touchpad (bus I2C propio, direccion 0x15) con comandos HID estandar.
# Ejecutar en un arranque NORMAL (sin F9). No deja nada permanente.
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"
user=${SUDO_USER:?}
if grep -q ELAN0718 /proc/bus/input/devices; then
  echo "El touchpad esta funcionando. Apaga y enciende SIN F9 antes de probar."; exit 1
fi

pacman -S --needed --noconfirm i2c-tools >/dev/null || exit 1
modprobe i2c-dev
ctl=/sys/bus/platform/devices/AMDI0010:03
echo on >$ctl/power/control
bus=$(ls $ctl | sed -n 's/^i2c-\([0-9]\+\)$/\1/p' | head -1)
[[ -n $bus ]] || { echo "No encuentro el bus"; exit 1; }

mkdir -p "/home/$user/touchpad-diag"
log="/home/$user/touchpad-diag/i2c-prueba.txt"

leer() { # pide 100 veces el descriptor HID y cuenta cuantas contesta
  local ok=0 r ultimo=""
  for _ in $(seq 100); do
    if r=$(i2ctransfer -y "$bus" w2@0x15 0x01 0x00 r30 2>/dev/null); then ok=$((ok+1)); ultimo=$r; fi
    sleep 0.05
  done
  echo "$1: contesta $ok de 100"
  [[ -n $ultimo ]] && echo "   $ultimo"
}

{
  echo "bus i2c-$bus"
  leer "1. Sin hacer nada"
  # SET_POWER encendido (registro de comandos 0x0005, habitual en ELAN)
  for _ in $(seq 20); do i2ctransfer -y "$bus" w4@0x15 0x05 0x00 0x00 0x08 2>/dev/null && break; sleep 0.1; done
  sleep 1
  leer "2. Tras orden de encendido"
  # RESET
  for _ in $(seq 20); do i2ctransfer -y "$bus" w4@0x15 0x05 0x00 0x00 0x01 2>/dev/null && break; sleep 0.1; done
  sleep 1
  leer "3. Tras orden de reinicio"
} | tee "$log"

echo auto >$ctl/power/control
chown -R "$user": "/home/$user/touchpad-diag"
