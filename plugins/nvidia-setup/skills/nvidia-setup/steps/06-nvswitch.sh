#!/usr/bin/env bash
# Copyright (c) 2026 Metrum AI. Licensed under the Apache License 2.0.
# Step 6: Install NVSwitch services (Fabric Manager, optionally NVLSM) when present.

set -euo pipefail

TARGET_DRIVER="${TARGET_DRIVER:-620}"
NVSWITCH_PRESENT="${NVSWITCH_PRESENT:-false}"
NEEDS_NVLSM="${NEEDS_NVLSM:-false}"
APT=(sudo DEBIAN_FRONTEND=noninteractive apt-get)

if [ "${NVSWITCH_PRESENT}" != "true" ]; then
  echo "=== NVSwitch not present (NVSWITCH_PRESENT=false), skipping Step 6 ==="
  exit 0
fi

echo "=== Installing NVSwitch Services (NVLSM: ${NEEDS_NVLSM}) ==="

if [ "${TARGET_DRIVER}" -ge 580 ]; then
  # The branch pinning package from Step 5 selects the matching Fabric Manager version.
  "${APT[@]}" install -y nvidia-fabricmanager
else
  "${APT[@]}" install -y "nvidia-fabricmanager-${TARGET_DRIVER}"
fi
if [ "${NEEDS_NVLSM}" = "true" ]; then
  "${APT[@]}" install -y nvlsm
fi

sudo systemctl enable --now nvidia-fabricmanager

echo
systemctl status nvidia-fabricmanager --no-pager || true

echo "=== NVSwitch services installed ==="
