# Lo ejecuta el instalador de Magisk (no usar exit aqui).
ui_print "- Equipo: $(getprop ro.product.model) / $(getprop ro.board.platform) / API $API"

[ "$API" -ge 29 ] || abort "! Necesita Android 10 o superior."
[ -e /sys/devices/system/cpu/cpufreq/policy0/cpuinfo_max_freq ] || abort "! Este kernel no permite controlar la CPU."
[ -e /proc/self/cpuset ] || abort "! Este kernel no permite detectar el juego en pantalla."

# Los dos modulos a la vez se pisarian los ajustes.
OTHER=/data/adb/modules/selene_gameboost
if [ -d "$OTHER" ] && [ ! -f "$OTHER/disable" ] && [ ! -f "$OTHER/remove" ]; then
  abort "! Desactiva o elimina primero Selene GameBoost."
fi

DATA=/data/adb/gameboost
mkdir -p "$DATA"
# Una configuracion de otra version se guarda como .old y se reemplaza.
if [ -f "$DATA/config.conf" ] && ! grep -q "^CONFIG_VERSION=2" "$DATA/config.conf"; then
  mv -f "$DATA/config.conf" "$DATA/config.conf.old"
fi
if [ -f "$DATA/config.conf" ]; then
  ui_print "- Se conserva tu configuracion"
else
  cp "$MODPATH/config.conf" "$DATA/config.conf"
fi
chmod 700 "$DATA"
chmod 600 "$DATA/config.conf"

ui_print "- Reinicia, espera 1 minuto y pulsa Accion para ver el estado"
