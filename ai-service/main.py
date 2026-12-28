from __future__ import annotations

import hmac
import io
import ipaddress
import os
import threading
from contextlib import asynccontextmanager
from typing import Annotated
from urllib.error import HTTPError, URLError
from urllib.parse import urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

from fastapi import Depends, FastAPI, Header, HTTPException, Request as FastAPIRequest
from fastapi.responses import JSONResponse
from PIL import Image, ImageOps, UnidentifiedImageError
from pydantic import BaseModel, ConfigDict, Field, HttpUrl, model_validator
from file_store import create_storage_router

MAX_IMAGE_BYTES = 5 * 1024 * 1024
MAX_IMAGE_PIXELS = 20_000_000
IMAGE_FETCH_TIMEOUT_SECONDS = 3
CLIP_MODEL_ID = os.getenv("AI_CLIP_MODEL", "openai/clip-vit-base-patch32")
TEXT_MODEL_ID = os.getenv("AI_TEXT_MODEL", "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")
YOLO_MODEL_ID = os.getenv("AI_YOLO_MODEL", "yolov8n.pt")

Image.MAX_IMAGE_PIXELS = MAX_IMAGE_PIXELS


# Prompt, nama Indonesia, kategori aplikasi. Model hanya mengusulkan label; pengguna tetap mengoreksi.
ITEMS = [
    ("smartphone", "Ponsel", "Elektronik"),
    ("laptop computer", "Laptop", "Elektronik"),
    ("tablet computer", "Tablet", "Elektronik"),
    ("wireless earbuds", "Earbud", "Elektronik"),
    ("headphones", "Headphone", "Elektronik"),
    ("earphones", "Earphone", "Elektronik"),
    ("phone charger", "Pengisi daya", "Elektronik"),
    ("power bank", "Power bank", "Elektronik"),
    ("camera", "Kamera", "Elektronik"),
    ("calculator", "Kalkulator", "Elektronik"),
    ("USB flash drive", "Flashdisk", "Elektronik"),
    ("computer mouse", "Mouse", "Elektronik"),
    ("computer keyboard", "Keyboard", "Elektronik"),
    ("charging cable", "Kabel", "Elektronik"),
    ("portable speaker", "Speaker", "Elektronik"),
    ("wallet", "Dompet", "Dompet"),
    ("handbag", "Tas tangan", "Tas"),
    ("backpack", "Tas ransel", "Tas"),
    ("tote bag", "Tas jinjing", "Tas"),
    ("suitcase", "Koper", "Tas"),
    ("student identification card", "Kartu mahasiswa", "Dokumen"),
    ("identity card", "Kartu identitas", "Dokumen"),
    ("passport", "Paspor", "Dokumen"),
    ("paper document", "Dokumen", "Dokumen"),
    ("book", "Buku", "Dokumen"),
    ("notebook", "Buku catatan", "Dokumen"),
    ("keys", "Kunci", "Kunci"),
    ("keychain", "Gantungan kunci", "Kunci"),
    ("key fob", "Remote kunci", "Kunci"),
    ("water bottle", "Botol minum", "Botol minum"),
    ("reusable tumbler", "Tumbler", "Botol minum"),
    ("umbrella", "Payung", "Lainnya"),
    ("eyeglasses", "Kacamata", "Aksesori"),
    ("sunglasses", "Kacamata hitam", "Aksesori"),
    ("wristwatch", "Jam tangan", "Aksesori"),
    ("ring", "Cincin", "Aksesori"),
    ("bracelet", "Gelang", "Aksesori"),
    ("necklace", "Kalung", "Aksesori"),
    ("shoes", "Sepatu", "Lainnya"),
    ("jacket", "Jaket", "Lainnya"),
    ("helmet", "Helm", "Lainnya"),
    ("lunch box", "Kotak makan", "Lainnya"),
    ("stuffed toy", "Boneka", "Lainnya"),
    ("remote control", "Remote control", "Elektronik"),
    ("other personal item", "Barang pribadi", "Lainnya"),
]

COLORS = [
    ("black", "hitam"),
    ("white", "putih"),
    ("gray", "abu-abu"),
    ("brown", "cokelat"),
    ("blue", "biru"),
    ("navy blue", "biru tua"),
    ("red", "merah"),
    ("green", "hijau"),
    ("yellow", "kuning"),
    ("orange", "oranye"),
    ("pink", "merah muda"),
    ("purple", "ungu"),
]

# COCO furniture/animals/people must not become the crop of a lost personal item.
ITEM_DETECTIONS = {
    "backpack", "umbrella", "handbag", "tie", "suitcase", "bottle", "cup",
    "laptop", "mouse", "remote", "keyboard", "cell phone", "book", "clock", "teddy bear",
}


