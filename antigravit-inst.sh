#!/usr/bin/env bash
set -euo pipefail

INSTALL_DIR="$HOME/.antigravity"
DESKTOP_FILE="$HOME/.local/share/applications/antigravity.desktop"
DOWNLOAD_PAGE="https://antigravity.google/download/"
TMP_DIR="$(mktemp -d "$HOME/.antigravity-install.XXXXXX")"
STAGING_DIR="$TMP_DIR/install"
BACKUP_DIR="$TMP_DIR/previous"

cleanup() {
  local status=$?
  trap - EXIT
  if [[ -e "$BACKUP_DIR" || -L "$BACKUP_DIR" ]]; then
    if (( status != 0 )) && [[ -e "$INSTALL_DIR" || -L "$INSTALL_DIR" ]]; then
      if ! rm -rf "$INSTALL_DIR"; then
        echo "Could not remove the failed installation; backup remains at $BACKUP_DIR." >&2
        exit 1
      fi
    fi
    if [[ ! -e "$INSTALL_DIR" && ! -L "$INSTALL_DIR" ]]; then
      if ! mv "$BACKUP_DIR" "$INSTALL_DIR"; then
        echo "Could not restore the previous installation; backup remains at $BACKUP_DIR." >&2
        exit 1
      fi
    fi
  fi
  if [[ ! -e "$BACKUP_DIR" && ! -L "$BACKUP_DIR" ]]; then
    rm -rf "$TMP_DIR"
  fi
  exit "$status"
}
trap cleanup EXIT

case "$(uname -m)" in
  x86_64)
    ASSET_ARCH="x64"
    ;;
  aarch64|arm64)
    ASSET_ARCH="arm"
    ;;
  *)
    echo "Unsupported architecture: $(uname -m)" >&2
    exit 1
    ;;
esac

echo "Finding the latest Google Antigravity IDE download..."
curl -fsSL "$DOWNLOAD_PAGE" -o "$TMP_DIR/download.html"
DOWNLOAD_URL="$(grep -oE "https://[^\" ]+/linux-${ASSET_ARCH}/Antigravity%20IDE\\.tar\\.gz" "$TMP_DIR/download.html" | sed -n '1p' || true)"
if [[ -z "$DOWNLOAD_URL" ]]; then
  echo "Could not find the official Antigravity IDE download for Linux $ASSET_ARCH." >&2
  exit 1
fi

mkdir -p "$STAGING_DIR" "$HOME/.local/share/applications"
echo "Downloading Google Antigravity IDE..."
curl -fL --retry 3 "$DOWNLOAD_URL" -o "$TMP_DIR/antigravity-ide.tar.gz"
tar -tzf "$TMP_DIR/antigravity-ide.tar.gz" >/dev/null
tar -xzf "$TMP_DIR/antigravity-ide.tar.gz" -C "$STAGING_DIR" --strip-components=1

if [[ ! -x "$STAGING_DIR/antigravity-ide" ]]; then
  echo "The downloaded archive does not contain the expected Antigravity IDE executable." >&2
  exit 1
fi

cat <<EOF >"$TMP_DIR/antigravity.desktop"
[Desktop Entry]
Name=Google Antigravity IDE
Comment=Agentic Development Environment from Google
Exec=$HOME/.antigravity/antigravity-ide --enable-features=UseOzonePlatform --ozone-platform=wayland %F
Icon=$HOME/.antigravity/resources/app/resources/linux/code.png
Terminal=false
Type=Application
Categories=Development;IDE;
MimeType=text/plain;
EOF
chmod +x "$TMP_DIR/antigravity.desktop"

if [[ -e "$INSTALL_DIR" || -L "$INSTALL_DIR" ]]; then
  mv "$INSTALL_DIR" "$BACKUP_DIR"
fi
mv "$STAGING_DIR" "$INSTALL_DIR"
mv "$TMP_DIR/antigravity.desktop" "$DESKTOP_FILE"
rm -rf "$BACKUP_DIR"

echo "Google Antigravity IDE installed. The previous Antigravity app has been replaced."
