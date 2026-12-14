"""SmartMoked data: one SQLite file on the server.

SQLite is a whole database inside one file, built into Python (no install).
This module owns that file: it creates the tables, adds the demo accounts,
and answers questions about users. main.py never writes SQL itself.
"""

import hashlib
import hmac
import os
import re
import secrets
import sqlite3
from contextlib import contextmanager
from datetime import datetime, timedelta, timezone

# Where the database file lives: always next to this file, whichever folder the
# server is started from. Tests point this at a temporary file.
DB_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "smartmoked.db")

# PBKDF2 repeats the hash this many times, so guessing passwords from a
# stolen file is slow. 600,000 is the current OWASP advice for SHA-256.
HASH_ROUNDS = 600_000

# Ready-made accounts (invented demo data): email, password, role, department.
DEMO_USERS = [
    ("resident1@smartmoked.test", "demo1234", "resident", None),
    ("resident2@smartmoked.test", "demo1234", "resident", None),
    ("triage@smartmoked.test", "demo1234", "staff", "Triage"),
    ("roads@smartmoked.test", "demo1234", "staff", "Roads"),
]

# The broad groups a resident may choose for a report ("Not sure" = default).
GROUPS = ("Not sure", "Infrastructure", "Environment", "Safety hazard")

# Every new report starts here; staff move it on in later features.
FIRST_STATUS = "In triage"

# Used to hash the typed password even when the email is unknown, so a wrong
# email takes as long as a wrong password (see check_login).
DUMMY_SALT = secrets.token_hex(16)


@contextmanager
def connect():
    """Use as `with connect() as conn:` - saves the changes and closes the file
    at the end of the block, even if an error happens inside it."""
    conn = sqlite3.connect(DB_PATH)
    # row_factory lets us read a column by name: row["email"] instead of row[1].
    conn.row_factory = sqlite3.Row
    try:
        yield conn
        conn.commit()
    finally:
        conn.close()


def hash_password(password, salt_hex):
    # The salt is random per user, so two equal passwords get different hashes
    # and a ready-made table of common-password hashes is useless.
    digest = hashlib.pbkdf2_hmac(
        "sha256", password.encode("utf-8"), bytes.fromhex(salt_hex), HASH_ROUNDS
    )
    return digest.hex()


def init_db(demo_reports=False):
    """Create the tables if missing; add the demo accounts if there are none.
    With demo_reports, a new database also gets the demo reports."""
    with connect() as conn:
        conn.execute(
            """CREATE TABLE IF NOT EXISTS users (
                   id            INTEGER PRIMARY KEY AUTOINCREMENT,
                   email         TEXT NOT NULL UNIQUE,
                   password_hash TEXT NOT NULL,
                   salt          TEXT NOT NULL,
                   role          TEXT NOT NULL,      -- 'resident' or 'staff'
                   department    TEXT                -- staff only, e.g. 'Triage'
               )"""
        )
        conn.execute(
            """CREATE TABLE IF NOT EXISTS complaints (
                   id          INTEGER PRIMARY KEY AUTOINCREMENT,
                   user_id     INTEGER NOT NULL REFERENCES users(id),
                   description TEXT NOT NULL,
                   address     TEXT NOT NULL,
                   group_name  TEXT NOT NULL,
                   status      TEXT NOT NULL,
                   created_at  TEXT NOT NULL,      -- UTC, ISO 8601
                   request_id  TEXT NOT NULL,      -- made by the app, one per report
                   updated_at  TEXT,               -- last change; = created_at at first
                   department  TEXT,               -- routed to; empty until routed
                   UNIQUE (user_id, request_id)    -- a repeat cannot become a 2nd row
               )"""
        )
        # A database file from before "last change" existed lacks the column.
        # SQLite cannot add a NOT NULL column without a default, so it is added
        # as optional and then filled with the date sent: no report is lost.
        columns = [row["name"] for row in conn.execute("PRAGMA table_info(complaints)")]
        if "updated_at" not in columns:
            conn.execute("ALTER TABLE complaints ADD COLUMN updated_at TEXT")
        conn.execute("UPDATE complaints SET updated_at = created_at WHERE updated_at IS NULL")
        # The department a complaint is routed to (F4): empty until triage
        # routes it. An older file gets the column, empty; no report is lost.
        if "department" not in columns:
            conn.execute("ALTER TABLE complaints ADD COLUMN department TEXT")
        conn.execute(
            """CREATE TABLE IF NOT EXISTS notes (
                   id           INTEGER PRIMARY KEY AUTOINCREMENT,
                   complaint_id INTEGER NOT NULL REFERENCES complaints(id),
                   text         TEXT NOT NULL,      -- up to 500 characters
                   for_resident INTEGER NOT NULL,   -- 1 = the resident sees it, 0 = staff only
                   created_at   TEXT NOT NULL
               )"""
        )
        count = conn.execute("SELECT COUNT(*) FROM users").fetchone()[0]
        if count == 0:
            for email, password, role, department in DEMO_USERS:
                salt = secrets.token_hex(16)
                # "?" placeholders: values are passed separately, never glued
                # into the SQL text - this is what blocks SQL injection.
                conn.execute(
                    "INSERT INTO users (email, password_hash, salt, role, department)"
                    " VALUES (?, ?, ?, ?, ?)",
                    (email, hash_password(password, salt), salt, role, department),
                )
            if demo_reports:
                add_demo_reports(conn)


