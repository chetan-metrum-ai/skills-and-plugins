---
name: nvidia-setup
description: Use this skill when installing or repairing NVIDIA GPU drivers, CUDA, Fabric Manager, or Docker GPU runtime on Ubuntu Linux servers. Trigger when the user asks to set up a GPU host, clean up an old NVIDIA stack, prepare a server for CUDA or vLLM workloads, or validate that containers can see GPUs.
---

# NVIDIA GPU Driver + CUDA Setup

Bare-metal or VM Ubuntu hosts that own NVIDIA GPUs. Do **not** use for WSL2, macOS, Windows, non-Ubuntu distros, or containers that do not own the host GPU stack.

Announce at start: `I'm using the nvidia-setup skill to configure the NVIDIA software stack.`

## Workflow

Run the bundled scripts in order. Prefer step-by-step over jumping to install.

```bash
cd /path/to/nvidia-setup/steps
./00-preflight.sh
./01-detect-gpu.sh
```

| Step | Script | Action |
| --- | --- | --- |
| 0 | `00-preflight.sh` | Verify Ubuntu (not WSL), tools, GPU present; warn on Secure Boot |
| 1 | `01-detect-gpu.sh` | Read-only: GPU model, driver, CUDA, packages, NVSwitch (prints `NVSWITCH_PRESENT`) |
| 2 | (research) | Reconfirm current driver/CUDA guidance against official NVIDIA docs |
| 3 | (confirm) | State `TARGET_*` values and reasoning before any install |
| 4 | `04-remove-old.sh` | Purge installed NVIDIA/CUDA packages when switching branches or cleaning a broken stack; reboot after |
| 5 | `05-install-driver.sh` | Kernel headers, CUDA repo, branch pin, driver, CUDA toolkit; **reboot required** |
| 6 | `06-nvswitch.sh` | Fabric Manager / NVLSM only when topology shows NVSwitch |
| 7 | `07-docker.sh` | Install Container Toolkit from NVIDIA's own repo and configure Docker |
| 8 | `08-validate.sh` | Host `nvidia-smi`, `nvcc`, services, container smoke test; exits non-zero on failure |

## Defaults (confirm before install)

```bash
TARGET_DRIVER=620          # latest branch (CUDA 13.5). CUDA 13.x needs >= 580. Maxwell/Pascal/Volta: 580
TARGET_CUDA_PKG=13-5
USE_OPEN_MODULES=true      # Turing and newer. false = proprietary, only on branches <= 610
NVSWITCH_PRESENT=false     # from Step 1 output
NEEDS_NVLSM=false          # only when the platform docs require NVLSM
NVIDIA_CONTAINER_TOOLKIT_VERSION=""   # empty = latest; e.g. 1.20.3-1 to pin
CUDA_TEST_IMAGE="nvidia/cuda:13.5.1-base-ubuntu24.04"
PYTORCH_IMAGE=""
```

- Branches `580+` use `nvidia-driver-pinning-<branch>` + unversioned `nvidia-open` / `cuda-drivers` / `nvidia-fabricmanager`. Do not use branch-suffixed names like `nvidia-open-595`. Older branches keep suffixed names (`nvidia-open-570`).
- From R615, the NVIDIA repo ships only open kernel modules (`cuda-drivers` and `nvidia-dkms` depend on the open packages).
- Pass the `TARGET_*` values as environment variables to the step scripts (e.g. `TARGET_DRIVER=580 ./05-install-driver.sh`); the scripts call `sudo` themselves.
- With Secure Boot on, Step 5 prints the `mokutil --import` command; enrolling the key needs console access at the next reboot.
- Do not treat the snapshot in this skill as fixed truth — reconfirm against official docs for the detected GPU family and intended CUDA version.

## Reference

- `references/compatibility.md` — Current branch snapshot, CUDA compatibility matrix, package naming, Container Toolkit, and GPU-family guidance
- Official docs: [Driver Installation Guide](https://docs.nvidia.com/datacenter/tesla/driver-installation-guide/), [CUDA Release Notes](https://docs.nvidia.com/cuda/cuda-toolkit-release-notes/), [CUDA Compatibility](https://docs.nvidia.com/deploy/cuda-compatibility/), [Unix Drivers](https://www.nvidia.com/en-us/drivers/unix/)
