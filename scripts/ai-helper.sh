#!/usr/bin/env bash
# yoga-ai - rootless AI container helper for yoga-arch
#
# Recipes:
#   toolbox  Distrobox "ai" container (Ubuntu/ROCm image) with AMD GPU passthrough
#   ollama   Podman Ollama container with persistent models and local API
#
# Run as your normal user (not root). GPU devices are passed through when
# /dev/kfd and /dev/dri exist; otherwise containers run CPU-only.
set -euo pipefail

PROG="yoga-ai"
TOOLBOX_NAME="${YOGA_AI_TOOLBOX_NAME:-ai}"
TOOLBOX_IMAGE="${YOGA_AI_TOOLBOX_IMAGE:-docker.io/ubuntu:24.04}"
OLLAMA_NAME="${YOGA_AI_OLLAMA_NAME:-yoga-ollama}"
OLLAMA_IMAGE="${YOGA_AI_OLLAMA_IMAGE:-docker.io/ollama/ollama:latest}"
OLLAMA_VOLUME="${YOGA_AI_OLLAMA_VOLUME:-yoga-ollama-data}"
OLLAMA_PORT="${YOGA_AI_OLLAMA_PORT:-11434}"
OLLAMA_DEFAULT_MODEL="${YOGA_AI_OLLAMA_MODEL:-llama3.2}"

info() { echo "[$PROG] $*"; }
warn() { echo "[$PROG] warning: $*" >&2; }
die() { echo "[$PROG] error: $*" >&2; exit 1; }

usage() {
  cat <<'USAGE'
Usage: yoga-ai <command> [options]

Commands:
  status                    Show podman/distrobox/GPU/container status
  toolbox [options]         Create/enter a Distrobox AI toolbox
      --name NAME           Distrobox name (default: ai)
      --image IMAGE         Container image (default: docker.io/ubuntu:24.04)
                            ROCm example: docker.io/rocm/dev-ubuntu-24.04:latest
      --rocm                Shorthand for --image docker.io/rocm/dev-ubuntu-24.04:latest
      --recreate            Delete and recreate the container first
      -- CMD...             Run CMD inside the toolbox instead of an interactive shell
  ollama start              Start (or create) the Ollama Podman container
  ollama run [MODEL]        Start if needed and run a model interactively
  ollama pull MODEL         Pull a model into the Ollama container
  ollama status             Show container/API status
  ollama logs               Show container logs
  ollama stop               Stop the Ollama container
  ollama rm                 Stop and remove the Ollama container (models volume kept)
  help                      Show this help

Environment overrides:
  YOGA_AI_TOOLBOX_NAME YOGA_AI_TOOLBOX_IMAGE
  YOGA_AI_OLLAMA_NAME YOGA_AI_OLLAMA_IMAGE YOGA_AI_OLLAMA_VOLUME
  YOGA_AI_OLLAMA_PORT YOGA_AI_OLLAMA_MODEL
USAGE
}

need_cmd() { command -v "$1" >/dev/null 2>&1 || die "missing command: $1"; }
require_user() {
  [ "$(id -u)" -ne 0 ] || die "run as your normal user (rootless Podman/Distrobox), not root/sudo"
}

has_amd_gpu() {
  [ -e /dev/kfd ] && [ -e /dev/dri ]
}

gpu_podman_flags() {
  if has_amd_gpu; then
    printf '%s\n' "--device" "/dev/kfd" "--device" "/dev/dri" "--group-add" "keep-groups"
  fi
}

cmd_status() {
  require_user
  echo "GPU:"
  if has_amd_gpu; then
    echo "  AMD KFD/DRI devices present (/dev/kfd, /dev/dri) - GPU passthrough enabled"
  else
    echo "  no /dev/kfd + /dev/dri found - CPU-only mode"
  fi
  for c in podman distrobox curl; do
    if command -v "$c" >/dev/null 2>&1; then
      echo "$c: $("$c" --version 2>/dev/null | head -1)"
    else
      echo "$c: missing"
    fi
  done
  if command -v podman >/dev/null 2>&1; then
    echo
    echo "Containers (podman ps -a):"
    podman ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}' 2>/dev/null || true
    echo
    echo "Distrobox containers:"
    if command -v distrobox >/dev/null 2>&1; then
      distrobox list 2>/dev/null || true
    fi
  fi
  if curl -fsS --max-time 2 "http://127.0.0.1:${OLLAMA_PORT}/api/tags" >/dev/null 2>&1; then
    echo
    echo "Ollama API: reachable on http://127.0.0.1:${OLLAMA_PORT}"
  else
    echo
    echo "Ollama API: not running"
  fi
}

cmd_toolbox() {
  require_user
  need_cmd distrobox
  need_cmd podman
  local name="$TOOLBOX_NAME" image="$TOOLBOX_IMAGE" recreate=0
  local -a extra_flags=() run_cmd=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --name) name="${2:-}"; shift 2 ;;
      --image) image="${2:-}"; shift 2 ;;
      --rocm) image="docker.io/rocm/dev-ubuntu-24.04:latest"; shift ;;
      --recreate) recreate=1; shift ;;
      --) shift; run_cmd=("$@"); break ;;
      -h|--help) usage; exit 0 ;;
      *) die "unknown toolbox option: $1 (use --help)" ;;
    esac
  done
  [ -n "$name" ] || die "--name cannot be empty"
  [ -n "$image" ] || die "--image cannot be empty"
  if has_amd_gpu; then
    extra_flags=(--device /dev/kfd --device /dev/dri --group-add keep-groups)
    info "AMD GPU passthrough enabled for toolbox '$name'"
  else
    warn "no AMD GPU devices found; toolbox '$name' will run CPU-only"
  fi
  if [ "$recreate" -eq 1 ]; then
    distrobox rm --force "$name" >/dev/null 2>&1 || true
  fi
  if distrobox list --no-color 2>/dev/null | awk 'NR>1 {print $2}' | grep -qx "$name"; then
    info "using existing Distrobox '$name'"
  else
    info "creating Distrobox '$name' from $image (this pulls the image on first run)"
    local -a create_args=(--name "$name" --image "$image" --yes)
    if [ "${#extra_flags[@]}" -gt 0 ]; then
      create_args+=(--additional-flags "${extra_flags[*]}")
    fi
    distrobox create "${create_args[@]}"
  fi
  if [ "${#run_cmd[@]}" -gt 0 ]; then
    distrobox enter "$name" -- "${run_cmd[@]}"
  else
    info "entering '$name' (type 'exit' to leave)"
    distrobox enter "$name"
  fi
}