# Reports a new database starts with, so every screen has something to show
# (invented demo data): resident email, text, address, group, status,
# department, days ago sent, days ago last changed, notes (text, for resident).
DEMO_REPORTS = [
    ("resident1@smartmoked.test",
     "A large pothole in the right lane near the bus stop.",
     "40 Jabotinsky Road", "Infrastructure", "In progress", "Roads", 4, 1,
     [("A road crew will repair the pothole this week.", 1),
      ("Crew B, asphalt patch, needs a lane closure.", 0)]),
    ("resident1@smartmoked.test",
     "The sidewalk is lifted by tree roots; people trip on it.",
     "7 Rothschild Avenue", "Infrastructure", "Routed", "Roads", 3, 2, []),
    ("resident2@smartmoked.test",
     "Overflowing trash bins behind the community center.",
     "5 HaShalom Street", "Environment", "In triage", None, 2, 2, []),
    ("resident1@smartmoked.test",
     "The streetlight at the corner of the park has been out for three nights.",
     "12 Herzl Street", "Not sure", "In triage", None, 1, 1, []),
]


def add_demo_reports(conn):
    now = datetime.now(timezone.utc)

    def days_ago(days):
        return (now - timedelta(days=days)).isoformat(timespec="seconds")

    for number, (email, text, address, group, status, department, sent, changed,
                 notes) in enumerate(DEMO_REPORTS, start=1):
        user_id = conn.execute("SELECT id FROM users WHERE email = ?", (email,)).fetchone()[0]
        cursor = conn.execute(
            "INSERT INTO complaints (user_id, description, address, group_name, status,"
            " created_at, request_id, updated_at, department)"
            " VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
            (user_id, text, address, group, status, days_ago(sent), f"demo-{number}",
             days_ago(changed), department),
        )
        for note_text, for_resident in notes:
            conn.execute(
                "INSERT INTO notes (complaint_id, text, for_resident, created_at)"
                " VALUES (?, ?, ?, ?)",
                (cursor.lastrowid, note_text, for_resident, days_ago(changed)),
            )


def check_login(email, password):
    """Return the user's row if email and password match, otherwise None."""
    with connect() as conn:
        user = conn.execute(
            "SELECT * FROM users WHERE email = ?", (email,)
        ).fetchone()
    if user is None:
        # Do the same slow hashing anyway: otherwise an unknown email answers
        # in ~2 ms and a known one in ~400 ms, and the timing reveals which
        # emails have accounts.
        hash_password(password, DUMMY_SALT)
        return None
    typed_hash = hash_password(password, user["salt"])
    # compare_digest takes the same time whether the first or the last
    # character differs, so timing cannot leak how close a guess was.
    if not hmac.compare_digest(typed_hash, user["password_hash"]):
        return None
    return user


def find_user_by_id(user_id):
    """Return the user's row, or None if there is no such user."""
    with connect() as conn:
        return conn.execute("SELECT * FROM users WHERE id = ?", (user_id,)).fetchone()


def ticket_for(complaint_id):
    # The ticket number is derived from the row id, so it is unique and is
    # never reused: AUTOINCREMENT never hands out an old id again.
    return f"SM-{1000 + complaint_id}"


