#!/usr/bin/env bash
set -Eeuo pipefail

LAB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${LAB_ROOT}/build"
LAYER_DIR="${BUILD_DIR}/reportlab-layer/python"

rm -rf "${BUILD_DIR}/reportlab-layer" "${BUILD_DIR}/reportlab-layer.zip"
mkdir -p "${LAYER_DIR}"

python3 -m pip install   --requirement "${LAB_ROOT}/layers/dashboard/requirements.txt"   --target "${LAYER_DIR}"

(
  cd "${BUILD_DIR}/reportlab-layer"
  zip -qr "../reportlab-layer.zip" python
)

echo "Created ${BUILD_DIR}/reportlab-layer.zip"
