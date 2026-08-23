# 🌐 Virtual Router Lab

A platform and automated toolkit for virtualizing, emulating, and running ARM & x86 router firmware (OpenWrt, GL.iNet, etc.) for **teaching, cybersecurity labs, and network experimentation**.

---

## 🎯 Objectives & Use Cases

* **Educational & Classroom Labs:** Provide students with hands-on access to real router firmware interfaces, UCI configuration, firewall mechanics, and routing protocols without requiring physical hardware.
* **ARM & MIPS Firmware Emulation:** Emulate ARM64 router architectures (like GL.iNet Flint/Flint 2/Slate) and standard OpenWrt environments using QEMU and containerized root filesystems.
* **Network & Security Testing:** Practice network segmentation, NAT, VPN tunnels (WireGuard, OpenVPN, Tailscale), firewall policies, and firmware reverse engineering.

---

## 🏗️ Architecture & Emulation Modes

```
                    ┌───────────────────────────────────────────┐
                    │            Virtual Router Lab             │
                    └─────────────────────┬─────────────────────┘
                                          │
            ┌─────────────────────────────┼─────────────────────────────┐
            ▼                             ▼                             ▼
  [ Mode 1: Docker / OCI ]      [ Mode 2: QEMU ARM64 ]        [ Mode 3: Native x86 ]
   Lightweight rootfs container   Full ARM64 virt machine       Standard OpenWrt VM
   Instant multi-student fleet    Full kernel & network stack   Hardware virtualization
```

| Mode | Technology | Best For | Resource Overhead |
| :--- | :--- | :--- | :--- |
| **1. Docker Container** | `qemu-user-static` + RootFS | Classroom fleets (20+ instances) | Very Low (~30MB RAM) |
| **2. QEMU ARM64 VM** | `qemu-system-aarch64` | Realistic ARM kernel & interface testing | Medium (~512MB RAM) |
| **3. x86 VM / KVM** | KVM / QEMU x86_64 | Standard high-throughput network labs | Low (~256MB RAM) |

---

## 🚀 Quick Start

### 1. Prerequisites
Ensure host dependencies are installed:
```bash
sudo apt-get update
sudo apt-get install -y qemu-system-arm qemu-user-static binfmt-support binwalk squashfs-tools docker.io
```

### 2. Extract Router Firmware
Extract the root filesystem from an ARM router `.bin` image:
```bash
./scripts/extract_firmware.sh path/to/glinet_firmware.bin
```

### 3. Launch via Docker (Multi-student mode)
```bash
./scripts/run_docker.sh
```

### 4. Launch Full QEMU ARM64 Virtual Machine
```bash
./scripts/run_qemu.sh
```

---

## 📂 Project Structure

```
virtual-router/
├── docs/                       # Guides and classroom lesson plans
│   ├── 01-getting-started.md   # Setup and installation instructions
│   └── 02-lab-exercises.md     # Ready-to-teach student lab assignments
├── firmware/                   # Directory for raw firmware and unpacked filesystems
├── docker/                     # Dockerfiles and container configurations
│   └── Dockerfile.rootfs       # Containerized router rootfs build
├── scripts/                    # Automation scripts
│   ├── extract_firmware.sh     # Firmware unpacker (SquashFS / binwalk)
│   ├── run_docker.sh           # Launch containerized router instance
│   └── run_qemu.sh             # Launch QEMU ARM64 system VM
├── configs/                    # Sample UCI and network configs
│   ├── network                 # Sample /etc/config/network
│   └── firewall                # Sample /etc/config/firewall
└── README.md
```

---

## 📜 License
MIT License. OpenWrt is licensed under GPLv2.
