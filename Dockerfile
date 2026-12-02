FROM runpod/pytorch:2.4.0-py3.11-cuda12.4.1-devel-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=on \
    SHELL=/bin/bash

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /

RUN apt-get update && apt-get install -y --no-install-recommends \
    fonts-dejavu-core rsync git jq moreutils aria2 wget curl \
    libglib2.0-0 libsm6 libgl1 libxrender1 libxext6 ffmpeg \
    libgoogle-perftools4 libtcmalloc-minimal4 procps python3-venv && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Создаем venv с доступом к уже установленному в образе PyTorch (--system-site-packages)
RUN python3 -m venv --system-site-packages /workspace/venv && \
    /workspace/venv/bin/pip install requests runpod huggingface_hub

# Ставим WebUI Forge и его зависимости
RUN git clone https://github.com /workspace/stable-diffusion-webui-forge && \
    cd /workspace/stable-diffusion-webui-forge && \
    /workspace/venv/bin/pip install -r requirements_versions.txt

# Скачиваем модели (Juggernaut XL + ControlNet OpenPose и Depth)
RUN mkdir -p /workspace/stable-diffusion-webui-forge/models/Stable-diffusion \
    && mkdir -p /workspace/stable-diffusion-webui-forge/models/ControlNet

RUN wget -q -O /workspace/stable-diffusion-webui-forge/models/Stable-diffusion/juggernautXL.safetensors \
    "https://huggingface.co"

RUN wget -q -O /workspace/stable-diffusion-webui-forge/models/ControlNet/openpose_xl.safetensors \
    "https://huggingface.co"

RUN wget -q -O /workspace/stable-diffusion-webui-forge/models/ControlNet/depth_xl.safetensors \
    "https://huggingface.co"

ENV IMAGE_VERSION=1.0.2 \
    MODEL_NAME="juggernautXL.safetensors"

COPY start.sh rp_handler.py ./
COPY schemas /schemas

RUN chmod +x /start.sh
ENTRYPOINT /start.sh
