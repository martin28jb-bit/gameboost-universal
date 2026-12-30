#!/system/bin/sh
# CPU, prioridad y WiFi vuelven solos al reiniciar. Solo la escala de
# resolucion es persistente. Va en segundo plano para no frenar el arranque,
# y no usa common.sh porque Magisk borra la carpeta del modulo.
(
  DATA=/data/adb/gameboost
  until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done
  for f in "$DATA"/overlay/*; do
    [ -f "$f" ] || continue
    pkg=${f##*/}
    old=$(cat "$f")
    if [ -z "$old" ] || [ "$old" = null ]; then
      device_config delete game_overlay "$pkg"
    else
      device_config put game_overlay "$pkg" "$old"
    fi
    cmd game mode standard "$pkg"
  done
  rm -rf /data/adb/gameboost
) >/dev/null 2>&1 &
