#!/usr/bin/env bash
set -euo pipefail

DEFAULT_REPO="NiebAnupat/DBKrub"
REPO="${DBKRUB_REPO:-$DEFAULT_REPO}"
METHOD="tar"
METHOD_EXPLICIT=false
VERSION_ARG="latest"
SCOPE="user"
LOCAL_FILE=""
UNINSTALL=false
SKIP_VERIFY=false

DATA_HOME=""
INSTALL_DIR=""
BIN_DIR=""
BIN_PATH=""
APPS_DIR=""
ICONS_HICOLOR_DIR=""
DESKTOP_FILE=""
ICON_SVG_PATH=""
ICON_PNG_PATH=""
TMP_DIR=""
SCRIPT_DIR=""

if [[ ${#BASH_SOURCE[@]} -gt 0 && -f "${BASH_SOURCE[0]}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

log() {
  printf '%s\n' "$*"
}

warn() {
  printf 'Warning: %s\n' "$*" >&2
}

die() {
  printf 'Error: %s\n' "$*" >&2
  exit 1
}

cleanup() {
  if [[ -n "$TMP_DIR" && -d "$TMP_DIR" ]]; then
    rm -rf "$TMP_DIR"
  fi
}

usage() {
  cat <<'EOF'
DBKrub Linux Installer

Usage:
  install-linux.sh [options]

Options:
  --version <ver>       Version to install (e.g. v0.6.6, 0.6.6, or latest). Default: latest
  --method <type>       Install format: tar (default, fast startup + auto-update) or appimage
  --file <path>         Install from a local .AppImage or .tar.gz file
  --system              Install/uninstall system-wide under /opt/dbkrub (requires root/sudo)
  --uninstall           Remove DBKrub installation and shortcut (keeps ~/.config/DBKrub data)
  --skip-verify         Skip SHA-256 checksum verification for remote downloads
  -h, --help            Show this help message

Examples:
  curl -fsSL https://raw.githubusercontent.com/NiebAnupat/DBKrub/main/scripts/install-linux.sh | bash
  ./scripts/install-linux.sh --method appimage
  sudo ./scripts/install-linux.sh --system
  ./scripts/install-linux.sh --file ~/Downloads/DBKrub-0.6.6-linux-x86_64.AppImage
  ./scripts/install-linux.sh --uninstall
EOF
}

configure_paths() {
  if [[ "$SCOPE" == "system" ]]; then
    INSTALL_DIR="/opt/dbkrub"
    BIN_DIR="/usr/local/bin"
    APPS_DIR="/usr/share/applications"
    ICONS_HICOLOR_DIR="/usr/share/icons/hicolor"
  else
    DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
    INSTALL_DIR="$DATA_HOME/dbkrub"
    BIN_DIR="$HOME/.local/bin"
    APPS_DIR="$DATA_HOME/applications"
    ICONS_HICOLOR_DIR="$DATA_HOME/icons/hicolor"
  fi
  BIN_PATH="$BIN_DIR/dbkrub"
  DESKTOP_FILE="$APPS_DIR/dbkrub.desktop"
  ICON_SVG_PATH="$ICONS_HICOLOR_DIR/scalable/apps/dbkrub.svg"
  ICON_PNG_PATH="$ICONS_HICOLOR_DIR/256x256/apps/dbkrub.png"
}

normalize_version() {
  local raw="${1:-}"
  if [[ ! "$raw" =~ ^v?[0-9]+\.[0-9]+\.[0-9]+([.-][A-Za-z0-9._-]+)?$ ]] || [[ "$raw" == *".."* ]]; then
    die "Invalid version format: '$raw' (expected e.g. 0.6.6 or v0.6.6)"
  fi
  if [[ "$raw" == v* ]]; then
    printf '%s\n' "$raw"
  else
    printf 'v%s\n' "$raw"
  fi
}

has_cmd() {
  command -v "$1" >/dev/null 2>&1
}

download_file() {
  local url="$1"
  local dest="$2"
  if has_cmd curl; then
    curl -fsSL --retry 3 --retry-delay 1 -o "$dest" "$url"
  elif has_cmd wget; then
    wget -q -O "$dest" "$url"
  else
    die "Neither curl nor wget is available."
  fi
}

resolve_latest_tag() {
  local latest_url="https://github.com/${REPO}/releases/latest"
  local effective_url=""
  local tag=""

  if has_cmd curl; then
    effective_url="$(curl -fsSL -o /dev/null -w '%{url_effective}' "$latest_url" 2>/dev/null || true)"
  elif has_cmd wget; then
    effective_url="$(wget -qS --max-redirect=0 --spider "$latest_url" 2>&1 | awk 'tolower($1) == "location:" { sub(/\r$/, "", $2); print $2 }' | tail -n 1 || true)"
  fi

  if [[ "$effective_url" =~ /releases/tag/([^/?#]+) ]]; then
    tag="${BASH_REMATCH[1]}"
  fi

  if [[ -z "$tag" ]]; then
    local api_url="https://api.github.com/repos/${REPO}/releases/latest"
    local json=""
    if has_cmd curl; then
      json="$(curl -fsSL -H 'Accept: application/vnd.github+json' "$api_url" 2>/dev/null || true)"
    elif has_cmd wget; then
      json="$(wget -qO- --header='Accept: application/vnd.github+json' "$api_url" 2>/dev/null || true)"
    fi
    if [[ "$json" =~ \"tag_name\"[[:space:]]*:[[:space:]]*\"([^\"]+)\" ]]; then
      tag="${BASH_REMATCH[1]}"
    fi
  fi

  [[ -n "$tag" ]] || die "Failed to resolve latest release tag from ${REPO}."
  normalize_version "$tag"
}

verify_sha256() {
  local file_path="$1"
  local checksums_file="$2"
  local asset_name="$3"
  local target_lower expected actual

  target_lower="$(printf '%s' "$asset_name" | tr '[:upper:]' '[:lower:]')"
  expected="$(awk -v target="$target_lower" '
    {
      line = $0
      sub(/\r$/, "", line)
      if (line ~ /^[0-9a-fA-F]{64}[ \t]+\*?.+$/) {
        hash = tolower(substr(line, 1, 64))
        file = substr(line, 65)
        sub(/^[ \t]+\*?/, "", file)
        sub(/[ \t]+$/, "", file)
        sub(/^\.\//, "", file)
        n = split(file, parts, "/")
        base = tolower(parts[n])
        if (base == target) {
          print hash
          exit
        }
      }
    }
  ' "$checksums_file")"

  if [[ -z "$expected" ]]; then
    die "Checksum entry not found for '$asset_name' in $checksums_file."
  fi

  actual="$(sha256sum "$file_path" | awk '{print tolower($1)}')"
  if [[ "$actual" != "$expected" ]]; then
    die "SHA-256 mismatch for '$asset_name' (expected $expected, got $actual)."
  fi
}

format_desktop_exec() {
  local bin_path="$1"
  if [[ "$bin_path" =~ [[:space:]\"\`\$\\\;\|\&\<\>\(\)\*\?\#\'\~] || "$bin_path" == *"%"* ]]; then
    local escaped="$bin_path"
    escaped="${escaped//\\/\\\\}"
    escaped="${escaped//\"/\\\"}"
    escaped="${escaped//\`/\\\`}"
    escaped="${escaped//\$/\\\$}"
    escaped="${escaped//%/%%}"
    printf '"%s"\n' "$escaped"
  else
    printf '%s\n' "$bin_path"
  fi
}

infer_local_method() {
  local file_path="$1"
  local lower
  lower="$(printf '%s' "$file_path" | tr '[:upper:]' '[:lower:]')"
  case "$lower" in
    *.appimage) printf 'appimage\n' ;;
    *.tar.gz | *.tgz) printf 'tar\n' ;;
    *) printf '\n' ;;
  esac
}

extract_version_from_filename() {
  local base
  base="$(basename "$1")"
  if [[ "$base" =~ ([0-9]+\.[0-9]+\.[0-9]+([.-][A-Za-z0-9._-]+)?) ]]; then
    printf '%s\n' "${BASH_REMATCH[1]}"
  else
    printf 'local\n'
  fi
}

write_launcher() {
  local target_exec escaped_target
  mkdir -p "$BIN_DIR"

  if [[ "$METHOD" == "appimage" ]]; then
    target_exec="$INSTALL_DIR/DBKrub.AppImage"
    escaped_target="$(printf '%q' "$target_exec")"
    cat >"$BIN_PATH" <<EOF
#!/usr/bin/env bash
set -euo pipefail

export CHROME_DESKTOP="\${CHROME_DESKTOP:-dbkrub.desktop}"

has_libfuse2() {
  if PATH="\$PATH:/sbin:/usr/sbin" ldconfig -p 2>/dev/null | grep -q 'libfuse\\.so\\.2'; then
    return 0
  fi
  local candidate
  for candidate in /lib/x86_64-linux-gnu/libfuse.so.2 /lib64/libfuse.so.2 /usr/lib/libfuse.so.2 /usr/lib64/libfuse.so.2; do
    if [[ -e "\$candidate" ]]; then
      return 0
    fi
  done
  return 1
}

if [[ -z "\${APPIMAGE_EXTRACT_AND_RUN:-}" ]] && { [[ ! -e /dev/fuse ]] || ! has_libfuse2; }; then
  export APPIMAGE_EXTRACT_AND_RUN=1
fi

exec ${escaped_target} "\$@"
EOF
  else
    target_exec="$INSTALL_DIR/app/dbkrub-desktop"
    escaped_target="$(printf '%q' "$target_exec")"
    cat >"$BIN_PATH" <<EOF
#!/usr/bin/env bash
set -euo pipefail

export CHROME_DESKTOP="\${CHROME_DESKTOP:-dbkrub.desktop}"
exec ${escaped_target} "\$@"
EOF
  fi

  chmod 0755 "$BIN_PATH"
}

write_desktop_entry() {
  local exec_bin
  mkdir -p "$APPS_DIR"
  exec_bin="$(format_desktop_exec "$BIN_PATH")"
  cat >"$DESKTOP_FILE" <<EOF
[Desktop Entry]
Name=DBKrub
GenericName=Database IDE
Comment=Cross-platform multi-database desktop IDE for PostgreSQL, MySQL, SQL Server, and SQLite
Exec=${exec_bin} %U
Icon=dbkrub
Terminal=false
Type=Application
Categories=Development;Database;
StartupNotify=true
StartupWMClass=dbkrub-desktop
Keywords=database;sql;postgres;mysql;mssql;sqlite;query;
EOF
  chmod 0644 "$DESKTOP_FILE"
}

write_embedded_svg_icon() {
  local dest="$1"
  cat >"$dest" <<'EOF'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024" fill="none">
  <defs>
    <linearGradient id="bgGrad" x1="120" y1="80" x2="904" y2="944" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#17253B" />
      <stop offset="55%" stop-color="#0F172A" />
      <stop offset="100%" stop-color="#080D18" />
    </linearGradient>
    <linearGradient id="rimGrad" x1="128" y1="64" x2="896" y2="960" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#475569" stop-opacity="0.7" />
      <stop offset="50%" stop-color="#1E293B" stop-opacity="0.4" />
      <stop offset="100%" stop-color="#0EA5E9" stop-opacity="0.35" />
    </linearGradient>
    <radialGradient id="auraGrad" cx="50%" cy="46%" r="44%">
      <stop offset="0%" stop-color="#38BDF8" stop-opacity="0.22" />
      <stop offset="60%" stop-color="#2563EB" stop-opacity="0.08" />
      <stop offset="100%" stop-color="#0F172A" stop-opacity="0" />
    </radialGradient>
    <linearGradient id="capGrad" x1="280" y1="240" x2="710" y2="390" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#7DD3FC" />
      <stop offset="55%" stop-color="#38BDF8" />
      <stop offset="100%" stop-color="#0284C7" />
    </linearGradient>
    <linearGradient id="tierTopGrad" x1="272" y1="320" x2="712" y2="480" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#38BDF8" />
      <stop offset="50%" stop-color="#2563EB" />
      <stop offset="100%" stop-color="#1D4ED8" />
    </linearGradient>
    <linearGradient id="tierMidGrad" x1="272" y1="470" x2="712" y2="620" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#2563EB" />
      <stop offset="55%" stop-color="#1D4ED8" />
      <stop offset="100%" stop-color="#1E40AF" />
    </linearGradient>
    <linearGradient id="tierBotGrad" x1="272" y1="620" x2="712" y2="780" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#1D4ED8" />
      <stop offset="55%" stop-color="#1E40AF" />
      <stop offset="100%" stop-color="#172554" />
    </linearGradient>
    <linearGradient id="sparkGrad" x1="684" y1="230" x2="784" y2="330" gradientUnits="userSpaceOnUse">
      <stop offset="0%" stop-color="#6EE7B7" />
      <stop offset="50%" stop-color="#10B981" />
      <stop offset="100%" stop-color="#059669" />
    </linearGradient>
  </defs>

  <!-- Rounded Squircle App Base -->
  <rect x="48" y="48" width="928" height="928" rx="216" fill="url(#bgGrad)" stroke="url(#rimGrad)" stroke-width="6" />
  <circle cx="504" cy="480" r="360" fill="url(#auraGrad)" />

  <!-- Subtle Geometric Grid Accent Ring -->
  <circle cx="496" cy="516" r="310" stroke="#38BDF8" stroke-opacity="0.1" stroke-width="3" stroke-dasharray="16 14" />

  <!-- Tier 3 (Bottom Cylinder) -->
  <path d="M 276 612 L 276 704 C 276 752 373 790 492 790 C 611 790 708 752 708 704 L 708 612 C 708 660 611 698 492 698 C 373 698 276 660 276 612 Z" fill="url(#tierBotGrad)" />

  <!-- Tier 2 (Middle Cylinder) -->
  <path d="M 276 474 L 276 566 C 276 614 373 652 492 652 C 611 652 708 614 708 566 L 708 474 C 708 522 611 560 492 560 C 373 560 276 522 276 474 Z" fill="url(#tierMidGrad)" />

  <!-- Tier 1 (Upper Cylinder Wall) -->
  <path d="M 276 334 L 276 428 C 276 476 373 514 492 514 C 611 514 708 476 708 428 L 708 334 C 708 382 611 420 492 420 C 373 420 276 382 276 334 Z" fill="url(#tierTopGrad)" />

  <!-- Top Cap Disc -->
  <ellipse cx="492" cy="334" rx="216" ry="76" fill="url(#capGrad)" />
  <ellipse cx="492" cy="334" rx="196" ry="62" stroke="#E0F2FE" stroke-opacity="0.38" stroke-width="3" />

  <!-- Clean Specular Facet Highlight on Left Flank -->
  <path d="M 314 398 L 314 460 C 336 474 358 484 376 490 L 376 428 C 356 420 334 410 314 398 Z" fill="#FFFFFF" fill-opacity="0.16" />
  <path d="M 314 538 L 314 600 C 336 614 358 624 376 630 L 376 568 C 356 560 334 550 314 538 Z" fill="#FFFFFF" fill-opacity="0.14" />
  <path d="M 314 676 L 314 736 C 336 750 358 760 376 766 L 376 706 C 356 698 334 688 314 676 Z" fill="#FFFFFF" fill-opacity="0.12" />

  <!-- Live Multi-Engine Status Node (Emerald Accent) -->
  <circle cx="728" cy="284" r="68" fill="#0F172A" />
  <circle cx="728" cy="284" r="50" fill="url(#sparkGrad)" />
  <path d="M 705 285 L 722 302 L 754 266" stroke="#FFFFFF" stroke-width="13" stroke-linecap="round" stroke-linejoin="round" />
</svg>
EOF
}

install_icons() {
  mkdir -p "$(dirname "$ICON_SVG_PATH")" "$(dirname "$ICON_PNG_PATH")"

  # SVG icon (prefer local repo copy when present, else embedded fallback)
  if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/../desktop/build/icon.svg" ]]; then
    cp -f "$SCRIPT_DIR/../desktop/build/icon.svg" "$ICON_SVG_PATH"
  else
    write_embedded_svg_icon "$ICON_SVG_PATH"
  fi
  chmod 0644 "$ICON_SVG_PATH"

  # PNG icon (256x256)
  if [[ "$METHOD" == "tar" && -f "$INSTALL_DIR/app/resources/icon.png" ]]; then
    cp -f "$INSTALL_DIR/app/resources/icon.png" "$ICON_PNG_PATH"
    chmod 0644 "$ICON_PNG_PATH"
  elif [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/../desktop/build/icons/256x256.png" ]]; then
    cp -f "$SCRIPT_DIR/../desktop/build/icons/256x256.png" "$ICON_PNG_PATH"
    chmod 0644 "$ICON_PNG_PATH"
  elif [[ "$METHOD" == "appimage" && -x "$INSTALL_DIR/DBKrub.AppImage" ]]; then
    local extract_dir="$TMP_DIR/icon-extract"
    rm -rf "$extract_dir"
    mkdir -p "$extract_dir"
    (
      cd "$extract_dir"
      "$INSTALL_DIR/DBKrub.AppImage" --appimage-extract "resources/icon.png" >/dev/null 2>&1 || true
      if [[ ! -f "squashfs-root/resources/icon.png" ]]; then
        "$INSTALL_DIR/DBKrub.AppImage" --appimage-extract "usr/share/icons/hicolor/256x256/apps/dbkrub-desktop.png" >/dev/null 2>&1 || true
      fi
    ) || true
    if [[ -f "$extract_dir/squashfs-root/resources/icon.png" ]]; then
      cp -f "$extract_dir/squashfs-root/resources/icon.png" "$ICON_PNG_PATH"
      chmod 0644 "$ICON_PNG_PATH"
    elif [[ -f "$extract_dir/squashfs-root/usr/share/icons/hicolor/256x256/apps/dbkrub-desktop.png" ]]; then
      cp -f "$extract_dir/squashfs-root/usr/share/icons/hicolor/256x256/apps/dbkrub-desktop.png" "$ICON_PNG_PATH"
      chmod 0644 "$ICON_PNG_PATH"
    fi
  fi
}

refresh_desktop_caches() {
  if has_cmd update-desktop-database && [[ -d "$APPS_DIR" ]]; then
    update-desktop-database -q "$APPS_DIR" 2>/dev/null || true
  fi
  if has_cmd gtk-update-icon-cache && [[ -d "$ICONS_HICOLOR_DIR" ]]; then
    gtk-update-icon-cache -f -t -q "$ICONS_HICOLOR_DIR" 2>/dev/null || true
  fi
  if [[ "$SCOPE" == "user" ]] && has_cmd kbuildsycoca6; then
    kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
  fi
}

install_appimage() {
  local src="$1"
  mkdir -p "$INSTALL_DIR"
  local tmp_target="$INSTALL_DIR/.DBKrub.AppImage.tmp"
  cp -f "$src" "$tmp_target"
  chmod 0755 "$tmp_target"
  mv -f "$tmp_target" "$INSTALL_DIR/DBKrub.AppImage"
  rm -rf "$INSTALL_DIR/app"
}

install_tarball() {
  local src="$1"
  local stage_dir="$TMP_DIR/tar-stage"
  local extracted_root=""
  mkdir -p "$INSTALL_DIR" "$stage_dir"

  tar -xzf "$src" -C "$stage_dir" --strip-components=1 --no-same-owner
  if [[ -e "$stage_dir/dbkrub-desktop" ]]; then
    extracted_root="$stage_dir"
  else
    local raw_dir="$TMP_DIR/tar-raw"
    mkdir -p "$raw_dir"
    tar -xzf "$src" -C "$raw_dir" --no-same-owner
    local found_bin
    found_bin="$(find "$raw_dir" -maxdepth 4 -type f -name 'dbkrub-desktop' | head -n 1 || true)"
    [[ -n "$found_bin" ]] || die "Could not find 'dbkrub-desktop' inside $src."
    extracted_root="$(dirname "$found_bin")"
  fi

  chmod 0755 "$extracted_root/dbkrub-desktop"
  if [[ -f "$extracted_root/resources/bin/dbkrub-engine" ]]; then
    chmod 0755 "$extracted_root/resources/bin/dbkrub-engine"
  fi

  local new_dir="$INSTALL_DIR/.app.new"
  local old_dir="$INSTALL_DIR/.app.old"
  rm -rf "$new_dir" "$old_dir"
  cp -a "$extracted_root" "$new_dir"
  if [[ "$SCOPE" == "system" ]]; then
    chown -R root:root "$new_dir"
    if [[ -f "$new_dir/chrome-sandbox" ]]; then
      chmod 4755 "$new_dir/chrome-sandbox"
    fi
  fi
  if [[ -e "$INSTALL_DIR/app" ]]; then
    mv "$INSTALL_DIR/app" "$old_dir"
  fi
  mv "$new_dir" "$INSTALL_DIR/app"
  rm -rf "$old_dir"
  rm -f "$INSTALL_DIR/DBKrub.AppImage"
}

do_uninstall() {
  log "Removing DBKrub (${SCOPE} scope)..."
  rm -rf "$INSTALL_DIR"
  rm -f "$BIN_PATH" "$DESKTOP_FILE" "$ICON_SVG_PATH" "$ICON_PNG_PATH"
  refresh_desktop_caches
  log "DBKrub removed. User data in ~/.config/DBKrub was preserved."
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --version)
        [[ $# -ge 2 ]] || die "--version requires a value."
        VERSION_ARG="$2"
        shift 2
        ;;
      --version=*)
        VERSION_ARG="${1#*=}"
        shift
        ;;
      --method)
        [[ $# -ge 2 ]] || die "--method requires a value (appimage or tar)."
        METHOD="$2"
        METHOD_EXPLICIT=true
        shift 2
        ;;
      --method=*)
        METHOD="${1#*=}"
        METHOD_EXPLICIT=true
        shift
        ;;
      --file)
        [[ $# -ge 2 ]] || die "--file requires a path."
        LOCAL_FILE="$2"
        shift 2
        ;;
      --file=*)
        LOCAL_FILE="${1#*=}"
        shift
        ;;
      --system)
        SCOPE="system"
        shift
        ;;
      --uninstall)
        UNINSTALL=true
        shift
        ;;
      --skip-verify)
        SKIP_VERIFY=true
        shift
        ;;
      -h | --help)
        usage
        exit 0
        ;;
      *)
        die "Unknown option: '$1'. Run with --help for usage."
        ;;
    esac
  done

  if [[ "$METHOD" != "appimage" && "$METHOD" != "tar" ]]; then
    die "Invalid --method '$METHOD'. Expected 'appimage' or 'tar'."
  fi
}

main() {
  parse_args "$@"

  if [[ "$(uname -s)" != "Linux" ]]; then
    die "This installer only supports Linux."
  fi

  if [[ "$SCOPE" == "system" && "$(id -u)" -ne 0 ]]; then
    die "System-wide installation/removal requires root privileges. Re-run with sudo."
  fi

  configure_paths

  if [[ "$UNINSTALL" == "true" ]]; then
    do_uninstall
    exit 0
  fi

  TMP_DIR="$(mktemp -d)"
  trap cleanup EXIT

  local tag=""
  local version=""
  local artifact_path=""

  if [[ -n "$LOCAL_FILE" ]]; then
    [[ -f "$LOCAL_FILE" ]] || die "Local file not found: '$LOCAL_FILE'"

    local inferred
    inferred="$(infer_local_method "$LOCAL_FILE")"
    if [[ "$METHOD_EXPLICIT" == "true" ]]; then
      if [[ -n "$inferred" && "$inferred" != "$METHOD" ]]; then
        die "Local file '$LOCAL_FILE' looks like '$inferred', which conflicts with --method '$METHOD'."
      fi
    elif [[ -n "$inferred" ]]; then
      METHOD="$inferred"
    else
      die "Cannot infer install method from '$LOCAL_FILE'. Pass --method appimage or --method tar."
    fi

    if [[ "$METHOD" == "tar" ]] && ! has_cmd tar; then
      die "tar is required to extract '$LOCAL_FILE'."
    fi

    if [[ "$VERSION_ARG" != "latest" ]]; then
      tag="$(normalize_version "$VERSION_ARG")"
      version="${tag#v}"
    else
      version="$(extract_version_from_filename "$LOCAL_FILE")"
      if [[ "$version" != "local" ]]; then
        tag="v${version}"
      fi
    fi

    artifact_path="$LOCAL_FILE"
    log "Installing DBKrub from local file: $LOCAL_FILE (method: $METHOD, scope: $SCOPE)"
  else
    local arch
    arch="$(uname -m)"
    if [[ "$arch" != "x86_64" ]]; then
      die "Unsupported architecture '$arch'. Prebuilt Linux releases currently support x86_64 only."
    fi

    if ! has_cmd curl && ! has_cmd wget; then
      die "Either curl or wget is required to download DBKrub."
    fi
    if [[ "$SKIP_VERIFY" != "true" ]] && ! has_cmd sha256sum; then
      die "sha256sum is required to verify downloads (or pass --skip-verify)."
    fi
    if [[ "$METHOD" == "tar" ]] && ! has_cmd tar; then
      die "tar is required to extract the tar.gz archive."
    fi

    if [[ "$VERSION_ARG" == "latest" ]]; then
      tag="$(resolve_latest_tag)"
    else
      tag="$(normalize_version "$VERSION_ARG")"
    fi
    version="${tag#v}"

    local asset_name
    if [[ "$METHOD" == "appimage" ]]; then
      asset_name="DBKrub-${version}-linux-x86_64.AppImage"
    else
      asset_name="DBKrub-${version}-linux-x64.tar.gz"
    fi

    local base_url="https://github.com/${REPO}/releases/download/${tag}"
    artifact_path="$TMP_DIR/$asset_name"
    log "Downloading ${asset_name} (${tag})..."
    download_file "${base_url}/${asset_name}" "$artifact_path"

    if [[ "$SKIP_VERIFY" != "true" ]]; then
      local checksums_path="$TMP_DIR/SHA256SUMS.txt"
      log "Verifying SHA-256 checksum..."
      if ! download_file "${base_url}/SHA256SUMS-linux.txt" "$checksums_path" 2>/dev/null; then
        download_file "${base_url}/SHA256SUMS.txt" "$checksums_path"
      fi
      verify_sha256 "$artifact_path" "$checksums_path" "$asset_name"
    fi
  fi

  if [[ "$METHOD" == "appimage" ]]; then
    install_appimage "$artifact_path"
  else
    install_tarball "$artifact_path"
  fi

  cat >"$INSTALL_DIR/.install-meta" <<EOF
METHOD=${METHOD}
VERSION=${version}
SCOPE=${SCOPE}
EOF

  write_launcher
  install_icons
  write_desktop_entry
  refresh_desktop_caches

  log ""
  log "DBKrub ${version} installed successfully (${SCOPE} scope, method: ${METHOD})!"
  log "  App:      ${INSTALL_DIR}"
  log "  CLI:      ${BIN_PATH}"
  log "  Shortcut: ${DESKTOP_FILE}"
  [[ -f "$ICON_SVG_PATH" ]] && log "  Icon SVG: ${ICON_SVG_PATH}"
  [[ -f "$ICON_PNG_PATH" ]] && log "  Icon PNG: ${ICON_PNG_PATH}"

  if [[ "$SCOPE" == "user" ]]; then
    log ""
    log "In-app auto-updates are enabled for this installation."
  elif [[ "$SCOPE" == "system" ]]; then
    log ""
    log "To update this system-wide installation later, re-run this script with sudo."
  fi

  if [[ ":${PATH}:" != *":${BIN_DIR}:"* ]]; then
    warn "${BIN_DIR} is not in your PATH. Add it to launch 'dbkrub' from a terminal."
  fi
}

if [[ ${#BASH_SOURCE[@]} -eq 0 || "${BASH_SOURCE[0]}" == "${0}" ]]; then
  main "$@"
fi
