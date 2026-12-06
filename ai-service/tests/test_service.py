from PIL import Image
from fastapi.testclient import TestClient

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
