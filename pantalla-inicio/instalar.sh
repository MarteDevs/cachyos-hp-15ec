#!/usr/bin/env bash
# Instala el diseño de noctalia-greeter. Antes copia tu imagen como fondo.jpg aquí.
# Uso: sudo ./instalar.sh
set -euo pipefail
[ "$EUID" -eq 0 ] && [ -n "${SUDO_USER:-}" ] || { echo "Ejecútalo con sudo desde tu usuario"; exit 1; }
src=$(cd "$(dirname "$0")" && pwd); dst=/var/lib/noctalia-greeter
[ -f "$src/fondo.jpg" ] || { echo "Falta $src/fondo.jpg"; exit 1; }
if [ -f "$dst/greeter.toml" ] && [ ! -f "$dst/greeter.toml.original" ]; then
  cp -a "$dst/greeter.toml" "$dst/greeter.toml.original"
fi
tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
sed "s/@USUARIO@/$SUDO_USER/" "$src/greeter.toml" > "$tmp"
install -o greeter -g greeter -m 644 "$src/fondo.jpg" "$dst/fondo.jpg"
install -o greeter -g greeter -m 644 "$tmp" "$dst/greeter.toml"
echo "Listo. Se verá al reiniciar."
