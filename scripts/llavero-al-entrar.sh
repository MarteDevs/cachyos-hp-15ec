#!/usr/bin/env bash
# Desbloquea el llavero GNOME con la clave de inicio de sesión (greetd). Uso: sudo ./llavero-al-entrar.sh
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo "Ejecútalo con sudo"; exit 1; }
f=/etc/pam.d/greetd
if grep -q pam_gnome_keyring "$f"; then echo "Ya estaba configurado"; exit 0; fi
[ -f "$f.original" ] || cp -a "$f" "$f.original"
# "optional": si el módulo falla, el inicio de sesión funciona igual
printf 'auth       optional     pam_gnome_keyring.so\nsession    optional     pam_gnome_keyring.so auto_start\n' >> "$f"
echo "Listo. Reinicia para probar."
