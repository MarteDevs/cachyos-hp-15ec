#!/usr/bin/env bash
# Monta particiones NTFS al arrancar, por etiqueta, en /run/media/<usuario>/<etiqueta>.
#   ./montar-discos.sh --ver Datos Fotos     muestra las líneas sin cambiar nada
#   sudo ./montar-discos.sh Datos Fotos      las añade a /etc/fstab
set -euo pipefail
ver=0; [ "${1:-}" = --ver ] && { ver=1; shift; }
[ $# -gt 0 ] || { echo "Uso: $0 [--ver] ETIQUETA..." >&2; lsblk -o LABEL,SIZE,FSTYPE | grep ntfs >&2 || true; exit 2; }
user=${SUDO_USER:-$USER}
opts="uid=$(id -u "$user"),gid=$(id -g "$user"),windows_names,noatime,nosuid,nodev,nofail,x-systemd.device-timeout=10s"
lines=(); points=()
for nom in "$@"; do
  [[ $nom =~ ^[[:alnum:]_-]+$ ]] || { echo "Etiqueta no admitida (sin espacios): $nom" >&2; exit 1; }
  id=$(lsblk -rno LABEL,FSTYPE,UUID | awk -v l="$nom" '$1==l && $2=="ntfs"{print $3; exit}')
  [ -n "$id" ] || { echo "No hay partición NTFS con etiqueta $nom" >&2; exit 1; }
  lines+=("UUID=$id /run/media/$user/$nom ntfs3 $opts 0 0"); points+=("/run/media/$user/$nom")
done
[ $ver = 0 ] || { printf '%s\n' "${lines[@]}"; exit 0; }
[ "$EUID" -eq 0 ] || { echo "Ejecútalo con sudo" >&2; exit 1; }
new=$(mktemp); trap 'rm -f "$new"' EXIT; cp /etc/fstab "$new"
for l in "${lines[@]}"; do grep -q "^${l%% *}[[:space:]]" "$new" || echo "$l" >> "$new"; done
mkdir -p "${points[@]}"
findmnt --verify --tab-file "$new" || { echo "Configuración inválida, no cambio nada" >&2; exit 1; }
[ -f /etc/fstab.original ] || cp -a /etc/fstab /etc/fstab.original
install -m 644 "$new" /etc/fstab
systemctl daemon-reload
for p in "${points[@]}"; do
  if mountpoint -q "$p" || mount "$p"; then echo "OK    $p"
  else echo "FALLO $p: si Windows quedó hibernado, apágalo del todo y reinicia"; fi
done
