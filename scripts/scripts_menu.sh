#!/usr/bin/env bash
# TUI panel for background daemons and one-shot actions (niri Mod+O).
# Add a daemon: shortcut in DAEMONS + label_/is_on_/start_/stop_ functions (copy phone_audio).
# Add a backlight action (one-shot): 1 entry in BACKLIGHT_ACTIONS + label_/run_ functions.
set -euo pipefail
started_us=${SCRIPTS_MENU_START_US:-${EPOCHREALTIME//[.,]/}}
unset SCRIPTS_MENU_START_US
elapsed_ms=""
SCRIPT_DIR=$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")
. "$SCRIPT_DIR/lib/log.sh"

RUNTIME="${XDG_RUNTIME_DIR:-/tmp}/daemons"
PIDFILE="$RUNTIME/scrcpy-audio.pid"

declare -A DAEMONS=([p]=phone_audio [f]=float_sticky)
BACKLIGHT_ACTIONS=(lightstrip_static lightstrip_wallpaper lightstrip_off)
CAST_ACTIONS=(cast_window cast_pick cast_monitor cast_clear cast_stop)
UDISKIE_ACTIONS=(udiskie_mount udiskie_umount)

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
check_module u "udiskie" udiskie-mount udiskie-umount

label_udiskie_mount() { echo "mount -a"; }
label_udiskie_umount() { echo "umount -a"; }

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
  adb devices | grep -q $'\tdevice$' || {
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
  if light-strip off; then
    notify-send "light-strip" "OFF"
  else
    notify-send "light-strip" "failed"
    return 1
  fi
}

label_lightstrip_wallpaper() { echo "Paint LEDs from wallpaper (DP-2)"; }
run_lightstrip_wallpaper() {
  local wall
  wall=$(noctalia msg wallpaper-get DP-2) || {
    notify-send "light-strip" "wallpaper-get failed"
    return 1
  }
  [ -n "$wall" ] || {
    notify-send "light-strip" "no wallpaper for DP-2"
    return 1
  }
  if light-strip wallpaper "$wall"; then
    notify-send "light-strip" "painted: $(basename "$wall")"
  else
    notify-send "light-strip" "failed"
    return 1
  fi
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
  if [[ -z ${disabled[u]:-} ]]; then
    group_rows u udiskie "udiskie" "${3:-}" "${UDISKIE_ACTIONS[@]}"
  fi
}

stop_timer() {
  local now_us=${EPOCHREALTIME//[.,]/}
  elapsed_ms=$(((now_us - started_us + 500) / 1000))
}

draw_disabled() {
  local height=$1 line=$2 column=$3 key
  local -a modules=()
  for key in p f b s u; do
    [[ -n ${disabled[$key]:-} ]] && modules+=("${disabled[$key]}")
  done
  # Leave the timer its own row if the last module would overlap it.
  if ((column <= ${#modules[-1]} + 5)); then
    height=$((height - 1))
  fi
  # Reserve the bottom rows without overwriting the menu in a short terminal.
  if ((height - ${#disabled[@]} > line)); then
    printf '\033[%d;1H' "$((height - ${#disabled[@]}))"
  else
    printf '\n\n'
  fi
  printf '\033[35m  Disabled modules'
  printf '\n    %s' "${modules[@]}"
  printf '\033[0m'
}

draw_footer() {
  local height width timer column
  read -r height width < <(stty size 2>/dev/null) || {
    height=0
    width=0
  }
  [[ -n $elapsed_ms ]] || stop_timer
  timer="$elapsed_ms ms"
  column=$((width - ${#timer} + 1))
  if (($# && ${#disabled[@]})); then
    draw_disabled "$height" "$1" "$column"
  fi
  if ((column > 0)); then
    printf '\0337\033[%d;%dH\033[90m%s\033[0m\0338' "$height" "$column" "$timer"
  fi
}

draw_menu() {
  local id row section="" style rows line=4 indent shortcut label
  local hotkey=$'\033[1;32m' reset=$'\033[0m'
  rows=$(picklist)
  printf '\033[H\033[2J\n  \033[1;35m✦  Scripts\033[0m\n\n'
  while IFS='|' read -r id row; do
    [[ -n $id ]] || continue
    if [[ $id == backlight || $id == cast || $id == udiskie ]]; then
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
  fi
  draw_footer "$line"
}

open_menu() {
  export SCRIPTS_MENU_START_US=$started_us
  exec foot --app-id=dev.gidrex.Scripts --title=Scripts --override=pad=10x8 \
    "$SCRIPT_DIR/scripts_menu.sh" menu "$@"
}

# Discord opens a separate recording stream for each shared application.
# Its microphone uses "Discord capture", not "game capture".
discord_captures() {
  pactl -f json list source-outputs | jq -r '
    .[] | select(.properties["application.name"] == "discord_capture"
                 and .properties["media.name"] == "game capture")
    | [.index, .mute] | @tsv'
}

restore_cast_audio() {
  local id muted
  kill "$subscriber" 2>/dev/null || true
  while read -r id muted; do
    if [[ $muted == true && -n ${changed[$id]:-} ]]; then
      pactl set-source-output-mute "$id" 0 || warn "Cannot restore Discord capture $id"
    fi
  done < <(discord_captures)
}

hide_cast_audio() {
  local id muted event captures deadline
  declare -gA changed=()
  mkdir -p "$RUNTIME"
  exec 9>"$RUNTIME/cast-audio.lock"
  flock -n 9 || return 0
  exec 8< <(LC_ALL=C exec pactl subscribe 9>&-)
  subscriber=$!
  trap restore_cast_audio EXIT

  while niri msg -j casts | jq -e 'any(.[]; .kind == "PipeWire" and .is_dynamic_target and .target.Nothing != null)' >/dev/null; do
    captures=$(discord_captures)
    while read -r id muted; do
      [[ $muted == false ]] || continue
      if pactl set-source-output-mute "$id" 1; then
        changed[$id]=1
      else
        notify-send -u critical "Discord" "Failed to mute capture $id"
      fi
    done <<<"$captures"
    # Wake immediately for new streams, periodically check for resume or stop.
    deadline=$((SECONDS + 1))
    while ((SECONDS < deadline)); do
      if IFS= read -r -t 0.5 -u 8 event; then
        [[ $event != "Event 'new' on source-output "* ]] || break
      elif (($? > 128)); then
        break
      else
        return 1
      fi
    done
  done
}

run_action() {
  local sessions session
  case "$1" in
  phone_audio | float_sticky) toggle "$1" ;;
  udiskie_mount) udiskie-mount -a ;;
  udiskie_umount) udiskie-umount -a ;;
  cast_pick) niri msg action spawn -- "$SCRIPT_DIR/scripts_menu.sh" pick-window ;;
  cast_window)
    [ -n "$window" ] || {
      error "No focused window"
      return 1
    }
    niri msg action set-dynamic-cast-window --id "$window"
    ;;
  cast_monitor) niri msg action set-dynamic-cast-monitor ;;
  cast_clear)
    niri msg action clear-dynamic-cast-target || return 1
    niri msg action spawn -- "$SCRIPT_DIR/scripts_menu.sh" hide-cast-audio
    ;;
  cast_stop)
    sessions=$(niri msg -j casts | jq -r '[.[] | select(.kind == "PipeWire" and .is_dynamic_target) | .session_id] | unique[]') || return 1
    if [ -z "$sessions" ]; then
      echo "No dynamic screencast"
      return 0
    fi
    while read -r session; do
      niri msg action stop-cast --session-id "$session" || return 1
    done <<<"$sessions"
    ;;
  lightstrip_*) "run_$1" ;;
  esac
}

show_output() {
  local category=$1 action=$2 label key rc=0
  label=$(label_"$action")
  [[ $category != udiskie ]] || label="udiskie-$label"
  printf '\033[H\033[2J\n  \033[1;35m✦  Scripts\033[0m  ·  \033[1;36m%s\033[0m\n' "$category"
  printf '  \033[1;32m❯\033[0m %s\n\n' "$label"
  started_us=${EPOCHREALTIME//[.,]/}
  run_action "$action" || rc=$?
  stop_timer
  printf '\n'
  if ((rc)); then
    error "  ✗  Exit $rc"
  else
    green "  ✓  Exit 0"
  fi
  printf '\n  \033[1;32mEnter\033[0m  Menu'
  draw_footer
  while IFS= read -rsn1 key; do
    case "$key" in
    '') return 0 ;;
    $'\e') exit 0 ;;
    esac
  done
  exit 0
}

case "${1:-}" in
launch)
  # Capture focus before the menu takes it.
  window=""
  if [[ -z ${disabled[s]:-} ]]; then
    window=$(niri msg -j focused-window | jq -r '.id // empty')
  fi
  open_menu "$window"
  ;;
menu) window=${2:-} ;;
hide-cast-audio)
  set -E
  trap 'notify-send -u critical "Discord" "Stream audio mute failed"' ERR
  hide_cast_audio
  exit 0
  ;;
pick-window)
  window=$(niri msg -j pick-window | jq -r '.id // empty')
  [ -n "$window" ] || exit 0
  run_action cast_window
  exit 0
  ;;
