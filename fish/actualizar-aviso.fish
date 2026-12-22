# Recuerda verificar una actualización pendiente (la crea `actualizar-todo aplicar`; la borra `actualizar-todo verificar`)
if status is-interactive; and test -f ~/.local/state/actualizar-todo/pendiente.env
    echo (set_color yellow)"Hay una actualización sin verificar: ejecuta  actualizar-todo verificar"(set_color normal)
end
