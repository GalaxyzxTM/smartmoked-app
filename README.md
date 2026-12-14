# SmartMoked

[![Flutter CI](https://github.com/GalaxyzxTM/smartmoked-app/actions/workflows/flutter-ci.yml/badge.svg)](https://github.com/GalaxyzxTM/smartmoked-app/actions/workflows/flutter-ci.yml)
[![Server CI](https://github.com/GalaxyzxTM/smartmoked-app/actions/workflows/server-ci.yml/badge.svg)](https://github.com/GalaxyzxTM/smartmoked-app/actions/workflows/server-ci.yml)

A smart complaint hotline. Residents report a problem in their own words and follow its status; staff handle their
department's reports in a work queue. *Moked* (מוקד) is Hebrew for a service hotline.

The project has two parts: a Flutter app and a small Python server it talks to.

## Repository layout

| Folder | Contents |
|---|---|
| `frontend/` | Flutter (Dart) app, Android first, also runs in a browser |
| `server/` | Python FastAPI server: the app's data and rules |
| `docs/` | The product PRD, the architecture, the feature PRDs and screenshots |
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

Pick the Android emulator or a browser when asked. The app reaches the server at `10.0.2.2:8000` on the Android
emulator (the emulator's name for this computer) and at `localhost:8000` in a browser; other targets (a real phone,
desktop) need the address changed in `frontend/lib/config.dart`.

Signing out removes the sign-in on the server. If the server cannot be reached at that moment, the app still returns
to Sign in; the old sign-in then ends when the server restarts.

## Demo accounts

The server creates these on its first start (invented demo data; password `demo1234` for all):

| Email | Role | Opens |
|---|---|---|
| `resident1@smartmoked.test` | Resident | My Reports |
| `resident2@smartmoked.test` | Resident | My Reports |
| `triage@smartmoked.test` | Staff, Triage | Work Queue – Triage |
| `roads@smartmoked.test` | Staff, Roads | Work Queue – Roads |

The data lives in `server/smartmoked.db` (created automatically, not in Git). Delete that file to start fresh.

## Features

| Feature | PRD |
|---|---|
| F1 Sign in and sign out | [docs/prd/F1_sign_in.md](docs/prd/F1_sign_in.md) |
| F2 New Report (resident) | [docs/prd/F2_new_report.md](docs/prd/F2_new_report.md) |
| F3 My Reports and Report Details (resident) | [docs/prd/F3_my_reports.md](docs/prd/F3_my_reports.md) |
| F4 Work Queue (staff) | [docs/prd/F4_work_queue.md](docs/prd/F4_work_queue.md) |

Each feature PRD carries two kinds of IDs. Short ones (US-3, FR-5) are the product-level requirements of SmartMoked
that the feature implements, defined in the product PRD
([docs/SmartMoked_Product_PRD.pdf](docs/SmartMoked_Product_PRD.pdf)); IDs with the feature number (US-F4.1, FR-F2.3,
AC-F3.8) belong to that feature alone. The PRD's last section maps every acceptance criterion to its automatic test and
a manual check.

The product PRD describes the whole product, including the AI classification and the staff actions; the features
above are the parts built so far.

## Screenshots

| Sign in | New Report | Confirmation |
|---|---|---|
| ![Sign in](docs/screenshots/01_sign_in.png) | ![New Report](docs/screenshots/02_new_report.png) | ![Confirmation](docs/screenshots/03_confirmation.png) |

| My Reports | Report Details | Work Queue |
|---|---|---|
| ![My Reports](docs/screenshots/04_my_reports.png) | ![Report Details](docs/screenshots/05_report_details.png) | ![Work Queue](docs/screenshots/06_work_queue.png) |

## Known limits

- No AI classification yet: every new report goes to the Triage department's queue with the status *In triage*.
- Staff can see their queue but not yet change a report's status or write notes, so no staff notes appear yet.
- The address is typed; the phone's location is not used yet.
- The demo runs over plain HTTP on one computer (server and emulator together); a real deployment needs HTTPS.
- Accounts are the four demo accounts; there is no sign-up.

## Tests

```
cd server   && pytest
cd frontend && flutter analyze --no-fatal-infos && flutter test
```

GitHub Actions runs the same checks on every push (`.github/workflows/`).
