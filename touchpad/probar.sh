#!/usr/bin/env bash
# Carga el controlador modificado SOLO hasta el proximo reinicio (no instala nada).
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"
dir=$(dirname "$(readlink -f "$0")")
if grep -q ELAN0718 /proc/bus/input/devices; then
  echo "El touchpad ya funciona. Para probar, apaga y enciende SIN F9."; exit 1
fi

modprobe -r i2c_hid_acpi i2c_hid || exit 1
insmod "$dir/i2c-hid.ko" || { modprobe i2c_hid_acpi; exit 1; }
modprobe i2c_hid_acpi
sleep 6

if grep -q 'ELAN0718.*Touchpad' /proc/bus/input/devices; then
  echo ">>> TOUCHPAD CREADO. Muevelo, prueba dos dedos y el clic."
else
  echo ">>> No aparecio el touchpad. Avisa para leer el registro."
fi
