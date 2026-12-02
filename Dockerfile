FROM nvidia/cuda:12.1.1-cudnn8-devel-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=on \
    SHELL=/bin/bash

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

WORKDIR /

# Upgrade apt packages and install required dependencies
RUN apt update && \
    apt upgrade -y && \
    apt install -y \
      python3-dev \
      python3-pip \
      fonts-dejavu-core \
      rsync \
      git \
      jq \
      moreutils \
      aria2 \
      wget \
      curl \
      libglib2.0-0 \
      libsm6 \
      libgl1 \
      libxrender1 \
      libxext6 \
      ffmpeg \
      libgoogle-perftools4 \
      libtcmalloc-minimal4 \
      procps && \
    apt-get autoremove -y && \
    rm -rf /var/lib/apt/lists/* && \
    apt-get clean -y

# Set Python
RUN ln -s /usr/bin/python3.10 /usr/bin/python

# Install Worker dependencies
RUN pip install requests runpod huggingface_hub

# Set Docker image version
ENV IMAGE_VERSION=1.0.2

# Add RunPod Handler and Docker container start script
COPY start.sh rp_handler.py ./
COPY schemas /schemas

# 1. Создаем виртуальное окружение /workspace/venv, которое ищет start.sh, и ставим PyTorch
RUN python3 -m venv /workspace/venv && \
    /workspace/venv/bin/pip install --upgrade pip && \
    /workspace/venv/bin/pip install torch torchvision torchaudio --index-url https://pytorch.org

# 2. Устанавливаем WebUI Forge и его зависимости внутрь этого venv
RUN git clone https://github.com /workspace/stable-diffusion-webui-forge && \
    cd /workspace/stable-diffusion-webui-forge && \
    /workspace/venv/bin/pip install -r requirements_versions.txt

# 3. Скачиваем модели для SDXL + ControlNet (поза и глубина)
RUN mkdir -p /workspace/stable-diffusion-webui-forge/models/Stable-diffusion \
    && mkdir -p /workspace/stable-diffusion-webui-forge/models/ControlNet

RUN wget -q --show-progress -O /workspace/stable-diffusion-webui-forge/models/Stable-diffusion/juggernautXL.safetensors \
    "https://huggingface.co"

RUN wget -q --show-progress -O /workspace/stable-diffusion-webui-forge/models/ControlNet/openpose_xl.safetensors \
    "https://huggingface.co"

RUN wget -q --show-progress -O /workspace/stable-diffusion-webui-forge/models/ControlNet/depth_xl.safetensors \
    "https://huggingface.co"

ENV MODEL_NAME="juggernautXL.safetensors"


# Start the container
RUN chmod +x /start.sh
ENTRYPOINT /start.sh
