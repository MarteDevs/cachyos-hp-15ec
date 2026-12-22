#!/bin/sh
# Actualiza el sistema y las herramientas comprobando que las versiones encajen entre sí, con
# respaldo antes, protección durante y verificación después de reiniciar (con vuelta atrás).
#   actualizar.sh [comprobar] [proyecto ...]  solo lee: no instala nada ni pide contraseña
#   actualizar.sh aplicar [proyecto ...]      protecciones -> respaldo e instantánea -> sudo pacman -Syu
#                                             -> comprobación posterior -> rustup/pipx -> verificación
#   actualizar.sh verificar                   tras reiniciar: comprueba que todo funciona y, si no, cómo volver
#   actualizar.sh volver [paquete ...]        baja a su versión anterior (de la caché, con firma) los paquetes
#                                             de la última actualización; sin nombres, todos
# Pide confirmación en cada paso y NUNCA usa --noconfirm, `pacman -Sy` ni toca SigLevel.
# Sin proyectos como argumento, revisa el backend de referencia de ~/Memoria si existe; si no, la carpeta actual.
# Si existe ~/Memoria, además verifica esa memoria al terminar (nota personal, fuera de este repositorio).
set -u
AQUI=$(CDPATH= cd -- "$(dirname -- "$(readlink -f -- "$0")")" && pwd)
COMPROBAR="$AQUI/actualizar.py"
REPO=$(CDPATH= cd -- "$AQUI/.." && pwd)
ESTADO=${ACTUALIZAR_ESTADO:-$HOME/.local/state/actualizar-todo}
CACHE=${ACTUALIZAR_CACHE:-/var/cache/pacman/pkg}

case "${1:-}" in
  comprobar|aplicar|verificar|volver) modo=$1; shift ;;
  *) modo=comprobar ;;
esac

sino() { printf '%s [s/N] ' "$1"; read -r r; [ "$r" = s ] || [ "$r" = S ]; }
corta() { echo "ALTO: $1"; exit 1; }

