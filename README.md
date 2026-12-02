# M1K3-MultiSuite

Modulare Cross-Platform-Suite (**macOS, Linux, Windows**) zur standardisierten Einrichtung moderner Terminal- und Systemumgebungen. Entwickelt für reproduzierbare Deployments, granulare Ausbaustufen, automatische Terminal-Font-Konfiguration und revisionssicheres Logging inkl. automatischem Rollback.

## Namenskonventionen
* **Projekt & Repository:** `M1K3-MultiSuite`
* **Umgebungsvariablen:** `M1K3_MS_*`
* **CLI-Befehle & Aliases:** `m1k3-*`, `upall`, `lt`, `lta`
* **Logfiles:** `<HOSTNAME>_M1K3-MultiSuite_<YYYYMMDD-HHMMSS>_(rollout|rollback).(log|jsonl)`

## Architektur & 5-Bausteine-Profil
1. **`01-core`**: Basis-Umgebungsvariablen, `PATH`-Erweiterungen (MacPorts, Homebrew, `~/.local/bin`), XDG-Konventionen und private Overrides (`config/local.env`).
2. **`02-aliases`**: Einheitliche Kurzbefehle (`ls`/`ll`/`la`/`lt`/`lta` -> `eza`, `cat` -> `bat`, `grep` -> `rg`, `lg` -> `lazygit`, `yz` -> `yazi`, `ff` -> `fastfetch`) sowie Suite-Kommandos (`m1k3-doctor`, `m1k3-update`, `m1k3-logs`, `upall`).
3. **`03-prompt`**: Integration von **Oh My Posh** (`assets/themes/m1k3-default.omp.json`), automatische Einrichtung von **CaskaydiaCove Nerd Font Mono** (GNOME Terminal, Apple Terminal, Windows Terminal) und **Signalrot-Alarm-Styling für `root`-Sessions** (`/root/.bashrc`).
4. **`04-completion`**: Interaktive Befehlsvervollständigung und Vorschlags-History via **PSReadLine** (Windows), **zsh-autosuggestions** (Zsh) bzw. **ble.sh** (Bash) sowie **fzf** & **zoxide**.
5. **`05-autostart`**: Automatischer Start von **btop** gefolgt von **fastfetch** bei jeder neuen interaktiven Shell (deaktivierbar via `M1K3_MS_NO_AUTOSTART=1`).

## Ausbaustufen (`config/manifest.json`)
* **Stufe 1 – `Must2Have`:** PowerShell 7 *(Windows)*, Oh My Posh + Theme + CaskaydiaCove Nerd Font Mono, Vorschlags-History (`PSReadLine` / `zsh-autosuggestions` / `ble.sh`), `eza` (inkl. `lt` & `lta`), `btop`, `fastfetch`, `Google Chrome`.
* **Stufe 2 – `Nice4Have`:** `bat`, `rg`, `fd`, `zoxide`, `fzf`, `yazi`, `mc`, `lazygit`, `delta`, `jq`, `yq`, `tldr`, `trip`, `doggo`, `xh`, `gping`, `gsudo` *(Windows)* sowie automatische GitHub-Release-Fallbacks (`core/linux-fallbacks.py`) für Linux (`x86_64` & `aarch64`).
* **Stufe 3 – `AddonApps`:** Optionale Desktop- & GUI-Apps (`vscode`, `ghostty`, `iterm2`, `vlc`, `docker-desktop`, `wireshark`, `bitwarden`, `obsidian`, `signal`) via `--stage AddonApps` / `-Stage AddonApps`.

## Schnellstart

### macOS & Linux (`MacPorts` / `Homebrew` / `apt` / `dnf` / `pacman`)
```bash
git clone https://github.com/Only4Demo/M1K3-MultiSuite.git/Only4Demo/M1K3-MultiSuite.git ~/M1K3-MultiSuite
cd ~/M1K3-MultiSuite
./install.sh --stage Must2Have   # oder --stage Nice4Have
```

### Windows (`winget` / PowerShell 5.1 & 7)
```powershell
git clone https://github.com/Only4Demo/M1K3-MultiSuite.git/Only4Demo/M1K3-MultiSuite.git C:\Dev\M1K3-MultiSuite
cd C:\Dev\M1K3-MultiSuite
.\install.ps1 -Stage Must2Have   # oder -Stage Nice4Have
```

### Rollback & Verwaltung
```bash
./install.sh --rollback logs/<HOST>_M1K3-MultiSuite_<RUN_ID>_rollout.jsonl
m1k3-doctor   # System- & Tool-Status pruefen
upall         # Paketmanager, tldr-Cache & Suite aktualisieren
```

## Datenschutz & Private Hosts
Private Hostnamen, Ports oder SSH-Shortcuts (z. B. `ssh-home`) sind über `.gitignore` vollständig ausgeschlossen. Kopiere `config/local.env.example` nach `config/local.env` für deine lokalen Anpassungen.

---

> **Transparenz-Hinweis (AI-Assisted Engineering):**
> Teile der Architektur, Skript-Module, Dokumentationen und Logging-Spezifikationen dieses Repositories wurden unter Einsatz von Künstlicher Intelligenz (LLMs) entworfen, strukturiert und refaktoriert. Alle Skripte werden vor dem produktiven Einsatz manuell geprüft und auf Zielsystemen validiert.

