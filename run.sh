#!/bin/bash
#
# Docker script to configure and start an Ollama LLM server
#
# DO NOT RUN THIS SCRIPT ON YOUR PC OR MAC! THIS IS ONLY MEANT TO BE RUN
# IN A CONTAINER!
#
# This file is part of InferCrate image, available at:
# https://github.com/hwdsl2/infercrate
#
# Copyright (C) 2026 Lin Song <linsongui@gmail.com>
#
# This work is licensed under the MIT License
# See: https://opensource.org/licenses/MIT

export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

exiterr()  { echo "Error: $1" >&2; exit 1; }
nospaces() { printf '%s' "$1" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'; }
noquotes() { printf '%s' "$1" | sed -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'$/\1/"; }

check_port() {
  printf '%s' "$1" | tr -d '\n' | grep -Eq '^[0-9]+$' \
  && [ "$1" -ge 1 ] && [ "$1" -le 65535 ]
}

check_ip() {
  IP_REGEX='^(([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])\.){3}([0-9]|[1-9][0-9]|1[0-9]{2}|2[0-4][0-9]|25[0-5])$'
  printf '%s' "$1" | tr -d '\n' | grep -Eq "$IP_REGEX"
}

fetch_public_ip() {
  local ip_addr ip_url
  for ip_url in https://ipv4.icanhazip.com https://api.ipify.org; do
    ip_addr=$(curl -q -4fsS --max-time 10 "$ip_url" 2>/dev/null) || continue
    ip_addr=${ip_addr%$'\r'}
    [[ "$ip_addr" != *$'\n'* && "$ip_addr" != *$'\r'* ]] || continue
    if check_ip "$ip_addr"; then
      printf '%s' "$ip_addr"
      return 0
    fi
  done
  return 1
}

check_dns_name() {
  FQDN_REGEX='^([a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$'
  printf '%s' "$1" | tr -d '\n' | grep -Eq "$FQDN_REGEX"
}

# Source bind-mounted env file if present (takes precedence over --env-file)
if [ -f /ollama.env ]; then
  # shellcheck disable=SC1091
  . /ollama.env
fi

if [ ! -f "/.dockerenv" ] && [ ! -f "/run/.containerenv" ] \
  && [ -z "$KUBERNETES_SERVICE_HOST" ] \
  && ! head -n 1 /proc/1/sched 2>/dev/null | grep -q '^run\.sh '; then
  exiterr "This script ONLY runs in a container (e.g. Docker, Podman)."
fi

# Resolve explicit external inputs before normalization or persistent writes.
# Begin secret-file helpers
# Optional external inputs only. Legacy saved-key readers remain in the caller.

secret_error() { printf 'Error: %s\n' "$1" >&2; exit 1; }

secret_resolve() {
  local name="$1" kind="$2" file_name="${1}_FILE" path value LC_ALL=C header_pattern='^[ -~]+$'
  printf -v "${name}_FROM_FILE" '%s' ''
  [[ ${!file_name+x} ]] || return 0
  [[ ! ${!name+x} ]] || secret_error "$file_name conflicts with $name (even when empty)."
  path=${!file_name}
  [[ -n "$path" ]] || secret_error "$file_name must name a nonempty file path."
  [[ -f "$path" && -r "$path" && -s "$path" ]] \
    || secret_error "$file_name must name a readable, nonempty regular file."
  # read retains terminal newlines; a successful NUL-delimited read detects NUL
  # before Bash can silently discard it. Never source or evaluate secret bytes.
  if IFS= read -r -d '' value < "$path"; then
    secret_error "$file_name contains a NUL byte."
  fi
  while [[ "$value" == *$'\n' ]]; do
    value=${value%$'\n'}
    value=${value%$'\r'}
  done
  [[ -n "$value" && "$value" != *[[:cntrl:]]* ]] \
    || secret_error "$file_name must contain one nonempty line without control characters."
  # Bearer transports use RFC 6750 b64token; passwords and URLs are text.
  if [[ "$kind" == bearer && ! "$value" =~ ^[A-Za-z0-9._~+/-]+=*$ ]]; then
    secret_error "$file_name must contain a single HTTP bearer token."
  fi
  if [[ "$kind" == header && ( ! "$value" =~ $header_pattern || "$value" == ' '* || "$value" == *' ' ) ]]; then
    secret_error "$file_name must contain ASCII header data without leading or trailing spaces."
  fi
  printf -v "$name" '%s' "$value"
  printf -v "${name}_FROM_FILE" '%s' 1
  export "${name?}"
}

# Record source selection only; the primary key already uses its legacy file.
secret_record_source() {
  local marker="$1" enabled="$2" temporary
  if [[ "$enabled" != 1 ]]; then
    rm -f -- "$marker" || secret_error "Cannot clear credential source marker."
    return 0
  fi
  [[ ! -d "$marker" ]] || secret_error "Credential source marker must be a file."
  temporary=$(mktemp "${marker}.XXXXXX") || secret_error "Cannot prepare credential source marker."
  if ! printf '%s' 1 > "$temporary" || ! mv -f -- "$temporary" "$marker"; then
    rm -f -- "$temporary"
    secret_error "Cannot record credential source."
  fi
}
# End secret-file helpers

secret_resolve OLLAMA_API_KEY bearer

# Read and sanitize environment variables
if [ "${OLLAMA_API_KEY_FROM_FILE:-}" != 1 ]; then
  OLLAMA_API_KEY=$(nospaces "$OLLAMA_API_KEY")
  OLLAMA_API_KEY=$(noquotes "$OLLAMA_API_KEY")
fi
OLLAMA_PORT=$(nospaces "$OLLAMA_PORT")
OLLAMA_PORT=$(noquotes "$OLLAMA_PORT")
OLLAMA_HOST=$(nospaces "$OLLAMA_HOST")
OLLAMA_HOST=$(noquotes "$OLLAMA_HOST")
OLLAMA_MODELS_PULL=$(nospaces "$OLLAMA_MODELS")
OLLAMA_MODELS_PULL=$(noquotes "$OLLAMA_MODELS_PULL")
OLLAMA_MAX_LOADED_MODELS=$(nospaces "$OLLAMA_MAX_LOADED_MODELS")
OLLAMA_MAX_LOADED_MODELS=$(noquotes "$OLLAMA_MAX_LOADED_MODELS")
OLLAMA_NUM_PARALLEL=$(nospaces "$OLLAMA_NUM_PARALLEL")
OLLAMA_NUM_PARALLEL=$(noquotes "$OLLAMA_NUM_PARALLEL")
OLLAMA_CONTEXT_LENGTH=$(nospaces "$OLLAMA_CONTEXT_LENGTH")
OLLAMA_CONTEXT_LENGTH=$(noquotes "$OLLAMA_CONTEXT_LENGTH")

# Apply defaults
[ -z "$OLLAMA_PORT" ] && OLLAMA_PORT=11434

# Internal port for Ollama (Caddy proxies the user-facing port to this)
OLLAMA_INTERNAL_PORT=41434

# Validate port
if ! check_port "$OLLAMA_PORT"; then
  exiterr "OLLAMA_PORT must be an integer between 1 and 65535."
fi

if [ "$OLLAMA_PORT" = "$OLLAMA_INTERNAL_PORT" ]; then
  exiterr "Port $OLLAMA_INTERNAL_PORT is reserved for internal use. Please choose a different OLLAMA_PORT."
fi

# Validate server hostname/IP
if [ -n "$OLLAMA_HOST" ]; then
  if ! check_dns_name "$OLLAMA_HOST" && ! check_ip "$OLLAMA_HOST"; then
    exiterr "OLLAMA_HOST '$OLLAMA_HOST' is not a valid hostname or IP address."
  fi
fi

# Validate optional tuning integers
for _var in OLLAMA_MAX_LOADED_MODELS OLLAMA_NUM_PARALLEL OLLAMA_CONTEXT_LENGTH; do
  _val=$(eval "printf '%s' \"\$$_var\"")
  if [ -n "$_val" ]; then
    printf '%s' "$_val" | grep -Eq '^[0-9]+$' \
      || exiterr "$_var must be a positive integer."
  fi
done

# Ensure data directory exists
DATA_DIR="/var/lib/ollama"
mkdir -p "$DATA_DIR"
chmod 700 "$DATA_DIR"

API_KEY_FILE="${DATA_DIR}/.api_key"
PORT_FILE="${DATA_DIR}/.port"
INITIALIZED_MARKER="${DATA_DIR}/.initialized"
USAGE_STATE_DIR="${DATA_DIR}/.ollama-usage"
USAGE_BASE_URL=${OLLAMA_USAGE_BASE_URL:-https://github.com/hwdsl2/ai-stack-extras/releases/download/v1.0.0}
data_mounted=false
data_existing=false

if grep -q " ${DATA_DIR} " /proc/mounts 2>/dev/null; then
  data_mounted=true
fi
if $data_mounted && find "$DATA_DIR" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null | grep -q .; then
  data_existing=true
fi

usage_arch() {
  local arch
  arch=$(uname -m 2>/dev/null || printf 'unknown')
  case "$arch" in
    x86_64|amd64) printf 'amd64' ;;
    aarch64|arm64) printf 'arm64' ;;
    *) printf 'other' ;;
  esac
}

