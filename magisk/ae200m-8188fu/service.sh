#!/system/bin/sh
# Auto-detect RTL8188EU USB WiFi adapter (0bda:0179), load 8188eu.ko,
# put its interface into monitor mode, and play the alert sound on plug-in.
PATH=/debug_ramdisk:/sbin:/system/bin:/system/xbin:$PATH
MOD="/data/adb/modules/ae200m-8188fu/8188eu.ko"
ALERT_CMD="/data/data/com.termux/files/usr/bin/play-rtl-alert"
LOG="/data/local/tmp/rtl8188eu-auto.log"
DONE_FLAG="/dev/.rtl8188eu_ready"
IFACE=""
IW=""

log() { echo "$(date) $*" >> "$LOG"; }

find_iw() {
  for c in /data/data/com.termux/files/usr/bin/iw /system/bin/iw; do
    if [ -x "$c" ]; then
      echo "$c"
      return 0
    fi
  done
  return 1
}

find_iface() {
  for d in /sys/class/net/*; do
    [ -e "$d/device/driver" ] || continue
    case "$(readlink "$d/device/driver" 2>/dev/null)" in
      *8188eu*)
        echo "${d##*/}"
        return 0
        ;;
    esac
  done
  return 1
}

iface_is_monitor() {
  [ -n "$IW" ] || return 1
  "$IW" dev "$IFACE" info 2>/dev/null | grep -q "type monitor"
}

configure_monitor() {
  IW=$(find_iw) || return 1
  if iface_is_monitor; then
    if [ "$(cat "/sys/class/net/$IFACE/operstate" 2>/dev/null)" != "up" ]; then
      ip link set "$IFACE" up 2>/dev/null || true
    fi
    return 0
  fi
  ip link set "$IFACE" down 2>/dev/null || true
  "$IW" dev "$IFACE" set type monitor >> "$LOG" 2>&1 || return 1
  ip link set "$IFACE" up 2>/dev/null || true
  iface_is_monitor
}

play_alert() {
  n=0
  while [ "$n" -lt 300 ]; do
    [ -f "$DONE_FLAG" ] || return 0
    if [ -x /data/data/com.termux/files/usr/bin/play-rtl-alert ] && [ -f /storage/emulated/0/Download/o.mp3 ]; then
      break
    fi
    n=$((n + 1))
    sleep 2
  done
  su u0_a270 -c "PATH=/data/data/com.termux/files/usr/bin:\$PATH; $ALERT_CMD" >> "$LOG" 2>&1 || true
}

: > "$LOG"
log "started (boot auto-detect)"
WAIT_LOGGED=0

while true; do
  FOUND=0
  for p in /sys/bus/usb/devices/*; do
    [ -f "$p/idVendor" ] && [ -f "$p/idProduct" ] || continue
    V=$(tr -d "[:space:]" < "$p/idVendor" 2>/dev/null)
    P=$(tr -d "[:space:]" < "$p/idProduct" 2>/dev/null)
    if [ "$V" = "0bda" ] && [ "$P" = "0179" ]; then
      FOUND=1
      break
    fi
  done

  if [ "$FOUND" -eq 1 ]; then
    if ! lsmod | grep -q "^8188eu"; then
      log "adapter found (0bda:0179), loading 8188eu.ko"
      if ! insmod "$MOD" >> "$LOG" 2>&1; then
        log "insmod failed"
        sleep 2
        continue
      fi
    fi

    IFACE=$(find_iface) || IFACE=""
    if [ -n "$IFACE" ]; then
      if configure_monitor; then
        if [ ! -f "$DONE_FLAG" ]; then
          : > "$DONE_FLAG"
          log "$IFACE monitor ready - playing o.mp3"
          ( play_alert ) &
        fi
        WAIT_LOGGED=0
      else
        if [ "$WAIT_LOGGED" -eq 0 ]; then
          log "$IFACE present, waiting for iw / user unlock to set monitor mode"
          WAIT_LOGGED=1
        fi
      fi
    fi
  else
    if [ -f "$DONE_FLAG" ]; then
      log "adapter unplugged"
    fi
    rm -f "$DONE_FLAG" 2>/dev/null || true
    WAIT_LOGGED=0
  fi

  sleep 2
done
