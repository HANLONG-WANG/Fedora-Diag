#!/usr/bin/env bash
# Installer for fedora-diag.
# SPDX-License-Identifier: MIT

set -euo pipefail

PROGRAM="fedora-diag"
INSTALL_SCOPE="system"
WITH_TOOLS=0
UNINSTALL=0

usage() {
    cat <<'USAGE'
Usage:
  ./install.sh [--system|--user] [--with-tools]
  ./install.sh --uninstall [--system|--user]

Options:
  --system       Install to /usr/local/bin and /usr/local/share/doc (default).
                 sudo is requested when the script is not already running as root.
  --user         Install to ~/.local/bin and ~/.local/share/doc; no root access
                 is needed for installation. fedora-diag itself will still ask
                 for sudo when collecting privileged diagnostic information.
  --with-tools   On Fedora, also install a small set of optional read-only
                 diagnostic utilities: smartmontools, nvme-cli, lm_sensors,
                 sysstat, ethtool, pciutils, usbutils, and lshw.
  --uninstall    Remove files installed by this script. Diagnostic archives and
                 system configuration are never removed.
  -h, --help     Show this help.
USAGE
}

while (( $# > 0 )); do
    case "$1" in
        --system)
            INSTALL_SCOPE="system"
            ;;
        --user)
            INSTALL_SCOPE="user"
            ;;
        --with-tools)
            WITH_TOOLS=1
            ;;
        --uninstall)
            UNINSTALL=1
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'Unknown option: %s\n\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
    shift
done

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_PROGRAM="$SCRIPT_DIR/fedora-diag"
SOURCE_README="$SCRIPT_DIR/README.md"

[[ -f "$SOURCE_PROGRAM" ]] || { echo "Missing $SOURCE_PROGRAM" >&2; exit 1; }
[[ -f "$SOURCE_README" ]] || { echo "Missing $SOURCE_README" >&2; exit 1; }
bash -n "$SOURCE_PROGRAM"

RUN_AS_ROOT=()
if [[ "$INSTALL_SCOPE" == "system" && $EUID -ne 0 ]]; then
    command -v sudo >/dev/null 2>&1 || { echo "sudo is required for --system installation" >&2; exit 1; }
    sudo -v
    RUN_AS_ROOT=(sudo)
fi

if [[ "$INSTALL_SCOPE" == "system" ]]; then
    BIN_DIR="/usr/local/bin"
    DOC_DIR="/usr/local/share/doc/$PROGRAM"
else
    BIN_DIR="$HOME/.local/bin"
    DOC_DIR="$HOME/.local/share/doc/$PROGRAM"
fi

if (( UNINSTALL == 1 )); then
    "${RUN_AS_ROOT[@]}" rm -f -- "$BIN_DIR/$PROGRAM"
    "${RUN_AS_ROOT[@]}" rm -f -- "$DOC_DIR/README.md"
    "${RUN_AS_ROOT[@]}" rmdir --ignore-fail-on-non-empty "$DOC_DIR" 2>/dev/null || true
    printf 'Removed:\n  %s\n  %s\n' "$BIN_DIR/$PROGRAM" "$DOC_DIR/README.md"
    exit 0
fi

"${RUN_AS_ROOT[@]}" install -d -m 0755 -- "$BIN_DIR" "$DOC_DIR"
"${RUN_AS_ROOT[@]}" install -m 0755 -- "$SOURCE_PROGRAM" "$BIN_DIR/$PROGRAM"
"${RUN_AS_ROOT[@]}" install -m 0644 -- "$SOURCE_README" "$DOC_DIR/README.md"

if (( WITH_TOOLS == 1 )); then
    PACKAGE_MANAGER=""
    if command -v dnf5 >/dev/null 2>&1; then
        PACKAGE_MANAGER="dnf5"
    elif command -v dnf >/dev/null 2>&1; then
        PACKAGE_MANAGER="dnf"
    fi

    if [[ -z "$PACKAGE_MANAGER" ]]; then
        echo "DNF5/DNF is unavailable; skipping optional tools" >&2
    else
        TOOL_PACKAGES=(
            smartmontools
            nvme-cli
            lm_sensors
            sysstat
            ethtool
            pciutils
            usbutils
            lshw
        )
        if (( EUID == 0 )); then
            "$PACKAGE_MANAGER" install -y "${TOOL_PACKAGES[@]}"
        else
            sudo "$PACKAGE_MANAGER" install -y "${TOOL_PACKAGES[@]}"
        fi
    fi
fi

printf 'Installed %s to:\n  %s\n' "$PROGRAM" "$BIN_DIR/$PROGRAM"
printf 'README installed to:\n  %s\n' "$DOC_DIR/README.md"

if [[ "$INSTALL_SCOPE" == "user" && ":$PATH:" != *":$BIN_DIR:"* ]]; then
    cat <<EOF_PATH

$BIN_DIR is not currently in PATH.
Add this line to ~/.bashrc or ~/.zshrc, then open a new terminal:

  export PATH="\$HOME/.local/bin:\$PATH"
EOF_PATH
else
    printf '\nVerification:\n'
    "$BIN_DIR/$PROGRAM" --version
fi

cat <<'EOF_DONE'

Examples:
  fedora-diag post-reboot
  fedora-diag live
EOF_DONE
