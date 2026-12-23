# DBKrub (ดีบีครับ)

Cross-platform multi-database desktop IDE (`.NET 10` JSON-RPC sidecar + Electron / React) for **PostgreSQL**, **MySQL / MariaDB**, **Microsoft SQL Server**, and **SQLite**.

![DBKrub Workbench](./screenshots/workbench.png)

## Features

- **Multi-Engine Support:** PostgreSQL, MySQL / MariaDB, Microsoft SQL Server, and SQLite with OS keyring secret storage and SSH tunneling.
- **High-Speed Data Grid & Export:** Virtualized Glide Data Grid with multi-condition filtering, inline editing, transaction control (`Begin Tx` / `Commit` / `Rollback`), and CSV/TSV/JSON/SQL/XLSX export.
- **SQL Editor & Power Tools:** CodeMirror 6 SQL editor with clickable error lines, Visual JOIN builder, Table Designer, Routine runner, and Global Find in Database.
- **Schema & Data Compare:** Same-engine Schema/Data Compare, Cross-Engine Data-Only Compare, Deploy Script generator, and isolated sandbox simulation.
- **Safety & Audit:** Read-Only / `PROD` protection, Execution & Revert Log, Light/Dark themes, and full Thai UTF-8 support.
- **Built-in Auto-Update:** Checks GitHub Releases on startup and every 12 hours with SHA-256 verification.

---

## Download & Installation

Download the package for your operating system from the [Latest Release](https://github.com/NiebAnupat/DBKrub/releases/latest):

### Linux (`x86_64`)

#### 1. Quick Install Script (Recommended — App Menu Icon + Auto-Update)

Install the latest release with the `dbkrub` CLI launcher and desktop application icon/shortcut:

```bash
curl -fsSL https://raw.githubusercontent.com/NiebAnupat/DBKrub/main/scripts/install-linux.sh | bash
```

By default, this extracts the `.tar.gz` archive for the current user (`~/.local/share/dbkrub/app`) for fast native startup with no FUSE 2 requirement. It verifies SHA-256 checksums against `SHA256SUMS-linux.txt` and supports built-in in-app Auto-Update (via SHA-256 verified atomic swap) starting with `v0.6.7+`.

Common options:

- `--method appimage`: install the AppImage instead of `.tar.gz` (with automatic `APPIMAGE_EXTRACT_AND_RUN=1` fallback if `libfuse.so.2` is missing)
- `--system`: install/uninstall system-wide under `/opt/dbkrub` (run with `sudo`; update by re-running with `sudo`)
- `--version v0.6.6`: pin a specific release version
- `--file <path>`: install from a local `.AppImage` or `.tar.gz` file
- `--uninstall`: remove the app, launcher, icon, and shortcut (preserves `~/.config/DBKrub`)

**Uninstall:**

```bash
# User install (default)
curl -fsSL https://raw.githubusercontent.com/NiebAnupat/DBKrub/main/scripts/install-linux.sh | bash -s -- --uninstall

# System-wide install (--system)
curl -fsSL https://raw.githubusercontent.com/NiebAnupat/DBKrub/main/scripts/install-linux.sh | sudo bash -s -- --system --uninstall
```

User data and connection settings in `~/.config/DBKrub` are preserved; run `rm -rf ~/.config/DBKrub` if you want to remove them too.

#### 2. AppImage (Portable, Full Auto-Update Support)

```bash
chmod +x DBKrub-*-linux-x86_64.AppImage
./DBKrub-*-linux-x86_64.AppImage
```

> **Note (FUSE 2 Requirement):** The AppImage currently uses `electron-builder` v25's AppImageKit runtime, which requires **`libfuse.so.2` (FUSE 2)** rather than FUSE 3. If double-clicking does nothing or you see `dlopen(): error loading libfuse.so.2`, install FUSE 2 for your distro or run with `--appimage-extract-and-run`:
>
> - **Ubuntu 24.04+ / Debian:** `sudo apt install libfuse2t64` *(Ubuntu 22.04: `sudo apt install libfuse2`)*
> - **Arch / CachyOS / Manjaro / EndeavourOS:** `sudo pacman -S fuse2`
> - **Fedora:** `sudo dnf install fuse-libs`
> - **Run without installing FUSE 2:** `./DBKrub-*-linux-x86_64.AppImage --appimage-extract-and-run`

To add **DBKrub** to your Application Menu, manage the AppImage with [Gear Lever](https://flathub.org/apps/it.mijorus.gearlever) or **AppImageLauncher** (keeping a fixed path ensures Auto-Update preserves your menu shortcut).

#### 3. Debian / Ubuntu (`.deb` — Adds App Menu Icon Automatically)

```bash
sudo apt install ./DBKrub-*-linux-amd64.deb
```

#### 4. Flatpak (`.flatpak` — No FUSE 2 Required, Adds App Menu Icon Automatically)

Requires Flathub runtime `24.08` (`org.freedesktop.Platform//24.08`):

```bash
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user DBKrub-*-linux-x86_64.flatpak
flatpak run io.dbkrub.DBKrub
```

#### 5. Portable Tarball (`.tar.gz` — No FUSE 2 Required)

```bash
tar -xzf DBKrub-*-linux-x64.tar.gz
./DBKrub-*-linux-x64/dbkrub-desktop
```

### Windows (`x64`)

1. Download `DBKrub-*-win-x64.exe` from [Latest Release](https://github.com/NiebAnupat/DBKrub/releases/latest).
2. Double-click the installer to install DBKrub.
3. If Windows SmartScreen appears (the binary is not yet code-signed), click **More info** -> **Run anyway**.

### macOS (`Apple Silicon / arm64`)

1. Download `DBKrub-*-mac-arm64.dmg` from [Latest Release](https://github.com/NiebAnupat/DBKrub/releases/latest).
2. Open the `.dmg` and drag **DBKrub** into **Applications**.
3. On first launch (unsigned build), right-click **DBKrub.app** -> **Open** (or allow via **System Settings -> Privacy & Security -> Open Anyway**).

---

## Verify Checksums (Optional)

Every release includes `SHA256SUMS.txt`:

```bash
sha256sum -c SHA256SUMS.txt --ignore-missing
```

```powershell
Get-FileHash .\DBKrub-*-win-x64.exe -Algorithm SHA256
```

## Updating

Open **Settings -> Application Updates** inside DBKrub (or click the **Update** pill in the top toolbar when a new version is detected) to verify SHA-256 and download/install updates automatically.
