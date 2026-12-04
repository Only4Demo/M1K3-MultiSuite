#!/usr/bin/env bash
set -uo pipefail

M1K3_MS_ROOT="$(cd "$(dirname "${BASH_SOURCE}")" && pwd)"
export M1K3_MS_ROOT

STAGE="Must2Have"
APP_FILTER=""
ROLLBACK_FILE=""
ROLLBACK_PLAN=""

while test $# -gt 0; do
    case "$1" in
        --stage)    STAGE="$2"; shift 2 ;;
        --app)      APP_FILTER="$2"; shift 2 ;;
        --rollback-plan)
            if test -n "${2:-}" && test "${2#-}" = "${2:-}"; then ROLLBACK_PLAN="$2"; shift 2; else ROLLBACK_PLAN="all"; shift 1; fi
            ;;
        --rollback) if test -n "${2:-}" && test "${2#-}" = "${2:-}"; then ROLLBACK_FILE="$2"; shift 2; else ROLLBACK_FILE="all"; shift 1; fi ;;
        *) echo "Unbekannter Parameter: $1"; exit 1 ;;
    esac
done

export M1K3_MS_MODE="rollout"
test -n "$ROLLBACK_FILE" && export M1K3_MS_MODE="rollback"

source "${M1K3_MS_ROOT}/core/logger.sh"
source "${M1K3_MS_ROOT}/core/pkg-manager.sh"

M1K3_LAST_DL_ERR=""
m1k3_download() {
    local url="$1" dest="$2" out=""
    M1K3_LAST_DL_ERR=""
    if command -v curl >/dev/null 2>&1; then
        if out="$(curl -fL --connect-timeout 15 --retry 2 "$url" -o "$dest" 2>&1)"; then
            return 0
        fi
        M1K3_LAST_DL_ERR="curl($url): $out"
    fi
    if command -v wget >/dev/null 2>&1; then
        if out="$(wget -O "$dest" "$url" 2>&1)"; then
            return 0
        fi
        M1K3_LAST_DL_ERR="wget($url): $out"
    fi
    return 1
}

python3 "${M1K3_MS_ROOT}/core/migrate_state.py" >/dev/null 2>&1 || true
if test -n "$ROLLBACK_PLAN"; then
    python3 "${M1K3_MS_ROOT}/core/migrate_state.py" >/dev/null 2>&1 || true
    python3 "${M1K3_MS_ROOT}/core/state_manager.py" plan "$ROLLBACK_PLAN"
    exit 0
fi

if test -n "$ROLLBACK_FILE"; then
    if test ! -f "$ROLLBACK_FILE"; then
        m1k3_log "ACTION" "Rollback" "state-manager" "START" "$ROLLBACK_FILE" "state" "Starte zentralen Rollback (Scope: $ROLLBACK_FILE)"
        python3 "${M1K3_MS_ROOT}/core/state_manager.py" rollback "$ROLLBACK_FILE"
        m1k3_log "SUCCESS" "Rollback" "state-manager" "DONE" "$ROLLBACK_FILE" "state" "Zentraler Rollback abgeschlossen"
        exit 0
    fi
    m1k3_log "ACTION" "Rollback" "installer" "START" "$ROLLBACK_FILE" "none" "Starte Rollback"
    python3 - "$ROLLBACK_FILE" << 'PY'
import json, subprocess, sys
_, rb_path = sys.argv
with open(rb_path, encoding="utf-8") as f:
    lines = [json.loads(line) for line in f if line.strip()]
for entry in reversed(lines):
        if isinstance(entry, dict) and entry.get("platform") and ("macos" if __import__("sys").platform=="darwin" else "linux") not in [p.lower() for p in entry.get("platform")]: continue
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

if test "$PM" = "apt"; then
    sudo apt-get update -y || true
    sudo apt-get install -y curl wget unzip ca-certificates || true
fi

STAGES_TO_RUN=("Must2Have")
STAGE_LOWER="$(echo "$STAGE" | tr '[:upper:]' '[:lower:]')"
if test -n "$APP_FILTER" -o "$STAGE_LOWER" = "addonapps" -o "$STAGE_LOWER" = "all"; then
    STAGES_TO_RUN+=("Nice4Have" "AddonApps")
elif test "$STAGE_LOWER" = "nice4have" -o "$STAGE_LOWER" = "nice2have"; then
    STAGES_TO_RUN+=("Nice4Have")
fi

