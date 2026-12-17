#!/usr/bin/env bash
# TUI panel for background daemons and one-shot actions (niri Mod+O).
# Add a daemon: shortcut in DAEMONS + label_/is_on_/start_/stop_ functions (copy phone_audio).
# Add a backlight action (one-shot): 1 entry in BACKLIGHT_ACTIONS + label_/run_ functions.
set -euo pipefail
SCRIPT_DIR=$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")
. "$SCRIPT_DIR/lib/log.sh"

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}/daemons"
PIDFILE="$RUNTIME/scrcpy-audio.pid"

declare -A DAEMONS=([p]=phone_audio [f]=float_sticky)
BACKLIGHT_ACTIONS=(lightstrip_static lightstrip_wallpaper lightstrip_off)
CAST_ACTIONS=(cast_window cast_pick cast_monitor cast_clear cast_stop)

declare -A disabled=()
check_module() {
  local key=$1 title=$2 cmd
  shift 2
  for cmd; do
    if ! command -v "$cmd" >/dev/null; then
      disabled[$key]="$title · $cmd"
      return
    fi
  done
}

check_module p "Phone audio" scrcpy adb setsid pgrep pkill notify-send
check_module f "Float sticky" niri-float-sticky setsid pgrep pkill notify-send
check_module b "Monitor backlight" light-strip noctalia /usr/bin/python3 notify-send
check_module s "Niri screencast" niri jq notify-send

label_cast_window() { echo "Share current window"; }
label_cast_pick() { echo "Pick window with mouse"; }
label_cast_monitor() { echo "Share current monitor"; }
label_cast_clear() { echo "Hide stream content"; }
label_cast_stop() { echo "Stop screencast"; }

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

group_rows() {
  local key=$1 id=$2 title=$3 state=$4 action i=1
  shift 4
  if [ "$state" = collapsed ]; then
    echo "$id|[$key] ▸ $title"
    return
  fi
  echo "$id|[$key] ▾ $title"
  for action; do
    echo "$action|    [$i] $(label_"$action")"
    ((i++))
  done
}

picklist() {
  local key
  for key in p f; do
    [[ -z ${disabled[$key]:-} ]] || continue
    echo "${DAEMONS[$key]}|[$key] $(status_line "${DAEMONS[$key]}")"
  done
  if [[ -z ${disabled[b]:-} ]]; then
    group_rows b backlight "Monitor backlight" "${1:-}" "${BACKLIGHT_ACTIONS[@]}"
  fi
  if [[ -z ${disabled[s]:-} ]]; then
    group_rows s cast "Niri screencast" "${2:-}" "${CAST_ACTIONS[@]}"
  fi
}

