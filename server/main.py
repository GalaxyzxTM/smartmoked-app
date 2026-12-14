"""SmartMoked server: the app's only backend.

The Flutter app sends every request here over HTTP and gets JSON back.
Endpoints are added feature by feature; this file is the entry point.
Run: uvicorn main:app --reload   (then open http://127.0.0.1:8000/docs)
"""

import secrets
from contextlib import asynccontextmanager

from fastapi import FastAPI, Header, HTTPException, Request, Response
from fastapi.exception_handlers import request_validation_exception_handler
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

import database

# Load the demo reports into a new database. The tests switch this off, so each
# test starts with no reports.
DEMO_REPORTS = True


@asynccontextmanager
async def lifespan(app):
    # Runs once when the server starts (before the first request):
    # make sure the database file, its tables and the demo accounts exist;
    # a new file also gets the demo reports.
    database.init_db(demo_reports=DEMO_REPORTS)
    yield


# One FastAPI object = the whole server. Its title shows on the /docs page.
app = FastAPI(title="SmartMoked server", lifespan=lifespan)

# CORS: browsers block a web page from calling another address unless the
# server allows it. Needed only for the web version of the app.
app.add_middleware(
    CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"]
)

# Signed-in users: token -> user id. Kept in memory on purpose: a server
# restart signs everyone out, and no token is ever written to disk.
tokens = {}


class LoginRequest(BaseModel):
    # The JSON body the app sends to /login. FastAPI checks its shape and
    # answers 422 by itself if a field is missing or too long. The limits stop
    # a caller from making the server hash a huge password (254 = the longest
    # valid email address).
    email: str = Field(max_length=254)
    password: str = Field(max_length=128)


class ComplaintRequest(BaseModel):
    # Missing text fields arrive as "" so that check_complaint answers them
    # with a clear 400 message. Any extra field (a ticket, a status) is ignored:
    # those are set by the server only. The max_length values are a first,
    # generous stop for huge bodies (spaces around the text still fit);
    # check_complaint applies the exact rules.
    description: str = Field(default="", max_length=4000)
    address: str = Field(default="", max_length=1000)
    group: str = Field(default="Not sure", max_length=50)
    request_id: str = Field(default="", max_length=64)


@app.exception_handler(RequestValidationError)
async def validation_error(request: Request, exc: RequestValidationError):
    # A report in the wrong shape (not JSON, a number instead of text, far too
    # long) is an invalid report: 400, like every other broken rule. Other
    # endpoints keep FastAPI's usual 422.
    if request.url.path == "/complaints":
        # The body is checked before the endpoint runs, so the order of the
        # checks is kept here too: who are you (401), are you allowed (403),
        # and only then is the data right (400).
        user_id = tokens.get(bearer_token(request.headers.get("authorization")))
        user = database.find_user_by_id(user_id) if user_id is not None else None
        if user is None:
            return JSONResponse(status_code=401, content={"detail": "Please sign in again"})
        if request.method == "POST" and user["role"] != "resident":
            return JSONResponse(
                status_code=403, content={"detail": "Only residents can send reports"}
            )
        return JSONResponse(status_code=400, content={"detail": "Invalid report"})
    return await request_validation_exception_handler(request, exc)


def bearer_token(authorization):
    """Return the token from an "Authorization: Bearer <token>" header, or None.
    The word "Bearer" may have any capitals, as HTTP allows."""
    if not authorization:
        return None
    parts = authorization.split()
    if len(parts) != 2 or parts[0].lower() != "bearer":
        return None
    return parts[1]


@app.get("/health")
def health():
    # A cheap "are you alive?" check: the app and the tests call it to confirm
    # the server is reachable before doing real work.
    return {"status": "ok"}


@app.post("/login")
def login(body: LoginRequest):
    # Emails are compared trimmed and in lower case: "Resident1@..." works too.
    user = database.check_login(body.email.strip().lower(), body.password)
    if user is None:
        # One message for a wrong email and a wrong password alike, so nobody
        # can find out which emails have accounts.
        raise HTTPException(status_code=401, detail="Email or password is incorrect")
    # A long random string, impossible to guess; the app sends it back with
    # every later request so the server knows who is asking.
    token = secrets.token_urlsafe(32)
    tokens[token] = user["id"]
    return {"token": token, "role": user["role"], "department": user["department"]}


