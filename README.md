# M1K3-MultiSuite

Plattformübergreifende Terminal-, Shell- und System-Setup-Suite für **macOS** (Homebrew & MacPorts), **Linux** (Debian, Ubuntu, Linux Mint, Kali, Mageia, Arch) und **Windows** (Windows 10/11, PowerShell 5.1 & PowerShell 7).

---

## Vorschau (btop & fastfetch mit Oh-My-Posh-Prompt)

| Systemmonitor (`btop`) | Systeminfo (`fastfetch`) & M1K3-Prompt |
| :---: | :---: |
| ![btop Systemmonitor](docs/btop.png) | ![fastfetch und M1K3 Prompt](docs/fastfetch-prompt.png) |

---

## Terminal-Vorschau (`btop` -> `fastfetch` -> M1K3-Prompt)

Nach jedem interaktiven Login startet zunächst **`btop`**. Sobald `btop` mit `q` beendet wird, erscheint die Systemübersicht über **`fastfetch`** gefolgt vom einheitlichen **Oh-My-Posh-Prompt**:

```text
                     ..'          iministrator@M1K3M4ProMax
                 ,xNMM.           -------------------------
               .OMMMMo            OS: macOS 27.2.1 (26B131) arm64
               lMM"               Host: MacBook Pro (M4 Pro / Max)
     .;loddo:.  .olloddol;.       Kernel: Darwin 27.2.0
   cKMMMMMMMMMMNWMMMMMMMMMM0:     Packages: 84 (brew), 12 (brew-cask)
 .KMMMMMMMMMMMMMMMMMMMMMMMWd.     Shell: zsh 5.9
 XMMMMMMMMMMMMMMMMMMMMMMMX.       Terminal: Apple Terminal / Kitty / Ghostty
;MMMMMMMMMMMMMMMMMMMMMMMM:        CPU: Apple M4 Max
:MMMMMMMMMMMMMMMMMMMMMMMM:        Memory: 11.40 GiB / 64.00 GiB (18%)
.MMMMMMMMMMMMMMMMMMMMMMMMX.       Local IP (en0): 192.168.113.139/24
 kMMMMMMMMMMMMMMMMMMMMMMMMWd.     Locale: de_DE.UTF-8

   iministrator@M1K3M4ProMax   M1K3-MultiSuite   main ≡            124ms
❯
```

---

## Getestete Testumgebung & Plattform-Matrix

Die Suite wird kontinuierlich auf realer Hardware (Bare-Metal) sowie virtualisierten Testsystemen (UTM / Hyper-V / VMware) über **9 Plattform-Konfigurationen** hinweg verifiziert:

| # | Plattform / OS | Architektur | Paketmanager | Shell & Terminal |
| :-: | :--- | :--- | :--- | :--- |
| **1** | **macOS (Apple Silicon)** | `arm64` | Homebrew (`brew`) | `zsh` / Apple Terminal, Kitty, Ghostty, iTerm2 |
| **2** | **macOS (Intel / Legacy)** | `x86_64` | Homebrew (`brew`) | `zsh` / Apple Terminal, iTerm2 |
| **3** | **macOS (MacPorts)** | `arm64` / `x86_64` | MacPorts (`port`) | `zsh` / Apple Terminal |
| **4** | **Debian Linux** | `amd64` / `arm64` | `apt` | `bash` / `zsh` |
| **5** | **Ubuntu Linux** | `amd64` / `arm64` | `apt` | `bash` / `zsh` |
| **6** | **Linux Mint** | `amd64` | `apt` | `bash` / `zsh` |
| **7** | **Kali Linux** | `amd64` / `arm64` | `apt` | `zsh` / `bash` |
| **8** | **Mageia Linux** | `x86_64` | `urpmi` / `dnf` | `bash` / `zsh` |
| **9** | **Windows 10 / 11 Pro** | `x86_64` / `arm64` | `winget` + DISM | PowerShell 7 (`pwsh`) / Windows Terminal (`112×32`) |

---

## 1. Erste Schritte (Zero-Touch Bootstrap)

Auf einem frischen oder neu aufgesetzten System genügt ein einziger Befehl. Der Bootstrapper installiert bei Bedarf automatisch `git`, klont das Repository und startet den schnellen Basis-Rollout (`Must2Have`).

### Windows (PowerShell)
```powershell
irm https://githubusercontent.com/Only4Demo/M1K3-MultiSuite/main/bootstrap.ps1 | iex
```

### macOS & Linux (Bash / Zsh)
```bash
curl -fsSL https://githubusercontent.com/Only4Demo/M1K3-MultiSuite/main/bootstrap.sh | bash
```
*(Optional mit direkter Ausbaustufe: `... | bash -s -- Nice4Have` oder `... | bash -s -- all`)*

