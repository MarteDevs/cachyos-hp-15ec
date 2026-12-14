#!/usr/bin/env bash
# Reintenta iniciar el touchpad. No cambia nada permanente.
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"
drv=/sys/bus/platform/drivers/i2c_designware
# Solo hay éxito si aparece como dispositivo de entrada real.
existe() { grep -qiE '^N: Name=.*(ELAN0718|04F3:30FD)' /proc/bus/input/devices; }

modprobe i2c_hid_acpi
modprobe hid_multitouch
# Evita que el controlador I2C se duerma (ahorro de energía)
echo on > /sys/bus/platform/devices/AMDI0010:03/power/control
for i in $(seq 1 60); do
  existe && break
  echo "Intento $i de 60..."
  [[ -e $drv/AMDI0010:03 ]] && echo AMDI0010:03 > $drv/unbind
  sleep 2
  echo AMDI0010:03 > $drv/bind
  sleep 5
done

if existe; then
  echo ">>> Touchpad creado. Mueve el dedo ahora."
else
  echo ">>> Ningún intento funcionó."
fi
