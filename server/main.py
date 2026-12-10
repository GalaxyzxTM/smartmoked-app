"""SmartMoked server: the app's only backend.

The Flutter app sends every request here over HTTP and gets JSON back.
Endpoints are added feature by feature; this file is the entry point.
Run: uvicorn main:app --reload   (then open http://127.0.0.1:8000/docs)
"""

from fastapi import FastAPI

# One FastAPI object = the whole server. Its title shows on the /docs page.
app = FastAPI(title="SmartMoked server")


@app.get("/health")
def health():
    # A cheap "are you alive?" check: the app and the tests call it to confirm
    # the server is reachable before doing real work.
    return {"status": "ok"}
