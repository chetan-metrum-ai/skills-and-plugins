#!/usr/bin/env bash
# Copyright (c) 2026 Metrum AI. Licensed under the Apache License 2.0.
# Step 7: Install NVIDIA Container Toolkit from its own repository and configure Docker.

set -euo pipefail

# Optional exact pin, e.g. NVIDIA_CONTAINER_TOOLKIT_VERSION=1.20.3-1; empty = latest.
NVIDIA_CONTAINER_TOOLKIT_VERSION="${NVIDIA_CONTAINER_TOOLKIT_VERSION:-}"
APT=(sudo DEBIAN_FRONTEND=noninteractive apt-get)
KEYRING=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg

echo "=== Configuring Docker for NVIDIA GPU ==="

if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: Docker is not installed."
  echo "Install Docker Engine from Docker's official APT repository (not Snap) first."
  exit 1
fi

echo "Adding NVIDIA Container Toolkit repository..."
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey \
  | sudo gpg --batch --yes --dearmor -o "$KEYRING"
curl -fsSL https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
  | sed "s#deb https://#deb [signed-by=${KEYRING}] https://#g" \
  | sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list >/dev/null

"${APT[@]}" update
PKGS=(nvidia-container-toolkit nvidia-container-toolkit-base libnvidia-container-tools libnvidia-container1)
if [ -n "${NVIDIA_CONTAINER_TOOLKIT_VERSION}" ]; then
  PKGS=("${PKGS[@]/%/=${NVIDIA_CONTAINER_TOOLKIT_VERSION}}")
fi
echo "Installing ${PKGS[*]}..."
"${APT[@]}" install -y "${PKGS[@]}"

echo "Configuring Docker runtime..."
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker

echo
echo "Docker runtimes:"
sudo docker info --format '{{json .Runtimes}}' | grep -o '"nvidia"' >/dev/null \
  && echo "  [OK] nvidia runtime registered" \
  || { echo "  ERROR: nvidia runtime not registered in Docker"; exit 1; }

echo "=== Docker configured ==="
