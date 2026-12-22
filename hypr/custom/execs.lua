-- Tras arrancar una instantánea de Snapper desde Limine, avisa de que hay que restaurarla.
-- En un arranque normal solo imprime "You are not in a snapshot." y no hace nada.
hl.on("hyprland.start", function ()
    hl.exec_cmd("limine-snapper-restore --notify")
end)
