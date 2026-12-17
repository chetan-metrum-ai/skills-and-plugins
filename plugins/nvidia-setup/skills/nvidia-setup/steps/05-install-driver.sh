#!/usr/bin/env bash
# Copyright (c) 2026 Metrum AI. Licensed under the Apache License 2.0.
# Step 5: Install a pinned NVIDIA driver branch and CUDA toolkit from NVIDIA's repo.

set -euo pipefail

TARGET_DRIVER="${TARGET_DRIVER:-620}"
TARGET_CUDA_PKG="${TARGET_CUDA_PKG:-13-5}"
USE_OPEN_MODULES="${USE_OPEN_MODULES:-true}"
export DEBIAN_FRONTEND=noninteractive
APT=(sudo DEBIAN_FRONTEND=noninteractive apt-get)

echo "=== Installing Driver + CUDA ==="
echo "Driver branch: ${TARGET_DRIVER}  CUDA toolkit: ${TARGET_CUDA_PKG}  Open modules: ${USE_OPEN_MODULES}"

if ! [ "${TARGET_DRIVER}" -gt 0 ] 2>/dev/null; then
  echo "ERROR: TARGET_DRIVER must be a branch number such as 620 or 580."
  exit 1
fi
if [ "${USE_OPEN_MODULES}" != "true" ] && [ "${TARGET_DRIVER}" -ge 615 ]; then
  echo "ERROR: R615 and later ship only open kernel modules (cuda-drivers depends on nvidia-open)."
  echo "       For proprietary modules use TARGET_DRIVER<=610; Maxwell/Pascal/Volta GPUs need TARGET_DRIVER=580."
  exit 1
fi
if [ "${TARGET_DRIVER}" -lt 580 ] && [ "${TARGET_CUDA_PKG%%-*}" -ge 13 ] 2>/dev/null; then
  echo "WARNING: CUDA 13.x needs driver R580 or later; R${TARGET_DRIVER} will not run CUDA ${TARGET_CUDA_PKG} code."
fi

# shellcheck disable=SC1091
. /etc/os-release
if [ "${ID:-}" != "ubuntu" ]; then
  echo "ERROR: Unsupported distro: ${ID:-unknown}"
  exit 1
fi
REPO="ubuntu$(printf '%s' "${VERSION_ID}" | tr -d '.')"
case "$(dpkg --print-architecture)" in
  amd64) REPO_ARCH=x86_64 ;;
  arm64) REPO_ARCH=sbsa ;;
  *) echo "ERROR: unsupported architecture $(dpkg --print-architecture)"; exit 1 ;;
esac
echo "Repository: ${REPO}/${REPO_ARCH}"

echo "Installing kernel headers for $(uname -r)..."
"${APT[@]}" update
"${APT[@]}" install -y "linux-headers-$(uname -r)"

echo "Adding NVIDIA CUDA repository..."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fsSL -o "$TMP/cuda-keyring.deb" \
  "https://developer.download.nvidia.com/compute/cuda/repos/${REPO}/${REPO_ARCH}/cuda-keyring_1.1-1_all.deb"
sudo dpkg -i "$TMP/cuda-keyring.deb"
"${APT[@]}" update

if [ "${TARGET_DRIVER}" -ge 580 ]; then
  # Branches 580+ use a pinning package plus unversioned driver packages.
  echo "Pinning driver branch ${TARGET_DRIVER}..."
  "${APT[@]}" install -y --purge "nvidia-driver-pinning-${TARGET_DRIVER}"
  if [ "${USE_OPEN_MODULES}" = "true" ]; then
    "${APT[@]}" install -y nvidia-open
  else
    "${APT[@]}" install -y cuda-drivers
  fi
else
  # Older branches use branch-suffixed package names.
  if [ "${USE_OPEN_MODULES}" = "true" ]; then
    "${APT[@]}" install -y "nvidia-open-${TARGET_DRIVER}"
  else
    "${APT[@]}" install -y "nvidia-driver-${TARGET_DRIVER}"
  fi
fi

echo "Installing CUDA toolkit cuda-toolkit-${TARGET_CUDA_PKG}..."
"${APT[@]}" install -y "cuda-toolkit-${TARGET_CUDA_PKG}"

# Non-interactive installs skip the MOK password prompt, so a Secure Boot host
# needs the DKMS signing key enrolled by hand before the module will load.
MOK=/var/lib/shim-signed/mok/MOK.der
if command -v mokutil >/dev/null 2>&1 && grep -qi 'SecureBoot enabled' <<<"$(mokutil --sb-state 2>/dev/null)" \
  && [ -f "$MOK" ] && ! grep -qi 'already enrolled' <<<"$(mokutil --test-key "$MOK" 2>/dev/null)"; then
  echo
  echo ">>> SECURE BOOT: enroll the module signing key before rebooting <<<"
  echo "    sudo mokutil --import $MOK      # choose a one-time password"
  echo "    Then reboot and, at the blue MOK Manager console, choose Enroll MOK and enter that password."
fi

echo
echo ">>> REBOOT REQUIRED - continue from Step 6 after reboot <<<"
echo "After reboot, verify with: nvidia-smi"
echo "nvcc is at /usr/local/cuda/bin/nvcc; add /usr/local/cuda/bin to PATH for interactive use."
