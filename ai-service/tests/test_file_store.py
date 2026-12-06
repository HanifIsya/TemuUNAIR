import base64
from contextlib import contextmanager

from fastapi.testclient import TestClient
import pytest

import file_store
import main

TOKEN = "storage-test-" + "x" * 32
KEY = "abcdef0123456789abcdef0123456789.png"
HEADERS = {"Authorization": f"Bearer {TOKEN}"}
PNG = base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==")


@contextmanager
def client(monkeypatch, tmp_path):
    monkeypatch.setenv("AI_SKIP_MODEL_LOAD", "1")
    monkeypatch.setenv("AI_SERVICE_TOKEN", TOKEN)
    monkeypatch.setenv("AI_UPLOAD_DIR", str(tmp_path))
    with TestClient(main.app) as api:
        yield api


def test_storage_persists_across_app_restarts_and_requires_auth(monkeypatch, tmp_path):
    with client(monkeypatch, tmp_path) as api:
        assert api.put(f"/files/{KEY}", content=PNG).status_code == 401
        assert api.put(f"/files/{KEY}", content=PNG, headers=HEADERS).status_code == 201
        assert api.get(f"/files/{KEY}").status_code == 401
        assert api.delete(f"/files/{KEY}").status_code == 401
        response = api.get(f"/files/{KEY}", headers=HEADERS)
        assert response.content == PNG
        assert response.headers["content-type"] == "image/png"
        assert response.headers["cache-control"] == "no-store"
    with client(monkeypatch, tmp_path) as api:
        assert api.get(f"/files/{KEY}", headers=HEADERS).content == PNG
        assert api.delete(f"/files/{KEY}", headers=HEADERS).status_code == 204
        assert api.delete(f"/files/{KEY}", headers=HEADERS).status_code == 204
        assert api.get(f"/files/{KEY}", headers=HEADERS).status_code == 404


def test_existing_file_is_never_overwritten(monkeypatch, tmp_path):
    with client(monkeypatch, tmp_path) as api:
        assert api.put(f"/files/{KEY}", content=PNG, headers=HEADERS).status_code == 201
        assert api.put(f"/files/{KEY}", content=PNG + b"changed", headers=HEADERS).status_code == 409
        assert (tmp_path / KEY).read_bytes() == PNG
        assert len(list(tmp_path.iterdir())) == 1


@pytest.mark.parametrize("content,key", [(b"", KEY), (b"not an image", KEY), (PNG, KEY.replace(".png", ".jpg"))])
def test_invalid_images_leave_no_partial_files(monkeypatch, tmp_path, content, key):
    with client(monkeypatch, tmp_path) as api:
        assert api.put(f"/files/{key}", content=content, headers=HEADERS).status_code == 422
    assert list(tmp_path.iterdir()) == []


def test_oversized_stream_leaves_no_partial_file(monkeypatch, tmp_path):
    monkeypatch.setattr(file_store, "MAX_BYTES", 32)
    with client(monkeypatch, tmp_path) as api:
        assert api.put(f"/files/{KEY}", content=PNG, headers=HEADERS).status_code == 413
    assert list(tmp_path.iterdir()) == []


@pytest.mark.parametrize("key", ["bad.png", "a" * 32 + ".txt", "A" * 32 + ".png", "a" * 65 + ".png"])
def test_invalid_keys_are_rejected(monkeypatch, tmp_path, key):
    with client(monkeypatch, tmp_path) as api:
        assert api.put(f"/files/{key}", content=PNG, headers=HEADERS).status_code == 404


def test_storage_disabled_fails_closed(monkeypatch, tmp_path):
    with client(monkeypatch, tmp_path) as api:
        monkeypatch.delenv("AI_UPLOAD_DIR")
        assert api.put(f"/files/{KEY}", content=PNG, headers=HEADERS).status_code == 503
        assert api.get(f"/files/{KEY}", headers=HEADERS).status_code == 503


def test_inference_capacity_does_not_block_image_storage(monkeypatch, tmp_path):
    with client(monkeypatch, tmp_path) as api:
        assert main.app.state.capacity.acquire(blocking=False)
        try:
            assert api.put(f"/files/{KEY}", content=PNG, headers=HEADERS).status_code == 201
            assert api.get(f"/files/{KEY}", headers=HEADERS).content == PNG
        finally:
            main.app.state.capacity.release()