def confidence_threshold(name: str) -> float:
    value = float(os.getenv(name, "0.5"))
    if not 0 <= value <= 1:
        raise RuntimeError(f"{name} harus antara 0 dan 1.")
    return value


class StrictModel(BaseModel):
    model_config = ConfigDict(populate_by_name=True, extra="forbid")


class AutofillInput(StrictModel):
    image_url: HttpUrl = Field(alias="imageUrl")


class EmbedInput(StrictModel):
    text: str | None = Field(default=None, max_length=4000)
    image_url: HttpUrl | None = Field(default=None, alias="imageUrl")

    @model_validator(mode="after")
    def require_input(self) -> "EmbedInput":
        if not (self.text and self.text.strip()) and self.image_url is None:
            raise ValueError("text atau imageUrl wajib diisi")
        return self


class AutofillOutput(StrictModel):
    name: str | None = Field(max_length=120)
    category: str | None = Field(max_length=60)
    color: str | None = Field(max_length=40)
    attributes: list[Annotated[str, Field(max_length=60)]] = Field(max_length=20)
    description: str | None = Field(max_length=500)
    confidence: float | None = Field(ge=0, le=1)


class EmbedOutput(StrictModel):
    text_embedding: list[float] | None = Field(alias="textEmbedding", min_length=8, max_length=4096)
    image_embedding: list[float] | None = Field(alias="imageEmbedding", min_length=8, max_length=4096)
    model: str = Field(max_length=100)


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, new_url):
        return None


def _allowed_hosts() -> set[str]:
    return {
        host.strip().lower().rstrip(".")
        for host in os.getenv("AI_ALLOWED_IMAGE_HOSTS", "").split(",")
        if host.strip()
    }


def _http_hosts() -> set[str]:
    return {
        host.strip().lower().rstrip(".")
        for host in os.getenv("AI_ALLOW_HTTP_HOSTS", "localhost,127.0.0.1,host.docker.internal").split(",")
        if host.strip()
    }


def _validate_image_url(image_url: str) -> None:
    parsed = urlsplit(image_url)
    host = (parsed.hostname or "").lower().rstrip(".")
    if parsed.scheme not in {"http", "https"} or not host or parsed.username or parsed.password:
        raise HTTPException(status_code=422, detail="URL gambar tidak valid.")
    if host not in _allowed_hosts():
        raise HTTPException(status_code=422, detail="Host gambar tidak diizinkan.")

    try:
        address = ipaddress.ip_address(host)
    except ValueError:
        address = None
    if address:
        # Metadata/link-local, multicast, reserved, dan alamat tak tentu selalu ditolak.
        if address.is_link_local or address.is_multicast or address.is_reserved or address.is_unspecified:
            raise HTTPException(status_code=422, detail="Alamat gambar tidak diizinkan.")
        # Alamat privat/LAN hanya boleh bila host sudah lolos allowlist eksplisit di atas,
        # sehingga operator memilih sendiri host yang dipercaya (mis. backend di 192.168.x.x).
        if not address.is_global and not address.is_loopback and not address.is_private:
            raise HTTPException(status_code=422, detail="Alamat gambar tidak diizinkan.")
    if parsed.scheme == "http" and host not in _http_hosts():
        raise HTTPException(status_code=422, detail="URL gambar publik harus memakai HTTPS.")
    if parsed.scheme == "https" and address and address.is_loopback:
        raise HTTPException(status_code=422, detail="URL loopback harus memakai HTTP.")


def download_image(image_url: str) -> Image.Image:
    _validate_image_url(image_url)
    request = Request(image_url, headers={"Accept": "image/jpeg,image/png,image/webp"})
    opener = build_opener(NoRedirect())
    try:
        with opener.open(request, timeout=IMAGE_FETCH_TIMEOUT_SECONDS) as response:
            content_type = response.headers.get_content_type()
            if content_type not in {"image/jpeg", "image/png", "image/webp"}:
                raise HTTPException(status_code=422, detail="URL tidak mengarah ke gambar yang didukung.")
            size = response.headers.get("Content-Length")
            if size and int(size) > MAX_IMAGE_BYTES:
                raise HTTPException(status_code=413, detail="Ukuran gambar melebihi 5 MB.")
            data = response.read(MAX_IMAGE_BYTES + 1)
    except HTTPException:
        raise
    except (HTTPError, URLError, TimeoutError, OSError, ValueError) as exc:
        raise HTTPException(status_code=502, detail="Gambar tidak dapat diambil dari backend.") from exc

    if len(data) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Ukuran gambar melebihi 5 MB.")
    try:
        with Image.open(io.BytesIO(data)) as source:
            if source.format not in {"JPEG", "PNG", "WEBP"}:
                raise HTTPException(status_code=422, detail="Format gambar tidak didukung.")
            if source.width * source.height > MAX_IMAGE_PIXELS:
                raise HTTPException(status_code=413, detail="Resolusi gambar terlalu besar.")
            source.load()
            image = ImageOps.exif_transpose(source).convert("RGB")
            image.thumbnail((1024, 1024))
            return image
    except HTTPException:
        raise
    except (UnidentifiedImageError, OSError, ValueError, Image.DecompressionBombError) as exc:
        raise HTTPException(status_code=422, detail="Berkas bukan gambar yang valid.") from exc