# ---------------------------------------------------------------- verificar
verificar() {
  mal=0
  echo "== Verificación tras la actualización =="
  [ -f "$ESTADO/pendiente.env" ] && . "$ESTADO/pendiente.env"
  chequea() { n=$1; shift; if "$@" >/dev/null 2>&1; then echo "  OK     $n"; else echo "  FALLA  $n"; mal=$((mal + 1)); fi; }
  k=$(uname -r); export k
  nuevo=$(ls /usr/lib/modules 2>/dev/null | sort -V | tail -1)
  if [ -n "$nuevo" ] && [ "$nuevo" != "$k" ]; then
    echo "  AVISO  usas el kernel $k y hay otro instalado ($nuevo): reinicia y vuelve a ejecutar esta verificación"
  else
    echo "  OK     kernel en uso al día ($k)"
  fi
  chequea "unidades de systemd fallidas: no más que antes (${FALLIDAS_ANTES:-0})" \
    sh -c '[ "$(systemctl --failed --no-legend 2>/dev/null | wc -l)" -le "$1" ]' sh "${FALLIDAS_ANTES:-0}"
  chequea "módulos DKMS compilados para el kernel en uso" \
    sh -c '[ -z "$(dkms status 2>/dev/null | grep -F "$k" | grep -v installed)" ]'
  if dkms status 2>/dev/null | grep -q i2c-hid-elan; then
    chequea "touchpad ELAN detectado" sh -c 'grep -qiE "ELAN0718|touchpad" /proc/bus/input/devices'
  fi
  [ -n "${WAYLAND_DISPLAY:-}" ] && chequea "Hyprland en marcha" pgrep -x Hyprland
  command -v nmcli >/dev/null 2>&1 && chequea "red conectada" sh -c 'nmcli -t -f STATE general | grep -q connected'
  chequea "base de paquetes consistente (pacman -Dk)" pacman -Dkq
  for c in "java -version" "javac -version" "rustc --version" "cargo --version" "node -v" "python3 -V" "git --version" "terraform version"; do
    set -- $c
    command -v "$1" >/dev/null 2>&1 && chequea "$c" $c
  done
  echo "  -- configuración versionada frente a la del sistema (solo informa):"
  d=0
  for par in "fish:$HOME/.config/fish/conf.d" "hypr/custom:$HOME/.config/hypr/custom" "camara:$HOME/.config/systemd/user"; do
    src=${par%%:*}; dst=${par#*:}
    for f in "$REPO/$src"/*; do
      [ -f "$f" ] || continue
      b=$(basename "$f")
      if [ ! -f "$dst/$b" ]; then echo "     no instalado: $dst/$b"; d=$((d + 1))
      elif ! cmp -s "$f" "$dst/$b"; then echo "     difiere: $dst/$b"; d=$((d + 1)); fi
    done
  done
  [ "$d" -eq 0 ] && echo "     todo coincide"
  echo
  if [ "$mal" -eq 0 ]; then
    echo "TODO CORRECTO."
    if [ -f "$ESTADO/pendiente.env" ]; then
      rm -f "$ESTADO/pendiente.env"
      echo "Actualización dada por buena. La instantánea #${SNAPSHOT:-?} la borra sola el limpiador de snapper cuando toque."
    fi
    return 0
  fi
  echo "HAY $mal COMPROBACIONES FALLIDAS. Para volver atrás, de menos a más drástico:"
  echo "  1) Solo algunos paquetes:    actualizar-todo volver <paquete> ...   (los de la lista en $ESTADO/cambios.txt)"
  echo "  2) Todos los de la última actualización:  actualizar-todo volver"
  echo "     (bajar paquetes sueltos puede dejar el sistema a medias entre versiones; si dudas, usa la 3)"
  echo "  3) Todo el sistema como estaba: reinicia, en el menú de Limine elige la instantánea${SNAPSHOT:+ #$SNAPSHOT}"
  echo "     «antes de actualizar-todo» (o la «pre» de pacman), arranca y ejecuta  sudo limine-snapper-restore"
  echo "     /home es otro subvolumen: tus archivos personales no se tocan. (Vuelta completa NO probada aún.)"
  echo "  4) Si no arranca: el mismo menú de Limine, sin necesidad de este script."
  return 1
}

# ------------------------------------------------------------------- volver
volver() {
  [ -f "$ESTADO/cambios.txt" ] || corta "no hay registro de la última actualización ($ESTADO/cambios.txt); usa la instantánea desde el menú de Limine"
  lista=""; falta=""
  while read -r nombre vieja nueva; do
    [ -n "$nombre" ] || continue
    if [ $# -gt 0 ]; then case " $* " in *" $nombre "*) ;; *) continue ;; esac; fi
    f=$(ls "$CACHE/$nombre-$vieja-"*.pkg.tar.zst 2>/dev/null | head -1)
    if [ -n "$f" ] && [ -f "$f.sig" ]; then lista="$lista $f"; else falta="$falta $nombre"; fi
  done < "$ESTADO/cambios.txt"
  [ -n "$falta" ] && corta "no hay paquete y firma en la caché para:$falta. No bajo nada a medias; usa la instantánea de Limine"
  [ -n "$lista" ] || corta "ningún paquete coincide con lo pedido"
  echo "Se bajarán $(echo $lista | wc -w) paquetes a su versión anterior (pacman verifica la firma de cada uno):"
  for f in $lista; do echo "  $(basename "$f")"; done | head -12
  [ "$(echo $lista | wc -w)" -gt 12 ] && echo "  … y $(( $(echo $lista | wc -w) - 12 )) más"
  sino "¿Ejecutar 'sudo pacman -U' con esos paquetes?" || corta "no se bajó nada"
  # shellcheck disable=SC2086
  sudo pacman -U $lista || corta "pacman -U falló; no se cambió nada más"
  echo "Hecho. Reinicia y ejecuta: actualizar-todo verificar"
}

case "$modo" in
  comprobar) exec python3 -I "$COMPROBAR" comprobar "$@" ;;
  verificar) verificar; exit $? ;;
  volver) volver "$@"; exit $? ;;
esac

# ------------------------------------------------------------------- aplicar
echo "== 0/6 Protecciones antes de empezar =="
[ -e /var/lib/pacman/db.lck ] && corta "pacman está en uso (existe /var/lib/pacman/db.lck)"
libre=$(df -Pk / | awk 'NR==2{print int($4/1048576)}')
[ "$libre" -ge 5 ] || corta "quedan solo ${libre} GB libres en /; hacen falta al menos 5 (paquetes e instantáneas)"
for b in /sys/class/power_supply/BAT*; do
  [ -d "$b" ] || continue
  cap=$(cat "$b/capacity"); st=$(cat "$b/status")
  if [ "$st" = Discharging ]; then
    [ "$cap" -ge 40 ] || corta "batería al $cap% y sin cargador: conéctalo antes de actualizar"
    echo "AVISO: funcionas con batería ($cap%). Mejor conectado al cargador."
  fi
done
echo "Espacio libre: ${libre} GB; sin bloqueos de pacman; batería correcta."

echo; echo "== 1/6 Comprobación previa (versiones y compatibilidad) =="
python3 -I "$COMPROBAR" comprobar "$@"
if [ $? -ne 0 ]; then
  echo "Hay errores de compatibilidad (arriba)."
  sino "¿Seguir de todos modos?" || corta "revisa los errores antes de actualizar"
fi

echo; echo "== 2/6 Respaldo e instantánea =="
sello=$(date +%F-%H%M)
lista=""
for d in .config/hypr .config/illogical-impulse .config/quickshell .config/kitty .config/fish; do
  [ -e "$HOME/$d" ] && lista="$lista $d"
done
mkdir -p "$HOME/Respaldos"
destino="$HOME/Respaldos/config-$sello.tar.gz"
( umask 077; tar czf "$destino" -C "$HOME" $lista ) || corta "el respaldo falló; no sigo"
( umask 077; pacman -Q > "$HOME/Respaldos/paquetes-$sello.txt" ) || corta "no pude guardar la lista de paquetes; no sigo"
echo "Respaldo de configuración: $destino"
echo "Lista de paquetes y versiones: $HOME/Respaldos/paquetes-$sello.txt"
command -v snapper >/dev/null 2>&1 || corta "snapper no está instalado: sin instantánea no actualizo"
snap=$(sudo snapper -c root create --type single --cleanup-algorithm number --print-number \
  --description "antes de actualizar-todo $sello") || corta "no se pudo crear la instantánea; no sigo"
echo "Instantánea #$snap creada (podrás volver a ella desde el menú de Limine)."
trap 'echo; echo "Interrumpido. Si pacman llegó a tocar algo, vuelve con la instantánea #'"$snap"' (menú de Limine + sudo limine-snapper-restore) o con: actualizar-todo volver"; exit 130' INT TERM
mkdir -p "$ESTADO"; chmod 700 "$ESTADO"
fallidas_antes=$(systemctl --failed --no-legend 2>/dev/null | wc -l)

echo; echo "== 3/6 Sistema (pacman) =="
py_antes=$(python3 -c 'import sys;print("%d.%d"%sys.version_info[:2])')
kernel_antes=$(uname -r)
ini=$(date +%Y-%m-%dT%H:%M:%S)
checkupdates >/dev/null 2>&1; c=$?
if [ "$c" -eq 2 ]; then
  echo "El sistema ya está al día."
elif sino "¿Ejecutar 'sudo pacman -Syu'? (te pedirá la contraseña y mostrará los avisos)"; then
  sudo pacman -Syu || corta "pacman falló (firmas, espejo o conflicto). No sigo y NO se desactiva ninguna verificación. Si algo quedó a medias: instantánea #$snap o 'actualizar-todo volver'"
  awk -v ini="$ini" '/\[ALPM\] upgraded/ { if (substr($1, 2, 19) >= ini) print }' /var/log/pacman.log \
    | sed -n 's/.*upgraded \([^ ]*\) (\(.*\) -> \(.*\))/\1 \2 \3/p' > "$ESTADO/cambios.txt"
  printf 'FECHA=%s\nSNAPSHOT=%s\nKERNEL_ANTES=%s\nFALLIDAS_ANTES=%s\nRESPALDO=%s\n' \
    "$sello" "$snap" "$kernel_antes" "$fallidas_antes" "$destino" > "$ESTADO/pendiente.env"
  echo "$(wc -l < "$ESTADO/cambios.txt") paquetes actualizados (lista en $ESTADO/cambios.txt)."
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
echo "(rustup y pipx viven en tu /home: la instantánea del sistema NO las cubre)"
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
echo
if [ -f "$ESTADO/pendiente.env" ]; then
  echo "AHORA: reinicia el equipo y, al volver, ejecuta:  actualizar-todo verificar"
  echo "(el primer terminal fish que abras te lo recordará). Si algo falla, te dirá cómo volver atrás."
fi
