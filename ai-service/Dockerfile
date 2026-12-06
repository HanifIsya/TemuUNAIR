FROM python:3.11-slim AS test

WORKDIR /app
COPY requirements-test.txt ./
RUN pip install --no-cache-dir -r requirements-test.txt
COPY main.py file_store.py ./
COPY tests ./tests
CMD ["python", "-m", "pytest", "-q", "tests"]

FROM python:3.11-slim AS base

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    HF_HOME=/models/huggingface \
    YOLO_CONFIG_DIR=/models/ultralytics

RUN apt-get update && apt-get install -y --no-install-recommends libgl1 libglib2.0-0 libgomp1 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY requirements.txt ./
RUN pip install --no-cache-dir --index-url https://download.pytorch.org/whl/cpu --extra-index-url https://pypi.org/simple \
    torch==2.15.0+cpu torchvision==0.29.2+cpu \
    && pip install --no-cache-dir -r requirements.txt

FROM base AS runtime
COPY main.py file_store.py ./

EXPOSE 8000
CMD ["sh", "-c", "uvicorn main:app --host 0.0.0.0 --port ${PORT:-8000} --workers 1"]
