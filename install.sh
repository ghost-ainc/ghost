#!/usr/bin/env bash
# Ghost Cognitive — Public Installer
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/ghost-ainc/ghost/main/install.sh | bash

set -euo pipefail

REPO="ghost-ainc/ghost"
VERSION="${GHOST_VERSION:-latest}"
INSTALL_DIR="${GHOST_INSTALL_DIR:-}"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
info()    { echo -e "${BLUE}[ghost]${NC} $*"; }
success() { echo -e "${GREEN}[ghost]${NC} $*"; }
warn()    { echo -e "${YELLOW}[ghost]${NC} $*"; }
error()   { echo -e "${RED}[ghost]${NC} $*" >&2; }

detect_platform() {
  local os arch
  os="$(uname -s)"; arch="$(uname -m)"
  case "${os}" in
    Linux)  os="linux" ;; Darwin) os="darwin" ;;
    *) error "Unsupported OS: ${os}"; exit 1 ;;
  esac
  case "${arch}" in
    x86_64|amd64) arch="x86_64" ;; aarch64|arm64) arch="arm64" ;;
    *) error "Unsupported arch: ${arch}"; exit 1 ;;
  esac
  echo "${os}-${arch}"
}

resolve_install_dir() {
  if [[ -n "${INSTALL_DIR}" ]]; then echo "${INSTALL_DIR}"; return; fi
  if [[ "$(uname -s)" == "Darwin" ]]; then echo "/usr/local/bin"
  else echo "${HOME}/.local/bin"; fi
}

resolve_version() {
  local version="${1}"
  if [[ "${version}" == "latest" ]]; then
    info "Fetching latest release..."
    version="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" \
      | grep '"tag_name"' | sed -E 's/.*"v?([^"]+)".*/\1/')"
    [[ -z "${version}" ]] && { error "Could not determine latest version."; exit 1; }
  fi
  echo "${version}"
}

download_binary() {
  local version="${1}" platform="${2}" install_dir="${3}"
  local url="https://github.com/${REPO}/releases/download/v${version}/ghost-${platform}"
  local duckdb_url="https://github.com/${REPO}/releases/download/v${version}/duckdb-${platform}.node"
  local dest="${install_dir}/ghost"

  info "Downloading ghost v${version} for ${platform}..."
  mkdir -p "${install_dir}" "${install_dir}/lib"
  curl -fsSL --progress-bar "${url}" -o "${dest}"
  chmod +x "${dest}"

  info "Downloading native module..."
  curl -fsSL "${duckdb_url}" -o "${install_dir}/lib/duckdb.node" 2>/dev/null || warn "duckdb.node download failed (non-fatal)"

  success "Downloaded to ${dest}"
}

verify_binary() {
  local bin="${1}/ghost"
  if ! "${bin}" --version &>/dev/null; then
    error "Binary failed to run. This may be an architecture mismatch."
    exit 1
  fi
  success "Verified: Ghost Cognitive v$("${bin}" --version)"
}

print_next_steps() {
  local install_dir="${1}"
  echo ""
  success "Ghost Cognitive installed!"
  echo ""
  if [[ ":${PATH}:" != *":${install_dir}:"* ]]; then
    warn "${install_dir} is not in your PATH."
    local shell_rc
    case "${SHELL}" in
      */zsh)  shell_rc="~/.zshrc" ;; */fish) shell_rc="~/.config/fish/config.fish" ;; *) shell_rc="~/.bashrc" ;;
    esac
    echo "  echo 'export PATH=\"${install_dir}:\$PATH\"' >> ${shell_rc}"
    echo "  source ${shell_rc}"
    echo ""
  fi
  echo "  Next steps:"
  echo ""
  echo "  1. Activate your license:"
  echo "     ghost activate <your-license-key>"
  echo ""
  echo "  2. Start the daemon:"
  echo "     ghost runtime start"
  echo ""
  echo "  3. Get a license key at:"
  echo "     https://ghost-cognitive.dev/subscribe"
  echo ""
}

main() {
  echo ""; info "Ghost Cognitive Installer"; echo ""
  local platform install_dir version
  platform="$(detect_platform)"
  install_dir="$(resolve_install_dir)"
  version="$(resolve_version "${VERSION}")"
  info "Platform: ${platform}"; info "Install:  ${install_dir}"; info "Version:  ${version}"; echo ""
  download_binary "${version}" "${platform}" "${install_dir}"
  verify_binary "${install_dir}"
  "${install_dir}/ghost" install --yes 2>&1
  print_next_steps "${install_dir}"
}

main "$@"