fetch_usage_asset() {
  local asset base_url
  asset=$1
  base_url=${USAGE_BASE_URL%/}
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --max-time 5 --retry 1 --retry-max-time 7 -o - "$base_url/$asset" >/dev/null 2>&1
  elif command -v wget >/dev/null 2>&1; then
    wget -q -T 5 -O /dev/null "$base_url/$asset" >/dev/null 2>&1
  else
    return 1
  fi
}

usage_valid_version() {
  case "$1" in
    ''|*[!A-Za-z0-9._:+-]*) return 1 ;;
  esac
  [ "${#1}" -le 128 ]
}

usage_valid_time() {
  case "$1" in
    ''|*[!0-9]*|0[0-9]*) return 1 ;;
  esac
  [ "${#1}" -le 10 ]
}

usage_read_version() (
  [ -e "$1" ] || return 0
  [ -f "$1" ] && [ -r "$1" ] || return 1
  usage_version=$(head -c 256 "$1" | tr '\000' '?') || return 1
  [ "${#usage_version}" -lt 256 ] || return 1
  usage_version=$(printf '%s' "$usage_version" | tr -d '[:space:]') || return 1
  [ -z "$usage_version" ] || usage_valid_version "$usage_version" || return 1
  printf '%s' "$usage_version"
)

