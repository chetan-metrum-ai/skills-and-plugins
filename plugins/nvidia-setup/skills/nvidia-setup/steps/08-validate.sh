#!/usr/bin/env bash
# Copyright (c) 2026 Metrum AI. Licensed under the Apache License 2.0.
# Step 8: Validate the installed NVIDIA stack on the host and in Docker.

set -euo pipefail

CUDA_TEST_IMAGE="${CUDA_TEST_IMAGE:-nvidia/cuda:13.5.1-base-ubuntu24.04}"
PYTORCH_IMAGE="${PYTORCH_IMAGE:-}"
FAIL=0

echo "=== Validating NVIDIA Stack ==="

echo "1. Driver (nvidia-smi):"
nvidia-smi || { echo "  FAIL: driver not loaded (reboot after Step 5?)"; exit 1; }

echo
echo "2. CUDA (nvcc):"
NVCC="$(command -v nvcc || true)"
[ -z "$NVCC" ] && [ -x /usr/local/cuda/bin/nvcc ] && NVCC=/usr/local/cuda/bin/nvcc
if [ -n "$NVCC" ]; then "$NVCC" --version | tail -2; else echo "  FAIL: nvcc not installed"; FAIL=1; fi

echo
echo "3. Services:"
for svc in nvidia-fabricmanager nvidia-persistenced; do
  state="$(systemctl is-active "$svc" 2>/dev/null || true)"
  echo "  - $svc: ${state:-not installed}"
done
if [ "$(lspci -d 10de: | grep -ci bridge || true)" -gt 0 ] \
  && [ "$(systemctl is-active nvidia-fabricmanager 2>/dev/null || true)" != "active" ]; then
  echo "  WARNING: NVIDIA PCI bridges (likely NVSwitch) found but nvidia-fabricmanager is not active"
fi

echo
echo "4. CUDA container smoke test (${CUDA_TEST_IMAGE}):"
if sudo docker run --rm --gpus all "${CUDA_TEST_IMAGE}" nvidia-smi -L; then
  echo "  [OK] containers see the GPUs"
else
  echo "  FAIL: container GPU access"
  FAIL=1
fi

echo
echo "5. Optional framework validation:"
if [ -n "${PYTORCH_IMAGE}" ]; then
  sudo docker run --rm --gpus all --entrypoint python3 "${PYTORCH_IMAGE}" \
    -c "import torch; assert torch.cuda.is_available(); print('CUDA OK, GPUs:', torch.cuda.device_count())" \
    || FAIL=1
else
  echo "  Skipped. Set PYTORCH_IMAGE to a CUDA-matched image for a framework-level check."
fi

echo
if [ "$FAIL" -ne 0 ]; then
  echo "=== Validation FAILED ==="
  exit 1
fi
echo "=== Validation passed ==="
