# SmartMoked - architecture

## The parts

```
Flutter app (frontend/)  --HTTP + JSON-->  Python FastAPI server (server/)  -->  SQLite database file
```

- **The app** shows the screens and sends every request to the server. It holds no business rules and no secrets.
- **The server** owns the data and the rules: who may see which report, how a report moves between states.
  FastAPI checks each request's shape and lists every endpoint on its `/docs` page.
- **The database** (added with the first feature that stores data) is one SQLite file next to the server (Python's built-in `sqlite3`). It is created on first start
  and is not stored in the repository.

## Why this shape

- Anything inside the app reaches every phone that installs it; anything on the server stays private. Rules and any
  future service keys therefore live on the server.
- One server, one database file, no cloud setup: the whole system runs on one computer for development and the demo.

## App structure (grows feature by feature)

| Folder | Holds |
|---|---|
| `lib/screens/` | one file per screen |
| `lib/models/` | plain data classes with `fromJson` |
| `lib/services/` | the one class that does all HTTP calls |

## Server structure

| File | Holds |
|---|---|
| `main.py` | the FastAPI app and its endpoints |
| `test_main.py` | the server tests (FastAPI `TestClient`) |
| `requirements.txt` | exact package versions |