def require_token(authorization: str | None = Header(default=None)) -> None:
    expected = os.getenv("AI_SERVICE_TOKEN", "")
    if not expected:
        raise HTTPException(status_code=503, detail="AI_SERVICE_TOKEN belum dikonfigurasi.")
    supplied = authorization.removeprefix("Bearer ") if authorization else ""
    if not authorization or not authorization.startswith("Bearer ") or not hmac.compare_digest(supplied.encode(), expected.encode()):
        raise HTTPException(status_code=401, detail="Token layanan AI tidak valid.")


def require_capacity(request: FastAPIRequest):
    # Reject overload before downloading images, instead of queuing on the model lock.
    capacity = request.app.state.capacity
    if not capacity.acquire(blocking=False):
        raise HTTPException(status_code=503, detail="Layanan AI sedang sibuk. Coba lagi.", headers={"Retry-After": "1"})
    try:
        yield
    finally:
        capacity.release()


class VisionModel:
    def __init__(self) -> None:
        import torch
        import torch.nn.functional as functional
        from sentence_transformers import SentenceTransformer
        from transformers import CLIPModel, CLIPProcessor
        from ultralytics import YOLO

        self.torch = torch
        self.functional = functional
        torch.set_num_threads(max(1, int(os.getenv("AI_TORCH_THREADS", "2"))))
        self.processor = CLIPProcessor.from_pretrained(CLIP_MODEL_ID)
        self.clip = CLIPModel.from_pretrained(CLIP_MODEL_ID).eval()
        self.text_model = SentenceTransformer(TEXT_MODEL_ID, device="cpu")
        self.detector = YOLO(YOLO_MODEL_ID)
        self.lock = threading.Lock()
        self.min_item_confidence = confidence_threshold("AI_MIN_ITEM_CONFIDENCE")
        self.min_color_confidence = confidence_threshold("AI_MIN_COLOR_CONFIDENCE")
        suggest_color = os.getenv("AI_SUGGEST_COLOR", "false")
        if suggest_color not in {"true", "false"}:
            raise RuntimeError("AI_SUGGEST_COLOR harus true atau false.")
        # Color trial precision was only 3/6: manual color remains the production default.
        self.suggest_color = suggest_color == "true"
        self.model_label = f"text:{TEXT_MODEL_ID.rsplit('/', 1)[-1]};image:{CLIP_MODEL_ID.rsplit('/', 1)[-1]}"
        if len(self.model_label) > 100:
            raise RuntimeError("Nama model gabungan melebihi batas kontrak 100 karakter.")

        self.items = ITEMS
        self.item_features = self._encode_clip_text([f"a photo of {prompt}" for prompt, _, _ in ITEMS])
        self.color_features = self._encode_clip_text([f"a photo of a {color} object" for color, _ in COLORS])
        self.object_color_features = self._encode_clip_text([
            f"a photo of a {color} {prompt}" for prompt, _, _ in ITEMS for color, _ in COLORS
        ]).reshape(len(ITEMS), len(COLORS), -1) if self.suggest_color else None
        self.scale = float(self.clip.logit_scale.exp().item())
        self.text_model.encode(["warmup"], normalize_embeddings=True, convert_to_numpy=True)
        sample = Image.new("RGB", (224, 224))
        self.detector.predict(sample, imgsz=640, conf=0.15, verbose=False)
        self._image_features(sample)

    def _normalize(self, features):
        return self.functional.normalize(features.float(), p=2, dim=-1)

    def _encode_clip_text(self, texts: list[str]):
        inputs = self.processor(text=texts, return_tensors="pt", padding=True, truncation=True)
        with self.torch.inference_mode():
            return self._normalize(self.clip.get_text_features(**inputs))

    def _crop_object(self, image: Image.Image) -> Image.Image:
        result = self.detector.predict(image, imgsz=640, conf=0.15, verbose=False)[0]
        boxes = result.boxes
        if boxes is None or len(boxes) == 0:
            return image

        candidates = []
        for box in boxes:
            class_id = int(box.cls[0].item())
            label = str(result.names.get(class_id, "")).lower()
            if label not in ITEM_DETECTIONS:
                continue
            x1, y1, x2, y2 = (int(v) for v in box.xyxy[0].tolist())
            area = max(0, x2 - x1) * max(0, y2 - y1)
            confidence = float(box.conf[0].item())
            if confidence < 0.35 or area < image.width * image.height * 0.04:
                continue
            candidates.append((confidence * (area / max(1, image.width * image.height)) ** 0.5, x1, y1, x2, y2))

        if not candidates:
            return image
        _, x1, y1, x2, y2 = max(candidates)
        pad_x, pad_y = int((x2 - x1) * 0.08), int((y2 - y1) * 0.08)
        return image.crop((max(0, x1 - pad_x), max(0, y1 - pad_y), min(image.width, x2 + pad_x), min(image.height, y2 + pad_y)))

    def _image_features(self, image: Image.Image):
        inputs = self.processor(images=image, return_tensors="pt")
        with self.torch.inference_mode():
            return self._normalize(self.clip.get_image_features(**inputs))

    def _best(self, image_features, candidates):
        logits = (image_features @ candidates.T) * self.scale
        probabilities = self.torch.softmax(logits[0], dim=0)
        index = int(probabilities.argmax().item())
        return index, float(probabilities[index].item())

    def autofill(self, image: Image.Image) -> dict:
        with self.lock, self.torch.inference_mode():
            crop = self._crop_object(image)
            features = self._image_features(crop)
            item_index, confidence = self._best(features, self.item_features)

            if confidence < self.min_item_confidence or item_index == len(self.items) - 1:
                return {
                    "name": None, "category": None, "color": None, "attributes": [],
                    "description": None, "confidence": round(confidence, 4),
                }

            _, name, category = self.items[item_index]
            color = None
            if self.suggest_color:
                color_index, color_confidence = self._best(features, self.object_color_features[item_index])
                color = COLORS[color_index][1] if color_confidence >= self.min_color_confidence else None
            attributes = [f"warna {color}"] if color else []
            description = name + (f" berwarna {color}" if color else "")
            return {
                "name": name,
                "category": category,
                "color": color,
                "attributes": attributes,
                "description": description,
                "confidence": round(confidence, 4),
            }

    def embed(self, text: str | None, image: Image.Image | None) -> dict:
        with self.lock, self.torch.inference_mode():
            text_embedding = (
                self.text_model.encode([text.strip()], normalize_embeddings=True, convert_to_numpy=True)[0].tolist()
                if text and text.strip()
                else None
            )
            image_embedding = self._image_features(image)[0] if image is not None else None
            return {
                "textEmbedding": [round(float(x), 6) for x in text_embedding] if text_embedding is not None else None,
                "imageEmbedding": [round(float(x), 6) for x in image_embedding.tolist()] if image_embedding is not None else None,
                "model": self.model_label,
            }