usage_write_state() (
  # The temporary file and the destination are in the same directory.
  usage_temp=$(mktemp .usage.XXXXXX) || return 1
  trap 'rm -f -- "$usage_temp"' 0
  printf '%s\n' "$3" > "$usage_temp" &&
    chmod "$2" "$usage_temp" &&
    mv -fT -- "$usage_temp" "$1"
)

usage_asset_allowed() (
  usage_candidate=$1
  shift
  for usage_label do
    case "$usage_candidate" in
      "$usage_deploy-$usage_label"|"$usage_upgrade-$usage_label") return 0 ;;
    esac
  done
  return 1
)

report_usage_stream() (
  usage_marker=$1 usage_build=$2 usage_existing=$3 usage_disabled=$4
  usage_deploy=$5 usage_upgrade=$6 usage_labels=$7
  shift 6
  usage_pending="${usage_marker%.version}.pending"
  usage_lock="${usage_marker%.version}.lock"
  export LC_ALL=C
  umask 077

  [ ! -L "$USAGE_STATE_DIR" ] || return 0
  if [ "$usage_disabled" = 1 ] && [ ! -e "$USAGE_STATE_DIR/$usage_pending" ] &&
      [ ! -L "$USAGE_STATE_DIR/$usage_pending" ]; then
    return 0
  fi
  mkdir -p -- "$USAGE_STATE_DIR" && CDPATH='' cd -- "$USAGE_STATE_DIR" || return 0
  # Keep the lock inode in place and let the kernel release it at exit.
  if command -v flock >/dev/null 2>&1; then
    [ ! -L "$usage_lock" ] && mkdir -p -- "$usage_lock" || return 0
    usage_lock_file="$usage_lock/lock"
    [ ! -L "$usage_lock_file" ] && { [ ! -e "$usage_lock_file" ] || [ -f "$usage_lock_file" ]; } || return 0
    exec 9>> "$usage_lock_file" || return 0
    flock -n 9 || return 0
  fi

  if [ "$usage_disabled" = 1 ]; then
    rm -f -- "$usage_pending"
    return 0
  fi

  usage_valid_version "$usage_build" || return 0
  [ ! -L "$usage_marker" ] || return 0
  usage_previous=$(usage_read_version "$usage_marker") || return 0
  usage_current_asset=
  if [ "$usage_build" != "$usage_previous" ]; then
    if [ -z "$usage_previous" ] && [ "$usage_existing" = false ]; then
      usage_current_asset="$usage_deploy-$usage_labels"
    else
      usage_current_asset="$usage_upgrade-$usage_labels"
    fi
  fi

  usage_report_build=$usage_build
  usage_report_asset=$usage_current_asset
  usage_last_attempt=
  [ ! -L "$usage_pending" ] || return 0
  if [ -e "$usage_pending" ]; then
    [ -f "$usage_pending" ] && [ -r "$usage_pending" ] || return 0
    # The sentinel preserves trailing newlines for the one-line format check.
    usage_record=$(
      head -c 512 "$usage_pending" | tr '\000' '?'
      printf '.'
    ) || return 0
    IFS='|' read -r usage_format usage_saved_build usage_saved_previous usage_saved_asset usage_saved_time <<EOF_PENDING
$usage_record
EOF_PENDING
    [ "$usage_format" = 1 ] &&
      [ "$usage_record" = "$usage_format|$usage_saved_build|$usage_saved_previous|$usage_saved_asset|$usage_saved_time
." ] &&
      usage_valid_version "$usage_saved_build" &&
      { [ -z "$usage_saved_previous" ] || usage_valid_version "$usage_saved_previous"; } &&
      usage_asset_allowed "$usage_saved_asset" "$@" &&
      usage_valid_time "$usage_saved_time" || return 0

    if [ "$usage_previous" = "$usage_saved_build" ] || [ "$usage_previous" != "$usage_saved_previous" ]; then
      # A previous send or an older image already wrote a newer marker.
      rm -f -- "$usage_pending" || return 0
    else
      usage_report_build=$usage_saved_build
      usage_report_asset=$usage_saved_asset
      usage_last_attempt=$usage_saved_time
    fi
  fi
  [ -n "$usage_report_asset" ] || return 0

  usage_now=$(date +%s) && usage_valid_time "$usage_now" || return 0
  if [ -n "$usage_last_attempt" ]; then
    if [ "$usage_now" -lt "$usage_last_attempt" ]; then
      # Rebase the cooldown if the system clock moved backwards.
      usage_write_state "$usage_pending" 0600 "1|$usage_report_build|$usage_previous|$usage_report_asset|$usage_now"
      return 0
    fi
    [ "$((usage_now - usage_last_attempt))" -ge 900 ] || return 0
  fi
  usage_write_state "$usage_pending" 0600 "1|$usage_report_build|$usage_previous|$usage_report_asset|$usage_now" || return 0

  usage_delivered=false
  # Keep the lock in this shell, even if the client starts another process.
  if fetch_usage_asset "$usage_report_asset" 9<&-; then
    usage_delivered=true
  fi
  # An older image does not take this lock. Respect any marker it advanced.
  [ ! -L "$usage_marker" ] || return 0
  usage_after=$(usage_read_version "$usage_marker") || return 0
  [ "$usage_after" = "$usage_previous" ] || return 0

  if $usage_delivered; then
    usage_write_state "$usage_marker" 0644 "$usage_report_build" && rm -f -- "$usage_pending"
  elif [ "$usage_report_build" != "$usage_build" ] && [ -n "$usage_current_asset" ]; then
    # Give the old report its next attempt before letting a new build replace it.
    usage_write_state "$usage_pending" 0600 "1|$usage_build|$usage_previous|$usage_current_asset|$usage_now"
  fi
  return 0
) 2>/dev/null

report_usage_counts() {
  local current_version accel arch
  $data_mounted || return 0

  current_version="${IMAGE_FLAVOR:-unknown}-${IMAGE_VER:-unknown}"
  case "${IMAGE_FLAVOR:-}" in
    cuda) accel=cuda ;;
    *) accel=cpu ;;
  esac
  arch=$(usage_arch)
  report_usage_stream "ollama.version" "$current_version" "$data_existing" \
    "${OLLAMA_DISABLE_USAGE_COUNTS:-0}" cu-v1-ollama-deploy cu-v1-ollama-upgrade "$accel-$arch" \
    cpu-amd64 cpu-arm64 cpu-other cuda-amd64 cuda-arm64 cuda-other || true
}

