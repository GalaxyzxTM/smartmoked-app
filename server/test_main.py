"""Server tests. Run from this folder: pytest"""

import os
import threading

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


# ---- F2: New report -------------------------------------------------------

STREETLIGHT = "The streetlight next to building 12 has been out for three days"


def auth(client, email="resident1@smartmoked.test"):
    token = login(client, email).json()["token"]
    return {"Authorization": f"Bearer {token}"}


def report(**changes):
    body = {
        "description": STREETLIGHT,
        "address": "Herzl 12",
        "group": "Not sure",
        "request_id": "req-1",
    }
    body.update(changes)
    return body


def complaint_count():
    with database.connect() as conn:
        return conn.execute("SELECT COUNT(*) FROM complaints").fetchone()[0]


def test_create_complaint(client):  # AC-1.1
    response = client.post("/complaints", json=report(), headers=auth(client))
    assert response.status_code == 201
    assert response.json() == {"ticket": "SM-1001", "status": "In triage"}
    with database.connect() as conn:
        row = conn.execute("SELECT * FROM complaints").fetchone()
    assert row["description"] == STREETLIGHT
    assert row["group_name"] == "Not sure"
    assert row["created_at"]


def test_complaint_short_text(client):  # AC-1.2: spaces do not count
    response = client.post(
        "/complaints", json=report(description="   short    "), headers=auth(client)
    )
    assert response.status_code == 400
    assert complaint_count() == 0


def test_complaint_long_text(client):  # AC-1.3: 1000 is fine, 1001 is not
    headers = auth(client)
    ok = client.post("/complaints", json=report(description="a" * 1000), headers=headers)
    assert ok.status_code == 201
    too_long = client.post(
        "/complaints", json=report(description="a" * 1001, request_id="r2"), headers=headers
    )
    assert too_long.status_code == 400


def test_complaint_short_address(client):  # AC-1.4
    response = client.post("/complaints", json=report(address=" abc "), headers=auth(client))
    assert response.status_code == 400


def test_complaint_long_address(client):  # AC-F2.15
    response = client.post("/complaints", json=report(address="a" * 201), headers=auth(client))
    assert response.status_code == 400


def test_complaint_bad_group(client):  # AC-F2.15
    response = client.post("/complaints", json=report(group="Roads"), headers=auth(client))
    assert response.status_code == 400


def test_complaint_bad_request_id(client):  # AC-F2.15
    headers = auth(client)
    for bad in ("", "x" * 65):
        response = client.post("/complaints", json=report(request_id=bad), headers=headers)
        assert response.status_code == 400
    assert complaint_count() == 0


def test_complaint_wrong_shape(client):  # AC-F2.15: wrong type or huge -> 400
    headers = auth(client)
    for bad in (report(description=None), report(address=12345), report(description="a" * 5000)):
        response = client.post("/complaints", json=bad, headers=headers)
        assert response.status_code == 400
    not_json = client.post("/complaints", content=b"not json", headers=headers)
    assert not_json.status_code == 400
    assert complaint_count() == 0


def test_same_request_id_same_ticket(client):  # AC-1.5, AC-F2.7
    headers = auth(client)
    first = client.post("/complaints", json=report(), headers=headers)
    again = client.post("/complaints", json=report(), headers=headers)
    assert first.status_code == 201
    assert again.status_code == 200
    assert again.json()["ticket"] == first.json()["ticket"]
    assert complaint_count() == 1


def test_same_moment_repeat_gives_one_ticket(client):  # NFR-F2.3
    user_id = database.check_login("resident1@smartmoked.test", "demo1234")["id"]
    tickets = []

    def send():
        tickets.append(
            database.create_complaint(user_id, STREETLIGHT, "Herzl 12", "Not sure", "same")[0]
        )

    threads = [threading.Thread(target=send) for _ in range(5)]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()
    assert len(set(tickets)) == 1
    assert complaint_count() == 1


def test_request_id_is_per_user(client):  # two residents may pick the same id
    first = client.post("/complaints", json=report(), headers=auth(client))
    second = client.post(
        "/complaints", json=report(), headers=auth(client, "resident2@smartmoked.test")
    )
    assert second.status_code == 201
    assert second.json()["ticket"] != first.json()["ticket"]


def test_ticket_numbers_increase(client):  # FR-9
    headers = auth(client)
    tickets = [
        client.post("/complaints", json=report(request_id=f"r{n}"), headers=headers).json()["ticket"]
        for n in range(3)
    ]
    assert tickets == ["SM-1001", "SM-1002", "SM-1003"]


def test_client_cannot_set_status_or_ticket(client):  # FR-F2.2
    response = client.post(
        "/complaints",
        json=report(status="Closed", ticket="SM-9999", created_at="2000-01-01"),
        headers=auth(client),
    )
    assert response.json() == {"ticket": "SM-1001", "status": "In triage"}


def test_hebrew_saved_exactly(client):  # AC-F2.12
    hebrew = "פנס הרחוב ליד בניין 12 לא דולק כבר שלושה ימים"
    client.post(
        "/complaints", json=report(description=hebrew, address="הרצל 12"), headers=auth(client)
    )
    with database.connect() as conn:
        row = conn.execute("SELECT description, address FROM complaints").fetchone()
    assert row["description"] == hebrew
    assert row["address"] == "הרצל 12"


def test_staff_cannot_create_complaint(client):  # AC-F2.14
    response = client.post(
        "/complaints", json=report(), headers=auth(client, "triage@smartmoked.test")
    )
    assert response.status_code == 403
    assert complaint_count() == 0


def test_complaint_needs_sign_in(client):  # AC-F2.16
    assert client.post("/complaints", json=report()).status_code == 401
    bad = {"Authorization": "Bearer not-a-real-token"}
    assert client.post("/complaints", json=report(), headers=bad).status_code == 401


def test_old_token_refused_after_logout(client):  # AC-F2.16, completes AC-13.5
    headers = auth(client)
    client.post("/logout", headers=headers)
    response = client.post("/complaints", json=report(), headers=headers)
    assert response.status_code == 401
    assert complaint_count() == 0
