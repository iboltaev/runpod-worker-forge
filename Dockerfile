FROM runpod/pytorch:2.2.0-py3.10-cuda12.1.1-devel-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=on \
    PIP_CONSTRAINT=/etc/pip-constraints.txt \
    SHELL=/bin/bash

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
WORKDIR /

RUN printf "numpy<2.0.0\nbitsandbytes==0.44.1\n" > /etc/pip-constraints.txt

RUN apt-get update && apt-get install -y --no-install-recommends \
    fonts-dejavu-core rsync git jq moreutils aria2 wget curl \
    libglib2.0-0 libsm6 libgl1 libxrender1 libxext6 ffmpeg \
    libgoogle-perftools4 libtcmalloc-minimal4 procps && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

RUN pip install --upgrade pip && \
    pip install requests runpod huggingface_hub joblib einops "bitsandbytes==0.44.1"

RUN GH="https://github.com" && \
    git clone "${GH}/lllyasviel/stable-diffusion-webui-forge.git" /workspace/stable-diffusion-webui-forge && \
    cd /workspace/stable-diffusion-webui-forge && \
    pip install -r requirements_versions.txt

RUN mkdir -p /workspace/stable-diffusion-webui-forge/models/Stable-diffusion \
    && mkdir -p /workspace/stable-diffusion-webui-forge/models/ControlNet \
    && mkdir -p /workspace/stable-diffusion-webui-forge/models/adetailer \
    && mkdir -p /workspace/stable-diffusion-webui-forge/models/ControlNetPreprocessor/depth_anything_v2 \
    && mkdir -p /workspace/florence2

# --- Загрузка Flux, ControlNet Depth (JasperAI), препроцессора DepthAnythingV2 и Florence-2 ---
RUN HF="https://huggingface.co" && \
    wget -q -O /workspace/stable-diffusion-webui-forge/models/Stable-diffusion/flux1-dev-bnb-nf4-v2.safetensors \
    "${HF}/lllyasviel/flux1-dev-bnb-nf4/resolve/main/flux1-dev-bnb-nf4-v2.safetensors" && \
    wget -q -O /workspace/stable-diffusion-webui-forge/models/ControlNet/flux1-dev-controlnet-depth.safetensors \
    "${HF}/JasperAI/Flux.1-dev-Controlnet-Depth/resolve/main/diffusion_pytorch_model.safetensors" && \
    wget -q -O /workspace/stable-diffusion-webui-forge/models/ControlNetPreprocessor/depth_anything_v2/depth_anything_v2_vitl.safetensors \
    "${HF}/MackinationsAi/Depth-Anything-V2_Safetensors/resolve/main/depth_anything_v2_vitl.safetensors" && \
    python3 -c "from huggingface_hub import snapshot_download; snapshot_download('microsoft/Florence-2-base', local_dir='/workspace/florence2', local_dir_use_symlinks=False)"
# ----------------------------------------------------------------------------------------------

RUN mkdir -p /workspace/stable-diffusion-webui-forge/repositories && \
    GH="https://github.com" && \
    git clone "${GH}/lllyasviel/huggingface_guess.git" /workspace/stable-diffusion-webui-forge/repositories/huggingface_guess

RUN pip install "setuptools<70.0.0" wheel && \
    GH="https://github.com" && \
    pip install --no-build-isolation "${GH}/openai/CLIP/archive/d50d76daa670286dd6cacf3bcd80b5e4823fc8e1.zip" && \
    pip install --no-deps open-clip-torch ftfy regex timm && \
    pip install --force-reinstall --no-deps "scikit-image==0.22.0" "scipy==1.11.4" "opencv-python-headless==4.9.0.80" "diffusers==0.30.3"

RUN rm -rf /usr/local/lib/python3.10/dist-packages/numpy* /usr/lib/python3/dist-packages/numpy* && \
    pip install --no-cache-dir --no-deps "numpy==1.26.4" && \
    python3 -c "import numpy; assert numpy.__version__ == '1.26.4', numpy.__version__"

RUN cd /workspace/stable-diffusion-webui-forge && \
    PYTHONPATH="/workspace/stable-diffusion-webui-forge:/workspace/stable-diffusion-webui-forge/repositories/huggingface_guess" \
    python3 launch.py --exit --use-cpu all --skip-torch-cuda-test --skip-version-check --no-download-sd-model

ENV IMAGE_VERSION=3.2.5 \
    MODEL_NAME="flux1-dev-bnb-nf4-v2.safetensors"

COPY start.sh rp_handler.py ./
COPY schemas /schemas

RUN sed -i 's/\r$//' /start.sh /rp_handler.py && chmod +x /start.sh
ENTRYPOINT ["/start.sh"]
