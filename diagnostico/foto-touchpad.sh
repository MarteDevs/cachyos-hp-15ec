#!/usr/bin/env bash
# Toma una "foto" del hardware del touchpad. Solo lee; instala acpica (descompilador ACPI).
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"
user=${SUDO_USER:?}

if grep -q 'ELAN0718' /proc/bus/input/devices; then modo=funciona; else modo=falla; fi
out="/home/$user/touchpad-diag/$modo"
mkdir -p "$out"

pacman -S --needed --noconfirm acpica >/dev/null || echo "AVISO: no se pudo instalar acpica"

# Pines: aquí se vería si el touchpad recibe energía o sale de reinicio.
cat /sys/kernel/debug/gpio >"$out/gpio.txt" 2>&1
cat /sys/kernel/debug/pinctrl/AMDI0030:00/pins >"$out/pines.txt" 2>&1
cat /proc/interrupts >"$out/interrupts.txt"
journalctl -k -b --no-pager >"$out/kernel.txt"

# Ajustes de velocidad y tiempos del bus I2C (registros del controlador).
python3 -I - >"$out/i2c.txt" 2>&1 <<'EOF'
import mmap, os, re, struct
base = None
for line in open('/proc/iomem'):
    if 'AMDI0010:03' in line:
        base = int(re.match(r'\s*([0-9a-f]+)', line).group(1), 16)
        break
if not base:
    raise SystemExit('sin direccion del controlador')
open('/sys/bus/platform/devices/AMDI0010:03/power/control', 'w').write('on')
fd = os.open('/dev/mem', os.O_RDONLY | os.O_SYNC)
m = mmap.mmap(fd, 4096, mmap.MAP_SHARED, mmap.PROT_READ, offset=base)
for name, off in [('CON',0),('TAR',4),('SS_HCNT',0x14),('SS_LCNT',0x18),('FS_HCNT',0x1c),
                  ('FS_LCNT',0x20),('SDA_HOLD',0x7c),('ENABLE_STATUS',0x9c),('TX_ABRT',0x80)]:
    print(name, hex(struct.unpack_from('<I', m, off)[0]))
EOF
echo auto >/sys/bus/platform/devices/AMDI0010:03/power/control

# Tablas ACPI: el "manual" que la BIOS le da al sistema sobre el touchpad.
mkdir -p "$out/acpi"
cp /sys/firmware/acpi/tables/DSDT /sys/firmware/acpi/tables/SSDT* "$out/acpi/"

chown -R "$user": "/home/$user/touchpad-diag"
echo ">>> Foto guardada: $modo"
