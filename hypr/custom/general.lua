

-- Keyboard: latam everywhere, US only on the external Evision AK820
hl.config({ input = { kb_layout = "latam", numlock_by_default = true, accel_profile = "flat" } })
for _, name in ipairs({ "evision-ak820", "evision-ak820-keyboard" }) do
    hl.device({ name = name, kb_layout = "us" })
end

-- Monitors: automatic scale, as in the previous CachyOS config
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

-- Portátil: escala 1.25 (se ve más pequeño que con 1.5)
hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1.25 })
