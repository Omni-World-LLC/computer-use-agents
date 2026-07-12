#!/usr/bin/env bash
set -euo pipefail

CUA_DRIVER_BIN="${CUA_DRIVER_BIN:-cua-driver}"
SHOT_DIR="${CUA_SCREENSHOT_DIR:-/tmp/cua-screenshots}"

usage() {
  cat <<'EOF'
Usage: cua-driver-agent <command> [args]

CLI-first helper for agentic Cua Driver workflows. Install by putting this
script on PATH as `cua-driver-agent` or `cua`.

Commands:
  driver <args...>              Pass through to cua-driver
  call <tool> [json] [flags...] Pass through to cua-driver call
  serve                         Start one headless Cua Driver daemon
  status                        Show version, config, permissions, process state
  fast                          Automation mode: cursor off, capture_mode=ax
  demo                          Visible cursor mode: cursor on, fast motion
  ax | vision | som             Set capture_mode
  apps                          cua-driver call list_apps '{}'
  windows <pid>                 cua-driver call list_windows '{"pid":pid}'
  capture <pid> <window_id> [mode] [out.png]
                                Native-style capture. mode=ax|som|vision; explicit pid/window_id
  state <pid> <window_id> [query]
                                AX get_window_state; optional query filter
  state-shot <pid> <window_id> [out.png]
                                som get_window_state with screenshot_out_file, then restore ax
  screenshot <window_id> [out.png]
                                Window screenshot. Tries CUA, falls back to macOS screencapture -l
  screen [out.png]              Full-display screenshot via macOS screencapture
  click <pid> <window_id> <element_index>
  click-xy <pid> <x> <y>
  type <pid> <text>
  key <pid> <key>
  hotkey <pid> <key1> [key2 ...]
  scroll <pid> <direction> [amount] [window_id] [element_index]
  drag <pid> <from_x> <from_y> <to_x> <to_y>
  set <pid> <window_id> <element_index> <value>
  calc                          Launch Calculator and print pid/window_id candidates
EOF
}

