#!/system/bin/sh
# Vigila si hay un juego en primer plano y aplica o quita los ajustes.
MODDIR=${0%/*}
. "$MODDIR/common.sh"

until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 5; done
sleep 30

mkdir -p "$DATA"
echo $$ > "$PIDFILE"
# Log nuevo en cada arranque; el anterior queda como .old
[ -f "$LOG" ] && mv -f "$LOG" "$LOG.old"
load_config

save_all_orig
apply_overlays
log_msg "Servicio listo"

ACTIVE=0
MISSES=0
LAST_PID=

start_session() {
  load_config
  ACTIVE=1
  HOT=0
  GAME=$FG_PKG
  T_START=$(date +%s)
  TEMP_START=$(read_temp)
  TEMP_MAX=${TEMP_START:-0}
  HOT_COUNT=0
  TICKS=0
  log_msg "Juego en pantalla: $GAME"

  # Solo al abrir el juego, no cada vez que vuelves a el.
  if [ "$FG_PID" != "$LAST_PID" ]; then
    am kill-all >/dev/null 2>&1 && log_msg 'RAM: OK' || log_msg 'RAM: fallo'
  fi
  LAST_PID=$FG_PID
  cmd wifi force-low-latency-mode enabled >/dev/null 2>&1 && log_msg 'WiFi: OK' || log_msg 'WiFi: no disponible'
  apply_overlay "$GAME"
}

# Lee lo que quedo aplicado de verdad, para comprobarlo despues.
log_check() {
  read_node "$PPM" | while read -r line; do log_msg "PPM $line"; done
  for p in "$CPUFREQ"/policy*; do
    log_msg "${p##*/}: min $(read_node "$p/scaling_min_freq") ahora $(read_node "$p/scaling_cur_freq")"
  done
  log_msg "Prioridad: $(read_node "$BOOST")"
}

tick_session() {
  TICKS=$((TICKS + 1))
  # Antes de reescribir los valores: asi se ve si el sistema los cambio.
  [ "$TICKS" = 6 ] && log_check
  temp=$(read_temp)
  # Sin lectura de temperatura no se fuerza la CPU.
  if [ -z "$temp" ]; then
    [ "$HOT" = 0 ] && log_msg "Sin temperatura: refuerzo de CPU apagado"
    HOT=1
    cpu_boost_off
    return
  fi
  [ "$temp" -gt "$TEMP_MAX" ] && TEMP_MAX=$temp

  if [ "$HOT" = 0 ] && [ "$temp" -ge "$TEMP_HOT" ]; then
    HOT=1
    HOT_COUNT=$((HOT_COUNT + 1))
    cpu_boost_off
    log_msg "Caliente ($temp): refuerzo de CPU apagado"
  elif [ "$HOT" = 1 ] && [ "$temp" -le "$TEMP_COOL" ]; then
    HOT=0
    log_msg "Temperatura normal ($temp): refuerzo de CPU activo"
  fi
  # Se repite en cada ciclo porque el sistema puede sobrescribirlo.
  [ "$HOT" = 0 ] && cpu_boost_on
}

end_session() {
  cpu_boost_off
  cmd wifi force-low-latency-mode disabled >/dev/null 2>&1
  secs=$(( $(date +%s) - T_START ))
  [ -f "$CSV" ] || echo "fecha,juego,segundos,temp_inicio,temp_max,veces_caliente" > "$CSV"
  echo "$(date '+%Y-%m-%d %H:%M'),$GAME,$secs,$TEMP_START,$TEMP_MAX,$HOT_COUNT" >> "$CSV"
  log_msg "Fin de sesion: ${secs}s, temp max $TEMP_MAX"
  ACTIVE=0
}

while true; do
  # Al desactivar o quitar el modulo en Magisk se deshace todo sin reiniciar.
  if [ -f "$MODDIR/disable" ] || [ -f "$MODDIR/remove" ]; then
    [ "$ACTIVE" = 1 ] && end_session
    restore_overlays
    log_msg "Modulo desactivado: ajustes revertidos"
    rm -f "$PIDFILE"
    exit 0
  fi

  if foreground_game; then
    MISSES=0
    [ "$ACTIVE" = 0 ] && start_session
    tick_session
  elif [ "$ACTIVE" = 1 ]; then
    # Dos fallos seguidos, para no cortar por un cambio momentaneo.
    MISSES=$((MISSES + 1))
    [ "$MISSES" -ge 2 ] && end_session
  fi
  sleep 5
done