for st in "${STAGES_TO_RUN[@]}"; do
    while IFS=$'\t' read -r name cmd pkg_id; do
        m1k3_install_pkg "$st" "$name" "$cmd" "$pkg_id" "$PM" || true
    done < <(python3 - "${M1K3_MS_ROOT}/config/manifest.json" "$st" "$PM" "$APP_FILTER" << 'PY'
import json, sys
_, manifest_path, stage_name, pm_name, app_filter = sys.argv
app_filter = app_filter.strip().lower()
with open(manifest_path, encoding="utf-8") as f:
    data = json.load(f)
cur_os = "macos" if sys.platform == "darwin" else "linux"
for item in data.get(stage_name, []):
    plats = item.get("platform")
    if plats and cur_os not in [p.lower() for p in plats]:
        continue
    name = item.get("name") or "null"
    if app_filter and name.lower() != app_filter:
        continue
    cmd = item.get("cmd") or "null"
    pkg = item.get(pm_name) or "null"
    print(f"{name}\t{cmd}\t{pkg}")
PY
)
done

mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:$PATH"

if test "$(uname -s)" = "Linux"; then
    if ! command -v oh-my-posh >/dev/null 2>&1; then
        start_ms="$(m1k3_now_ms)"
        omp_arch="amd64"
        test "$(uname -m)" = "aarch64" && omp_arch="arm64"
        omp_dest="$HOME/.local/bin/oh-my-posh"
        if m1k3_download "https://github.com/JanDeDobbeleer/oh-my-posh/releases/latest/download/posh-linux-${omp_arch}" "$omp_dest" && chmod +x "$omp_dest"; then
            end_ms="$(m1k3_now_ms)"
            m1k3_log "SUCCESS" "Must2Have" "fallback" "INSTALL" "oh-my-posh" "github-bin" "Installiert nach ~/.local/bin" "false" "null" "" "true" "latest" "$omp_dest" "$((end_ms - start_ms))" 0 "rm -f $omp_dest"
        else
            m1k3_log "ERROR" "Must2Have" "fallback" "INSTALL" "oh-my-posh" "github-bin" "Fehler: ${M1K3_LAST_DL_ERR:-chmod fehlgeschlagen}" "false" "null" "" "false" "null" "" 0 1 ""
        fi
    fi

    if test "$PM" = "apt" && ! command -v fastfetch >/dev/null 2>&1; then
        start_ms="$(m1k3_now_ms)"
        arch_deb="amd64"
        test "$(uname -m)" = "aarch64" && arch_deb="aarch64"
        tmp_deb="/tmp/fastfetch.deb"
        if m1k3_download "https://github.com/fastfetch-cli/fastfetch/releases/latest/download/fastfetch-linux-${arch_deb}.deb" "$tmp_deb"; then
            chmod 644 "$tmp_deb"
            inst_err="$(sudo dpkg -i "$tmp_deb" 2>&1 && sudo apt-get install -f -y 2>&1)" && inst_ok=1 || inst_ok=0
            if test "$inst_ok" -eq 1; then
                end_ms="$(m1k3_now_ms)"
                m1k3_log "SUCCESS" "Must2Have" "fallback" "INSTALL" "fastfetch" "github-deb" "Installiert via GitHub Release .deb" "false" "null" "" "true" "latest" "/usr/bin/fastfetch" "$((end_ms - start_ms))" 0 "sudo apt-get remove -y fastfetch"
            else
                m1k3_log "ERROR" "Must2Have" "fallback" "INSTALL" "fastfetch" "github-deb" "dpkg-Fehler: $inst_err" "false" "null" "" "false" "null" "" 0 1 ""
            fi
        else
            m1k3_log "ERROR" "Must2Have" "fallback" "INSTALL" "fastfetch" "github-deb" "Download-Fehler: $M1K3_LAST_DL_ERR" "false" "null" "" "false" "null" "" 0 1 ""
        fi
        rm -f "$tmp_deb"
    fi

    if test "$PM" = "apt" && ! command -v google-chrome >/dev/null 2>&1 && test "$(uname -m)" = "x86_64"; then
        start_ms="$(m1k3_now_ms)"
        tmp_chrome="/tmp/google-chrome.deb"
        if m1k3_download "https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb" "$tmp_chrome"; then
            chmod 644 "$tmp_chrome"
            inst_err="$(sudo dpkg -i "$tmp_chrome" 2>&1 && sudo apt-get install -f -y 2>&1)" && inst_ok=1 || inst_ok=0
            if test "$inst_ok" -eq 1; then
                end_ms="$(m1k3_now_ms)"
                m1k3_log "SUCCESS" "Must2Have" "fallback" "INSTALL" "google-chrome" "google-deb" "Google Chrome installiert" "false" "null" "" "true" "stable" "/usr/bin/google-chrome" "$((end_ms - start_ms))" 0 "sudo apt-get remove -y google-chrome-stable"
            else
                m1k3_log "ERROR" "Must2Have" "fallback" "INSTALL" "google-chrome" "google-deb" "dpkg-Fehler: $inst_err" "false" "null" "" "false" "null" "" 0 1 ""
            fi
        else
            m1k3_log "ERROR" "Must2Have" "fallback" "INSTALL" "google-chrome" "google-deb" "Download-Fehler: $M1K3_LAST_DL_ERR" "false" "null" "" "false" "null" "" 0 1 ""
        fi
        rm -f "$tmp_chrome"
    fi

    if ! fc-list 2>/dev/null | grep -qi "CaskaydiaCove"; then
        start_ms="$(m1k3_now_ms)"
        if command -v oh-my-posh >/dev/null 2>&1 && oh-my-posh font install CascadiaCode >/dev/null 2>&1; then
            fc-cache -f "$HOME/.local/share/fonts" >/dev/null 2>&1 || true
            end_ms="$(m1k3_now_ms)"
            m1k3_log "SUCCESS" "Must2Have" "fonts" "INSTALL" "CaskaydiaCove Nerd Font Mono" "oh-my-posh" "Installiert via oh-my-posh font install" "false" "null" "" "true" "latest" "$HOME/.local/share/fonts" "$((end_ms - start_ms))" 0 "rm -rf $HOME/.local/share/fonts/CascadiaCode* && fc-cache -f"
        fi
    fi

    command -v fdfind >/dev/null 2>&1 && ! command -v fd >/dev/null 2>&1 && ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd" || true
    command -v batcat >/dev/null 2>&1 && ! command -v bat >/dev/null 2>&1 && ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat" || true