ollama_exists() {
  podman container exists "$OLLAMA_NAME" >/dev/null 2>&1
}

ollama_running() {
  [ "$(podman inspect -f '{{.State.Running}}' "$OLLAMA_NAME" 2>/dev/null || true)" = "true" ]
}

cmd_ollama_start() {
  require_user
  need_cmd podman
  if ollama_exists; then
    if ollama_running; then
      info "container '$OLLAMA_NAME' is already running"
    else
      info "starting existing container '$OLLAMA_NAME'"
      podman start "$OLLAMA_NAME" >/dev/null
    fi
  else
    podman volume inspect "$OLLAMA_VOLUME" >/dev/null 2>&1 || podman volume create "$OLLAMA_VOLUME" >/dev/null
    local -a args=(run -d --name "$OLLAMA_NAME" --restart unless-stopped
      -p "127.0.0.1:${OLLAMA_PORT}:11434"
      -e "OLLAMA_HOST=0.0.0.0:11434"
      -v "${OLLAMA_VOLUME}:/root/.ollama")
    if has_amd_gpu; then
      info "AMD GPU passthrough enabled for Ollama"
      args+=(--device /dev/kfd --device /dev/dri --group-add keep-groups)
    else
      warn "no AMD GPU devices found; Ollama will run CPU-only"
    fi
    args+=("$OLLAMA_IMAGE")
    info "creating Ollama container '$OLLAMA_NAME' from $OLLAMA_IMAGE (pulls image on first run)"
    podman "${args[@]}" >/dev/null
  fi
  info "waiting for Ollama API on http://127.0.0.1:${OLLAMA_PORT} ..."
  local i
  for i in $(seq 1 60); do
    if curl -fsS --max-time 2 "http://127.0.0.1:${OLLAMA_PORT}/api/tags" >/dev/null 2>&1; then
      info "Ollama is ready: http://127.0.0.1:${OLLAMA_PORT}"
      return 0
    fi
    sleep 1
  done
  warn "Ollama API did not become ready in time; check: yoga-ai ollama logs"
  return 1
}

cmd_ollama() {
  [ $# -gt 0 ] || { usage; exit 1; }
  local sub="${1:-}"; shift
  case "$sub" in
    start) cmd_ollama_start ;;
    run)
      local model="${1:-$OLLAMA_DEFAULT_MODEL}"
      cmd_ollama_start
      info "running model '$model' (downloads if needed; Ctrl-C to stop)"
      podman exec -it "$OLLAMA_NAME" ollama run "$model"
      ;;
    pull)
      [ $# -gt 0 ] || die "usage: yoga-ai ollama pull MODEL"
      cmd_ollama_start
      podman exec "$OLLAMA_NAME" ollama pull "$1"
      ;;
    status)
      require_user; need_cmd podman
      if ollama_exists; then
        podman ps -a --filter "name=^${OLLAMA_NAME}$" --format '{{.Names}}: {{.Status}}'
        if ollama_running; then
          podman exec "$OLLAMA_NAME" ollama list || true
        fi
      else
        echo "Ollama container '$OLLAMA_NAME' does not exist"
      fi
      if curl -fsS --max-time 2 "http://127.0.0.1:${OLLAMA_PORT}/api/tags" >/dev/null 2>&1; then
        echo "API: http://127.0.0.1:${OLLAMA_PORT} (reachable)"
      else
        echo "API: http://127.0.0.1:${OLLAMA_PORT} (not running)"
      fi
      ;;
    logs)
      require_user; need_cmd podman
      ollama_exists || die "container '$OLLAMA_NAME' does not exist"
      podman logs -f "$OLLAMA_NAME"
      ;;
    stop)
      require_user; need_cmd podman
      ollama_exists || { info "container '$OLLAMA_NAME' does not exist"; return 0; }
      podman stop "$OLLAMA_NAME" >/dev/null
      info "stopped '$OLLAMA_NAME'"
      ;;
    rm)
      require_user; need_cmd podman
      if ollama_exists; then
        podman rm -f "$OLLAMA_NAME" >/dev/null
        info "removed '$OLLAMA_NAME' (model volume '$OLLAMA_VOLUME' kept)"
      else
        info "container '$OLLAMA_NAME' does not exist"
      fi
      ;;
    -h|--help|help) usage ;;
    *) die "unknown ollama command: $sub (use --help)" ;;
  esac
}

main() {
  [ $# -gt 0 ] || { usage; exit 1; }
  local cmd="$1"; shift
  case "$cmd" in
    status) cmd_status ;;
    toolbox) cmd_toolbox "$@" ;;
    ollama) cmd_ollama "$@" ;;
    help|-h|--help) usage ;;
    *) die "unknown command: $cmd (use --help)" ;;
  esac
}

main "$@"
