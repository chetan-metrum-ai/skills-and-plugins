#!/usr/bin/env bash
# Copyright (c) 2026 Metrum AI. Licensed under the Apache License 2.0.
# Step 1: Detect current NVIDIA GPU state and host details (read-only).

set -euo pipefail

echo "=== GPU Hardware ==="
lspci -d 10de: | grep -iE 'vga|3d|display' || echo "No NVIDIA GPU in lspci"

echo
echo "=== Driver (nvidia-smi) ==="
nvidia-smi 2>/dev/null || echo "nvidia-smi not available or driver not loaded"

echo
echo "=== CUDA compiler ==="
NVCC="$(command -v nvcc || true)"
[ -z "$NVCC" ] && [ -x /usr/local/cuda/bin/nvcc ] && NVCC=/usr/local/cuda/bin/nvcc
if [ -n "$NVCC" ]; then "$NVCC" --version | tail -2; else echo "nvcc not installed"; fi

echo
echo "=== Installed nvidia/cuda packages ==="
dpkg-query -W -f='${db:Status-Abbrev} ${Package} ${Version}\n' 2>/dev/null \
  | awk '$1 ~ /^ii/ && $2 ~ /(nvidia|cuda|nvlsm)/ {print $2, $3}' || true

echo
echo "=== NVSwitch ==="
# NVSwitch devices show up as NVIDIA PCI bridges, even before a driver is loaded.
NVSWITCH_COUNT="$(lspci -d 10de: | grep -ci bridge || true)"
if [ "${NVSWITCH_COUNT}" -gt 0 ]; then
  echo "NVSWITCH_PRESENT=true (${NVSWITCH_COUNT} NVIDIA PCI bridges, likely NVSwitch). Confirm with the platform docs; Fabric Manager is needed (Step 6)."
  echo "Set NEEDS_NVLSM=true only if the platform documentation requires NVLSM."
else
  echo "NVSWITCH_PRESENT=false"
fi

echo
echo "=== Host ==="
echo "Kernel: $(uname -r)"
. /etc/os-release && echo "OS: ${PRETTY_NAME}"
command -v mokutil >/dev/null 2>&1 && mokutil --sb-state 2>/dev/null || true