@app.post("/logout")
def logout(authorization: str | None = Header(default=None)):
    # Forgetting the token makes it useless; an unknown or missing token is
    # fine (already signed out), so logout always answers 200.
    token = bearer_token(authorization)
    if token:
        tokens.pop(token, None)
    return {"status": "signed out"}


def current_user(authorization):
    """Return the signed-in user for this request, or answer 401."""
    user_id = tokens.get(bearer_token(authorization))
    user = database.find_user_by_id(user_id) if user_id is not None else None
    if user is None:
        raise HTTPException(status_code=401, detail="Please sign in again")
    return user


def current_resident(authorization):
    """The signed-in user if they are a resident: 401 first (who are you?),
    then 403 (are you allowed?)."""
    user = current_user(authorization)
    if user["role"] != "resident":
        raise HTTPException(status_code=403, detail="Only residents can do this")
    return user


def current_staff(authorization):
    """The signed-in user if they are staff: 401 first, then 403."""
    user = current_user(authorization)
    if user["role"] != "staff":
        raise HTTPException(status_code=403, detail="Only staff can do this")
    return user


# The characters the app's trim() removes (Dart's list), written as numbers so
# they stay visible. Python's plain strip() removes a few more, which would let
# the app accept a report the server then refuses; with one list both agree.
WHITESPACE = "".join(
    chr(code)
    for code in (
        0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20, 0x85, 0xA0, 0x1680,
        *range(0x2000, 0x200B),  # U+2000 to U+200A
        0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF,
    )
)


def check_complaint(body):
    """Apply the data rules of the F2 PRD (section 7); answer 400 if one fails.

    Python's len() counts Unicode code points - the app counts the same way,
    so both sides agree on what "1000 characters" means.
    """
    description = body.description.strip(WHITESPACE)
    address = body.address.strip(WHITESPACE)
    try:
        # A lone half of an emoji (a "surrogate") cannot be stored. The request
        # check usually refuses it first; this is the safety net, so it is
        # always an invalid report (400), never a server error (500).
        description.encode("utf-8")
        address.encode("utf-8")
    except UnicodeEncodeError:
        raise HTTPException(400, "Invalid report")
    if not 10 <= len(description) <= 1000:
        raise HTTPException(400, "Please describe the problem in 10 to 1000 characters")
    if not 5 <= len(address) <= 200:
        raise HTTPException(400, "Add an address of 5 to 200 characters")
    if body.group not in database.GROUPS:
        raise HTTPException(400, "Unknown group")
    if not 1 <= len(body.request_id) <= 64:
        raise HTTPException(400, "Invalid request id")
    return description, address


@app.post("/complaints")
def create_complaint(
    body: ComplaintRequest,
    response: Response,
    authorization: str | None = Header(default=None),
):
    user = current_user(authorization)
    if user["role"] != "resident":
        raise HTTPException(status_code=403, detail="Only residents can send reports")
    description, address = check_complaint(body)
    ticket, is_new = database.create_complaint(
        user["id"], description, address, body.group, body.request_id
    )
    # 201 = a new complaint was created; 200 = this report was already saved
    # (a repeat), and its first ticket is returned.
    response.status_code = 201 if is_new else 200
    return {"ticket": ticket, "status": database.FIRST_STATUS}


@app.get("/complaints")
def list_complaints(authorization: str | None = Header(default=None)):
    # Only the signed-in resident's own complaints, newest first (FR-3, FR-29).
    user = current_resident(authorization)
    return database.list_complaints(user["id"])


@app.get("/complaints/{ticket}")
def get_complaint(ticket: str, authorization: str | None = Header(default=None)):
    user = current_resident(authorization)
    complaint_id = database.ticket_id(ticket)
    complaint = database.get_complaint(user["id"], complaint_id) if complaint_id else None
    if complaint is None:
        # The same answer for "no such ticket" and "someone else's ticket", so
        # guessing numbers reveals nothing (AC-F3.10).
        raise HTTPException(status_code=404, detail="Report not found")
    return complaint


@app.get("/queue")
def work_queue(authorization: str | None = Header(default=None)):
    # The signed-in staff member's department queue, oldest first (FR-4, FR-20, FR-24).
    user = current_staff(authorization)
    return database.list_queue(user["department"])
