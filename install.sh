#!/usr/bin/env bash
set -euo pipefail

M1K3_MS_ROOT="$(cd "$(dirname "${BASH_SOURCE}")" && pwd)"
export M1K3_MS_ROOT

source "${M1K3_MS_ROOT}/core/logger.sh"
source "${M1K3_MS_ROOT}/core/pkg-manager.sh"

STAGE="Must2Have"
ROLLBACK_FILE=""

while test $# -gt 0; do
    case "$1" in
        --stage)    STAGE="$2"; shift 2 ;;
        --rollback) ROLLBACK_FILE="$2"; shift 2 ;;
        *) echo "Unbekannter Parameter: $1"; exit 1 ;;
    esac
done

if test -n "$ROLLBACK_FILE"; then
    if test ! -f "$ROLLBACK_FILE"; then echo "Rollback-Datei nicht gefunden: $ROLLBACK_FILE"; exit 1; fi
    m1k3_log "ACTION" "Rollback" "installer" "START" "$ROLLBACK_FILE" "none" "Starte Rollback"
    python3 - "$ROLLBACK_FILE" << 'PY'
import json, subprocess, sys
_, rb_path = sys.argv
with open(rb_path, encoding="utf-8") as f:
    lines = [json.loads(line) for line in f if line.strip()]
for entry in reversed(lines):
    cmd = entry.get("rollback_cmd")
    if cmd:
        print(f"[ROLLBACK] Fuehre aus: {cmd}")
        subprocess.run(cmd, shell=True)
PY
    m1k3_log "SUCCESS" "Rollback" "installer" "DONE" "$ROLLBACK_FILE" "none" "Rollback abgeschlossen"
    exit 0
fi

PM="$(m1k3_detect_pkg_mgr)"
m1k3_log "INFO" "$STAGE" "installer" "START" "M1K3-MultiSuite" "$PM" "Starte Deployment auf $M1K3_MS_OS_DISTRO ($M1K3_MS_OS_BUILD)"

STAGES_TO_RUN=("Must2Have")
STAGE_LOWER="$(echo "$STAGE" | tr '[:upper:]' '[:lower:]')"
test "$STAGE_LOWER" = "nice4have" && STAGES_TO_RUN+=("Nice4Have")

for st in "${STAGES_TO_RUN[@]}"; do
    while IFS=$'\t' read -r name cmd pkg_id; do
        m1k3_install_pkg "$st" "$name" "$cmd" "$pkg_id" "$PM"
    done < <(python3 - "${M1K3_MS_ROOT}/config/manifest.json" "$st" "$PM" << 'PY'
import json, sys
_, manifest_path, stage_name, pm_name = sys.argv
with open(manifest_path, encoding="utf-8") as f:
    data = json.load(f)
for item in data.get(stage_name, []):
    name = item.get("name") or "null"
    cmd = item.get("cmd") or "null"
    pkg = item.get(pm_name) or "null"
    print(f"{name}\t{cmd}\t{pkg}")
PY
)
done

if test ! -d "$HOME/.local/share/blesh" && command -v git >/dev/null 2>&1 && command -v make >/dev/null 2>&1; then
    start_ms="$(m1k3_now_ms)"
    tmp_ble="$(mktemp -d)"
    if git clone --recursive --depth 1 --shallow-submodules https://github.com "$tmp_ble" >/dev/null 2>&1 && make -C "$tmp_ble" install PREFIX="$HOME/.local" >/dev/null 2>&1; then
        end_ms="$(m1k3_now_ms)"
        m1k3_log "SUCCESS" "Must2Have" "ble.sh" "INSTALL" "ble.sh" "git+make" "Bash Vorschlags-History installiert" "false" "null" "" "true" "latest" "$HOME/.local/share/blesh/ble.sh" "$((end_ms - start_ms))" 0 "rm -rf $HOME/.local/share/blesh"
    fi
    rm -rf "$tmp_ble"
fi

HOOK_LINE="export M1K3_MS_ROOT=\"${M1K3_MS_ROOT}\"; source \"\${M1K3_MS_ROOT}/profiles/load-all.sh\""
for rc in "$HOME/.zshrc" "$HOME/.bashrc"; do
    if test -f "$rc" || (test "$rc" = "$HOME/.zshrc" && test "$(uname -s)" = "Darwin"); then
        touch "$rc"
        if ! grep -q "M1K3-MultiSuite" "$rc"; then
            bak="$(m1k3_backup_target "$rc")"
            {
                echo ""
                echo "# >>> M1K3-MultiSuite >>>"
                echo "$HOOK_LINE"
                echo "# <<< M1K3-MultiSuite <<<"
            } >> "$rc"
            m1k3_log "SUCCESS" "$STAGE" "profile-hook" "LINK" "$rc" "file" "4-Bausteine-Profil verknuepft" "false" "null" "$bak" "true" "linked" "$rc" 0 0 ""
        fi
    fi
done

m1k3_log "SUCCESS" "$STAGE" "installer" "FINISH" "M1K3-MultiSuite" "$PM" "Deployment abgeschlossen. Log: $M1K3_MS_JSON_LOG"
