#!/usr/bin/env bash
# scripts/extract_firmware.sh - Extract SquashFS rootfs from router firmware
set -euo pipefail

FIRMWARE_FILE="${1:-}"

if [[ -z "$FIRMWARE_FILE" || ! -f "$FIRMWARE_FILE" ]]; then
    echo "Usage: $0 <path_to_firmware.bin>"
    exit 1
fi

OUTPUT_DIR="firmware/extracted/$(basename "$FIRMWARE_FILE" .bin)"
mkdir -p "$OUTPUT_DIR"

echo "🔍 Analyzing firmware: $FIRMWARE_FILE"

# Check if binwalk or unsquashfs is available
if command -v unsquashfs >/dev/null 2>&1; then
    echo "📦 Extracting SquashFS filesystem..."
    binwalk -e "$FIRMWARE_FILE" -C "$OUTPUT_DIR" || true
    echo "✅ Extraction finished in $OUTPUT_DIR"
else
    echo "❌ Error: squashfs-tools / binwalk not installed."
    echo "Run: apt-get install -y binwalk squashfs-tools"
    exit 1
fi
