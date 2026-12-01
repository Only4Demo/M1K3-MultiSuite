#!/usr/bin/env bash
if [[ -z "${M1K3_MS_ROOT:-}" ]]; then
    M1K3_MS_ROOT="$(cd "$(dirname "${BASH_SOURCE}")/.." && pwd)"
    export M1K3_MS_ROOT
fi

export M1K3_MS_RUN_ID="${M1K3_MS_RUN_ID:-$(date +"%Y%m%d-%H%M%S")}"
M1K3_MS_LOG_DIR="${M1K3_MS_ROOT}/logs"
M1K3_MS_BACKUP_DIR="${M1K3_MS_LOG_DIR}/backups/${M1K3_MS_RUN_ID}"
M1K3_MS_HOST="$(hostname -s 2>/dev/null || hostname)"
M1K3_MS_MODE="${M1K3_MS_MODE:-rollout}"
export M1K3_MS_TEXT_LOG="${M1K3_MS_TEXT_LOG:-${M1K3_MS_LOG_DIR}/${M1K3_MS_HOST}_M1K3-MultiSuite_${M1K3_MS_RUN_ID}_${M1K3_MS_MODE}.log}"
export M1K3_MS_JSON_LOG="${M1K3_MS_JSON_LOG:-${M1K3_MS_LOG_DIR}/${M1K3_MS_HOST}_M1K3-MultiSuite_${M1K3_MS_RUN_ID}_${M1K3_MS_MODE}.jsonl}"

mkdir -p "${M1K3_MS_LOG_DIR}" "${M1K3_MS_BACKUP_DIR}"

m1k3_detect_os() {
    local platform distro build arch
    platform="$(uname -s)"
    arch="$(uname -m)"
    if [[ "$platform" == "Darwin" ]]; then
        distro="macOS $(sw_vers -productVersion 2>/dev/null || echo 'unknown')"
        build="$(sw_vers -buildVersion 2>/dev/null || uname -r)"
    elif [[ -f /etc/os-release ]]; then
        . /etc/os-release
        distro="${PRETTY_NAME:-Linux}"
        build="$(uname -r)"
    else
        distro="Linux"
        build="$(uname -r)"
    fi
    M1K3_MS_OS_PLATFORM="$platform"
    M1K3_MS_OS_DISTRO="$distro"
    M1K3_MS_OS_BUILD="$build"
    M1K3_MS_OS_ARCH="$arch"
}
m1k3_detect_os

m1k3_json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'
'/\\n}"
    s="${s//$'
'/}"
    s="${s//$'	'/\\t}"
    printf '%s' "$s"
}

m1k3_now_ms() {
    python3 -c 'import time; print(int(time.time() * 1000))'
}

m1k3_backup_target() {
    local target_path="$1"
    if [[ -e "$target_path" ]]; then
        local safe_name dest
        safe_name="$(echo "$target_path" | sed 's|/|_|g; s|^_||')"
        dest="${M1K3_MS_BACKUP_DIR}/${safe_name}"
        cp -a "$target_path" "$dest"
        printf '%s' "$dest"
    else
        printf ''
    fi
}

m1k3_log() {
    local level="${1:-INFO}" stage="${2:-Core}" module="${3:-system}" action="${4:-LOG}"
    local target="${5:--}" pkg_source="${6:-none}" message="${7:-}"
    local before_inst="${8:-false}" before_ver="${9:-null}" before_bak="${10:-}"
    local after_inst="${11:-false}" after_ver="${12:-null}" after_path="${13:-}"
    local duration_ms="${14:-0}" exit_code="${15:-0}" rollback_cmd="${16:-}"

    local ts short_ts color reset="\033[0m"
    ts="$(date +"%Y-%m-%dT%H:%M:%S%z" | sed 's/\([+-][0-9][0-9]\)\([0-9][0-9]\)/\1:\2/')"
    short_ts="$(date +"%H:%M:%S")"

    case "$level" in
        INFO)    color="\033[0;36m" ;;
        WARN)    color="\033[0;33m" ;;
        ERROR)   color="\033[0;31m" ;;
        SUCCESS) color="\033[0;32m" ;;
        ACTION)  color="\033[0;35m" ;;
        *)       color="\033[0m"    ;;
    esac

    local extra=""
    [[ "$duration_ms" -gt 0 ]] && extra=" (${duration_ms}ms, Exit: ${exit_code})"
    printf "%b[%s] [%s] [%s/%s] %s : %s%s%b\n" "$color" "$short_ts" "$level" "$stage" "$module" "$target" "$message" "$extra" "$reset"
    printf "%s | %s | %s | %s | %s | %s | Src:%s | Dur:%sms | Exit:%s | %s\n" "$ts" "$level" "$stage" "$module" "$action" "$target" "$pkg_source" "$duration_ms" "$exit_code" "$message" >> "$M1K3_MS_TEXT_LOG"

    local rb_json="null" bak_json="null" path_json="null" bver_json="null" aver_json="null"
    [[ "$exit_code" -eq 0 && "$before_inst" == "false" && -n "$rollback_cmd" ]] && rb_json="\"$(m1k3_json_escape "$rollback_cmd")\""
    [[ -n "$before_bak" ]] && bak_json="\"$(m1k3_json_escape "$before_bak")\""
    [[ -n "$after_path" ]] && path_json="\"$(m1k3_json_escape "$after_path")\""
    [[ "$before_ver" != "null" && -n "$before_ver" ]] && bver_json="\"$(m1k3_json_escape "$before_ver")\""
    [[ "$after_ver" != "null" && -n "$after_ver" ]] && aver_json="\"$(m1k3_json_escape "$after_ver")\""

    printf '{"timestamp":"%s","run_id":"%s","level":"%s","stage":"%s","module":"%s","action":"%s","target":"%s","message":"%s","os_info":{"platform":"%s","distro":"%s","build":"%s","arch":"%s"},"pkg_source":"%s","state_before":{"installed":%s,"version":%s,"config_backup":%s},"state_after":{"installed":%s,"version":%s,"config_path":%s},"duration_ms":%s,"exit_code":%s,"rollback_cmd":%s}\n' "$ts" "$M1K3_MS_RUN_ID" "$level" "$(m1k3_json_escape "$stage")" "$(m1k3_json_escape "$module")" "$(m1k3_json_escape "$action")" "$(m1k3_json_escape "$target")" "$(m1k3_json_escape "$message")" "$(m1k3_json_escape "$M1K3_MS_OS_PLATFORM")" "$(m1k3_json_escape "$M1K3_MS_OS_DISTRO")" "$(m1k3_json_escape "$M1K3_MS_OS_BUILD")" "$(m1k3_json_escape "$M1K3_MS_OS_ARCH")" "$(m1k3_json_escape "$pkg_source")" "$before_inst" "$bver_json" "$bak_json" "$after_inst" "$aver_json" "$path_json" "$duration_ms" "$exit_code" "$rb_json" >> "$M1K3_MS_JSON_LOG"
}
