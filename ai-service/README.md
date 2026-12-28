# TemuUNAIR AI Service

FastAPI service implementing the backend contract in `docs/api-contract.md`:

- `POST /autofill` — YOLOv8n selects an object crop; CLIP suggests an item name, category, and color.
- `POST /embed` — multilingual MiniLM returns normalized 384-dimensional text embeddings; CLIP returns normalized 512-dimensional image embeddings.
- `GET /health` — 200 when ready, 503 when models are unavailable (no authentication).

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

**Deployment aktual memakai VPS yang sudah ada, bukan instance Render AI berbayar.**
`deploy/compose.ai.yml` menyediakan bind model cache dan `/uploads` ke disk host, satu worker,
limit 2 GB RAM dan 1,5 CPU. `runtime.env` privat/diabaikan Git. `AI_UPLOAD_DIR=/uploads` mengaktifkan
endpoint internal `PUT/GET/DELETE /files/{key}` yang semuanya membutuhkan token layanan.
Frontend tetap melalui backend `/uploads`; token tidak diberikan ke Flutter. Tidak ada fallback ke disk Render.
Pada VPS 2 GB yang juga menjalankan aplikasi lain, monitor swap, latensi dan throughput; tidak ada jaminan SLA.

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
| `AI_TORCH_THREADS` | no | CPU inference threads (default 2); benchmark on the target machine. |
| `AI_MIN_ITEM_CONFIDENCE` | no | Relative CLIP score required for an item suggestion (default 0.5). |
| `AI_MIN_COLOR_CONFIDENCE` | no | Relative object-specific color score required (default 0.5). |
| `AI_SUGGEST_COLOR` | no | `false` by default: color must be entered manually. `true` is experimental pending domain calibration. |

Then set backend `AI_SERVICE_URL` to the AI service base URL (without `/autofill` or `/embed`) and `AI_SERVICE_TOKEN` to the shared token. Do not expose this token in Flutter or commit it to the repository.

Set backend `AI_REQUIRED=true` for a deployment advertising AI features. Run `npm run config:check`
and `npm run ai:check` from `backend` before release. The latter verifies readiness and an authenticated
384-dimensional text inference; it does not replace a photo-upload smoke test.

One inference request per process is accepted, including the image download. Busy requests fail fast
with HTTP 503 and `Retry-After: 1`; the backend falls back to manual flows. Use one worker to avoid
duplicating model RAM. Keep the AI service on a private network or firewall it to the backend and add
rate limits at the reverse proxy; a shared service token is not a per-user abuse quota.

YOLO ignores non-item classes such as animals, people, and furniture. A detection must have confidence
≥0.35 and area ≥4%; otherwise the full image is used. CLIP abstains when the item score is too low or
the class is "other personal item". Color prompts use the predicted object type. A color below threshold
is omitted from `color`, attributes, and description. These thresholds are conservative guardrails,
**not calibrated probabilities** and not a guarantee that a confident prediction is correct.
Automatic color is **disabled by default**: even with object-specific prompts and a 0.5 threshold,
the post-fix color trial was only 3/6 correct on the 13 labeled COCO fixtures. Do not enable it for
production without a larger, independently labeled campus validation set.

Regression tests: `python -m pytest -q tests` **from `ai-service`** (no model downloads).
Real-model checks: run `tools/ml_eval/verify_production_ai.py` from the repository root with the evaluation
environment and cached COCO fixtures. New outputs are separate from the original evaluation baselines.

## Limitations

CLIP ranks a fixed catalog of common lost-and-found items and colors; it does not generate brand/model names or detect arbitrary attributes. The returned confidence is a relative score, not a calibrated probability. New categories/items should be added to `ITEMS` and covered by a test before being presented as supported.

The Ultralytics YOLO dependency is AGPL-3.0; review that license for the intended deployment/distribution. Use an appropriately licensed detector or a commercial Ultralytics license if AGPL obligations are unsuitable.
