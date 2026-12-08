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

- **AppImage (Portable, Recommended for Auto-Update):**
  ```bash
  chmod +x DBKrub-*-linux-x86_64.AppImage
  ./DBKrub-*-linux-x86_64.AppImage
  ```
- **Debian / Ubuntu (`.deb`):**
  ```bash
  sudo apt install ./DBKrub-*-linux-amd64.deb
  ```
- **Flatpak (`.flatpak`):**
  ```bash
  flatpak install --user DBKrub-*-linux-x86_64.flatpak
  flatpak run io.dbkrub.DBKrub
  ```
- **Tarball (`.tar.gz`):**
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
