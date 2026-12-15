#!/usr/bin/env bash
# Vuelve a la pantalla de inicio anterior. Uso: sudo ./deshacer.sh
set -euo pipefail
dst=/var/lib/noctalia-greeter
if [ -f "$dst/greeter.toml.original" ]; then cp -a "$dst/greeter.toml.original" "$dst/greeter.toml"; else rm -f "$dst/greeter.toml"; fi
echo "Restaurado."
