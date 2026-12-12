"""Server tests. Run from this folder: pytest"""

import os
import sqlite3
import threading
import time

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


def test_login_too_long_email(client):  # 254 is the longest valid email
    response = login(client, "a" * 243 + "@example.com", "demo1234")  # 255 characters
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


def test_wrong_shape_still_checks_who_first(client):  # 401, then 403, then 400
    bad_body = report(description=None)
    assert client.post("/complaints", json=bad_body).status_code == 401
    staff = auth(client, "triage@smartmoked.test")
    assert client.post("/complaints", json=bad_body, headers=staff).status_code == 403
    assert client.post("/complaints", json=bad_body, headers=auth(client)).status_code == 400


def test_broken_character_is_invalid_not_error(client):  # AC-F2.15: 400, never 500
    body = '{"description": "Broken \\ud800 streetlight here", "address": "Herzl 12",' \
           ' "group": "Not sure", "request_id": "req-1"}'
    headers = {**auth(client), "Content-Type": "application/json"}
    response = client.post("/complaints", content=body.encode(), headers=headers)
    assert response.status_code == 400
    assert complaint_count() == 0


def test_server_trims_like_the_app(client):  # same "at least 10" on both sides
    # U+001C..U+001F count as spaces for Python's strip() but not for the app's
    # trim(): the server must not remove them either.
    headers = auth(client)
    body = report(description="\x1c" + "streetlit")  # 10 characters for the app
    assert client.post("/complaints", json=body, headers=headers).status_code == 201
    # ...while what the app trims is trimmed - here U+FEFF, which Python's plain
    # strip() would keep.
    padded = report(description=chr(0xFEFF) + "streetlit", request_id="req-2")
    assert client.post("/complaints", json=padded, headers=headers).status_code == 400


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


# ---- F3: My Reports and Report Details ------------------------------------


def send(client, headers, n=1, **changes):
    """Send n reports and return their tickets in send order."""
    return [
        client.post("/complaints", json=report(request_id=f"r{i}", **changes), headers=headers)
        .json()["ticket"]
        for i in range(n)
    ]


def test_list_empty(client):  # AC-3.2
    response = client.get("/complaints", headers=auth(client))
    assert response.status_code == 200
    assert response.json() == []


def test_list_newest_first(client):  # AC-F3.3
    headers = auth(client)
    send(client, headers, 2)
    rows = client.get("/complaints", headers=headers).json()
    assert [r["ticket"] for r in rows] == ["SM-1002", "SM-1001"]
    assert rows[0]["status"] == "In triage"
    assert rows[0]["description"] == STREETLIGHT
    assert rows[0]["updated_at"]


def test_list_text_is_cut_to_200(client):  # NFR-F3.1
    headers = auth(client)
    send(client, headers, description="a" * 900)
    assert len(client.get("/complaints", headers=headers).json()[0]["description"]) == 200
    assert len(client.get("/complaints/SM-1001", headers=headers).json()["description"]) == 900


def test_list_only_own(client):  # AC-F3.10, FR-3
    send(client, auth(client))
    other = client.get("/complaints", headers=auth(client, "resident2@smartmoked.test"))
    assert other.json() == []


def test_details_own_complaint(client):  # AC-F3.5
    headers = auth(client)
    send(client, headers)
    details = client.get("/complaints/SM-1001", headers=headers).json()
    assert details["ticket"] == "SM-1001"
    assert details["description"] == STREETLIGHT
    assert details["address"] == "Herzl 12"
    assert details["group"] == "Not sure"
    assert details["category"] is None and details["department"] is None
    assert details["created_at"] == details["updated_at"]
    assert details["notes"] == []