> **Wichtig nach dem ersten Durchlauf:** Terminal-App einmal komplett neu starten (oder `reload` ausführen), damit die **CaskaydiaCove Nerd Font Mono**, das **Oh-My-Posh-Prompt** sowie der Autostart (`btop` -> `fastfetch`) aktiv werden.

---

## 2. Ausbaustufen (`Stage`)

| Stufe | Beschreibung | Enthaltene Werkzeuge (Auszug) |
| :--- | :--- | :--- |
| **`Must2Have`** | Schnelle Basis-Umgebung *(Standard beim Bootstrap)* | Oh My Posh, CaskaydiaCove Nerd Font Mono, `btop`, `fastfetch`, `eza`, `mosh`, `kitty` *(Unix)*, PowerShell 7 *(Windows)*, Google Chrome |
| **`Nice4Have`** | Erweiterte CLI-, Admin- & Netzwerk-Tools | `bat`, `ripgrep`, `fd`, `zoxide`, `fzf`, `yazi`, `mc`, `lazygit`, `git-delta`, `jq`, `yq`, `tealdeer`, `trippy` *(inkl. GeoLite2-City)*, `doggo`, `xh`, `gping`, `nmap`, `7zip`, `iperf3`, `gsudo` *(Win)*, `Sysinternals` *(Win)*, `OpenSSH-Server` *(Win, PS7 DefaultShell)*, `webmin` *(Linux)* |
| **`AddonApps`** | Grafische Arbeitsplatz- & Analyse-Apps | Wireshark *(inkl. ChmodBPF auf macOS)*, VLC, VS Code, Docker Desktop *(inkl. WSL2-Check auf Win)*, Bitwarden, Obsidian, Signal, PowerToys, WinSCP, mRemoteNG, WizTree, Everything, LibreOffice |
| **`all`** | Komplett-Rollout über alle drei Stufen | `Must2Have` + `Nice4Have` + `AddonApps` |

### Einzelne Stufen nachträglich ausführen
* **macOS / Linux:**
  ```bash
  ~/M1K3-MultiSuite/install.sh --stage Nice4Have
  ~/M1K3-MultiSuite/install.sh --stage AddonApps
  ~/M1K3-MultiSuite/install.sh --stage all
  ```
* **Windows (PowerShell):**
  ```powershell
  C:\Dev\M1K3-MultiSuite\install.ps1 -Stage Nice4Have
  C:\Dev\M1K3-MultiSuite\install.ps1 -Stage AddonApps
  C:\Dev\M1K3-MultiSuite\install.ps1 -Stage all
  ```

### Einzelne Programme gezielt installieren (`--app` / `-App`)
* **macOS / Linux:** `~/M1K3-MultiSuite/install.sh --app wireshark`
* **Windows:** `C:\Dev\M1K3-MultiSuite\install.ps1 -App openssh-server`

> **Windows Terminal Automatik:** Bei der Windows-Einrichtung wird Windows Terminal automatisch auf **PowerShell 7.x (`pwsh.exe`)**, **112 × 32 Zeichen**, **zentrierten Start** sowie **Autostart bei Anmeldung** konfiguriert.
>
> **SSH-Erlebnis (Windows & Unix):** Eingehende SSH-Verbindungen starten automatisch in PowerShell 7 (`DefaultShell`), führen **`btop` -> `fastfetch`** aus und blenden die Befehls-Ladezeit im Prompt automatisch aus.

---

## 3. Verzeichnis- & Dateistruktur

```text
M1K3-MultiSuite/
├── bootstrap.sh                  # Zero-Touch-Installer für Linux & macOS (Standard: Must2Have)
├── bootstrap.ps1                 # Zero-Touch-Installer für Windows (Standard: Must2Have)
├── install.sh                    # Haupt-Installer & Rollback-Steuerung für Unix (macOS/Linux)
├── install.ps1                   # Haupt-Installer & Rollback-Steuerung für Windows
├── README.md                     # Dokumentation & Schnellstart
├── config/
│   └── manifest.json             # Zentrale Paket-Matrix (winget, brew, port, apt, dnf, urpmi, pacman)
├── core/
│   ├── logger.sh / logger.ps1    # Strukturiertes JSONL- & Text-Logging + Backup-Verwaltung
│   ├── pkg-manager.sh / .ps1     # Plattformübergreifende Paket-Installation & Vorab-Checks
│   ├── state_manager.py          # Zentrale State-Verwaltung (<HOSTNAME>_state.json) & Rollback-Engine
│   ├── migrate_state.py          # Migration alter NAS-.txt-Logs & .jsonl-Logs in den zentralen State
│   └── trippy-geodb.py           # Automatischer Download & Konfiguration der GeoLite2-City-Datenbank
├── profiles/                     # 5-Bausteine-Shell-Architektur (Bash, Zsh & PowerShell)
│   ├── load-all.sh / .ps1        # Zentraler Loader für alle 5 Bausteine
│   ├── 01-core/init.sh / .ps1    # PATH, Editor, Basis-Umgebung & WinGet-Links
│   ├── 02-aliases/init.sh / .ps1 # Power-User-Aliase & Funktionen (help-m1k3, upall, m1k3-update, trippy, ...)
│   ├── 03-prompt/init.sh / .ps1  # Oh-My-Posh-Initialisierung & Theme-Anbindung
│   ├── 04-completion/init.sh/.ps1# Fzf-, Zoxide- & PSReadLine-Autovervollständigung
│   └── 05-autostart/init.sh/.ps1 # Interaktiver Startablauf (btop -> fastfetch -> Prompt)
├── assets/
│   └── themes/                   # Einheitliche Oh-My-Posh-Themes über alle Betriebssysteme
└── logs/                         # Laufzeit-Logs (*.jsonl, *.log), Backups & <HOSTNAME>_state.json
```