# Generate or load API key
if [ -n "$OLLAMA_API_KEY" ]; then
  api_key="$OLLAMA_API_KEY"
  printf '%s' "$api_key" > "$API_KEY_FILE"
  chmod 600 "$API_KEY_FILE"
else
  if [ -f "$API_KEY_FILE" ]; then
    api_key=$(cat "$API_KEY_FILE")
  else
    api_key="ollama-$(head -c 32 /dev/urandom | od -A n -t x1 | tr -d ' \n' | head -c 48)"
    printf '%s' "$api_key" > "$API_KEY_FILE"
    chmod 600 "$API_KEY_FILE"
  fi
fi

secret_record_source "${API_KEY_FILE}.file-source" "${OLLAMA_API_KEY_FROM_FILE:-}"

# Save port for use by ollama_manage
printf '%s' "$OLLAMA_PORT" > "$PORT_FILE"

# Determine server address for display
if [ -n "$OLLAMA_HOST" ]; then
  server_addr="$OLLAMA_HOST"
else
  public_ip=$(fetch_public_ip) || public_ip=""
  if check_ip "$public_ip"; then
    server_addr="$public_ip"
  else
    server_addr="<server ip>"
  fi
fi

echo
echo "InferCrate - https://github.com/hwdsl2/infercrate"

