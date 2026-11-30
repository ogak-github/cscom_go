#!/bin/sh
# Install the cscom TUI from the latest GitHub release.
#
#   curl -fsSL https://raw.githubusercontent.com/ogak-github/cscom_go/main/get.sh | sh
#
# Env overrides:
#   CSCOM_VERSION      release tag to install (default: latest), e.g. v0.1.1
#   CSCOM_INSTALL_DIR  where to put the binary (default: /usr/local/bin)
set -eu

REPO="ogak-github/cscom_go"
VERSION="${CSCOM_VERSION:-latest}"
INSTALL_DIR="${CSCOM_INSTALL_DIR:-/usr/local/bin}"

err() { echo "Error: $*" >&2; exit 1; }

command -v curl >/dev/null 2>&1 || err "curl is required"

case "$(uname -s)" in
  Linux)  os="linux" ;;
  Darwin) os="darwin" ;;
  *)      err "unsupported OS '$(uname -s)'" ;;
esac
case "$(uname -m)" in
  x86_64|amd64)  arch="amd64" ;;
  aarch64|arm64) arch="arm64" ;;
  *)             err "unsupported architecture '$(uname -m)'" ;;
esac

asset="cscom_${os}_${arch}"
if [ "$VERSION" = "latest" ]; then
  base="https://github.com/${REPO}/releases/latest/download"
else
  base="https://github.com/${REPO}/releases/download/${VERSION}"
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

echo "→ Downloading ${asset} (${VERSION})…"
curl -fsSL "${base}/${asset}" -o "${tmp}/${asset}" || err "download failed: ${base}/${asset}"
curl -fsSL "${base}/checksums.txt" -o "${tmp}/checksums.txt" || err "could not fetch checksums.txt"

echo "→ Verifying checksum…"
expected="$(awk -v f="$asset" '$2 == f {print $1}' "${tmp}/checksums.txt")"
[ -n "$expected" ] || err "${asset} not listed in checksums.txt"
if command -v sha256sum >/dev/null 2>&1; then
  actual="$(sha256sum "${tmp}/${asset}" | awk '{print $1}')"
else
  actual="$(shasum -a 256 "${tmp}/${asset}" | awk '{print $1}')"
fi
[ "$expected" = "$actual" ] || err "checksum mismatch for ${asset}"

# only reach for sudo when we can't create/write the target dir ourselves
SUDO=""
if ! { mkdir -p "$INSTALL_DIR" 2>/dev/null && [ -w "$INSTALL_DIR" ]; }; then
  [ "$(id -u)" -eq 0 ] || SUDO="sudo"
fi

echo "→ Installing to ${INSTALL_DIR}…"
$SUDO mkdir -p "$INSTALL_DIR"
$SUDO install -m 755 "${tmp}/${asset}" "${INSTALL_DIR}/cscom"

echo ""
echo "✓ Done! $("${INSTALL_DIR}/cscom" --version 2>/dev/null || true)"
case ":$PATH:" in
  *":${INSTALL_DIR}:"*) echo "  Run: cscom" ;;
  *) echo "  ${INSTALL_DIR} is not in your PATH; add it, or run ${INSTALL_DIR}/cscom" ;;
esac
