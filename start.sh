#!/usr/bin/env bash

echo "Worker Initiated"
echo "Docker image version: ${IMAGE_VERSION}"

mkdir -p /workspace/logs

if [ -f "/workspace/venv/bin/activate" ]; then
    echo "Starting Stable Diffusion WebUI Forge API"
    source /workspace/venv/bin/activate
    TCMALLOC="$(ldconfig -p | grep -Po "libtcmalloc.so.\d" | head -n 1)"
    export LD_PRELOAD="${TCMALLOC}"
    export PYTHONUNBUFFERED=true
    export HF_HOME="/workspace"
    python3 /workspace/stable-diffusion-webui-forge/webui.py \
      --xformers \
      --no-half-vae \
      --skip-python-version-check \
      --skip-torch-cuda-test \
      --lowram \
      --opt-sdp-attention \
      --disable-safe-unpickle \
      --port 3000 \
      --api \
      --nowebui \
      --skip-version-check \
      --no-hashing \
      --ckpt /workspace/stable-diffusion-webui-forge/models/Stable-diffusion/juggernautXL.safetensors \
      --no-download-sd-model &
    deactivate
else
    echo "ERROR: The Python Virtual Environment (/workspace/venv/bin/activate) could not be activated"
    exit 1
fi

echo "Starting RunPod Handler"
python3 -u /rp_handler.py
