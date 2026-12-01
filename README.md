# M1K3-MultiSuite

Modulare Cross-Platform-Suite (macOS, Linux, Windows) zur standardisierten Einrichtung moderner Terminal- und Systemumgebungen. Entwickelt für reproduzierbare Deployments, granulare Ausbaustufen und revisionssicheres Logging inkl. Rollback-Unterstützung.

## Namenskonventionen
* **Projekt & Logs:** `M1K3-MultiSuite`
* **Umgebungsvariablen:** `M1K3_MS_*`
* **CLI-Befehle & Aliases:** `m1k3-*`

## Architektur & 4-Bausteine-Profil
1. **`01-core`**: Basis-Umgebungsvariablen, `PATH`-Erweiterungen, XDG-Konventionen und lokale Overrides (`config/local.env`).
2. **`02-aliases`**: Einheitliche Kurzbefehle über alle Plattformen (z. B. `ls` -> `eza`, `cat` -> `bat`, `grep` -> `rg`).
3. **`03-prompt`**: Integration von **Oh My Posh**, Custom-Themes und **CaskaydiaCove Nerd Font Mono**.
4. **`04-completion`**: Interaktive Befehlsvervollständigung und History-Suggestions via **PSReadLine** (Windows) bzw. **ble.sh** & **fzf** (macOS/Linux).

## Ausbaustufen
* **Stufe 1 – `Must2Have`:** PowerShell 7 *(Windows)*, Oh My Posh + Theme + CaskaydiaCove Nerd Font Mono, Vorschlags-History (`PSReadLine` / `ble.sh`), `btop`, `fastfetch`, `Google Chrome`.
* **Stufe 2 – `Nice4Have`:** Standard-CLI-Tools (`eza`, `bat`, `rg`, `fd`, `zoxide`, `fzf`, `yazi`, `mc`, `lazygit`, `delta`, `jq`, `yq`, `tldr`, `trip`, `doggo`, `xh`, `gping`, `gsudo` etc.) und Addon-GUI-Apps.

---

> **Transparenz-Hinweis (AI-Assisted Engineering):**
> Teile der Architektur, Skript-Module, Dokumentationen und Logging-Spezifikationen dieses Repositories wurden unter Einsatz von Künstlicher Intelligenz (LLMs) entworfen, strukturiert und refaktoriert. Alle Skripte werden vor dem produktiven Einsatz manuell geprüft und auf Zielsystemen validiert.
