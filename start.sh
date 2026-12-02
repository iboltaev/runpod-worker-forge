#!/usr/bin/env bash
set -e

echo "=== 1. STARTING FORGE ==="
export PYTHONUNBUFFERED=true
export HF_HOME="/workspace"

cd /workspace/stable-diffusion-webui-forge

python3 webui.py \
  --xformers \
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
  --ckpt /workspace/stable-diffusion-webui-forge/models/Stable-diffusion/juggernautXL.safetensors \
  --no-download-sd-model &

echo "=== 2. WAITING FOR PORT 3000 ==="
for i in {1..90}; do
  if curl -s http://127.0.0 > /dev/null; then
    echo "=== FORGE IS READY ==="
    break
  fi
  sleep 2
done

echo "=== 3. STARTING HANDLER ==="
python3 -u /rp_handler.py
