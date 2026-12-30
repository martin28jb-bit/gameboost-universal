# Funciones compartidas por service.sh y action.sh. Requiere MODDIR definido.

DATA=/data/adb/gameboost
LOG=$DATA/gameboost.log
CSV=$DATA/sesiones.csv
PIDFILE=$DATA/daemon.pid

# PPM solo existe en algunos MediaTek; en los demas se usa scaling_min_freq.
PPM=/proc/ppm/policy/hard_userlimit_min_cpu_freq
CPUFREQ=/sys/devices/system/cpu/cpufreq
BATT_TEMP=/sys/class/power_supply/battery/temp

# schedtune en kernels viejos, uclamp en los nuevos.
BOOST=/dev/stune/top-app/schedtune.boost
[ -e "$BOOST" ] || BOOST=/dev/cpuctl/top-app/cpu.uclamp.min

log_msg() {
  echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"
}

# Los valores del modulo sirven de respaldo si falta algo en el archivo activo.
load_config() {
  . "$MODDIR/config.conf"
  [ -f "$DATA/config.conf" ] && . "$DATA/config.conf"
  GAMES=$(echo $GAMES)  # una sola linea
  return 0
}

# write_node VALOR ARCHIVO
write_node() {
  [ -e "$2" ] || return 1
  { echo "$1" > "$2"; } 2>/dev/null
}

read_node() {
  cat "$1" 2>/dev/null
}

# Temperatura en decimas. Si el archivo falta o usa otra unidad, pregunta a Android.
read_temp() {
  rt=$(read_node "$BATT_TEMP")
  case "$rt" in
    [1-6][0-9][0-9]) echo "$rt" ;;
    *) dumpsys battery 2>/dev/null | sed -n 's/^ *temperature: *//p' | head -n 1 ;;
  esac
}

# save_orig NOMBRE ARCHIVO: guarda el valor de reposo. El sistema lo sube
# por momentos, asi que se queda con el menor de 3 lecturas.
save_orig() {
  so_min=
  for so_i in 1 2 3; do
    so_v=$(read_node "$2")
    so_v=${so_v%%.*}
    case "$so_v" in
      ''|*[!0-9]*) ;;
      *) if [ -z "$so_min" ] || [ "$so_v" -lt "$so_min" ]; then so_min=$so_v; fi ;;
    esac
    sleep 1
  done
  rm -f "$DATA/orig/$1"
  if [ -n "$so_min" ]; then echo "$so_min" > "$DATA/orig/$1"; fi
}

save_all_orig() {
  mkdir -p "$DATA/orig"
  save_orig boost "$BOOST"
  for sa_p in "$CPUFREQ"/policy*; do
    save_orig "${sa_p##*/}" "$sa_p/scaling_min_freq"
  done
}

# restore_orig NOMBRE ARCHIVO
restore_orig() {
  if [ -f "$DATA/orig/$1" ]; then write_node "$(cat "$DATA/orig/$1")" "$2"; fi
}

# pick_freq OBJETIVO DIR: menor frecuencia disponible >= objetivo
pick_freq() {
  pf_best=0
  for pf_f in $(read_node "$2/scaling_available_frequencies"); do
    if [ "$pf_f" -ge "$1" ]; then
      if [ "$pf_best" -eq 0 ] || [ "$pf_f" -lt "$pf_best" ]; then
        pf_best=$pf_f
      fi
    fi
  done
  if [ "$pf_best" -gt 0 ]; then echo "$pf_best"; else echo "$1"; fi
}

cpu_boost_on() {
  cb_i=0
  for cb_p in "$CPUFREQ"/policy*; do
    cb_max=$(read_node "$cb_p/cpuinfo_max_freq")
    if [ -n "$cb_max" ]; then
      cb_f=$(pick_freq $((cb_max / 100 * CPU_MIN_PCT)) "$cb_p")
      if [ -e "$PPM" ]; then
        write_node "$cb_i $cb_f" "$PPM"
      else
        write_node "$cb_f" "$cb_p/scaling_min_freq"
      fi
    fi
    cb_i=$((cb_i + 1))
  done
  if [ "$TOPAPP_BOOST" -gt 0 ]; then write_node "$TOPAPP_BOOST" "$BOOST"; fi
  return 0
}

cpu_boost_off() {
  cb_i=0
  for cb_p in "$CPUFREQ"/policy*; do
    if [ -e "$PPM" ]; then
      write_node "$cb_i -1" "$PPM"
    else
      restore_orig "${cb_p##*/}" "$cb_p/scaling_min_freq"
    fi
    cb_i=$((cb_i + 1))
  done
  restore_orig boost "$BOOST"
  return 0
}

