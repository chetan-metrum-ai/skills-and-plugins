#!/usr/bin/env bash
# Copyright (c) 2026 Metrum AI. Licensed under the Apache License 2.0.
# Step 0: Pre-flight checks for Ubuntu GPU hosts.

set -euo pipefail

echo "=== Pre-flight System Checks ==="

if [ "$(uname -s)" != "Linux" ]; then
  echo "ERROR: This workflow only supports Linux hosts."
  exit 1
fi

if grep -qiE "(microsoft|wsl)" /proc/sys/kernel/osrelease 2>/dev/null; then
  echo "ERROR: WSL detected."
  echo "Install the NVIDIA driver on the Windows host instead of inside WSL."
  exit 1
fi

# shellcheck disable=SC1091
. /etc/os-release
if [ "${ID:-}" != "ubuntu" ]; then
  echo "ERROR: Unsupported distro: ${ID:-unknown}. This skill targets Ubuntu 22.04/24.04/26.04."
  exit 1
fi
case "${VERSION_ID:-}" in
  22.04|24.04|26.04) echo "[OK] Ubuntu ${VERSION_ID}" ;;
  *) echo "WARNING: Ubuntu ${VERSION_ID:-unknown} is not in NVIDIA's supported list (22.04/24.04/26.04)." ;;
esac

for tool in curl gpg lspci; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: $tool not found. Install it first: sudo apt-get install -y curl gnupg pciutils"
    exit 1
  fi
done

echo "[OK] Linux host: $(uname -r)"

if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi >/dev/null 2>&1; then
  echo "[OK] NVIDIA driver already loaded:"
  nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader
elif grep -qiE 'vga|3d|display' <<<"$(lspci -d 10de:)"; then
  echo "[OK] NVIDIA GPU detected via lspci:"
  lspci -d 10de: | grep -iE 'vga|3d|display'
else
  echo "ERROR: No NVIDIA GPU hardware detected on this system."
  exit 1
fi

# DKMS-built modules must be signed when Secure Boot is on; that needs an
# interactive MOK enrollment at the next boot console.
if command -v mokutil >/dev/null 2>&1 && grep -qi 'SecureBoot enabled' <<<"$(mokutil --sb-state 2>/dev/null)"; then
  echo "WARNING: Secure Boot is enabled. After Step 5, enroll the DKMS signing key"
  echo "         (Step 5 prints the mokutil command); enrollment needs console access at reboot."
fi

echo "=== Pre-flight checks passed ==="
