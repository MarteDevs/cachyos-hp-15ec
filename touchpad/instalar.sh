#!/usr/bin/env bash
# Instala el controlador con reintentos para que cargue en cada arranque.
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"
set -e
dir=$(dirname "$(readlink -f "$0")")
dest=/usr/src/i2c-hid-elan-1.0

pacman -S --needed --noconfirm dkms
install -d "$dest"
for f in dkms.conf Makefile i2c-hid-core.c i2c-hid-dmi-quirks.c i2c-hid.h hid-ids.h; do
  install -m644 "$dir/$f" "$dest/$f"
done

dkms status i2c-hid-elan/1.0 | grep -q . || dkms add i2c-hid-elan/1.0
for k in /usr/lib/modules/*; do
  [[ -e $k/build/Makefile ]] && dkms install --force i2c-hid-elan/1.0 -k "$(basename "$k")"
done

# La imagen de arranque debe llevar el controlador nuevo.
limine-mkinitcpio

echo
dkms status i2c-hid-elan
echo "En uso al arrancar: $(modinfo -n i2c_hid)"