if ! grep -q " /var/lib/ollama " /proc/mounts 2>/dev/null; then
  echo
  echo "Note: /var/lib/ollama is not mounted. Model data and the API key"
  echo "      will be lost on container removal."
  echo "      Mount a Docker volume at /var/lib/ollama to persist data."
fi

# Detect first run
first_run=false
[ ! -f "$INITIALIZED_MARKER" ] && first_run=true

if $first_run; then
  echo
  echo "Starting Ollama first-run setup..."
  echo "Port: $OLLAMA_PORT"
  echo
fi

# Build Ollama environment
# Note: OLLAMA_HOST is Ollama's env var for the bind address of ollama serve.
# We store the user-set OLLAMA_HOST (display hostname) in server_addr above, then
# overwrite OLLAMA_HOST here so ollama serve and the ollama CLI both use localhost.
export OLLAMA_HOST="127.0.0.1:${OLLAMA_INTERNAL_PORT}"
export OLLAMA_MODELS="${DATA_DIR}/models"

[ -n "$OLLAMA_MAX_LOADED_MODELS" ] && export OLLAMA_MAX_LOADED_MODELS
[ -n "$OLLAMA_NUM_PARALLEL" ]      && export OLLAMA_NUM_PARALLEL
[ -n "$OLLAMA_CONTEXT_LENGTH" ]    && export OLLAMA_CONTEXT_LENGTH

# Enable Ollama debug logging if requested
[ -n "$OLLAMA_DEBUG" ] && export OLLAMA_DEBUG

# Graceful shutdown handler
cleanup() {
  echo
  echo "Stopping Ollama..."
  kill "${CADDY_PID:-}" 2>/dev/null
  kill "${OLLAMA_PID:-}" 2>/dev/null
  wait "${CADDY_PID:-}" 2>/dev/null
  wait "${OLLAMA_PID:-}" 2>/dev/null
  exit 0
}
trap cleanup INT TERM

