# NVIDIA Compatibility Notes

This reference captures the public guidance that informed the bundled workflow. Reconfirm on the official NVIDIA docs before changing a production host.

The bundled scripts in this repository target Ubuntu hosts, not generic Debian-family systems.

## Official docs to consult

- NVIDIA data center driver index:
  `https://docs.nvidia.com/datacenter/tesla/index.html`
- NVIDIA driver installation guide:
  `https://docs.nvidia.com/datacenter/tesla/driver-installation-guide/`
- CUDA forward compatibility:
  `https://docs.nvidia.com/deploy/cuda-compatibility/`
- CUDA Linux installation guide:
  `https://docs.nvidia.com/cuda/cuda-installation-guide-linux/`
- Container Toolkit install guide:
  `https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html`

## Current branch snapshot

Checked against NVIDIA sources on **December 17, 2026**:

- `https://download.nvidia.com/XFree86/Linux-x86_64/latest.txt` reports `620.73.04`.
- The driver installation guide (updated Nov 24, 2026) covers branch 620 on Ubuntu 22.04, 24.04 and 26.04.
- The CUDA repo for `ubuntu2404/x86_64` carries `nvidia-driver-pinning-` 570 to 620 and `cuda-toolkit-13-0` to `13-5`.
- CUDA Toolkit 13.5 Update 1 is the latest toolkit. Since CUDA 13.4 the Linux driver is no longer bundled with the toolkit.
- Container Toolkit latest release: `1.20.3` (Dec 14, 2026).

Implication:

- Default to `TARGET_DRIVER=620` (latest branch) with `TARGET_CUDA_PKG=13-5`. Sources disagree on whether 620 or 595 is the current production branch; pick per workload.
- Use an older branch (595, 580) when a workload or vendor image certifies it. CUDA 13.x applications run on any driver `>=580` under minor-version compatibility; newer toolkit features need the matching branch below.

## CUDA compatibility guidance

NVIDIA's compatibility guidance:

- CUDA 13.x minor-version compatibility requires `580+`
- CUDA 12.x minor-version compatibility requires `525+` and `<580`
- CUDA 11.x minor-version compatibility requires `450+` and `<525`

CUDA Toolkit and corresponding driver branch (CUDA 13.5 Update 1 release notes, Table 2):

| CUDA Toolkit | Driver branch |
|---|---|
| CUDA 13.5 | R620 |
| CUDA 13.4 | R615 |
| CUDA 13.3 | R610 |
| CUDA 13.2 | R595 |
| CUDA 13.1 | R590 |
| CUDA 13.0 | R580 |

Do not select the CUDA package independently from the driver branch.

## Kernel module guidance

From the NVIDIA driver installation guide:

- Proprietary kernel modules are required for older Maxwell, Pascal, and Volta GPUs.
- Open kernel modules are supported on Turing and newer GPUs.
- Starting with the 560 driver series, open kernel modules are the default and suggested installation.

Practical rule for this skill:

- Maxwell / Pascal / Volta: proprietary, and only up to branch R580 (`TARGET_DRIVER=580 USE_OPEN_MODULES=false`); R580 is the last branch supporting them
- From R615 the NVIDIA Ubuntu repo has no proprietary modules: `cuda-drivers` and `nvidia-dkms` depend on `nvidia-open` / `nvidia-dkms-open` (checked in the `ubuntu2404/x86_64` package index, Dec 2026)
- Turing and newer: prefer open unless the environment has a documented reason not to

## CUDA package guidance

The CUDA installation guide recommends `cuda-toolkit` meta packages for generic installs.

For pinned installs, distro repositories commonly expose versioned toolkit packages such as:

- `cuda-toolkit-13-5`
- `cuda-toolkit-13-4`
- `cuda-toolkit-13-3`
- `cuda-toolkit-13-2`
- `cuda-toolkit-13-1`
- `cuda-toolkit-13-0`

The bundled install script accepts `TARGET_CUDA_PKG` so you can pin the exact package line you researched. The default is `13-5`.

## Ubuntu driver package guidance

NVIDIA changed Ubuntu driver package naming for branch 590 and later; the CUDA repo also publishes branch 580 under the new scheme (pinning package plus unversioned `nvidia-open`, `cuda-drivers`, `nvidia-fabricmanager`), so the bundled scripts use it for every branch `580+`:

- Install `nvidia-driver-pinning-<branch>` to lock a branch such as `595`.
- Then install the unversioned package:
  - `nvidia-open` for Turing and newer GPUs using open kernel modules.
  - `cuda-drivers` for proprietary modules or legacy GPU families.
- Do not use old branch-suffixed package names such as `nvidia-open-595`. There is no `nvidia-fabricmanager-580` in the Ubuntu 24.04 repo.
- Branches older than 580 keep branch-suffixed names (`nvidia-open-<branch>`, `nvidia-driver-<branch>`, `nvidia-fabricmanager-<branch>`); the bundled scripts use them below 580.

Ubuntu 22.04, 24.04, and **26.04** are all supported platforms in the latest kernel module tables.

## NVSwitch and services

Use Fabric Manager only when the platform actually needs it. Common cases:

- PCIe-only single-GPU or multi-GPU hosts: usually no Fabric Manager
- HGX / NVSwitch systems: Fabric Manager is typically required
- NVL systems that explicitly require NVLSM: install `nvlsm` in addition to Fabric Manager

Match Fabric Manager to the selected driver branch:

- Use unversioned `nvidia-fabricmanager` with the branch pinning package already installed.
- GB200/GB300 NVL multi-node NVLink domains also need `nvidia-imex`; install and configure it per NVIDIA's IMEX guide (not automated here).
- NVSwitch devices appear in `lspci -d 10de:` as bridges; Step 1 uses that to set `NVSWITCH_PRESENT`.

## Container Toolkit guidance

The NVIDIA Container Toolkit is installed from its own repository (`stable/deb`), not from the CUDA repo. Step 7 sets up the key and apt source, installs the four packages, and runs `nvidia-ctk runtime configure --runtime=docker`.

Latest release as of December 2026: **1.20.3**. Pin it with `NVIDIA_CONTAINER_TOOLKIT_VERSION=1.20.3-1 ./07-docker.sh`.

## Validation image guidance

The skill defaults to a lightweight CUDA image:

```bash
CUDA_TEST_IMAGE="nvidia/cuda:13.5.1-base-ubuntu24.04"
```

If you want a framework-level validation, set `PYTORCH_IMAGE` to a current image that matches the host CUDA stack before running the validation step.
