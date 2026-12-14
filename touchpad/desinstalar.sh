#!/usr/bin/env bash
# Vuelve al controlador original del kernel.
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"
dkms remove i2c-hid-elan/1.0 --all
rm -rf /usr/src/i2c-hid-elan-1.0
limine-mkinitcpio
echo "Controlador original restaurado. Reinicia."
