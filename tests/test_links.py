from fastapi.testclient import TestClient

from app.main import app


def test_create_follow_and_count():
    with TestClient(app) as client:
        created = client.post("/links", json={"url": "https://example.com/page"})
        assert created.status_code == 201
        code = created.json()["code"]
        assert len(code) == 7

        followed = client.get(f"/{code}", follow_redirects=False)
        assert followed.status_code == 307
        assert followed.headers["location"] == "https://example.com/page"

        stats = client.get(f"/links/{code}/stats").json()
        assert stats["clicks"] == 1


def test_rejects_invalid_url():
    with TestClient(app) as client:
        assert client.post("/links", json={"url": "not a url"}).status_code == 422


def test_unknown_code_is_404():
    with TestClient(app) as client:
        assert client.get("/nope123", follow_redirects=False).status_code == 404
