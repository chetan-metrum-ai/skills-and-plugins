#!/usr/bin/env bash
# Copyright (c) 2026 Metrum AI. Licensed under the Apache License 2.0.
# Step 4: Remove old NVIDIA and CUDA packages before a clean reinstall.

set -euo pipefail

PKG_REGEX='^(nvidia-|libnvidia-|cuda-|libcuda|libnccl|libcudnn|nvlsm$|libxnvctrl|xserver-xorg-video-nvidia|linux-(modules|objects|signatures)-nvidia-)'

echo "=== Removing Old NVIDIA/CUDA Packages ==="

echo "Stopping NVIDIA services if present..."
for svc in nvidia-fabricmanager nvidia-imex nvlsm nvidia-persistenced nvidia-dcgm; do
  sudo systemctl stop "$svc" 2>/dev/null || true
done

# Purge exactly the installed packages; apt aborts the whole command when any
# named pattern matches nothing, so globs of possibly-absent names are unsafe.
mapfile -t PKGS < <(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' \
  | awk '$1 ~ /^[ih]i/ {print $2}' | grep -E "$PKG_REGEX" || true)

if [ "${#PKGS[@]}" -gt 0 ]; then
  echo "Purging ${#PKGS[@]} packages:"
  printf '  %s\n' "${PKGS[@]}"
  sudo apt-mark unhold "${PKGS[@]}" >/dev/null 2>&1 || true
  sudo DEBIAN_FRONTEND=noninteractive apt-get purge -y "${PKGS[@]}"
  sudo DEBIAN_FRONTEND=noninteractive apt-get autoremove -y --purge
else
  echo "No NVIDIA/CUDA packages installed."
fi

echo "Removing NVIDIA apt sources..."
sudo rm -f /etc/apt/sources.list.d/cuda*.list /etc/apt/sources.list.d/cuda*.sources \
  /etc/apt/sources.list.d/nvidia*.list /etc/apt/sources.list.d/nvidia*.sources
sudo apt-get update

echo
echo "Remaining nvidia/cuda packages:"
dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' | awk '$1 ~ /^[ih]i/ {print $2}' \
  | grep -E "$PKG_REGEX" || echo "Clean - no packages remaining"

echo "=== Removal complete (reboot before installing a different branch) ==="
