#!/usr/bin/env bash
# Headless batch runner for Tencent Hunyuan3D-2.1 on an NVIDIA RTX PRO 6000 Linux spot VM.
#
# Usage (from repo root, detached over SSH):
#   nohup bash custom-assets/scripts/run_hunyuan21_headless.sh --hunyuan-dir ~/Hunyuan3D-2.1 --auto-push > hunyuan21.log 2>&1 &
#   tail -f hunyuan21.log
#
# Optional flags:
#   --hunyuan-dir PATH  Path to your existing Hunyuan3D-2.1 checkout (default: $HOME/Hunyuan3D-2.1)
#   --auto-push         Commit & push custom-assets/models-3d/ after vehicles and after weapons (spot-safe!)
#   --                  Forward extra args directly to generate_hunyuan21_assets.py (e.g. --only SuperCar)

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HUNYUAN_DIR="${HUNYUAN_DIR:-$HOME/Hunyuan3D-2.1}"
AUTO_PUSH=0
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --hunyuan-dir) HUNYUAN_DIR="$2"; shift 2 ;;
    --auto-push) AUTO_PUSH=1; shift ;;
    --) shift; EXTRA_ARGS+=("$@"); break ;;
    *) EXTRA_ARGS+=("$1"); shift ;;
  esac
done

export DEBIAN_FRONTEND=noninteractive
export PYOPENGL_PLATFORM=egl
export MPLBACKEND=Agg
export PYTORCH_CUDA_ALLOC_CONF="expandable_segments:True"
export PYTHONUNBUFFERED=1

push_checkpoint() {
  local label="$1"
  if [[ "$AUTO_PUSH" -ne 1 ]]; then
    return 0
  fi
  cd "$REPO_ROOT"
  git add -- custom-assets/models-3d/vehicles/*.glb custom-assets/models-3d/weapons/*.glb 2>/dev/null || true
  if ! git diff --cached --quiet; then
    git commit -m "Add Hunyuan3D-2.1 GLB assets ($label)"
    git pull --rebase origin main || true
    git push origin main
  fi
}

cd "$REPO_ROOT"
echo "=== Running headless Hunyuan3D-2.1 batch from $REPO_ROOT (checkout: $HUNYUAN_DIR) ==="

if [[ "${#EXTRA_ARGS[@]}" -gt 0 ]]; then
  python custom-assets/scripts/generate_hunyuan21_assets.py \
    --hunyuan-dir "$HUNYUAN_DIR" \
    "${EXTRA_ARGS[@]}"
  push_checkpoint "custom batch"
else
  # Two-stage spot-safe run: 7 hero vehicles first, checkpoint push, then 16 weapons.
  python custom-assets/scripts/generate_hunyuan21_assets.py \
    --hunyuan-dir "$HUNYUAN_DIR" \
    --category vehicles
  push_checkpoint "7 vehicles"

  python custom-assets/scripts/generate_hunyuan21_assets.py \
    --hunyuan-dir "$HUNYUAN_DIR" \
    --category weapons
  push_checkpoint "16 weapons"
fi

echo "=== Headless Hunyuan3D-2.1 run complete ==="