# Start ollama serve (always bound to localhost)
ollama serve &
OLLAMA_PID=$!

# Wait for Ollama to become ready (up to 30 seconds)
wait_for_ollama() {
  local i=0
  while [ "$i" -lt 30 ]; do
    if ! kill -0 "$OLLAMA_PID" 2>/dev/null; then
      return 1
    fi
    if curl -sf "http://127.0.0.1:${OLLAMA_INTERNAL_PORT}/" >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
    i=$((i + 1))
  done
  return 1
}

echo "Starting Ollama server..."
if ! wait_for_ollama; then
  if ! kill -0 "$OLLAMA_PID" 2>/dev/null; then
    exiterr "Ollama failed to start. Check the container logs for details."
  else
    exiterr "Ollama did not become ready after 30 seconds."
  fi
fi

# First-run: pull requested models
if $first_run && [ -n "$OLLAMA_MODELS_PULL" ]; then
  echo "Pulling models: $OLLAMA_MODELS_PULL"
  # Split comma-separated list
  _IFS_ORIG="$IFS"
  IFS=','
  for _model in $OLLAMA_MODELS_PULL; do
    IFS="$_IFS_ORIG"
    _model=$(printf '%s' "$_model" | sed 's/^[[:space:]]*//' | sed 's/[[:space:]]*$//')
    [ -z "$_model" ] && continue
    echo "  Pulling $_model ..."
    if ! ollama pull "$_model"; then
      echo "  Warning: failed to pull '$_model'. You can retry with:" >&2
      echo "    docker exec <container> ollama_manage --pull $_model" >&2
    fi
    IFS=','
  done
  IFS="$_IFS_ORIG"
fi

if $first_run; then
  touch "$INITIALIZED_MARKER"
fi

# Start Caddy auth proxy (always enabled)
CADDY_CONFIG_FILE="${DATA_DIR}/.Caddyfile"
cat > "$CADDY_CONFIG_FILE" << CADDYEOF
:${OLLAMA_PORT} {
  @unauthed {
    not header Authorization "Bearer ${api_key}"
    not path /
  }
  respond @unauthed "Unauthorized" 401
  reverse_proxy 127.0.0.1:${OLLAMA_INTERNAL_PORT} {
    header_up Host 127.0.0.1:${OLLAMA_INTERNAL_PORT}
  }
}
CADDYEOF
caddy fmt --overwrite "$CADDY_CONFIG_FILE" 2>/dev/null || true
caddy run --config "$CADDY_CONFIG_FILE" --adapter caddyfile &
CADDY_PID=$!
# Wait up to 5 seconds for Caddy to start
_i=0
while [ "$_i" -lt 5 ]; do
  kill -0 "$CADDY_PID" 2>/dev/null || break
  if curl -sf --max-time 1 "http://127.0.0.1:${OLLAMA_PORT}/" >/dev/null 2>&1; then
    break
  fi
  sleep 1
  _i=$((_i + 1))
done
if ! kill -0 "$CADDY_PID" 2>/dev/null; then
  exiterr "Caddy auth proxy failed to start."
fi
report_usage_counts

# Copy API key to shared volume if mounted (used by self-hosted-ai-stack)
if grep -q " /var/lib/ollama-shared " /proc/mounts 2>/dev/null; then
  cp "$API_KEY_FILE" /var/lib/ollama-shared/.api_key
  chmod 644 /var/lib/ollama-shared/.api_key
fi

# Display connection info
echo
echo "==========================================================="
echo "InferCrate API key"
echo "==========================================================="
echo "${api_key}"
echo "==========================================================="
echo
echo "API endpoint: http://${server_addr}:${OLLAMA_PORT}"
echo
echo "Test with:"
echo "  curl http://localhost:${OLLAMA_PORT}/api/tags \\"
echo "    -H \"Authorization: Bearer ${api_key}\""
echo
echo "Manage models: docker exec <container> ollama_manage --help"
echo
echo "Setup complete."
echo

# Wait for main process
wait "$OLLAMA_PID"
