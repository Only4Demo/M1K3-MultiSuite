#!/usr/bin/env bash
set -euo pipefail

M1K3_MS_ROOT="$(cd "$(dirname "${BASH_SOURCE}")" && pwd)"
export M1K3_MS_ROOT

STAGE="Must2Have"
ROLLBACK_FILE=""

while test $# -gt 0; do
    case "$1" in
        --stage)    STAGE="$2"; shift 2 ;;
        --rollback) ROLLBACK_FILE="$2"; shift 2 ;;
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

if test "$PM" = "apt"; then
    sudo apt-get update -y || true
    sudo apt-get install -y curl wget unzip ca-certificates || true
fi

STAGES_TO_RUN=("Must2Have")
STAGE_LOWER="$(echo "$STAGE" | tr '[:upper:]' '[:lower:]')"
test "$STAGE_LOWER" = "nice4have" && STAGES_TO_RUN+=("Nice4Have")

for st in "${STAGES_TO_RUN[@]}"; do
    while IFS=$'\t' read -r name cmd pkg_id; do
        m1k3_install_pkg "$st" "$name" "$cmd" "$pkg_id" "$PM" || true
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

    if test "$STAGE_LOWER" = "nice4have"; then
        sys_arch="$(uname -m)"
        while IFS=$'\t' read -r fb_name fb_cmd fb_repo fb_pattern; do
            if command -v "$fb_cmd" >/dev/null 2>&1; then
                m1k3_log "INFO" "Nice4Have" "github-release" "CHECK" "$fb_name" "github" "Bereits installiert" "true" "existing" "" "true" "existing" "$(command -v "$fb_cmd")" 0 0 ""
                continue
            fi
            if test -z "$fb_pattern" || test "$fb_pattern" = "null"; then
                continue
            fi
            start_ms="$(m1k3_now_ms)"
            api_url="https://://github.com${fb_repo}/releases/latest"
            dl_url="$(curl -fsSL -H "User-Agent: M1K3-MultiSuite" "$api_url" 2>/dev/null | python3 - "$fb_pattern" << 'PY'
import json, sys
_, pat = sys.argv
pat_l = pat.lower()
try:
    data = json.load(sys.stdin)
    assets = [a.get("browser_download_url", "") for a in data.get("assets", [])]
    for u in assets:
        if u.lower().endswith(pat_l):
            print(u)
            break
    else:
        arch = "aarch64" if ("aarch64" in pat_l or "arm64" in pat_l) else "x86_64"
        for u in assets:
            ul = u.lower()
            if "linux" in ul and (arch in ul or ("amd64" in ul and arch == "x86_64")) and (ul.endswith(".tar.gz") or ul.endswith(".zip")):
                print(u)
                break
except Exception:
    pass
PY
)"
            if test -n "$dl_url"; then
                tmp_dir="$(mktemp -d)"
                archive_file="${tmp_dir}/pkg_archive"
                if m1k3_download "$dl_url" "$archive_file"; then
                    case "$dl_url" in
                        *.tar.gz|*.tgz) tar -xzf "$archive_file" -C "$tmp_dir" >/dev/null 2>&1 || true ;;
                        *.zip)          unzip -oq "$archive_file" -d "$tmp_dir" >/dev/null 2>&1 || true ;;
                    esac
                    found_bin="$(find "$tmp_dir" -type f -name "$fb_cmd" | head -n1 || true)"
                    if test -n "$found_bin"; then
                        chmod +x "$found_bin"
                        mv "$found_bin" "$HOME/.local/bin/$fb_cmd"
                        end_ms="$(m1k3_now_ms)"
                        m1k3_log "SUCCESS" "Nice4Have" "github-release" "INSTALL" "$fb_name" "$fb_repo" "Installiert nach ~/.local/bin/$fb_cmd" "false" "null" "" "true" "latest" "$HOME/.local/bin/$fb_cmd" "$((end_ms - start_ms))" 0 "rm -f $HOME/.local/bin/$fb_cmd"
                    else
                        m1k3_log "ERROR" "Nice4Have" "github-release" "INSTALL" "$fb_name" "$fb_repo" "Binary $fb_cmd im Archiv nicht gefunden" "false" "null" "" "false" "null" "" 0 1 ""
                    fi
                else
                    m1k3_log "ERROR" "Nice4Have" "github-release" "INSTALL" "$fb_name" "$fb_repo" "Download-Fehler: $M1K3_LAST_DL_ERR" "false" "null" "" "false" "null" "" 0 1 ""
                fi
                rm -rf "$tmp_dir"
            else
                m1k3_log "ERROR" "Nice4Have" "github-release" "INSTALL" "$fb_name" "$fb_repo" "Kein passendes Release-Asset fuer $fb_pattern gefunden" "false" "null" "" "false" "null" "" 0 1 ""
            fi
        done < <(python3 - "${M1K3_MS_ROOT}/config/manifest.json" "$sys_arch" << 'PY'
import json, sys
_, mpath, arch = sys.argv
data = json.load(open(mpath, encoding="utf-8"))
for item in data.get("LinuxReleaseFallbacks", []):
    print(f"{item['name']}\t{item['cmd']}\t{item['repo']}\t{item.get(arch) or 'null'}")
PY
)
    fi

    test "$STAGE_LOWER" = "nice4have" && python3 "${M1K3_MS_ROOT}/core/linux-fallbacks.py" || true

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
            gsettings set "$prof_path" font "CaskaydiaCove Nerd Font Mono 12" 2>/dev/null || true
            m1k3_log "SUCCESS" "Must2Have" "terminal-font" "CONFIG" "GNOME Terminal" "gsettings" "Font auf CaskaydiaCove Nerd Font Mono 12 gesetzt" "false" "null" "" "true" "configured" "$def_prof" 0 0 ""
        fi
    fi
elif test "$(uname -s)" = "Darwin" && command -v osascript >/dev/null 2>&1; then
    osascript -e 'tell application "Terminal" to set font name of default settings to "CaskaydiaCoveNFM-Regular"' >/dev/null 2>&1 || true
    osascript -e 'tell application "Terminal" to set font size of default settings to 12' >/dev/null 2>&1 || true
    m1k3_log "SUCCESS" "Must2Have" "terminal-font" "CONFIG" "Apple Terminal" "osascript" "Font auf CaskaydiaCoveNFM-Regular 12 gesetzt" "false" "null" "" "true" "configured" "default settings" 0 0 ""
fi

m1k3_log "SUCCESS" "$STAGE" "installer" "FINISH" "M1K3-MultiSuite" "$PM" "Deployment abgeschlossen. Log: $M1K3_MS_JSON_LOG"
