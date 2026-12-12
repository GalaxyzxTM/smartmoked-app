"""Server tests. Run from this folder: pytest"""

import os

import pytest
from fastapi.testclient import TestClient

import database
import main


@pytest.fixture
def client(tmp_path, monkeypatch):
    # Each test gets its own fresh database file in a temporary folder, so
    # tests never touch the real data and never affect each other.
    monkeypatch.setattr(database, "DB_PATH", str(tmp_path / "test.db"))
    main.tokens.clear()
    # "with" runs the server's startup (creates tables + demo accounts).
    # TestClient calls the app directly in memory: no real server or port.
    with TestClient(main.app) as test_client:
        yield test_client


def login(client, email, password="demo1234"):
    return client.post("/login", json={"email": email, "password": password})


def test_health_returns_ok(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_login_resident(client):  # AC-13.1
    response = login(client, "resident1@smartmoked.test")
    assert response.status_code == 200
    body = response.json()
    assert body["role"] == "resident"
    assert body["department"] is None
    assert len(body["token"]) > 20


def test_login_staff(client):  # AC-13.1b
    # Capitals and spaces in the email still work.
    response = login(client, "  Triage@SmartMoked.test ")
    assert response.status_code == 200
    assert response.json()["role"] == "staff"
    assert response.json()["department"] == "Triage"


def test_login_wrong_password(client):  # AC-13.2
    response = login(client, "resident1@smartmoked.test", "wrong")
    assert response.status_code == 401
    assert response.json()["detail"] == "Email or password is incorrect"


def test_login_unknown_email(client):  # AC-13.2: same answer as a wrong password
    response = login(client, "nobody@smartmoked.test")
    assert response.status_code == 401
    assert response.json()["detail"] == "Email or password is incorrect"


def test_logout_ends_token(client):  # AC-13.5
    token = login(client, "roads@smartmoked.test").json()["token"]
    assert token in main.tokens
    response = client.post("/logout", headers={"Authorization": f"Bearer {token}"})
    assert response.status_code == 200
    assert token not in main.tokens


def test_logout_accepts_any_capitals(client):  # "bearer" is as good as "Bearer"
    token = login(client, "roads@smartmoked.test").json()["token"]
    client.post("/logout", headers={"Authorization": f"bearer {token}"})
    assert token not in main.tokens


def test_login_too_long_password(client):  # input limit: no huge hashing work
    response = login(client, "resident1@smartmoked.test", "x" * 129)
    assert response.status_code == 422


def test_unknown_email_still_hashes(client, monkeypatch):  # no timing difference
    calls = []
    real_hash = database.hash_password
    monkeypatch.setattr(
        database, "hash_password", lambda p, s: calls.append(1) or real_hash(p, s)
    )
    login(client, "nobody@smartmoked.test")
    assert len(calls) == 1  # same hashing work as a wrong password


def test_db_path_is_next_to_the_code():  # not wherever the server was started
    # No fixture here, so DB_PATH has its real default value.
    server_folder = os.path.dirname(os.path.abspath(database.__file__))
    assert database.DB_PATH == os.path.join(server_folder, "smartmoked.db")


def test_passwords_stored_hashed(client):  # NFR-F1.3
    with database.connect() as conn:
        row = conn.execute(
            "SELECT password_hash FROM users WHERE email = ?",
            ("resident1@smartmoked.test",),
        ).fetchone()
    assert row["password_hash"] != "demo1234"
    assert len(row["password_hash"]) == 64  # SHA-256 = 32 bytes = 64 hex characters
