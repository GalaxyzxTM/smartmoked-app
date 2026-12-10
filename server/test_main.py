"""Server tests. Run from this folder: pytest"""

from fastapi.testclient import TestClient

from main import app

# TestClient calls the app directly in memory: no real server or port needed.
client = TestClient(app)


def test_health_returns_ok():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}
