#!/bin/bash
set -Eeuo pipefail

SERVER_DIR="/home/container"
SYSTEM_DIR="${SERVER_DIR}/System"
cd "$SERVER_DIR"

# Complex values (game type, sanitized map/server names, mode suffix) are
# prepared below and exported before running the expanded STARTUP command.

XVFB_PID=""
SERVER_PID=""

log() {
    printf '%s\n' "$*"
}

# STARTUP runs under setsid, so SERVER_PID is the process-group leader.
stop_process_group() {
    local pid="${1:-}"
    [[ -z "$pid" ]] && return 0
    kill -0 "$pid" 2>/dev/null || return 0

    kill -INT -- "-${pid}" 2>/dev/null || kill -INT "$pid" 2>/dev/null || true

    local i
    for i in 1 2 3 4 5; do
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.2
    done

    if kill -0 "$pid" 2>/dev/null; then
        kill -TERM -- "-${pid}" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
        sleep 0.5
    fi
    if kill -0 "$pid" 2>/dev/null; then
        kill -KILL -- "-${pid}" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
    fi

    wait "$pid" 2>/dev/null || true
}

cleanup() {
    if [[ -n "$SERVER_PID" ]]; then
        local pid="$SERVER_PID"
        SERVER_PID=""
        stop_process_group "$pid"
    fi

    wineserver -k 2>/dev/null || true

    if [[ -n "$XVFB_PID" ]]; then
        local xpid="$XVFB_PID"
        XVFB_PID=""
        if kill -0 "$xpid" 2>/dev/null; then
            kill "$xpid" 2>/dev/null || true
            wait "$xpid" 2>/dev/null || true
        fi
    fi
}

on_signal() {
    cleanup
    exit 130
}

trap cleanup EXIT
trap on_signal INT TERM

start_xvfb() {
    [[ "${XVFB:-1}" == "1" ]] || return 0

    export DISPLAY="${DISPLAY:-:0}"
    log "Starting Xvfb on ${DISPLAY}"
    Xvfb "${DISPLAY}" \
        -screen 0 "${DISPLAY_WIDTH:-1280}x${DISPLAY_HEIGHT:-720}x${DISPLAY_DEPTH:-24}" \
        -nolisten tcp \
        >/tmp/xvfb.log 2>&1 &
    XVFB_PID=$!
    sleep 1

    if ! kill -0 "$XVFB_PID" 2>/dev/null; then
        log "ERROR: Xvfb failed to start."
        cat /tmp/xvfb.log || true
        exit 1
    fi
}

sanitize_url_value() {
    local value="${1:-}"
    value="${value// /_}"
    value="${value//$'\t'/_}"
    value="${value//[?]/_}"
    value="${value//[&]/_}"
    printf '%s' "$value"
}

patch_engine_dll() {
    local dll="${SYSTEM_DIR}/Engine.dll"
    if [[ ! -f "$dll" ]]; then
        log "WARNING: System/Engine.dll not found; skipping dedicated-server patch."
        return 0
    fi
    if ! perl /usr/local/bin/patch-engine-dll.pl "$dll"; then
        log "ERROR: Failed to patch Engine.dll."
        exit 1
    fi
}

patch_ipdrvplus_u() {
    local package="${SYSTEM_DIR}/IpDrvPlus.u"
    if [[ ! -f "$package" ]]; then
        log "ERROR: System/IpDrvPlus.u not found."
        log "Install the GOG release with the XIII All-In-One Installer and keep 'XIII+ (Multiplayer Patch)' selected."
        exit 1
    fi
    if ! perl /usr/local/bin/patch-ipdrvplus-u.pl "$package"; then
        log "ERROR: Failed to patch IpDrvPlus.u for the query port."
        exit 1
    fi
}

