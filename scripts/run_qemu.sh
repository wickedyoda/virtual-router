#!/usr/bin/env bash
# scripts/run_qemu.sh - Boot full QEMU ARM64 Virtual Router Machine
set -euo pipefail

MEMORY="${MEMORY:-1024}"
CPUS="${CPUS:-2}"
HTTP_HOST_PORT="${HTTP_HOST_PORT:-8080}"
SSH_HOST_PORT="${SSH_HOST_PORT:-2222}"
DISK_IMAGE="${1:-firmware/router-arm64.qcow2}"

echo "🚀 Starting QEMU aarch64 Virtual Router..."
echo "   RAM: ${MEMORY}MB | CPUs: ${CPUS}"
echo "   Web UI forwarded to: http://localhost:${HTTP_HOST_PORT}"
echo "   SSH forwarded to:    localhost:${SSH_HOST_PORT}"

if [[ ! -f "$DISK_IMAGE" ]]; then
    echo "⚠️ Warning: Disk image $DISK_IMAGE not found."
    echo "Please prepare a disk image or provide the path: $0 <image.qcow2>"
    exit 1
fi

qemu-system-aarch64 \
  -M virt \
  -cpu cortex-a53 \
  -smp "$CPUS" \
  -m "$MEMORY" \
  -nographic \
  -drive file="$DISK_IMAGE",if=virtio,format=qcow2 \
  -netdev user,id=wan,hostfwd=tcp::${HTTP_HOST_PORT}-:80,hostfwd=tcp::${SSH_HOST_PORT}-:22 -device virtio-net-pci,netdev=wan \
  -netdev tap,id=lan,ifname=tap0,script=no -device virtio-net-pci,netdev=lan
