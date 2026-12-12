"""SmartMoked server: the app's only backend.

The Flutter app sends every request here over HTTP and gets JSON back.
Endpoints are added feature by feature; this file is the entry point.
Run: uvicorn main:app --reload   (then open http://127.0.0.1:8000/docs)
"""

import secrets
from contextlib import asynccontextmanager

from fastapi import FastAPI, Header, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel

import database


@asynccontextmanager
async def lifespan(app):
    # Runs once when the server starts (before the first request):
    # make sure the database file, its tables and the demo accounts exist.
    database.init_db()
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
    # answers 422 by itself if a field is missing.
    email: str
    password: str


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
    # The app sends "Authorization: Bearer <token>". Forgetting the token
    # makes it useless; an unknown or missing token is fine (already out).
    if authorization and authorization.startswith("Bearer "):
        tokens.pop(authorization.removeprefix("Bearer "), None)
    return {"status": "signed out"}