prepare_ports() {
    local game_port="${SERVER_PORT:-7777}"
    local query_port="${QUERY_PORT:-}"

    if [[ ! "$game_port" =~ ^[0-9]+$ ]] || (( 10#$game_port < 1024 || 10#$game_port > 65535 )); then
        log "ERROR: Invalid SERVER_PORT '${SERVER_PORT:-}'. Use a UDP port between 1024 and 65535."
        exit 1
    fi
    game_port=$((10#$game_port))

    if [[ -z "$query_port" ]]; then
        query_port=$((game_port + 1))
        if (( query_port > 65535 )); then
            log "ERROR: Cannot use game port ${game_port} + 1 for the query port; set QUERY_PORT to a valid port."
            exit 1
        fi
    fi
    if [[ ! "$query_port" =~ ^[0-9]+$ ]] || (( 10#$query_port < 1024 || 10#$query_port > 65535 )); then
        log "ERROR: Invalid QUERY_PORT '${QUERY_PORT:-}'. Use a UDP port between 1024 and 65535."
        exit 1
    fi
    query_port=$((10#$query_port))

    if (( query_port == game_port )); then
        log "ERROR: QUERY_PORT (${query_port}) must be different from the game port (${game_port})."
        exit 1
    fi
    if (( game_port == 8777 || query_port == 8777 )); then
        log "WARNING: UDP 8777 is used by the XIII LAN beacon; LAN discovery may not work with this port."
    fi

    XIII_GAME_PORT="$game_port"
    XIII_QUERY_PORT="$query_port"
    export XIII_GAME_PORT XIII_QUERY_PORT
    log "Game port: ${XIII_GAME_PORT}, query port: ${XIII_QUERY_PORT}"
}

prepare_server_ini() {
    if ! perl /usr/local/bin/configure-xiii-ini.pl \
        "$SYSTEM_DIR" "$XIII_GAME_PORT" "$XIII_QUERY_PORT" "${XIII_ONLINE:-0}"; then
        log "ERROR: Failed to configure System/Server.ini."
        exit 1
    fi
}

prepare_xiii_env() {
    local game_type="${GAME_TYPE:-dm}"
    game_type="${game_type,,}"
    local default_mutator=""

    case "$game_type" in
        dm|deathmatch)
            XIII_GAME_INDEX="0"
            XIII_GAME_CLASS="XIIIMP.XIIIMPGameInfo"
            ;;
        tdm|teamdeathmatch)
            XIII_GAME_INDEX="1"
            XIII_GAME_CLASS="XIIIMP.XIIIMPTeamGameInfo"
            ;;
        ctf|capturetheflag)
            XIII_GAME_INDEX="2"
            XIII_GAME_CLASS="XIIIMP.XIIIMPCTFGameInfo"
            ;;
        hunt|thehunt|duck)
            XIII_GAME_INDEX="3"
            XIII_GAME_CLASS="XIIIMP.XIIIMPDuckGameInfo"
            ;;
        sabotage|bomb)
            XIII_GAME_INDEX="4"
            XIII_GAME_CLASS="XIIIMP.XIIIMPBombGame"
            ;;
        powerup|mario)
            XIII_GAME_INDEX="5"
            XIII_GAME_CLASS="XIIIMP.XIIIMPGameInfo"
            default_mutator="XIIIMP.MarioMutator"
            ;;
        *)
            log "ERROR: Unknown GAME_TYPE '${GAME_TYPE:-}' (use dm, tdm, ctf, hunt, sabotage or powerup)."
            exit 1
            ;;
    esac

    local extra_mutators
    extra_mutators="$(printf '%s' "${MUTATORS:-}" | tr -d '[:space:]')"
    if [[ -n "$default_mutator" && -n "$extra_mutators" ]]; then
        XIII_MUTATOR="${default_mutator},${extra_mutators}"
    else
        XIII_MUTATOR="${default_mutator}${extra_mutators}"
    fi
    XIII_MUTATOR="$(sanitize_url_value "$XIII_MUTATOR")"

    local map="${MAP:-DM_Banque}"
    map="${map%.unr}"
    if [[ ! "$map" =~ ^[A-Za-z0-9_]+$ ]]; then
        log "ERROR: Invalid MAP '${MAP:-}'; use a map name without .unr, for example DM_Banque."
        exit 1
    fi
    XIII_MAP_FILE="${map}.unr"

    local map_name="${MAP_NAME:-}"
    if [[ -z "$map_name" && -f "${SYSTEM_DIR}/MapList.ini" ]]; then
        local line
        line="$(tr -d '\r' < "${SYSTEM_DIR}/MapList.ini" \
            | grep -iF "MapUnrName=\"${XIII_MAP_FILE}\"" \
            | head -n 1 || true)"
        if [[ -n "$line" ]]; then
            map_name="$(printf '%s\n' "$line" | sed -n 's/.*MapReadableName="\([^"]*\)".*/\1/p')"
        fi
    fi
    [[ -n "$map_name" ]] || map_name="$map"
    XIII_MAP_NAME="$(sanitize_url_value "$map_name")"

    XIII_SERVER_NAME="$(sanitize_url_value "${SERVER_NAME:-XIII_Server}")"
    if [[ -z "$XIII_SERVER_NAME" ]]; then
        XIII_SERVER_NAME="XIII_Server"
    fi
    if [[ ! "$XIII_SERVER_NAME" =~ ^[A-Za-z0-9._-]+$ ]]; then
        log "ERROR: Invalid SERVER_NAME '${SERVER_NAME:-}'; use only letters, numbers, '_', '-' and '.'."
        exit 1
    fi

    local friendly_fire="${FRIENDLY_FIRE:-false}"
    case "${friendly_fire,,}" in
        true|1|yes|on) XIII_FRIENDLY_FIRE="1" ;;
        *)             XIII_FRIENDLY_FIRE="0" ;;
    esac

    local lan_mode="${LAN_MODE:-true}"
    case "${lan_mode,,}" in
        false|0|no|off)
            XIII_MODE_OPTION="?GS=1"
            XIII_ONLINE="1"
            ;;
        *)
            XIII_MODE_OPTION="?LAN"
            XIII_ONLINE="0"
            ;;
    esac

    if [[ -n "${SERVER_PASSWORD:-}" ]]; then
        XIII_IS_PRIVATE="Y"
    else
        XIII_IS_PRIVATE="N"
    fi

    export XIII_GAME_INDEX XIII_GAME_CLASS XIII_MUTATOR
    export XIII_MAP_FILE XIII_MAP_NAME XIII_SERVER_NAME
    export XIII_FRIENDLY_FIRE XIII_MODE_OPTION XIII_ONLINE XIII_IS_PRIVATE
}

