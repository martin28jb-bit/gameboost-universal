#!/system/bin/sh
# Boton "Accion" de Magisk: muestra el estado, no cambia nada.
MODDIR=${0%/*}
. "$MODDIR/common.sh"
load_config

show() {
  if [ -e "$2" ]; then echo "  [OK] $1: $(read_node "$2" | head -c 30 | tr '\n' ' ')"; else echo "  [--] $1: no existe"; fi
}

echo "== GameBoost Universal =="
echo "Equipo: $(getprop ro.product.device) / Android $(getprop ro.build.version.release)"
echo "Procesador: $(getprop ro.board.platform) $(getprop ro.soc.model)"
echo "Kernel: $(uname -r)"

daemon=$(read_node "$PIDFILE")
if [ -n "$daemon" ] && [ -d "/proc/$daemon" ]; then
  echo "Servicio: activo (PID $daemon)"
else
  echo "Servicio: DETENIDO (reinicia o espera 1 minuto tras encender)"
fi

echo
echo "Controles del kernel:"
if [ -e "$PPM" ]; then echo "  CPU por PPM (MediaTek)"; else echo "  CPU por scaling_min_freq"; fi
show "Prioridad" "$BOOST"
echo "  Temp. bateria (decimas): $(read_temp)"
for p in "$CPUFREQ"/policy*; do
  max=$(read_node "$p/cpuinfo_max_freq")
  if [ -n "$max" ]; then echo "  ${p##*/}: max $max, refuerzo $(pick_freq $((max / 100 * CPU_MIN_PCT)) "$p")"; fi
done


echo
echo "Escala de resolucion: $DOWNSCALE"
echo
echo "Ultimas sesiones:"
tail -n 3 "$CSV" 2>/dev/null | while IFS=, read -r when game secs t0 tmax hot; do
  [ "$when" = fecha ] && continue
  echo "  $when: ${secs}s"
  echo "    temp $t0 a $tmax, caliente $hot veces"
done
echo
echo "Registro:"
tail -n 25 "$LOG" 2>/dev/null

echo
echo "Juegos que reconoce (tarda un poco):"
for pkg in $(pm list packages -3 | sed 's/^package://'); do
  is_game "$pkg" && echo "  $pkg"
done
echo "Fin"
