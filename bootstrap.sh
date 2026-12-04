#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/Only4Demo/M1K3-MultiSuite.git"
DEST_DIR="$HOME/M1K3-MultiSuite"
STAGE="${1:-Must2Have}"

printf "\033[1;36m=== M1K3-MultiSuite Unix Bootstrap (Stage: %s) ===\033[0m\n" "$STAGE"

if ! command -v git >/dev/null 2>&1; then
    printf "\033[1;33m[1/3] Git nicht gefunden - installiere Git...\033[0m\n"
    if [[ "$(uname -s)" == "Darwin" ]]; then
        xcode-select --install 2>/dev/null || true
        echo "Bitte Xcode Command Line Tools bestaetigen und bootstrap.sh erneut starten."
        exit 1
    elif command -v apt-get >/dev/null 2>&1; then
        sudo apt-get update -qq && sudo apt-get install -y -qq git curl
    elif command -v dnf >/dev/null 2>&1; then
        sudo dnf install -y -q git curl
    elif command -v urpmi >/dev/null 2>&1; then
        sudo urpmi --auto git curl
    elif command -v pacman >/dev/null 2>&1; then
        sudo pacman -Sy --noconfirm git curl
    else
        echo "Kein unterstuetzter Paketmanager fuer Git gefunden."
        exit 1
    fi
fi

if [[ -d "$DEST_DIR/.git" ]]; then
    printf "\033[1;33m[2/3] Aktualisiere bestehendes Repository unter %s...\033[0m\n" "$DEST_DIR"
    git -C "$DEST_DIR" pull
else
    rm -rf "$DEST_DIR"
    printf "\033[1;33m[2/3] Klone Repository nach %s...\033[0m\n" "$DEST_DIR"
    git clone "$REPO_URL" "$DEST_DIR"
fi

printf "\033[1;32m[3/3] Starte Installation (--stage %s)...\033[0m\n" "$STAGE"
cd "$DEST_DIR"
chmod +x install.sh bootstrap.sh
exec ./install.sh --stage "$STAGE"