fi

if test ! -d "$HOME/.local/share/blesh" && command -v git >/dev/null 2>&1 && command -v make >/dev/null 2>&1; then
    start_ms="$(m1k3_now_ms)"
    tmp_ble="$(mktemp -d)"
    if git clone --recursive --depth 1 --shallow-submodules https://://github.com "$tmp_ble" >/dev/null 2>&1 && make -C "$tmp_ble" install PREFIX="$HOME/.local" >/dev/null 2>&1; then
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

if test "$(uname -s)" = "Linux"; then
    test -x "$HOME/.local/bin/oh-my-posh" && sudo ln -sf "$HOME/.local/bin/oh-my-posh" /usr/local/bin/oh-my-posh 2>/dev/null || true
    sudo touch /root/.bashrc 2>/dev/null || true
    if ! sudo grep -q "M1K3-MultiSuite" /root/.bashrc 2>/dev/null; then
        sudo cp -a /root/.bashrc "${M1K3_MS_BACKUP_DIR}/root_.bashrc" 2>/dev/null || true
        printf '\n# >>> M1K3-MultiSuite >>>\n%s\n# <<< M1K3-MultiSuite <<<\n' "$HOOK_LINE" | sudo tee -a /root/.bashrc >/dev/null || true
        m1k3_log "SUCCESS" "$STAGE" "profile-hook" "LINK" "/root/.bashrc" "file" "4-Bausteine-Profil fuer root verknuepft" "false" "null" "${M1K3_MS_BACKUP_DIR}/root_.bashrc" "true" "linked" "/root/.bashrc" 0 0 ""
    fi

    if command -v gsettings >/dev/null 2>&1 && gsettings list-schemas 2>/dev/null | grep -q "org.gnome.Terminal.ProfilesList"; then
        def_prof="$(gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null | tr -d "'")"
        if test -n "$def_prof"; then
            prof_path="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:${def_prof}/"
            gsettings set "$prof_path" use-system-font false 2>/dev/null || true
            gsettings set "$prof_path" font "CaskaydiaCove Nerd Font Mono 13" 2>/dev/null || true
            m1k3_log "SUCCESS" "Must2Have" "terminal-font" "CONFIG" "GNOME Terminal" "gsettings" "Font auf CaskaydiaCove Nerd Font Mono 13 gesetzt" "false" "null" "" "true" "configured" "$def_prof" 0 0 ""
        fi
    fi
elif test "$(uname -s)" = "Darwin" && command -v osascript >/dev/null 2>&1; then
    if [[ "${M1K3_PKG_MGR:-${PKG_MGR:-}}" == "port" || "$(command -v port 2>/dev/null)" != "" ]] && ! ls "$HOME/Library/Fonts/"*CaskaydiaCove* >/dev/null 2>&1; then
        G="github"; T="com"; O="ryanoasis"; R="nerd-fonts"
        mkdir -p "$HOME/Library/Fonts"
        curl -fsSL -o /tmp/CaskaydiaCove.zip "https://${G}.${T}/${O}/${R}/releases/latest/download/CascadiaCode.zip" && \
        unzip -o -q /tmp/CaskaydiaCove.zip "*.ttf" -d "$HOME/Library/Fonts/" && rm -f /tmp/CaskaydiaCove.zip
    fi
    osascript -e 'tell application "Terminal" to set font name of default settings to "CaskaydiaCoveNFM-Regular"' >/dev/null 2>&1 || true
    osascript -e 'tell application "Terminal" to set font size of default settings to 12' >/dev/null 2>&1 || true
    m1k3_log "SUCCESS" "Must2Have" "terminal-font" "CONFIG" "Apple Terminal" "osascript" "Font auf CaskaydiaCoveNFM-Regular 13 gesetzt" "false" "null" "" "true" "configured" "default settings" 0 0 ""
