from PIL import Image
from fastapi.testclient import TestClient
import pytest

import main

TEST_TOKEN = "test-secret-" + "x" * 24


class FakeVision:
    def autofill(self, image):
        return {
            "name": "Dompet",
            "category": "Dompet",
            "color": "hitam",
            "attributes": ["warna hitam"],
            "description": "Dompet berwarna hitam",
            "confidence": 0.82,
        }

    def embed(self, text, image):
        vector = [0.25] * 8
        return {
            "textEmbedding": vector if text else None,
            "imageEmbedding": vector if image else None,
            "model": "clip-test",
        }


def client(monkeypatch):
    monkeypatch.setenv("AI_SKIP_MODEL_LOAD", "1")
    monkeypatch.setenv("AI_SERVICE_TOKEN", TEST_TOKEN)
    monkeypatch.setenv("AI_ALLOWED_IMAGE_HOSTS", "127.0.0.1")
    main.app.state.vision = FakeVision()
    return TestClient(main.app)


def test_autofill_requires_token_and_returns_contract(monkeypatch):
    with client(monkeypatch) as api:
        monkeypatch.setattr(main, "download_image", lambda _: Image.new("RGB", (16, 16)))
        assert api.post("/autofill", json={"imageUrl": "http://127.0.0.1/photo.png"}).status_code == 401

        response = api.post(
            "/autofill",
            headers={"Authorization": f"Bearer {TEST_TOKEN}"},
            json={"imageUrl": "http://127.0.0.1/photo.png"},
        )
        assert response.status_code == 200
        assert response.json() == {
            "name": "Dompet",
            "category": "Dompet",
            "color": "hitam",
            "attributes": ["warna hitam"],
            "description": "Dompet berwarna hitam",
            "confidence": 0.82,
        }


def test_embed_validates_input_and_returns_vectors(monkeypatch):
    with client(monkeypatch) as api:
        headers = {"Authorization": f"Bearer {TEST_TOKEN}"}
        assert api.post("/embed", headers=headers, json={}).status_code == 422

        response = api.post("/embed", headers=headers, json={"text": "Dompet hitam"})
        assert response.status_code == 200
        assert len(response.json()["textEmbedding"]) == 8
        assert response.json()["imageEmbedding"] is None
        assert response.json()["model"] == "clip-test"


def test_image_urls_are_allowlisted_and_redirects_are_not_followed(monkeypatch):
    monkeypatch.setenv("AI_ALLOWED_IMAGE_HOSTS", "backend.example.edu")
    try:
        main._validate_image_url("https://attacker.example/image.png")
        assert False, "unlisted host should be rejected"
    except main.HTTPException as error:
        assert error.status_code == 422

    monkeypatch.setenv("AI_ALLOWED_IMAGE_HOSTS", "127.0.0.1")
    assert main._validate_image_url("http://127.0.0.1:9000/image.png?next=https://attacker.example") is None
    assert main.NoRedirect().redirect_request(None, None, 302, "Found", {}, "https://attacker.example") is None


def test_private_lan_image_urls_require_explicit_allowlist(monkeypatch):
    # Backend lokal di LAN memakai http://192.168.x.x:3000/uploads/... — harus bisa diambil
    # hanya bila host dan skema HTTP diizinkan secara eksplisit.
    monkeypatch.setenv("AI_ALLOWED_IMAGE_HOSTS", "192.168.1.4")
    monkeypatch.setenv("AI_ALLOW_HTTP_HOSTS", "192.168.1.4")
    assert main._validate_image_url("http://192.168.1.4:3000/uploads/foto.png") is None

    monkeypatch.setenv("AI_ALLOWED_IMAGE_HOSTS", "127.0.0.1")
    with pytest.raises(main.HTTPException) as error:
        main._validate_image_url("http://192.168.1.4:3000/uploads/foto.png")
    assert error.value.status_code == 422

    # Host privat yang diizinkan tetap tidak boleh memakai HTTP bila tidak ada di AI_ALLOW_HTTP_HOSTS.
    monkeypatch.setenv("AI_ALLOWED_IMAGE_HOSTS", "192.168.1.4")
    monkeypatch.setenv("AI_ALLOW_HTTP_HOSTS", "127.0.0.1")
    with pytest.raises(main.HTTPException) as error:
        main._validate_image_url("http://192.168.1.4:3000/uploads/foto.png")
    assert error.value.status_code == 422


def test_health_is_not_ready_without_models(monkeypatch):
    with client(monkeypatch) as api:
        assert api.get("/health").json() == {"ok": True, "ready": True}
        main.app.state.vision = None
        response = api.get("/health")
        assert response.status_code == 503
        assert response.json() == {"ok": False, "ready": False}


def test_capacity_rejects_overload_before_downloading_and_recovers(monkeypatch):
    with client(monkeypatch) as api:
        def unexpected_download(_):
            pytest.fail("busy request must not download an image")
        monkeypatch.setattr(main, "download_image", unexpected_download)
        headers = {"Authorization": f"Bearer {TEST_TOKEN}"}
        assert main.app.state.capacity.acquire(blocking=False)
        try:
            response = api.post("/autofill", headers=headers, json={"imageUrl": "http://127.0.0.1/photo.png"})
            assert response.status_code == 503
            assert response.headers["Retry-After"] == "1"
            assert api.post("/embed", headers=headers, json={"text": "Dompet"}).status_code == 503
        finally:
            main.app.state.capacity.release()
        assert api.post("/embed", headers=headers, json={"text": "Dompet"}).status_code == 200


def test_capacity_is_released_on_download_error(monkeypatch):
    with client(monkeypatch) as api:
        def fail(_):
            raise main.HTTPException(status_code=413, detail="test")
        monkeypatch.setattr(main, "download_image", fail)
        headers = {"Authorization": f"Bearer {TEST_TOKEN}"}
        assert api.post("/autofill", headers=headers, json={"imageUrl": "http://127.0.0.1/photo.png"}).status_code == 413
        assert api.post("/embed", headers=headers, json={"text": "Dompet"}).status_code == 200


@pytest.mark.parametrize("url", [
    "https://user:password@backend.example.edu/photo.png",
    "http://backend.example.edu/photo.png", "https://169.254.169.254/latest/meta-data/",
    "https://backend.example.edu.attacker.example/photo.png",
])
def test_unsafe_image_urls_are_rejected(monkeypatch, url):
    monkeypatch.setenv("AI_ALLOWED_IMAGE_HOSTS", "backend.example.edu,169.254.169.254")
    with pytest.raises(main.HTTPException) as error:
        main._validate_image_url(url)
    assert error.value.status_code == 422


def test_non_ascii_invalid_token_is_unauthorized_not_server_error(monkeypatch):
    monkeypatch.setenv("AI_SERVICE_TOKEN", TEST_TOKEN)
    with pytest.raises(main.HTTPException) as error:
        main.require_token("Bearer salah-é")
    assert error.value.status_code == 401
