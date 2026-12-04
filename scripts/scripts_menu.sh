#!/usr/bin/env bash
# TUI panel for background daemons and one-shot actions (niri Mod+O).
# Add a daemon:  1 entry in DAEMONS + label_/is_on_/start_/stop_ functions (copy phone_audio).
# Add a backlight action (one-shot): 1 entry in BACKLIGHT_ACTIONS + label_/run_ functions.
set -euo pipefail
SCRIPT_DIR=$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")
. "$SCRIPT_DIR/lib/log.sh"

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}/daemons"
PIDFILE="$RUNTIME/scrcpy-audio.pid"

DAEMONS=(phone_audio float_sticky)
BACKLIGHT_ACTIONS=(lightstrip_static lightstrip_wallpaper lightstrip_off)

label_phone_audio() { echo "Phone audio (scrcpy)"; }
is_on_phone_audio() { ([ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null) || pgrep -f "scrcpy .*--audio-source" >/dev/null; }
start_phone_audio() {
  command -v scrcpy >/dev/null || {
    notify-send "Phone audio" "scrcpy not found"
    return 1
  }
  adb devices 2>/dev/null | grep -q $'\tdevice$' || {
    notify-send "Phone audio" "no adb device"
    return 1
  }
  mkdir -p "$RUNTIME"
  setsid scrcpy --no-window --no-video --no-control --audio-source=output </dev/null >/dev/null 2>&1 &
  echo $! >"$PIDFILE"
  notify-send "Phone audio" "ON"
}
stop_phone_audio() {
  [ -f "$PIDFILE" ] && kill "$(cat "$PIDFILE")" 2>/dev/null || true
  pkill -f "scrcpy .*--audio-source" 2>/dev/null || true # only matches our flag, not plain mirroring
  rm -f "$PIDFILE"
  notify-send "Phone audio" "OFF"
}

label_float_sticky() { echo "Float sticky (Picture-in-Picture)"; }
is_on_float_sticky() { pgrep -f "niri-float-sticky" >/dev/null; }
start_float_sticky() {
  command -v niri-float-sticky >/dev/null || {
    notify-send "Float sticky" "niri-float-sticky not found"
    return 1
  }
  setsid niri-float-sticky -app-id glide-glide -title '^Picture-in-Picture$' </dev/null >/dev/null 2>&1 &
  notify-send "Float sticky" "ON"
}
stop_float_sticky() {
  pkill -f "niri-float-sticky" 2>/dev/null || true
  notify-send "Float sticky" "OFF"
}

label_lightstrip_static() { echo "Set a static color"; }
save_lightstrip_color() (
  local color_file=$1 hex=$2 temp
  mkdir -p -- "${color_file%/*}" && temp=$(mktemp -- "$color_file.XXXXXX") || return 1
  trap 'rm -f -- "$temp"' EXIT
  printf '%s\n' "$hex" >"$temp" && mv -fT -- "$temp" "$color_file"
)

run_lightstrip_static() {
  local color_file="${XDG_STATE_HOME:-$HOME/.local/state}/scripts-menu/light-strip-color"
  local initial='#ffffff' hex
  if [ -f "$color_file" ]; then
    IFS= read -r initial <"$color_file" || true
    [[ $initial =~ ^#[0-9a-fA-F]{6}$ ]] || initial='#ffffff'
  fi
  # Keep the host's GTK libraries and introspection data on the same ABI.
  hex=$(env -u GI_TYPELIB_PATH -u GIO_EXTRA_MODULES /usr/bin/python3 "$SCRIPT_DIR/light-strip-color.py" "$initial") || {
    notify-send "light-strip" "Color picker failed"
    return 1
  }
  [ -n "$hex" ] || return 0
  [[ $hex =~ ^#[0-9a-fA-F]{6}$ ]] || {
    notify-send "light-strip" "Invalid color: $hex"
    return 1
  }
  if light-strip static "$((16#${hex:1:2}))" "$((16#${hex:3:2}))" "$((16#${hex:5:2}))"; then
    if save_lightstrip_color "$color_file" "$hex"; then
      notify-send "light-strip" "Color set: $hex"
    else
      notify-send "light-strip" "Color set: $hex (could not save)"
    fi
  else
    notify-send "light-strip" "failed"
    return 1
  fi
}

label_lightstrip_off() { echo "Turn off"; }
run_lightstrip_off() {
  light-strip off && notify-send "light-strip" "OFF" || notify-send "light-strip" "failed"
}

label_lightstrip_wallpaper() { echo "Paint LEDs from wallpaper (DP-2)"; }
run_lightstrip_wallpaper() {
  local wall
  wall=$(noctalia msg wallpaper-get DP-2 2>/dev/null) || {
    notify-send "light-strip" "wallpaper-get failed"
    return 1
  }
  [ -n "$wall" ] || {
    notify-send "light-strip" "no wallpaper for DP-2"
    return 1
  }
  light-strip wallpaper "$wall" && notify-send "light-strip" "painted: $(basename "$wall")" || notify-send "light-strip" "failed"
}

status_line() { # $1 = id -> "● label [ON]" / "○ label [off]"
  if "is_on_$1"; then
    echo "● $(label_"$1") [ON]"
  else echo "○ $(label_"$1") [off]"; fi
}
toggle() { # $1 = id
  if "is_on_$1"; then "stop_$1"; else "start_$1"; fi
}

case "${1:-}" in
status)
  for d in "${DAEMONS[@]}"; do status_line "$d"; done
  exit 0
  ;;
picklist) # id|display lines for tv --source-command
  for d in "${DAEMONS[@]}"; do echo "$d|$(status_line "$d")"; done
  if [ "${2:-}" = collapsed ]; then
    echo "backlight|▸ Monitor backlight managment"
  else
    echo "backlight|▾ Monitor backlight managment"
    for a in "${BACKLIGHT_ACTIONS[@]}"; do echo "$a|  ▷ $(label_"$a") [oneshot]"; done
  fi
  exit 0
  ;;
toggle)
  toggle "${2:?usage: scripts_menu.sh toggle <id>}"
  exit 0
  ;;
"") ;;
*)
  error "usage: scripts_menu.sh [status|picklist [collapsed]|toggle <id>]"
  exit 1
  ;;
esac

command -v tv >/dev/null || {
  error "television (tv) not found"
  exit 1
}
SCRIPT="${BASH_SOURCE[0]}"
backlight=expanded
while true; do
  pick=$(tv --source-command "\"$SCRIPT\" picklist $backlight" --source-display '{split:|:1}' --source-output '{split:|:0}' --no-sort --no-preview --no-remote --input-prompt "Scripts (Esc=close) > ") || exit 0
  case "$pick" in
    "") exit 0 ;;
    backlight)
      if [ "$backlight" = expanded ]; then backlight=collapsed; else backlight=expanded; fi
      ;;
    *)
      # Keep the panel open if an action or daemon command fails.
      for a in "${BACKLIGHT_ACTIONS[@]}"; do if [ "$pick" = "$a" ]; then "run_$a" || true; fi; done
      for d in "${DAEMONS[@]}"; do if [ "$pick" = "$d" ]; then toggle "$d" || true; fi; done
      ;;
  esac
done