def test_details_show_status_and_notes(client):  # AC-3.1 (data put in directly)
    headers = auth(client)
    send(client, headers)
    with database.connect() as conn:
        conn.execute("UPDATE complaints SET status = 'In progress' WHERE id = 1")
        for text, for_resident in (("A crew is on the way", 1), ("Internal: check budget", 0),
                                   ("Fixed tomorrow", 1)):
            conn.execute(
                "INSERT INTO notes (complaint_id, text, for_resident, created_at)"
                " VALUES (1, ?, ?, '2026-12-12T10:00:00+00:00')",
                (text, for_resident),
            )
    assert client.get("/complaints", headers=headers).json()[0]["status"] == "In progress"
    details = client.get("/complaints/SM-1001", headers=headers).json()
    assert details["status"] == "In progress"
    # Only the notes meant for the resident, oldest first.
    assert [n["text"] for n in details["notes"]] == ["A crew is on the way", "Fixed tomorrow"]


def test_other_residents_complaint_not_found(client):  # AC-F3.10
    send(client, auth(client))
    response = client.get("/complaints/SM-1001", headers=auth(client, "resident2@smartmoked.test"))
    assert response.status_code == 404
    assert response.json()["detail"] == "Report not found"


def test_unknown_ticket_not_found(client):  # AC-F3.10: same answer as above
    response = client.get("/complaints/SM-1999", headers=auth(client))
    assert response.status_code == 404
    assert response.json()["detail"] == "Report not found"


def test_bad_ticket_format_not_found(client):  # AC-F3.10: never a crash (500)
    headers = auth(client)
    send(client, headers)
    for bad in ("SM-1000", "SM-0999", "SM-0", "SM-01001", "SM-١٠٠١", "SM-" + "9" * 20, "abc",
                "sm-1001", "SM-1001x", "SM--1"):
        response = client.get(f"/complaints/{bad}", headers=headers)
        assert response.status_code == 404, bad


def test_staff_cannot_read_resident_reports(client):  # AC-F3.11
    send(client, auth(client))
    staff = auth(client, "triage@smartmoked.test")
    assert client.get("/complaints", headers=staff).status_code == 403
    assert client.get("/complaints/SM-1001", headers=staff).status_code == 403


def test_reading_needs_sign_in(client):  # AC-F3.12
    headers = auth(client)
    send(client, headers)
    client.post("/logout", headers=headers)
    for path in ("/complaints", "/complaints/SM-1001"):
        assert client.get(path).status_code == 401
        assert client.get(path, headers=headers).status_code == 401


def test_new_complaint_has_updated_at(client):  # FR-F3.5
    headers = auth(client)
    send(client, headers)
    with database.connect() as conn:
        row = conn.execute("SELECT created_at, updated_at FROM complaints").fetchone()
    assert row["updated_at"] == row["created_at"]


def test_old_database_gets_updated_at(tmp_path, monkeypatch):  # FR-F3.5, migration
    # A database file as F2 left it: complaints without updated_at, one report in it.
    path = str(tmp_path / "old.db")
    old = sqlite3.connect(path)
    old.execute(
        "CREATE TABLE complaints (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL,"
        " description TEXT NOT NULL, address TEXT NOT NULL, group_name TEXT NOT NULL,"
        " status TEXT NOT NULL, created_at TEXT NOT NULL, request_id TEXT NOT NULL,"
        " UNIQUE (user_id, request_id))"
    )
    old.execute(
        "INSERT INTO complaints (user_id, description, address, group_name, status, created_at,"
        " request_id) VALUES (1, ?, 'Herzl 12', 'Not sure', 'In triage',"
        " '2026-12-12T13:59:00+00:00', 'x')",
        (STREETLIGHT,),
    )
    old.commit()
    old.close()

    monkeypatch.setattr(database, "DB_PATH", path)
    database.init_db()  # must not fail, and must keep the report
    with database.connect() as conn:
        row = conn.execute("SELECT description, updated_at FROM complaints").fetchone()
    assert row["description"] == STREETLIGHT
    assert row["updated_at"] == "2026-12-12T13:59:00+00:00"


def test_list_200_is_fast(client):  # NFR-F3.1
    user_id = database.check_login("resident1@smartmoked.test", "demo1234")["id"]
    for i in range(200):
        database.create_complaint(user_id, "a" * 1000, "Herzl 12", "Not sure", f"bulk{i}")
    headers = auth(client)
    start = time.perf_counter()
    rows = client.get("/complaints", headers=headers).json()
    assert time.perf_counter() - start < 2
    assert len(rows) == 200