draw_disabled() {
  ((${#disabled[@]})) || return 0
  local height key
  read -r height _ < <(stty size 2>/dev/null) || height=0
  # Reserve the bottom rows without overwriting the menu in a short terminal.
  if ((height - ${#disabled[@]} > $1)); then
    printf '\033[%d;1H' "$((height - ${#disabled[@]}))"
  else
    printf '\n\n'
  fi
  printf '\033[35m  Disabled modules'
  for key in p f b s; do
    [[ -n ${disabled[$key]:-} ]] || continue
    printf '\n    %s' "${disabled[$key]}"
  done
  printf '\033[0m'
}

draw_menu() {
  local id row section="" style rows line=4 indent shortcut label
  local hotkey=$'\033[1;32m' reset=$'\033[0m'
  rows=$(picklist)
  printf '\033[H\033[2J\n  \033[1mScripts\033[0m\n\n'
  while IFS='|' read -r id row; do
    [[ -n $id ]] || continue
    if [[ $id == backlight || $id == cast ]]; then
      if ((line > 4)); then
        printf '\n'
        ((line++))
      fi
      section=$id
    fi
    read -r shortcut label <<<"$row"
    if [[ $row == ' '* ]]; then
      indent='    '
      style=39
    else
      indent=''
      style=34
    fi
    if [[ -n $group ]]; then
      if [[ $section == "$group" ]]; then
        style='1;36'
      else
        style="2;$style"
      fi
    fi
    printf '  %s%s%s%s \033[%sm%s%s\n' "$indent" "$hotkey" "$shortcut" "$reset" "$style" "$label" "$reset"
    ((line++))
  done <<<"$rows"
  if [[ -n $group ]]; then
    printf '\n  %s1–%d%s  Select    %sEsc%s  Back' "$hotkey" "${#actions[@]}" "$reset" "$hotkey" "$reset"
    ((line += 2))
  elif [[ -z $rows ]]; then
    printf '\n  %sEsc%s  Close' "$hotkey" "$reset"
    ((line += 2))
  fi
  draw_disabled "$line"
}

case "${1:-}" in
launch)
  # Capture focus before Ghostty takes it.
  window=""
  if [[ -z ${disabled[s]:-} ]]; then
    window=$(niri msg -j focused-window | jq -r '.id // empty')
  fi
  exec ghostty --title=scripts -e "$SCRIPT_DIR/scripts_menu.sh" menu "$window"
  ;;
menu) window=${2:-} ;;
pick-window)
  window=$(niri msg -j pick-window | jq -r '.id // empty')
  [ -n "$window" ] || exit 0
  exec niri msg action set-dynamic-cast-window --id "$window"
  ;;
status)
  for key in p f; do
    [[ -z ${disabled[$key]:-} ]] || continue
    status_line "${DAEMONS[$key]}"
  done
  exit 0
  ;;
picklist)
  picklist "${2:-}" "${3:-}"
  exit 0
  ;;
toggle)
  toggle "${2:?usage: scripts_menu.sh toggle <id>}"
  exit 0
  ;;
"") window="" ;;
*)
  error "usage: scripts_menu.sh [launch|menu <window>|pick-window|status|picklist [backlight] [cast]|toggle <id>]"
  exit 1
  ;;
esac

group=""
actions=()
while true; do
  draw_menu
  IFS= read -rsn1 key || exit 0
  key=${key,,}
  if [[ $key == [pfbs] && -n ${disabled[$key]:-} ]]; then
    group=""
    continue
  fi
  case "$key" in
  $'\e')
    [[ -n $group ]] || exit 0
    group=""
    continue
    ;;
  p | f)
    toggle "${DAEMONS[$key]}" || warn "Could not toggle ${DAEMONS[$key]}"
    group=""
    continue
    ;;
  b)
    group=backlight
    actions=("${BACKLIGHT_ACTIONS[@]}")
    continue
    ;;
  s)
    group=cast
    actions=("${CAST_ACTIONS[@]}")
    continue
    ;;
  [1-9])
    [[ -n $group && $key -le ${#actions[@]} ]] || continue
    pick=${actions[key - 1]}
    group=""
    ;;
  *) continue ;;
  esac
  case "$pick" in
  cast_window)
    [ -n "$window" ] || {
      notify-send "Niri" "No focused window"
      exit 1
    }
    exec niri msg action set-dynamic-cast-window --id "$window"
    ;;
  # Let Ghostty close so the menu doesn't cover the window being picked.
  cast_pick) exec niri msg action spawn -- "$SCRIPT_DIR/scripts_menu.sh" pick-window ;;
  cast_monitor) exec niri msg action set-dynamic-cast-monitor ;;
  cast_clear) exec niri msg action clear-dynamic-cast-target ;;
  cast_stop)
    sessions=$(niri msg -j casts | jq -r '[.[] | select(.kind == "PipeWire" and .is_dynamic_target) | .session_id] | unique[]')
    if [ -z "$sessions" ]; then
      notify-send "Niri" "No dynamic screencast"
      exit 0
    fi
    while read -r session; do
      niri msg action stop-cast --session-id "$session"
    done <<<"$sessions"
    exit 0
    ;;
  lightstrip_*) "run_$pick" || warn "Backlight action failed" ;;
  esac
done