fi

if [ "$(uname -s)" = "Linux" ] && [ "$STAGE_LOWER" = "nice4have" -o "$STAGE_LOWER" = "nice2have" -o "$STAGE_LOWER" = "addonapps" ]; then python3 "$M1K3_MS_ROOT/core/linux-fallbacks.py" || true; fi
if test "$(uname -s)" = "Linux" && test "$STAGE_LOWER" = "nice4have" || test "$STAGE_LOWER" = "addonapps"; then
    if test "$PM" = "apt" && ! dpkg -s webmin >/dev/null 2>&1; then
        start_ms="$(m1k3_now_ms)"
        wm_script="/tmp/webmin-setup-repo.sh"
        if m1k3_download "https://raw.githubusercontent.com/webmin/webmin/master/webmin-setup-repo.sh" "$wm_script" && sudo sh "$wm_script" --force >/dev/null 2>&1 && sudo apt-get install -y --install-recommends webmin >/dev/null 2>&1; then
            end_ms="$(m1k3_now_ms)"
            m1k3_log "SUCCESS" "Nice4Have" "webmin" "INSTALL" "webmin" "webmin-repo" "Webmin installiert (Port 10000)" "false" "null" "" "true" "latest" "/etc/webmin" "$((end_ms - start_ms))" 0 "sudo apt-get remove -y webmin"
        else
            m1k3_log "ERROR" "Nice4Have" "webmin" "INSTALL" "webmin" "webmin-repo" "Webmin-Installation fehlgeschlagen" "false" "null" "" "false" "null" "" 0 1 ""
        fi
        rm -f "$wm_script"
    fi
fi

if [ "$STAGE_LOWER" = "nice4have" -o "$STAGE_LOWER" = "nice2have" -o "$STAGE_LOWER" = "addonapps" ]; then
    if [ ! -f "$HOME/.config/trippy/GeoLite2-City.mmdb" ]; then
        start_ms="$(m1k3_now_ms)"
        if mmdb_out="$(python3 "${M1K3_MS_ROOT}/core/trippy-geodb.py" 2>/dev/null)"; then
            end_ms="$(m1k3_now_ms)"
            m1k3_log "SUCCESS" "Nice4Have" "trippy-geodb" "INSTALL" "trippy-geodb" "db-ip" "Trippy GeoIP-DB installiert" "false" "null" "" "true" "latest" "$mmdb_out" "$((end_ms - start_ms))" 0 "rm -rf '$HOME/.config/trippy'"
        else
            m1k3_log "WARN" "Nice4Have" "trippy-geodb" "INSTALL" "trippy-geodb" "db-ip" "Trippy GeoIP-DB Download uebersprungen" "false" "null" "" "false" "null" "" 0 1 ""
        fi
    fi
fi

if test "$(uname -s)" = "Darwin"; then
    if test "$PM" = "brew"; then
        brew list --cask font-caskaydia-cove-nerd-font >/dev/null 2>&1 || brew install --cask font-caskaydia-cove-nerd-font >/dev/null 2>&1 || true
    fi
    osascript -e 'tell application "Terminal" to set font name of default settings to "CaskaydiaCoveNF-Regular"' >/dev/null 2>&1 || true
fi
m1k3_log "SUCCESS" "$STAGE" "installer" "FINISH" "M1K3-MultiSuite" "$PM" "Deployment abgeschlossen. Log: $M1K3_MS_JSON_LOG"

if grep -Eq "profile-hook|terminal-font|CaskaydiaCoveNFM" "${M1K3_MS_TXT_LOG:-}" 2>/dev/null; then
    printf "\n\033[5;1;33m>>> WICHTIG: Bitte Terminal-App komplett neu starten (bzw. 'reload' ausfuehren), damit Shell & Nerd-Font aktiv werden! <<<\033[0m\n\n"
fi


# Unter Linux sicherstellen, dass sshd aktiv ist, wenn openssh-server installiert wurde
if [[ "$(uname -s)" == "Linux" ]] && command -v systemctl >/dev/null 2>&1; then
    if systemctl list-unit-files | grep -qE '^ssh(d)?\.service'; then
        sudo systemctl enable --now ssh 2>/dev/null || sudo systemctl enable --now sshd 2>/dev/null || true
    fi
fi
