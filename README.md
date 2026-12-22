# CachyOS en HP Pavilion Gaming 15-ec1037la

Ryzen (Radeon Renoir) + GTX 1650 Ti, Hyprland con [illogical-impulse](https://github.com/end-4/dots-hyprland).

## Touchpad ELAN0718 (04F3:30FD) que no funciona

**Síntoma:** en un arranque normal el touchpad no aparece y el registro dice:

    i2c_hid_acpi i2c-ELAN0718:00: failed to fetch HID descriptor: -121

Arrancando a través del menú `F9` de la BIOS sí funciona.

**Lo que medimos:** el chip está vivo, pero en un arranque normal contesta solo entre un 7 % y un 16 % de las veces (100 lecturas por prueba). El controlador `i2c-hid` del kernel se rinde enseguida.

**Solución:** el mismo `i2c-hid` del kernel 7.3.8, reintentando cada mensaje hasta 200 veces cuando nadie contesta. Ver [`touchpad/reintentos.patch`](touchpad/reintentos.patch). No sabemos por qué falla el chip: esto rodea el problema.

    bash touchpad/probar.sh        # prueba temporal, hasta reiniciar
    bash touchpad/instalar.sh      # permanente, con DKMS
    bash touchpad/desinstalar.sh   # volver al original

Después de instalar, apaga y enciende. Probado en `linux-cachyos` 7.3.8, incluidos los gestos y la suspensión y reanudación; para `linux-cachyos-lts` 6.18 compila, pero no se ha probado en uso. `instalar.sh` usa `limine-mkinitcpio`: con otro gestor de arranque hay que cambiar esa línea.

No sirvió: kernel LTS, apagado completo, reiniciar el bus I2C, retardo de arranque en la BIOS ni `efibootmgr -t`.

## Resto de la configuración

| Carpeta | Contenido |
|---|---|
| `hypr/custom` | teclado `latam` (y `us` en un Evision AK820), escala 1.25, GPU principal; `execs.lua` avisa tras arrancar una instantánea de Snapper |
| `camara` | servicio de usuario con los ajustes de la webcam HP TrueVision (`~/.config/systemd/user`) |
| `pantalla-inicio` | diseño de la pantalla de inicio (noctalia-greeter) |
| `blender` | acceso que abre Blender con la NVIDIA |
| `udev` | nombres fijos para las dos GPU (van en `/etc/udev/rules.d`) |
| `fish` | rutas del SDK de Android, `JAVA_HOME` (sigue al Java predeterminado de `archlinux-java`) y paquetes globales de npm/pnpm sin sudo; copiar a `~/.config/fish/conf.d`; incluye un aviso si hay una actualización sin verificar |
| `nvim` | Neovim sobre LazyVim (LSP, formateo, depurador, pruebas); copiar a `~/.config/nvim` |
| `scripts` | instalación de illogical-impulse, herramientas de desarrollo, editores y juegos, y actualización con comprobación de compatibilidad (`actualizar.sh`) |
| `diagnostico` | scripts usados para investigar el touchpad |

Las direcciones PCI (`01:00.0`, `05:00.0`) y los nombres de dispositivos son de este equipo: revísalos antes de usar nada en otro.

## Claude Desktop en Hyprland

Si avisa de que no puede guardar contraseñas, abrirlo con `claude-desktop --password-store=gnome-libsecret` (se puede añadir a las líneas `Exec` de su archivo `.desktop`).

## Juegos

`scripts/instalar-juegos.sh` instala Discord, Sober (Roblox) y Bottles (programas de Windows, con acceso solo a `~/Juegos`).

Si en Sober la ventana *Security* se queda en blanco, se puede probar:

    flatpak override --user --env=WEBKIT_DISABLE_DMABUF_RENDERER=1 --env=WEBKIT_DISABLE_COMPOSITING_MODE=1 org.vinegarhq.Sober

No confirmamos que lo arregle: entramos con *Quick Sign-in* desde un navegador con la sesión ya abierta.

## Discos NTFS al arrancar

`scripts/montar-discos.sh` añade a `/etc/fstab` las particiones que indiques por etiqueta, para que no pidan clave al abrirlas. Primero revisa con `--ver`. Cualquier programa de tu usuario podrá leerlas y modificarlas. Para deshacer: `sudo cp /etc/fstab.original /etc/fstab`.

## Llavero al iniciar sesión

Con greetd, el llavero de GNOME pide la clave otra vez. `scripts/llavero-al-entrar.sh` lo desbloquea con la de inicio de sesión. Para deshacer: `sudo cp /etc/pam.d/greetd.original /etc/pam.d/greetd`.

## Pantalla de inicio

En `pantalla-inicio/`: copia tu imagen como `fondo.jpg` y ejecuta `sudo ./instalar.sh` (`deshacer.sh` lo revierte). El diseño está preparado, pero no hemos confirmado cómo se ve al arrancar.

## Blender con la NVIDIA

Copia `blender/blender.desktop` a `~/.local/share/applications/`. En Blender, *Preferences → System → OptiX*; con OptiX no hizo falta instalar `cuda`.

## Actualizar todo comprobando que encaje

`scripts/actualizar.sh` (con `actualizar.py` al lado) actualiza el sistema y las herramientas, y antes y después comprueba que las versiones sean compatibles entre sí. Un enlace en `~/.local/bin` permite llamarlo desde cualquier sitio: `ln -s ~/cachyos-hp-15ec/scripts/actualizar.sh ~/.local/bin/actualizar-todo`.

    actualizar-todo comprobar [proyecto ...]   # solo lee: no instala ni pide contraseña
    actualizar-todo aplicar   [proyecto ...]   # protecciones → respaldo e instantánea → sudo pacman -Syu → posterior → rustup/pipx → firmas
    actualizar-todo verificar                  # tras reiniciar: comprueba que todo funciona; si no, cómo volver atrás
    actualizar-todo volver [paquete ...]       # baja a su versión anterior (de la caché, con firma) lo de la última actualización

Pregunta antes de cada paso y nunca usa `--noconfirm`, `pacman -Sy` ni toca `SigLevel`. La compatibilidad se comprueba de verdad en copias temporales: `uv` resuelve los `requirements*.txt` y `npm` (`--package-lock-only`) los `package.json`, con las versiones fijadas y con las últimas; también cruza Java con Gradle (tabla de docs.gradle.org), `required_version` de Terraform con el instalado y los `engines` de cada MCP fijado con tu Node. Necesita `uv`, `npm`, `pipx` y `checkupdates` (`pacman-contrib`); `pip-audit`, `terraform` y `rustup` si los usas.

También hay un acceso de escritorio que abre una terminal con `aplicar`: `sed "s|@HOME@|$HOME|" scripts/actualizar-todo.desktop > ~/.local/share/applications/actualizar-todo.desktop` (usa `kitty --hold`, así la ventana no se cierra al terminar).

**Protección y vuelta atrás.** Antes de `pacman -Syu`, `aplicar` se niega a seguir si pacman está en uso, si quedan menos de 5 GB libres o si la batería está por debajo del 40 % sin cargador; guarda un respaldo de la configuración, la lista de paquetes con versiones y una instantánea de Snapper (la raíz debe ser Btrfs; `/home` es otro subvolumen y no se revierte). Si `pacman` falla, se detiene sin tocar firmas. Tras actualizar deja un marcador y la lista de lo cambiado en `~/.local/state/actualizar-todo`; el primer terminal fish que abras tras reiniciar te recuerda ejecutar `verificar` (`fish/actualizar-aviso.fish`). `verificar` comprueba el kernel en uso, las unidades de systemd, los módulos DKMS, el touchpad, Hyprland, la red, la consistencia de pacman y las herramientas, y compara la configuración versionada con la del sistema. Si algo falla ofrece, de menos a más drástico: `volver` con paquetes sueltos, `volver` con todos, o arrancar la instantánea desde el menú de Limine y ejecutar `sudo limine-snapper-restore`.

**Probado:** `comprobar`, incluida la detección de tres incompatibilidades sembradas; `verificar` en el sistema real, en el caso de fallo y en el de éxito; la extracción de cambios del registro de pacman y la búsqueda de paquetes y firmas en la caché para `volver` (respondiendo que no a `sudo`). **No probado:** `aplicar` completo, `pacman -U` real y la restauración completa con Limine (necesitan `sudo` y un reinicio).

## Licencia

`nvim/` parte de [LazyVim starter](https://github.com/LazyVim/starter) (Apache-2.0, ver `nvim/LICENSE`). El código de `touchpad/` viene del kernel Linux y mantiene su licencia GPL-2.0 (ver cabeceras).