resolve_startup() {
    local raw="${STARTUP:-}"
    if [[ -z "$raw" ]]; then
        log "ERROR: STARTUP is empty."
        exit 1
    fi
    printf '%s' "$raw" | sed -e 's/{{/${/g' -e 's/}}/}/g'
}

mask_secrets() {
    printf '%s' "$1" | sed -E \
        -e 's/(AdminPassword=)[^?]*/\1***/g' \
        -e 's/([?&]Password=)[^?]*/\1***/g'
}

log "Running on:"
[[ -f /etc/debian_version ]] && cat /etc/debian_version
[[ -f /etc/timezone ]] && log "Current timezone: $(cat /etc/timezone)"
log "Wine version:"
wine --version || true

INTERNAL_IP="$(ip route get 1 2>/dev/null | awk '{for (i = 1; i <= NF; i++) if ($i == "src") { print $(i + 1); exit }}')" || true
export INTERNAL_IP
log "Internal IP: ${INTERNAL_IP:-unknown}"

export WINEPREFIX="${WINEPREFIX:-${SERVER_DIR}/.wine_xiii}"
export WINEARCH="${WINEARCH:-win32}"
export WINEDEBUG="${WINEDEBUG:--all}"
export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-mscoree,mshtml=}"
log "Wine prefix: ${WINEPREFIX}"

if [[ -e "$WINEPREFIX" && ! -O "$WINEPREFIX" ]]; then
    log "ERROR: Wine prefix ${WINEPREFIX} is not owned by $(id -un) (uid=$(id -u))."
    ls -ld "$WINEPREFIX" || true
    log "Reinstall or delete the prefix so it is recreated by the server user."
    exit 1
fi
mkdir -p "$WINEPREFIX"

if [[ ! -f "${SYSTEM_DIR}/UCC.exe" ]]; then
    log "ERROR: System/UCC.exe not found in ${SERVER_DIR}."
    log "Install the GOG release with the XIII All-In-One Installer and put its contents (including System/) at the zip root."
    exit 1
fi
if [[ ! -w "$SYSTEM_DIR" ]]; then
    log "ERROR: ${SYSTEM_DIR} is not writable by $(id -un)."
    exit 1
fi

prepare_xiii_env
prepare_ports
patch_engine_dll
patch_ipdrvplus_u
prepare_server_ini

STARTUP_COMMAND="$(resolve_startup)"

start_xvfb

if [[ ! -f "${WINEPREFIX}/system.reg" ]]; then
    log "Initializing Wine prefix..."
    if ! wineboot --init; then
        log "WARNING: wineboot --init returned an error; continuing."
    fi
    wineserver -w 2>/dev/null || true
fi

log "Running:"
log "$(mask_secrets "$STARTUP_COMMAND")"

setsid bash -c "$STARTUP_COMMAND" <&0 &
SERVER_PID=$!

set +e
wait "$SERVER_PID"
EXIT_CODE=$?
set -e
SERVER_PID=""

exit "$EXIT_CODE"
