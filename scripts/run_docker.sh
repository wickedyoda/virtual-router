#!/usr/bin/env bash
# scripts/run_docker.sh - Run unpacked ARM rootfs in Docker container
set -euo pipefail

IMAGE_NAME="${1:-virtual-router:arm64}"
CONTAINER_NAME="${2:-router-lab-01}"
HTTP_PORT="${3:-8080}"

echo "🚀 Launching $CONTAINER_NAME on port $HTTP_PORT..."

docker run -d \
  --name "$CONTAINER_NAME" \
  --privileged \
  --cap-add=NET_ADMIN \
  -p "${HTTP_PORT}:80" \
  "$IMAGE_NAME" /sbin/init 2>/dev/null || \
docker run -d \
  --name "$CONTAINER_NAME" \
  --privileged \
  --cap-add=NET_ADMIN \
  -p "${HTTP_PORT}:80" \
  "$IMAGE_NAME" /bin/sh

echo "✅ Container $CONTAINER_NAME is running."
echo "🌐 Access Web UI: http://localhost:$HTTP_PORT"
echo "💻 Access Shell:  docker exec -it $CONTAINER_NAME /bin/sh"
