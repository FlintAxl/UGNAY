FROM python:3.11-slim-bookworm

# Needed to build insightface C++ extensions and satisfy OpenCV/ONNXRuntime libs
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libgl1 \
    libglib2.0-0 \
    libgomp1 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

ENV MALLOC_ARENA_MAX=2

COPY requirements.txt /tmp/requirements.txt
RUN sed 's/^opencv-python$/opencv-python-headless/' /tmp/requirements.txt > /tmp/requirements-docker.txt && \
    pip install --no-cache-dir --upgrade pip && \
    pip install --no-cache-dir -r /tmp/requirements-docker.txt && \
    rm -f /tmp/requirements.txt /tmp/requirements-docker.txt

# Pre-download buffalo_s during image build so container startup stays fast
RUN python -c "from insightface.app import FaceAnalysis; app = FaceAnalysis(name='buffalo_s', providers=['CPUExecutionProvider'], allowed_modules=['detection', 'recognition']); app.prepare(ctx_id=-1, det_size=(640, 640))"

COPY main.py detector_embedder.py ./

EXPOSE 8001

CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8001", "--workers", "1"]
