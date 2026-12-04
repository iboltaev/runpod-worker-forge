#!/usr/bin/env bash
set -e

echo "=== 1. STARTING FORGE (FLUX.1 DEV) ==="
export PYTHONUNBUFFERED=true
export HF_HOME="/workspace"
export PYTHONPATH="/workspace/stable-diffusion-webui-forge:/workspace/stable-diffusion-webui-forge/repositories/huggingface_guess:${PYTHONPATH}"

cd /workspace/stable-diffusion-webui-forge

python3 launch.py \
  -f \
  --no-half-vae \
  --skip-python-version-check \
  --skip-torch-cuda-test \
  --skip-install \
  --opt-sdp-attention \
  --disable-safe-unpickle \
  --port 3000 \
  --api \
  --nowebui \
  --skip-version-check \
  --no-hashing \
  --ckpt /workspace/stable-diffusion-webui-forge/models/Stable-diffusion/flux1-dev-bnb-nf4-v2.safetensors \
  --no-download-sd-model &

echo "=== 2. WAITING FOR PORT 3000 ==="
API_LOCAL="http://127.0.0.1:3000"
for i in {1..120}; do
  if curl -s "${API_LOCAL}/sdapi/v1/sd-models" > /dev/null; then
    echo "=== FORGE IS READY ==="
    break
  fi
  sleep 2
done

echo "=== 3. STARTING HANDLER ==="
python3 -u /rp_handler.py
