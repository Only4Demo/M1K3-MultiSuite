#!/usr/bin/env bash
m1k3_detect_pkg_mgr() {
    if [[ "$(uname -s)" == "Darwin" ]]; then
        if command -v port >/dev/null 2>&1; then echo "port"
        elif command -v brew >/dev/null 2>&1; then echo "brew"
        else echo "none"; fi
    else
        for pm in apt dnf pacman; do
            if command -v "$pm" >/dev/null 2>&1; then echo "$pm"; return; fi
        done
        echo "none"
    fi
}

m1k3_install_pkg() {
    local stage="$1" name="$2" cmd="$3" pkg_id="$4" pm="$5"
    if [[ -z "$pkg_id" || "$pkg_id" == "null" || "$pm" == "none" ]]; then
        m1k3_log "INFO" "$stage" "pkg-manager" "SKIP" "$name" "$pm" "Kein Paket-Mapping fuer $pm"
        return 0
    fi
    if [[ "$pm" == "port" ]] && port -q installed "$pkg_id" 2>/dev/null | grep -q "$pkg_id"; then
        m1k3_log "INFO" "$stage" "pkg-manager" "CHECK" "$name" "$pm" "Bereits installiert (MacPorts)" "true" "port" "" "true" "port" "$pkg_id" 0 0 ""
        return 0
    fi
    if [[ -n "$cmd" && "$cmd" != "null" ]] && command -v "$cmd" >/dev/null 2>&1; then
        local ver="$("$cmd" --version 2>/dev/null | head -n1 || echo "installed")"
        m1k3_log "INFO" "$stage" "pkg-manager" "CHECK" "$name" "$pm" "Bereits installiert" "true" "$ver" "" "true" "$ver" "$(command -v "$cmd")" 0 0 ""
        return 0
    fi
    m1k3_log "INFO" "$stage" "pkg-manager" "INSTALL" "$name" "$pm" "Starte Installation von $pkg_id ueber $pm..."
    if test "$pm" = "brew"; then
        local app_bundle=""
        case "$name" in
            google-chrome) app_bundle="/Applications/Google Chrome.app" ;;
            vlc)           app_bundle="/Applications/VLC.app" ;;
            wireshark)     app_bundle="/Applications/Wireshark.app" ;;
            kitty)         app_bundle="/Applications/kitty.app" ;;
            ghostty)       app_bundle="/Applications/Ghostty.app" ;;
            iterm2)        app_bundle="/Applications/iTerm.app" ;;
            vscode)        app_bundle="/Applications/Visual Studio Code.app" ;;
        esac
        if test -n "$app_bundle" && test -d "$app_bundle"; then
            m1k3_log "INFO" "$stage" "pkg-manager" "CHECK" "$name" "$pm" "Bereits installiert ($app_bundle)"
            return 0
        fi
    fi
    if test "$pm" = "brew" && test "$name" = "oh-my-posh"; then
        brew tap jandedobbeleer/oh-my-posh >/dev/null 2>&1 || true
        brew trust --formula jandedobbeleer/oh-my-posh/oh-my-posh >/dev/null 2>&1 || true
    fi
    if test "$pm" = "brew" && test "$name" = "wireshark"; then
        brew list wireshark-app >/dev/null 2>&1 || brew install wireshark-app >/dev/null 2>&1 || true
        brew list --cask wireshark-chmodbpf >/dev/null 2>&1 || brew install --cask wireshark-chmodbpf >/dev/null 2>&1 || true
    fi
    local install_cmd="" rollback_cmd=""
    case "$pm" in
        port)   install_cmd="sudo port -N install $pkg_id"; rollback_cmd="sudo port uninstall $pkg_id" ;;
        brew)   install_cmd="brew install $pkg_id"; rollback_cmd="brew uninstall $pkg_id"; test "$name" = "wireshark" && rollback_cmd="brew uninstall --cask wireshark-chmodbpf; brew uninstall wireshark-app $pkg_id" ;;
        apt)    install_cmd="sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold $pkg_id"; test "$name" = "wireshark" && install_cmd="echo wireshark-common wireshark-common/install-setuid boolean true | sudo debconf-set-selections; $install_cmd; sudo usermod -aG wireshark $USER"; rollback_cmd="sudo apt-get remove -y $pkg_id" ;;
        dnf)    install_cmd="sudo dnf install -y $pkg_id"; rollback_cmd="sudo dnf remove -y $pkg_id" ;;
        pacman) install_cmd="sudo pacman -S --noconfirm $pkg_id"; rollback_cmd="sudo pacman -R --noconfirm $pkg_id" ;;
    esac
    local start_ms end_ms dur_ms ec=0
    start_ms="$(m1k3_now_ms)"
    eval "$install_cmd" || ec=$?
    end_ms="$(m1k3_now_ms)"
    dur_ms=$(( end_ms - start_ms ))
    if [[ $ec -eq 0 ]]; then
        local bin_path=""
        [[ -n "$cmd" && "$cmd" != "null" ]] && bin_path="$(command -v "$cmd" 2>/dev/null || true)"
        m1k3_log "SUCCESS" "$stage" "pkg-manager" "INSTALL" "$name" "$pm" "Installiert ($pkg_id)" "false" "null" "" "true" "latest" "$bin_path" "$dur_ms" 0 "$rollback_cmd"
    else
        m1k3_log "ERROR" "$stage" "pkg-manager" "INSTALL" "$name" "$pm" "Fehler bei $pkg_id" "false" "null" "" "false" "null" "" "$dur_ms" "$ec" ""
    fi
}
