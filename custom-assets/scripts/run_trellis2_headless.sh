#!/usr/bin/env bash
# Headless batch runner for Microsoft TRELLIS.2 on an NVIDIA Blackwell (RTX PRO 6000) Linux spot VM.
#
# Usage (inside tmux or nohup over SSH, from repo root):
#   export HF_TOKEN="hf_..."
#   bash custom-assets/scripts/run_trellis2_headless.sh
#
# Optional flags:
#   --setup             Clone/build TRELLIS.2 + CUDA 12.8 Blackwell (sm_120) extensions into $TRELLIS_DIR
#   --auto-push         Commit & push custom-assets/models-3d/ after vehicles and after weapons (spot-safe!)
#   --trellis-dir PATH  Path to TRELLIS.2 checkout (default: $HOME/TRELLIS.2)
#   --                  Everything after -- is forwarded to generate_trellis2_assets.py
#
# Example (first run on fresh RTX PRO 6000 spot VM, detached):
#   export HF_TOKEN="hf_..."
#   nohup bash custom-assets/scripts/run_trellis2_headless.sh --setup --auto-push > trellis2.log 2>&1 &
#   tail -f trellis2.log

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TRELLIS_DIR="${TRELLIS_DIR:-$HOME/TRELLIS.2}"
DO_SETUP=0
AUTO_PUSH=0
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --setup) DO_SETUP=1; shift ;;
    --auto-push) AUTO_PUSH=1; shift ;;
    --trellis-dir) TRELLIS_DIR="$2"; shift 2 ;;
    --) shift; EXTRA_ARGS+=("$@"); break ;;
    *) EXTRA_ARGS+=("$1"); shift ;;
  esac
done

# Headless + Blackwell (sm_120) environment
export DEBIAN_FRONTEND=noninteractive
export PYOPENGL_PLATFORM=egl
export MPLBACKEND=Agg
export OPENCV_IO_ENABLE_OPENEXR=1
export PYTORCH_CUDA_ALLOC_CONF="expandable_segments:True"
export TORCH_CUDA_ARCH_LIST="${TORCH_CUDA_ARCH_LIST:-12.0}"
export PYTHONUNBUFFERED=1

if [[ -z "${HF_TOKEN:-}" && ! -f "$HOME/.cache/huggingface/token" ]]; then
  echo "WARN: HF_TOKEN is unset and no cached HF token found. Gated TRELLIS.2 weights (DINOv3/RMBG) may fail." >&2
fi

if [[ "$DO_SETUP" -eq 1 ]]; then
  echo "=== [1/2] Installing headless EGL/OpenGL libs + TRELLIS.2 (sm_120 / CUDA 12.8+) ==="
  if command -v apt-get >/dev/null 2>&1 && [[ "$(id -u)" -eq 0 ]]; then
    apt-get update -qq
    apt-get install -y -qq libegl1 libgl1 libglib2.0-0 libgomp1 git ninja-build >/dev/null
  fi
  if [[ ! -d "$TRELLIS_DIR/.git" ]]; then
    git clone --recursive https://github.com/microsoft/TRELLIS.2.git "$TRELLIS_DIR"
  fi
  # IMPORTANT: Do NOT run setup.sh --new-env on Blackwell; keep the VM's PyTorch 2.7+/2.8+cu128 env!
  python -c "import torch; assert torch.cuda.is_available(), 'No CUDA'; print('PyTorch:', torch.__version__, 'CUDA:', torch.version.cuda, 'GPU:', torch.cuda.get_device_name(0))"
  (
    cd "$TRELLIS_DIR"
    bash setup.sh --basic --nvdiffrast --nvdiffrec --cumesh --o-voxel --flexgemm
  )
fi

push_checkpoint() {
  local label="$1"
  if [[ "$AUTO_PUSH" -ne 1 ]]; then
    return 0
  fi
  cd "$REPO_ROOT"
  git add -- custom-assets/models-3d/vehicles/*.glb custom-assets/models-3d/weapons/*.glb 2>/dev/null || true
  if ! git diff --cached --quiet; then
    git commit -m "Add TRELLIS.2 GLB assets ($label)"
    git pull --rebase origin main || true
    git push origin main
  fi
}

cd "$REPO_ROOT"
echo "=== Running headless TRELLIS.2 batch from $REPO_ROOT ==="

if [[ "${#EXTRA_ARGS[@]}" -gt 0 ]]; then
  python custom-assets/scripts/generate_trellis2_assets.py \
    --trellis-dir "$TRELLIS_DIR" \
    "${EXTRA_ARGS[@]}"
  push_checkpoint "custom batch"
else
  # Two-stage spot-safe run: 7 hero vehicles first, checkpoint push, then 16 weapons.
  python custom-assets/scripts/generate_trellis2_assets.py \
    --trellis-dir "$TRELLIS_DIR" \
    --category vehicles
  push_checkpoint "7 vehicles"

  python custom-assets/scripts/generate_trellis2_assets.py \
    --trellis-dir "$TRELLIS_DIR" \
    --category weapons
  push_checkpoint "16 weapons"
fi

echo "=== Headless TRELLIS.2 run complete ==="
