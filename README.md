# SmartMoked

A smart complaint hotline. Residents report a problem in their own words and follow its status; staff handle their
department's reports in a work queue. *Moked* (מוקד) is Hebrew for a service hotline.

The project has two parts: a Flutter app and a small Python server it talks to.

## Repository layout

| Folder | Contents |
|---|---|
| `frontend/` | Flutter (Dart) app, Android first, also runs in a browser |
| `server/` | Python FastAPI server: the app's data and rules |
| `docs/` | Architecture and the feature PRDs |
| `.github/workflows/` | Continuous integration for the app and the server |

## Requirements

- Flutter 3.50.2 (stable), with the Android SDK and an Android emulator for the mobile run
- Python 3.14

## Run the server

From the `server/` folder, once:

```
python -m venv .venv
.venv\Scripts\activate          (Windows)   |   source .venv/bin/activate   (macOS / Linux)
pip install -r requirements.txt
```

Then, every time:

```
uvicorn main:app --reload
```

The server answers at `http://127.0.0.1:8000`. Its interactive API page is `http://127.0.0.1:8000/docs`, and
`http://127.0.0.1:8000/health` returns `{"status": "ok"}`.

## Run the app

Start the server first, then from the `frontend/` folder:

```
flutter pub get
flutter run
```

Pick the Android emulator or a browser when asked.

## Tests

```
cd server   && pytest
cd frontend && flutter analyze --no-fatal-infos && flutter test
```

GitHub Actions runs the same checks on every push (`.github/workflows/`).
