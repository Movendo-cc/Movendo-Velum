# Two stages. The first downloads the plate weights, checks their SHA-256 and converts them to ONNX
# (scripts/convert.py, with Ultralytics and PyTorch). The second is the service: it installs only requirements.txt
# and copies the one converted file across, so neither Ultralytics, PyTorch nor the original pickle reaches the image
# that runs. No model is committed to this repository (see ATTRIBUTION.md).

FROM python:3.13-slim AS convert
# CPU-only PyTorch: the conversion needs no GPU, and the CUDA wheels are several gigabytes.
ARG TORCH_INDEX=https://download.pytorch.org/whl/cpu
# Where the author publishes best.pt (dashcam_anonymizer's setup.sh). The file is refused unless its SHA-256 is the
# one recorded in scripts/convert.py, so a changed or swapped file stops the build before it is ever loaded.
ARG PLATES_PT_URL="https://drive.usercontent.google.com/download?id=1uV8IMuGDbmDabdjyeSy4SUKV9OS-ULbe&export=download&confirm=t"
WORKDIR /build
COPY requirements-convert.txt .
# Ultralytics pulls in OpenCV's desktop build, which needs system graphics libraries the slim image lacks. The headless
# build needs none, so it replaces it and no apt step is needed.
RUN pip install --no-cache-dir --index-url "$TORCH_INDEX" "torch==2.15.0" \
 && pip install --no-cache-dir -r requirements-convert.txt \
 && pip uninstall -y opencv-python \
 && pip install --no-cache-dir opencv-python-headless
COPY scripts ./scripts
RUN mkdir -p models \
 && python -c "import sys, urllib.request; urllib.request.urlretrieve(sys.argv[1], 'best.pt')" "$PLATES_PT_URL" \
 && YOLO_OFFLINE=1 python scripts/convert.py best.pt \
 && rm best.pt

FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY velum ./velum
COPY models ./models
COPY --from=convert /build/models/plates.onnx ./models/plates.onnx
# models/faces.onnx is needed only when BLUR_FACES=true and is not built here.
ENV BLUR_MODELS=/app/models
# fetch_model finds plates.onnx on disk and checks it against VELUM_PLATES_SHA256 when that is set (3b8e943f…8d5, see the
# README); VELUM_PLATES_URL is not needed with this image.
CMD ["sh", "-c", "python -m velum.fetch_model && uvicorn velum.app:app --host 0.0.0.0 --port ${PORT:-8080} --workers 1"]