def create_complaint(user_id, description, address, group_name, request_id):
    """Save a complaint and return (ticket, is_new).

    The same user sending the same request_id again (a double tap, or a retry
    after a lost answer) gets the first ticket back and no second row.
    """
    created_at = datetime.now(timezone.utc).isoformat(timespec="seconds")
    with connect() as conn:
        # ON CONFLICT DO NOTHING lets the database itself refuse the repeat in
        # one step, so two copies arriving at the same moment still make one row.
        cursor = conn.execute(
            "INSERT INTO complaints (user_id, description, address, group_name,"
            " status, created_at, request_id, updated_at)"
            " VALUES (?, ?, ?, ?, ?, ?, ?, ?)"
            " ON CONFLICT (user_id, request_id) DO NOTHING",
            (user_id, description, address, group_name, FIRST_STATUS, created_at,
             request_id, created_at),
        )
        is_new = cursor.rowcount == 1
        row = conn.execute(
            "SELECT id FROM complaints WHERE user_id = ? AND request_id = ?",
            (user_id, request_id),
        ).fetchone()
    return ticket_for(row["id"]), is_new


def ticket_id(ticket):
    """"SM-1001" -> 1. Anything else (another format, other digits, a number
    too big for the database, SM-1000 or lower) -> None, answered as not found."""
    # re.ASCII: only 0-9 count as digits (int() would accept e.g. Arabic-Indic).
    # [1-9] first: no leading zero, so each ticket has exactly one spelling.
    match = re.fullmatch(r"SM-([1-9]\d{0,8})", ticket, re.ASCII)
    if match is None:
        return None
    complaint_id = int(match.group(1)) - 1000
    return complaint_id if complaint_id >= 1 else None


# How much of each text the list carries: the row shows two lines anyway.
LIST_TEXT_LENGTH = 200


def list_complaints(user_id):
    """The user's own complaints, newest sent first (id = send order, no ties)."""
    with connect() as conn:
        rows = conn.execute(
            "SELECT id, status, description, updated_at FROM complaints"
            " WHERE user_id = ? ORDER BY id DESC",
            (user_id,),
        ).fetchall()
    return [
        {
            "ticket": ticket_for(row["id"]),
            "status": row["status"],
            "description": row["description"][:LIST_TEXT_LENGTH],
            "updated_at": row["updated_at"],
        }
        for row in rows
    ]


# The department that reviews new complaints, and the statuses a complaint has
# while it is with any other department.
TRIAGE = "Triage"
DEPARTMENT_STATUSES = ("Routed", "In progress")


def list_queue(department):
    """The complaints a staff member's department must handle, oldest sent
    first: Triage gets every complaint In triage; any other department those
    routed to it or in progress with it. Who sent a complaint is never part of
    it. A staff account without a department gets an empty queue."""
    if department is None:
        return []
    with connect() as conn:
        if department == TRIAGE:
            rows = conn.execute(
                "SELECT * FROM complaints WHERE status = ? ORDER BY id",
                (FIRST_STATUS,),
            ).fetchall()
        else:
            rows = conn.execute(
                "SELECT * FROM complaints WHERE department = ? AND status IN (?, ?)"
                " ORDER BY id",
                (department, *DEPARTMENT_STATUSES),
            ).fetchall()
    return [
        {
            "ticket": ticket_for(row["id"]),
            "status": row["status"],
            "description": row["description"][:LIST_TEXT_LENGTH],
            "address": row["address"],
            "group": row["group_name"],
            "created_at": row["created_at"],
        }
        for row in rows
    ]


def get_complaint(user_id, complaint_id):
    """One complaint with the notes meant for the resident, or None if it does
    not exist OR belongs to someone else - the caller cannot tell which."""
    with connect() as conn:
        row = conn.execute(
            "SELECT * FROM complaints WHERE id = ? AND user_id = ?",
            (complaint_id, user_id),
        ).fetchone()
        if row is None:
            return None
        notes = conn.execute(
            "SELECT text, created_at FROM notes"
            " WHERE complaint_id = ? AND for_resident = 1 ORDER BY id",
            (complaint_id,),
        ).fetchall()
    return {
        "ticket": ticket_for(row["id"]),
        "status": row["status"],
        "description": row["description"],
        "address": row["address"],
        "group": row["group_name"],
        # Category is set by AI classification (F6) or triage staff; until then
        # there is none. Department is empty until the complaint is routed.
        "category": None,
        "department": row["department"],
        "created_at": row["created_at"],
        "updated_at": row["updated_at"],
        "notes": [{"text": n["text"], "created_at": n["created_at"]} for n in notes],
    }