status)
  for key in p f; do
    [[ -z ${disabled[$key]:-} ]] || continue
    status_line "${DAEMONS[$key]}"
  done
  exit 0
  ;;
picklist)
  picklist "${2:-}" "${3:-}" "${4:-}"
  exit 0
  ;;
toggle)
  toggle "${2:?usage: scripts_menu.sh toggle <id>}"
  exit 0
  ;;
"") window="" ;;
*)
  error "usage: scripts_menu.sh [launch|menu <window>|pick-window|status|picklist [backlight] [cast] [udiskie]|toggle <id>]"
  exit 1
  ;;
esac

group=""
actions=()
while true; do
  # Foot starts at 80×24 before niri assigns the final window size.
  trap 'redraw=1' WINCH
  redraw=1
  while true; do
    if ((redraw)); then
      redraw=0
      draw_menu
    fi
    IFS= read -rsn1 -t 0.1 key && break
    (($? > 128)) || exit 0
  done
  trap - WINCH
  key=${key,,}
  if [[ $key == [pfbsu] && -n ${disabled[$key]:-} ]]; then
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
    show_output "Daemons" "${DAEMONS[$key]}"
    group=""
    continue
    ;;
  b)
    category="Monitor backlight"
    group=backlight
    actions=("${BACKLIGHT_ACTIONS[@]}")
    continue
    ;;
  s)
    category="Niri screencast"
    group=cast
    actions=("${CAST_ACTIONS[@]}")
    continue
    ;;
  u)
    category=udiskie
    group=udiskie
    actions=("${UDISKIE_ACTIONS[@]}")
    continue
    ;;
  [1-9])
    [[ -n $group && $key -le ${#actions[@]} ]] || continue
    pick=${actions[key - 1]}
    if [[ $group == cast ]]; then
      run_action "$pick"
      exit 0
    fi
    group=""
    ;;
  *) continue ;;
  esac
  show_output "$category" "$pick"
done
