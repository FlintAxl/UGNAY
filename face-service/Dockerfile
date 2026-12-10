FROM python:3.11-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    MALLOC_ARENA_MAX=2 \
    OMP_NUM_THREADS=1 \
    OPENBLAS_NUM_THREADS=1

# Needed if insightface builds Cython extensions on Linux
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Use headless OpenCV in Linux containers (no libGL needed)
COPY requirements.txt .
RUN sed 's/^opencv-python$/opencv-python-headless/' requirements.txt > requirements.docker.txt && \
    pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r requirements.docker.txt

# Pre-download buffalo_s and remove the 3 unused ONNX models to save space
RUN python -c "from insightface.app import FaceAnalysis; app = FaceAnalysis(name='buffalo_s', providers=['CPUExecutionProvider'], allowed_modules=['detection', 'recognition']); app.prepare(ctx_id=-1, det_size=(640, 640))" && \
    rm -f /root/.insightface/models/buffalo_s/1k3d68.onnx \
          /root/.insightface/models/buffalo_s/2d106det.onnx \
          /root/.insightface/models/buffalo_s/genderage.onnx \
          /root/.insightface/models/buffalo_s.zip

COPY main.py detector_embedder.py ./

CMD ["sh", "-c", "uvicorn main:app --host 0.0.0.0 --port ${PORT:-8001} --workers 1"]