# Librerias de los motores de juego mas usados (Unity, Unreal, Cocos, Godot...).
ENGINES='lib/[^/]+/lib(unity|il2cpp|UE4|Unreal|cocos[a-z0-9]*|godot_android|gdx|yoyo|roblox|minecraftpe|g)\.so'
TOP_APP=/dev/cpuset/top-app/cgroup.procs
FOUND_GAMES=
NOT_GAMES=

# has_engine PAQUETE: mira dentro del APK si trae un motor de juego.
has_engine() {
  for he_apk in $(pm path "$1" 2>/dev/null | sed 's/^package://'); do
    case "$he_apk" in /data/*) ;; *) return 1 ;; esac
    unzip -l "$he_apk" 2>/dev/null | grep -qE "$ENGINES" && return 0
  done
  return 1
}

# is_game PAQUETE: recuerda el resultado para revisar cada app una sola vez.
is_game() {
  case " $GAMES $FOUND_GAMES " in *" $1 "*) return 0 ;; esac
  case " $NOT_GAMES " in *" $1 "*) return 1 ;; esac
  if has_engine "$1"; then
    FOUND_GAMES="$FOUND_GAMES $1"
    return 0
  fi
  NOT_GAMES="$NOT_GAMES $1"
  return 1
}

foreground_pids() {
  fp_pids=$(read_node "$TOP_APP")
  if [ -n "$fp_pids" ]; then
    echo "$fp_pids"
  else
    fp_pkg=$(dumpsys activity activities 2>/dev/null | sed -n 's/.*ResumedActivity.* u[0-9]* \([^/ ]*\)\/.*/\1/p' | head -n 1)
    [ -n "$fp_pkg" ] && /system/bin/pidof "$fp_pkg"
  fi
}

# Deja en FG_PID y FG_PKG el juego en pantalla; falla si no hay ninguno.
# No se debe llamar con $(...): perderia lo que recuerda is_game.
foreground_game() {
  for FG_PID in $(foreground_pids); do
    FG_PKG=$({ tr -d '\000' < "/proc/$FG_PID/cmdline"; } 2>/dev/null)
    case "$FG_PKG" in
      */*|*:*|*' '*) continue ;;
      *.*) is_game "$FG_PKG" && return 0 ;;
    esac
  done
  return 1
}

# Devuelve la configuracion original de resolucion de cada juego.
# Cada archivo de overlay/ guarda el valor que habia antes ("null" = ninguno).
restore_overlays() {
  for ro_file in "$DATA"/overlay/*; do
    [ -f "$ro_file" ] || continue
    ro_pkg=${ro_file##*/}
    ro_old=$(cat "$ro_file")
    if [ -z "$ro_old" ] || [ "$ro_old" = null ]; then
      device_config delete game_overlay "$ro_pkg" >/dev/null 2>&1
    else
      device_config put game_overlay "$ro_pkg" "$ro_old" >/dev/null 2>&1
    fi
    cmd game mode standard "$ro_pkg" >/dev/null 2>&1
    rm -f "$ro_file"
    log_msg "Resolucion original restaurada: $ro_pkg"
  done
}

set_overlay_cfg() {
  OVERLAY_CFG=
  [ "$(getprop ro.build.version.sdk)" -ge 33 ] || return 0
  case "$DOWNSCALE" in
    0.9|0.85|0.8|0.75|0.7) OVERLAY_CFG="mode=2,downscaleFactor=$DOWNSCALE" ;;
  esac
}

# apply_overlay PAQUETE: el juego lo toma la proxima vez que se abre.
apply_overlay() {
  [ -n "$OVERLAY_CFG" ] || return 0
  pm path "$1" >/dev/null 2>&1 || return 0
  mkdir -p "$DATA/overlay"
  if [ ! -f "$DATA/overlay/$1" ]; then
    device_config get game_overlay "$1" > "$DATA/overlay/$1" 2>/dev/null
  fi
  [ "$(device_config get game_overlay "$1" 2>/dev/null)" = "$OVERLAY_CFG" ] && return 0
  device_config put game_overlay "$1" "$OVERLAY_CFG" >/dev/null 2>&1
  cmd game mode performance "$1" >/dev/null 2>&1
  log_msg "Pedido $OVERLAY_CFG: $1"
}

# Los juegos de la lista y los que ya se detectaron en otros arranques.
apply_overlays() {
  set_overlay_cfg
  if [ -z "$OVERLAY_CFG" ]; then restore_overlays; return 0; fi
  for ao_pkg in $GAMES $(ls "$DATA/overlay" 2>/dev/null); do
    apply_overlay "$ao_pkg"
  done
}