ensure_dir() { mkdir -p "$(dirname "$1")"; }
json_escape() { python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$1"; }
json_array() { python3 -c 'import json,sys; print(json.dumps(sys.argv[1:]))' "$@"; }

case "${1:-}" in
  ""|-h|--help|help) usage ;;
  driver) shift; exec "$CUA_DRIVER_BIN" "$@" ;;
  call) shift; exec "$CUA_DRIVER_BIN" call "$@" ;;
  serve) open -n -g -a CuaDriver --args serve ;;
  status)
    echo "== version =="; "$CUA_DRIVER_BIN" --version || true
    echo "== cursor =="; "$CUA_DRIVER_BIN" call get_agent_cursor_state '{}' || true
    echo "== config =="; "$CUA_DRIVER_BIN" call get_config '{}' || true
    echo "== permissions =="; "$CUA_DRIVER_BIN" call check_permissions '{}' || true
    echo "== processes =="
    ps -axo pid,ppid,stat,lstart,command | awk '/CuaDriver|cua-driver/ && !/awk/ {print}'
    ;;
  fast)
    "$CUA_DRIVER_BIN" call set_agent_cursor_enabled '{"enabled":false}'
    "$CUA_DRIVER_BIN" call set_agent_cursor_motion '{"glide_duration_ms":50,"dwell_after_click_ms":0,"idle_hide_ms":1000}'
    "$CUA_DRIVER_BIN" config set capture_mode ax
    ;;
  demo)
    "$CUA_DRIVER_BIN" call set_agent_cursor_enabled '{"enabled":true}'
    "$CUA_DRIVER_BIN" call set_agent_cursor_motion '{"glide_duration_ms":50,"dwell_after_click_ms":0,"idle_hide_ms":1000}'
    ;;
  ax|vision|som) "$CUA_DRIVER_BIN" config set capture_mode "$1" ;;
  apps) "$CUA_DRIVER_BIN" call list_apps '{}' ;;
  windows)
    pid="${2:?usage: cua-driver-agent windows <pid>}"
    "$CUA_DRIVER_BIN" call list_windows "{\"pid\":${pid}}"
    ;;
  capture)
    pid="${2:?usage: cua-driver-agent capture <pid> <window_id> [mode] [out.png]}"
    wid="${3:?usage: cua-driver-agent capture <pid> <window_id> [mode] [out.png]}"
    mode="${4:-som}"
    out="${5:-$SHOT_DIR/cua-capture-${pid}-${wid}-$(date +%s).png}"
    case "$mode" in
      ax)
        "$CUA_DRIVER_BIN" config set capture_mode ax >/dev/null
        "$CUA_DRIVER_BIN" call get_window_state "{\"pid\":${pid},\"window_id\":${wid}}"
        ;;
      som)
        ensure_dir "$out"
        "$CUA_DRIVER_BIN" config set capture_mode som >/dev/null
        cleanup() { "$CUA_DRIVER_BIN" config set capture_mode ax >/dev/null 2>&1 || true; }
        trap cleanup EXIT
        "$CUA_DRIVER_BIN" call get_window_state "{\"pid\":${pid},\"window_id\":${wid},\"screenshot_out_file\":\"${out}\"}"
        test -s "$out"
        printf '\nSCREENSHOT:%s\n' "$out"
        ;;
      vision)
        "$0" screenshot "$wid" "$out"
        ;;
      *) echo "mode must be ax, som, or vision" >&2; exit 64 ;;
    esac
    ;;
  state)
    pid="${2:?usage: cua-driver-agent state <pid> <window_id> [query]}"
    wid="${3:?usage: cua-driver-agent state <pid> <window_id> [query]}"
    if [[ $# -ge 4 ]]; then
      q=$(json_escape "$4")
      "$CUA_DRIVER_BIN" call get_window_state "{\"pid\":${pid},\"window_id\":${wid},\"query\":${q}}"
    else
      "$CUA_DRIVER_BIN" call get_window_state "{\"pid\":${pid},\"window_id\":${wid}}"
    fi
    ;;
  state-shot)
    pid="${2:?usage: cua-driver-agent state-shot <pid> <window_id> [out.png]}"
    wid="${3:?usage: cua-driver-agent state-shot <pid> <window_id> [out.png]}"
    out="${4:-$SHOT_DIR/cua-state-${pid}-${wid}-$(date +%s).png}"
    ensure_dir "$out"
    "$CUA_DRIVER_BIN" config set capture_mode som >/dev/null
    cleanup() { "$CUA_DRIVER_BIN" config set capture_mode ax >/dev/null 2>&1 || true; }
    trap cleanup EXIT
    "$CUA_DRIVER_BIN" call get_window_state "{\"pid\":${pid},\"window_id\":${wid},\"screenshot_out_file\":\"${out}\"}"
    test -s "$out"
    printf '\nSCREENSHOT:%s\n' "$out"
    ;;
  screenshot)
    wid="${2:?usage: cua-driver-agent screenshot <window_id> [out.png]}"
    out="${3:-$SHOT_DIR/cua-window-${wid}-$(date +%s).png}"
    ensure_dir "$out"
    if command -v timeout >/dev/null 2>&1; then
      native_ok() { timeout 20 "$CUA_DRIVER_BIN" call screenshot "{\"window_id\":${wid},\"format\":\"png\"}" --screenshot-out-file "$out"; }
    elif command -v gtimeout >/dev/null 2>&1; then
      native_ok() { gtimeout 20 "$CUA_DRIVER_BIN" call screenshot "{\"window_id\":${wid},\"format\":\"png\"}" --screenshot-out-file "$out"; }
    else
      native_ok() { "$CUA_DRIVER_BIN" call screenshot "{\"window_id\":${wid},\"format\":\"png\"}" --screenshot-out-file "$out"; }
    fi
    if native_ok >/tmp/cua-driver-agent-screenshot.log 2>&1 && test -s "$out"; then
      printf '%s\n' "$out"
    else
      if ! /usr/sbin/screencapture -x -l "$wid" "$out" || ! test -s "$out"; then
        /usr/sbin/screencapture -x "$out"
      fi
      test -s "$out"
      printf '%s\n' "$out"
    fi
    ;;
  screen)
    out="${2:-$SHOT_DIR/cua-screen-$(date +%s).png}"
    ensure_dir "$out"
    /usr/sbin/screencapture -x "$out"
    test -s "$out"
    printf '%s\n' "$out"
    ;;
  click)
    pid="${2:?usage: cua-driver-agent click <pid> <window_id> <element_index>}"
    wid="${3:?usage: cua-driver-agent click <pid> <window_id> <element_index>}"
    idx="${4:?usage: cua-driver-agent click <pid> <window_id> <element_index>}"
    "$CUA_DRIVER_BIN" call click "{\"pid\":${pid},\"window_id\":${wid},\"element_index\":${idx}}"
    ;;
  click-xy)
    pid="${2:?usage: cua-driver-agent click-xy <pid> <x> <y>}"
    x="${3:?usage: cua-driver-agent click-xy <pid> <x> <y>}"
    y="${4:?usage: cua-driver-agent click-xy <pid> <x> <y>}"
    "$CUA_DRIVER_BIN" call click "{\"pid\":${pid},\"x\":${x},\"y\":${y}}"
    ;;
  type)
    pid="${2:?usage: cua-driver-agent type <pid> <text>}"
    text="${3:?usage: cua-driver-agent type <pid> <text>}"
    text_json=$(json_escape "$text")
    "$CUA_DRIVER_BIN" call type_text "{\"pid\":${pid},\"text\":${text_json}}"
    ;;
  key)
    pid="${2:?usage: cua-driver-agent key <pid> <key>}"
    key="${3:?usage: cua-driver-agent key <pid> <key>}"
    key_json=$(json_escape "$key")
    "$CUA_DRIVER_BIN" call press_key "{\"pid\":${pid},\"key\":${key_json}}"
    ;;
  hotkey)
    pid="${2:?usage: cua-driver-agent hotkey <pid> <key1> [key2 ...]}"
    shift 2
    keys_json=$(json_array "$@")
    "$CUA_DRIVER_BIN" call hotkey "{\"pid\":${pid},\"keys\":${keys_json}}"
    ;;
  scroll)
    pid="${2:?usage: cua-driver-agent scroll <pid> <direction> [amount] [window_id] [element_index]}"
    direction="${3:?usage: cua-driver-agent scroll <pid> <direction> [amount] [window_id] [element_index]}"
    amount="${4:-3}"
    if [[ $# -ge 6 ]]; then
      wid="$5"; idx="$6"
      "$CUA_DRIVER_BIN" call scroll "{\"pid\":${pid},\"direction\":\"${direction}\",\"amount\":${amount},\"window_id\":${wid},\"element_index\":${idx}}"
    else
      "$CUA_DRIVER_BIN" call scroll "{\"pid\":${pid},\"direction\":\"${direction}\",\"amount\":${amount}}"
    fi
    ;;
  drag)
    pid="${2:?usage: cua-driver-agent drag <pid> <from_x> <from_y> <to_x> <to_y>}"
    fx="${3:?usage: cua-driver-agent drag <pid> <from_x> <from_y> <to_x> <to_y>}"
    fy="${4:?usage: cua-driver-agent drag <pid> <from_x> <from_y> <to_x> <to_y>}"
    tx="${5:?usage: cua-driver-agent drag <pid> <from_x> <from_y> <to_x> <to_y>}"
    ty="${6:?usage: cua-driver-agent drag <pid> <from_x> <from_y> <to_x> <to_y>}"
    "$CUA_DRIVER_BIN" call drag "{\"pid\":${pid},\"from_x\":${fx},\"from_y\":${fy},\"to_x\":${tx},\"to_y\":${ty}}"
    ;;
  set)
    pid="${2:?usage: cua-driver-agent set <pid> <window_id> <element_index> <value>}"
    wid="${3:?usage: cua-driver-agent set <pid> <window_id> <element_index> <value>}"
    idx="${4:?usage: cua-driver-agent set <pid> <window_id> <element_index> <value>}"
    value="${5:?usage: cua-driver-agent set <pid> <window_id> <element_index> <value>}"
    value_json=$(json_escape "$value")
    "$CUA_DRIVER_BIN" call set_value "{\"pid\":${pid},\"window_id\":${wid},\"element_index\":${idx},\"value\":${value_json}}"
    ;;
  calc) "$CUA_DRIVER_BIN" call launch_app '{"bundle_id":"com.apple.calculator"}' ;;
  *) echo "Unknown command: $1" >&2; usage >&2; exit 64 ;;
esac
