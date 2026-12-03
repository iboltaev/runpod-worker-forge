FROM runpod/pytorch:2.2.0-py3.10-cuda12.1.1-devel-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=on \
    SHELL=/bin/bash

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /

RUN apt-get update && apt-get install -y --no-install-recommends \
    fonts-dejavu-core rsync git jq moreutils aria2 wget curl \
    libglib2.0-0 libsm6 libgl1 libxrender1 libxext6 ffmpeg \
    libgoogle-perftools4 libtcmalloc-minimal4 procps && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

RUN pip install --upgrade pip && \
    pip install requests runpod huggingface_hub joblib scikit-learn scipy

RUN GH="https://github.com" && \
    git clone "${GH}/lllyasviel/stable-diffusion-webui-forge.git" /workspace/stable-diffusion-webui-forge && \
    cd /workspace/stable-diffusion-webui-forge && \
    pip install -r requirements_versions.txt

# Установка ADetailer с жесткой фиксацией совместимых версий numpy и opencv
RUN GH="https://github.com" && \
    git clone "${GH}/Bing-su/adetailer.git" /workspace/stable-diffusion-webui-forge/extensions/adetailer && \
    pip install ultralytics --no-deps && \
    pip install ultralytics-thop py-cpuinfo psutil pyyaml tqdm requests matplotlib pandas seaborn && \
    pip install --force-reinstall "numpy==1.26.4" "opencv-python-headless==4.9.0.80"

RUN mkdir -p /workspace/stable-diffusion-webui-forge/models/Stable-diffusion \
    && mkdir -p /workspace/stable-diffusion-webui-forge/models/ControlNet \
    && mkdir -p /workspace/stable-diffusion-webui-forge/models/adetailer

# Чекпоинт + облегченные ControlNet Canny/Depth (по 700 МБ) + модель лица ADetailer
RUN HF="https://huggingface.co" && \
    wget -q -O /workspace/stable-diffusion-webui-forge/models/Stable-diffusion/juggernautXL.safetensors \
    "${HF}/RunDiffusion/Juggernaut-XL-v9/resolve/main/Juggernaut-XL_v9_RunDiffusionPhoto_v2.safetensors" && \
    wget -q -O /workspace/stable-diffusion-webui-forge/models/ControlNet/canny_xl.safetensors \
    "${HF}/lllyasviel/sd_control_collection/resolve/main/sai_xl_canny_256lora.safetensors" && \
    wget -q -O /workspace/stable-diffusion-webui-forge/models/ControlNet/depth_xl.safetensors \
    "${HF}/lllyasviel/sd_control_collection/resolve/main/sai_xl_depth_256lora.safetensors" && \
    wget -q -O /workspace/stable-diffusion-webui-forge/models/adetailer/face_yolov8n.pt \
    "${HF}/Bingsu/adetailer/resolve/main/face_yolov8n.pt"

RUN mkdir -p /workspace/stable-diffusion-webui-forge/repositories && \
    GH="https://github.com" && \
    git clone "${GH}/lllyasviel/huggingface_guess.git" /workspace/stable-diffusion-webui-forge/repositories/huggingface_guess

RUN pip install "setuptools<70.0.0" wheel && \
    GH="https://github.com" && \
    pip install --no-build-isolation "${GH}/openai/CLIP/archive/d50d76daa670286dd6cacf3bcd80b5e4823fc8e1.zip" && \
    pip install open-clip-torch && \
    pip install --force-reinstall "numpy==1.26.4"

# Прогрев Forge
RUN cd /workspace/stable-diffusion-webui-forge && \
    PYTHONPATH="/workspace/stable-diffusion-webui-forge:/workspace/stable-diffusion-webui-forge/repositories/huggingface_guess" \
    python3 launch.py --exit --use-cpu all --skip-torch-cuda-test --skip-version-check --no-download-sd-model

ENV IMAGE_VERSION=2.1.0 \
    MODEL_NAME="juggernautXL.safetensors"

COPY start.sh rp_handler.py ./
COPY schemas /schemas

RUN sed -i 's/\r$//' /start.sh /rp_handler.py && chmod +x /start.sh
ENTRYPOINT ["/start.sh"]