---

## 4. Wichtige Befehle im Alltag

| Befehl | Funktion |
| :--- | :--- |
| **`help-m1k3`** | Zeigt das kompakte Befehls-Cheatsheet im Terminal an (optional filterbar: `help-m1k3 netzwerk`) |
| **`m1k3-update`** | Aktualisiert die M1K3-MultiSuite per `git pull` auf den neuesten Stand |
| **`m1k3-doctor`** | Prüft alle installierten Suite-Werkzeuge und Pfade auf Verfügbarkeit |
| **`m1k3-test`** | Zeigt die 256-Farben-ANSI-Matrix (`000`–`255`), TrueColor-Balken und Nerd-Font-Icons im Terminal |

| **`m1k3-net`** | Kompaktes Netzwerk-Dashboard (lokale IPs, Gateway, DNS, Public IP & lauschende Ports) |
| **`m1k3-bench`** | Misst Shell-Startzeit, Disk-Write-Speed, DNS-Latenz und Internet-Downloadrate |
| **`m1k3-matrix`** | Oldschool ANSI-Matrix-Regen direkt im Terminal (ohne Zusatzpakete, Beenden mit `q`, `Esc` oder `Strg+C`) |

| **`m1k3-ports`** | Interaktiver Listening-Port- & Prozess-Manager über `fzf` (Port & PID anzeigen oder gezielt beenden) |
| **`m1k3-ssh`** | Durchsuchbares `fzf`-Auswahlmenü aus `~/.ssh/config` und `known_hosts` für schnelle SSH-Logins |
| **`m1k3-weather`** | Kompakte einzeilige Terminal-Wettervorschau (`wttr.in`, Standard: München oder `m1k3-weather <Ort>`) |
| **`m1k3-qr`** | Erzeugt aus jeder URL oder jedem Text direkt einen scanbaren Unicode-QR-Code im Terminal |
| **`upall`** | Aktualisiert alle System- und Paketmanager-Pakete (`brew`, `port`, `apt`, `dnf`, `urpmi`, `pacman`, `winget`) |
| **`reload`** | Lädt das Shell-Profil (`~/.zshrc`, `~/.bashrc` oder `$PROFILE`) sofort neu |
| **`lt` / `lta`** | Baumansicht des aktuellen Verzeichnisses mit Icons (`eza --tree`) |
| **`y` / `mc`** | Startet Yazi (mit automatischem `cd` beim Beenden) oder Midnight Commander |
| **`trippy <host>`** | Visueller MTR-/Traceroute-Monitor mit GeoIP-Standortdaten und Weltkarte (`m`) |

---

## 5. Zentrales Rollback & Legacy-Migration

Jeder Host verwaltet seinen aktuellen Installationszustand in `logs/<HOSTNAME>_state.json`. Vorhandene `.txt`-Logs aus älteren Setup-/Remove-Läufen (`~/Desktop/_Logs`, `~/Schreibtisch/_Logs` oder `M1K3_LEGACY_LOG_DIR`) sowie `.jsonl`-Logs werden automatisch erkannt und zusammengeführt.

### Vorschau anzeigen (ohne Änderungen am System)
```bash
# macOS / Linux
~/M1K3-MultiSuite/install.sh --rollback-plan
~/M1K3-MultiSuite/install.sh --rollback-plan LegacyNAS

# Windows
C:\Dev\M1K3-MultiSuite\install.ps1 -RollbackPlan
C:\Dev\M1K3-MultiSuite\install.ps1 -RollbackPlan -RollbackScope LegacyNAS
```

### Gezielten oder vollständigen Rückbau ausführen (Stufen oder einzelne Apps)
```bash
# macOS / Linux (all | last | Must2Have | Nice4Have | AddonApps | LegacyNAS | <Paketname>)
~/M1K3-MultiSuite/install.sh --rollback Nice4Have
~/M1K3-MultiSuite/install.sh --rollback all

# Windows
C:\Dev\M1K3-MultiSuite\install.ps1 -Rollback -RollbackScope Nice4Have
C:\Dev\M1K3-MultiSuite\install.ps1 -Rollback -RollbackScope all
```
