RUN pip install "setuptools<70.0.0" wheel && \
    GH="https://github.com" && \
    pip install --no-build-isolation "${GH}/openai/CLIP/archive/d50d76daa670286dd6cacf3bcd80b5e4823fc8e1.zip" && \
    pip install open-clip-torch

COPY start.sh rp_handler.py ./
COPY schemas /schemas

RUN sed -i 's/\r$//' /start.sh && chmod +x /start.sh
ENTRYPOINT ["/start.sh"]