@asynccontextmanager
async def lifespan(app: FastAPI):
    app.state.capacity = threading.BoundedSemaphore(1)
    if os.getenv("AI_SKIP_MODEL_LOAD") != "1":
        token = os.getenv("AI_SERVICE_TOKEN", "")
        if len(token) < 32:
            raise RuntimeError("AI_SERVICE_TOKEN wajib berisi minimal 32 karakter.")
        if not _allowed_hosts():
            raise RuntimeError("AI_ALLOWED_IMAGE_HOSTS wajib diisi.")
        app.state.vision = VisionModel()
    yield
    app.state.vision = None


app = FastAPI(title="TemuUNAIR AI Service", version="1.0.0", lifespan=lifespan)
app.include_router(create_storage_router(require_token))


@app.get("/health")
def health(request: FastAPIRequest) -> JSONResponse:
    ready = getattr(request.app.state, "vision", None) is not None
    return JSONResponse({"ok": ready, "ready": ready}, status_code=200 if ready else 503)


@app.post("/autofill", response_model=AutofillOutput, dependencies=[Depends(require_token), Depends(require_capacity)])
def autofill(payload: AutofillInput, request: FastAPIRequest) -> dict:
    vision = getattr(request.app.state, "vision", None)
    if vision is None:
        raise HTTPException(status_code=503, detail="Model AI belum siap.")
    image = download_image(str(payload.image_url))
    return vision.autofill(image)


@app.post("/embed", response_model=EmbedOutput, dependencies=[Depends(require_token), Depends(require_capacity)])
def embed(payload: EmbedInput, request: FastAPIRequest) -> dict:
    vision = getattr(request.app.state, "vision", None)
    if vision is None:
        raise HTTPException(status_code=503, detail="Model AI belum siap.")
    image = download_image(str(payload.image_url)) if payload.image_url else None
    return vision.embed(payload.text, image)
