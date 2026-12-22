#!/bin/sh
# Actualiza el sistema y las herramientas comprobando que las versiones encajen entre sí.
#   actualizar.sh [comprobar] [proyecto ...]   solo lee; no instala nada ni pide contraseña
#   actualizar.sh aplicar [proyecto ...]       comprobación previa -> respaldo -> sudo pacman -Syu
#                                              -> comprobación posterior -> rustup/pipx -> verificación
# Pide confirmación en cada paso y NUNCA usa --noconfirm, `pacman -Sy` ni toca SigLevel.
# Sin proyectos como argumento, revisa el backend de referencia de ~/Memoria si existe; si no, la carpeta actual.
# Si existe ~/Memoria, además verifica esa memoria al terminar. Las reglas de compatibilidad están en
# ~/Memoria/ingenieria/compatibilidad-versiones.md (nota personal, fuera de este repositorio).
set -u
AQUI=$(CDPATH= cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd)
COMPROBAR="$AQUI/actualizar.py"

case "${1:-}" in
  comprobar|aplicar) modo=$1; shift ;;
  *) modo=comprobar ;;
esac

if [ "$modo" = comprobar ]; then
  exec python3 -I "$COMPROBAR" comprobar "$@"
fi

sino() { printf '%s [s/N] ' "$1"; read -r r; [ "$r" = s ] || [ "$r" = S ]; }
corta() { echo "ALTO: $1"; exit 1; }

echo "== 1/6 Comprobación previa (versiones y compatibilidad) =="
python3 -I "$COMPROBAR" comprobar "$@"
if [ $? -ne 0 ]; then
  echo "Hay errores de compatibilidad (arriba)."
  sino "¿Seguir de todos modos?" || corta "revisa los errores antes de actualizar"
fi

echo; echo "== 2/6 Respaldo de configuración =="
lista=""
for d in .config/hypr .config/illogical-impulse .config/quickshell .config/kitty .config/fish; do
  [ -e "$HOME/$d" ] && lista="$lista $d"
done
mkdir -p "$HOME/Respaldos"
destino="$HOME/Respaldos/config-$(date +%F-%H%M).tar.gz"
( umask 077; tar czf "$destino" -C "$HOME" $lista ) || corta "el respaldo falló; no sigo"
echo "Respaldo en $destino (solo lo lee tu usuario)"

echo; echo "== 3/6 Sistema (pacman) =="
py_antes=$(python3 -c 'import sys;print("%d.%d"%sys.version_info[:2])')
kernel_antes=$(uname -r)
checkupdates >/dev/null 2>&1; c=$?
if [ "$c" -eq 2 ]; then
  echo "El sistema ya está al día."
elif sino "¿Ejecutar 'sudo pacman -Syu'? (te pedirá la contraseña y mostrará los avisos)"; then
  sudo pacman -Syu || corta "pacman falló (firmas, espejo o conflicto). No sigo y NO se desactiva ninguna verificación; arregla eso primero"
else
  corta "no se actualizó el sistema; no sigo con las demás herramientas"
fi

echo; echo "== 4/6 Comprobación posterior (con las versiones nuevas) =="
python3 -I "$COMPROBAR" comprobar "$@"
py_despues=$(python3 -c 'import sys;print("%d.%d"%sys.version_info[:2])')
if [ "$py_antes" != "$py_despues" ]; then
  echo "Python cambió de $py_antes a $py_despues: los entornos de pipx hay que rehacerlos."
  sino "¿Ejecutar 'pipx reinstall-all'?" && pipx reinstall-all
fi

echo; echo "== 5/6 Herramientas fuera de pacman =="
sino "¿Ejecutar 'rustup update'?" && rustup update
sino "¿Ejecutar 'pipx upgrade-all' (PyPI no firma como pacman)?" && pipx upgrade-all

echo; echo "== 6/6 Verificación final =="
MEMORIA_PY="$HOME/Memoria/sistema/herramientas/memoria.py"
[ -f "$MEMORIA_PY" ] && python3 -I "$MEMORIA_PY" verificar | tail -1
sin_firma=""
for p in jdk25-openjdk jdk21-openjdk maven intellij-idea-oss rustup terraform tflint trivy gitleaks osv-scanner obsidian glab; do
  LC_ALL=C pacman -Qi "$p" >/dev/null 2>&1 || continue
  LC_ALL=C pacman -Qi "$p" | grep -q 'Validated By.*Signature' || sin_firma="$sin_firma $p"
done
[ -z "$sin_firma" ] && echo "Firmas: todos los paquetes vigilados siguen con firma." || echo "OJO, sin firma:$sin_firma"
echo "Java predeterminado: $(archlinux-java get 2>/dev/null)"
echo "Paquetes foráneos (pacman no los firma; se actualizan a mano):"; pacman -Qmq | sed 's/^/  /'
nuevo=$(ls /usr/lib/modules 2>/dev/null | sort -V | tail -1)
if [ -n "$nuevo" ] && [ "$nuevo" != "$kernel_antes" ]; then
  echo "Kernel nuevo ($nuevo, en uso $kernel_antes): reinicia y comprueba barra, pantallas y touchpad (DKMS)."
fi
echo "Listo. Si algo se rompió: arranca una instantánea desde el menú Limine."
