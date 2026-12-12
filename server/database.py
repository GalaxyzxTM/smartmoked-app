"""SmartMoked data: one SQLite file on the server.

SQLite is a whole database inside one file, built into Python (no install).
This module owns that file: it creates the tables, adds the demo accounts,
and answers questions about users. main.py never writes SQL itself.
"""

import hashlib
import hmac
import os
import secrets
import sqlite3
from contextlib import contextmanager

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


def init_db():
    """Create the users table if missing; add the demo accounts if it is empty."""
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
