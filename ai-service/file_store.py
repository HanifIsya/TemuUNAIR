"""Authenticated persistent image storage for the existing VPS (not a public file server)."""
import os
from pathlib import Path
import re
import tempfile
import threading

from fastapi import APIRouter, Depends, HTTPException, Request, Response
from fastapi.responses import FileResponse

MAX_BYTES = 5 * 1024 * 1024
FILE_KEY = re.compile(r"[a-f0-9]{16,64}\.(jpg|png|webp)")
MIME = {"jpg": "image/jpeg", "png": "image/png", "webp": "image/webp"}
WRITERS = threading.BoundedSemaphore(4)


def file_path(key: str) -> Path:
    if not FILE_KEY.fullmatch(key):
        raise HTTPException(404, "Berkas tidak ditemukan.")
    directory = os.getenv("AI_UPLOAD_DIR", "")
    if not directory:
        raise HTTPException(503, "Penyimpanan VPS belum dikonfigurasi.")
    root = Path(directory).resolve()
    root.mkdir(parents=True, exist_ok=True, mode=0o700)
    path = root / key
    if path.is_symlink():
        raise HTTPException(404, "Berkas tidak ditemukan.")
    return path


def image_extension(header: bytes) -> str | None:
    if header.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if header.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if header[:4] == b"RIFF" and header[8:12] == b"WEBP":
        return "webp"
    return None


def create_storage_router(authorize) -> APIRouter:
    router = APIRouter(prefix="/files", dependencies=[Depends(authorize)])

    @router.put("/{key}", status_code=201)
    async def put_file(key: str, request: Request):
        target = file_path(key)
        if not WRITERS.acquire(blocking=False):
            raise HTTPException(503, "Penyimpanan sedang sibuk.", headers={"Retry-After": "1"})
        temporary = None
        try:
            size = 0
            header = b""
            with tempfile.NamedTemporaryFile(dir=target.parent, prefix=".upload-", delete=False) as output:
                temporary = Path(output.name)
                async for chunk in request.stream():
                    size += len(chunk)
                    if size > MAX_BYTES:
                        raise HTTPException(413, "Ukuran gambar melebihi 5 MB.")
                    if len(header) < 12:
                        header += chunk[:12 - len(header)]
                    output.write(chunk)
            if size == 0 or image_extension(header) != target.suffix[1:]:
                raise HTTPException(422, "Format gambar tidak sesuai ekstensi.")
            # Atomic, create-only: retry/concurrent writers must never overwrite an existing photo.
            try:
                os.link(temporary, target)
            except FileExistsError:
                raise HTTPException(409, "Berkas sudah ada.")
            return Response(status_code=201)
        finally:
            if temporary is not None:
                temporary.unlink(missing_ok=True)
            WRITERS.release()

    @router.get("/{key}")
    def get_file(key: str):
        path = file_path(key)
        if not path.is_file():
            raise HTTPException(404, "Berkas tidak ditemukan.")
        return FileResponse(path, media_type=MIME[path.suffix[1:]], headers={"Cache-Control": "no-store"})

    @router.delete("/{key}", status_code=204)
    def delete_file(key: str):
        file_path(key).unlink(missing_ok=True)
        return Response(status_code=204)

    return router
