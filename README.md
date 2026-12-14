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
| `hypr/custom` | teclado `latam` (y `us` en un Evision AK820), escala 1.25, GPU principal |
| `camara` | servicio de usuario con los ajustes de la webcam HP TrueVision (`~/.config/systemd/user`) |
| `udev` | nombres fijos para las dos GPU (van en `/etc/udev/rules.d`) |
| `fish` | rutas del SDK de Android y paquetes globales de npm/pnpm sin sudo |
| `nvim` | Neovim sobre LazyVim (LSP, formateo, depurador, pruebas); copiar a `~/.config/nvim` |
| `scripts` | instalación de illogical-impulse, herramientas de desarrollo, editores y juegos |
| `diagnostico` | scripts usados para investigar el touchpad |

Las direcciones PCI (`01:00.0`, `05:00.0`) y los nombres de dispositivos son de este equipo: revísalos antes de usar nada en otro.

## Claude Desktop en Hyprland

Si avisa de que no puede guardar contraseñas, abrirlo con `claude-desktop --password-store=gnome-libsecret` (se puede añadir a las líneas `Exec` de su archivo `.desktop`).

## Juegos

`scripts/instalar-juegos.sh` instala Discord, Sober (Roblox) y Bottles (programas de Windows, con acceso solo a `~/Juegos`).

Si en Sober la ventana *Security* se queda en blanco, se puede probar:

    flatpak override --user --env=WEBKIT_DISABLE_DMABUF_RENDERER=1 --env=WEBKIT_DISABLE_COMPOSITING_MODE=1 org.vinegarhq.Sober

No confirmamos que lo arregle: entramos con *Quick Sign-in* desde un navegador con la sesión ya abierta.

## Licencia

`nvim/` parte de [LazyVim starter](https://github.com/LazyVim/starter) (Apache-2.0, ver `nvim/LICENSE`). El código de `touchpad/` viene del kernel Linux y mantiene su licencia GPL-2.0 (ver cabeceras).
