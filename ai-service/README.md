# TemuUNAIR AI Service

FastAPI service implementing the backend contract in `docs/api-contract.md`:

- `POST /autofill` — YOLOv8n selects an object crop; CLIP suggests an item name, category, and color.
- `POST /embed` — multilingual MiniLM returns normalized 384-dimensional text embeddings; CLIP returns normalized 512-dimensional image embeddings.
- `GET /health` — readiness check (no authentication).

Suggestions are not ownership evidence. The photo search endpoint still returns recommendations for a person to review.

## Run with Docker

```powershell
$token = [guid]::NewGuid().ToString("N") + [guid]::NewGuid().ToString("N")
docker build -t temu-unair-ai ./ai-service
docker run --rm -p 8001:8000 `
  -e AI_SERVICE_TOKEN=$token `
  -e AI_ALLOWED_IMAGE_HOSTS=host.docker.internal `
  temu-unair-ai
```

Run the model-free API tests in Docker with `docker build --target test -t temu-unair-ai:test ./ai-service` followed by `docker run --rm temu-unair-ai:test`.

Set the backend's `AI_SERVICE_URL` to `http://host.docker.internal:8001` and its `AI_SERVICE_TOKEN` to `$token`. The backend's `APP_URL` must also be reachable from the AI container: for a backend on the host, use `http://host.docker.internal:3000` and allow that hostname. When the backend runs in Docker too, use the backend and AI service names on their shared network instead.

The image host allowlist is exact (no wildcard or redirects). For a deployed backend, set `AI_ALLOWED_IMAGE_HOSTS` to the hostname used by its `APP_URL`, for example `temuunair-backend.onrender.com`. Loopback HTTP is allowed only when that loopback host is explicitly allowlisted, for local development.

## Deployment requirements

No paid AI-provider API key is needed. The Docker image pins CPU-only PyTorch and torchvision wheels; it does not need a GPU or CUDA runtime. The container downloads multilingual text, CLIP, and YOLO weights from their model repositories when it starts for the first time, so it needs outbound network access. Use one worker because each worker loads its own model copy. Plan for several GB of RAM and persistent model cache or a startup that can download over a gigabyte of model/dependency data. A free 512 MB web instance is not sufficient for these models and may sleep between requests.

Configure these environment variables on the AI service:

| Variable | Required | Purpose |
|---|---:|---|
| `AI_SERVICE_TOKEN` | yes | Shared Bearer token of at least 32 characters; set the exact same value on the backend. |
| `AI_ALLOWED_IMAGE_HOSTS` | yes | Comma-separated exact backend image hostnames. |
| `AI_ALLOW_HTTP_HOSTS` | no | Exact hosts allowed to use HTTP; defaults to local Docker/loopback names. Do not add public hosts. |
| `AI_CLIP_MODEL` | no | Defaults to `openai/clip-vit-base-patch32`. |
| `AI_TEXT_MODEL` | no | Defaults to `sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2`. |
| `AI_YOLO_MODEL` | no | Defaults to `yolov8n.pt`. |

Then set backend `AI_SERVICE_URL` to the AI service base URL (without `/autofill` or `/embed`) and `AI_SERVICE_TOKEN` to the shared token. Do not expose this token in Flutter or commit it to the repository.

## Limitations

CLIP ranks a fixed catalog of common lost-and-found items and colors; it does not generate brand/model names or detect arbitrary attributes. The returned confidence is a relative score, not a calibrated probability. New categories/items should be added to `ITEMS` and covered by a test before being presented as supported.

The Ultralytics YOLO dependency is AGPL-3.0; review that license for the intended deployment/distribution. Use an appropriately licensed detector or a commercial Ultralytics license if AGPL obligations are unsuitable.
