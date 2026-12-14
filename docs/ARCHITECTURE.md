# SmartMoked - architecture

## The parts

```
Flutter app (frontend/)  --HTTP + JSON-->  Python FastAPI server (server/)  -->  SQLite database file
```

- **The app** shows the screens and sends every request to the server. It holds no business rules and no secrets.
- **The server** owns the data and the rules: who may see which report, what a valid report is, which department's
  queue a report belongs to. FastAPI checks each request's shape and lists every endpoint on its `/docs` page.
- **The database** is one SQLite file next to the server (`server/smartmoked.db`, Python's built-in `sqlite3`). It
  is created on the first start, with the demo accounts and four demo reports, and is not stored in the repository.
  A file from an older version gets any missing column on start, keeping every report.

## Why this shape

- Anything inside the app reaches every phone that installs it; anything on the server stays private. Rules and any
  future service keys therefore live on the server.
- One server, one database file, no cloud setup: the whole system runs on one computer for development and the demo.

## Sign-in

`POST /login` checks the password (PBKDF2 with a per-user salt) and returns a random token with the account's role and
department. The app sends the token as `Authorization: Bearer <token>` on every later request. The server keeps the
tokens in memory, so a restart or `POST /logout` ends every sign-in; the app then answers a 401 by returning to Sign in
with "Your sign-in has expired".

## Endpoints

| Endpoint | Who | What | Feature |
|---|---|---|---|
| `GET /health` | anyone | `{"status": "ok"}` | - |
| `POST /login`, `POST /logout` | anyone | sign in (token, role, department) / end the sign-in | F1 |
| `POST /complaints` | resident | send a report; the same `request_id` twice gives the first ticket back | F2 |
| `GET /complaints` | resident | the resident's own reports, newest first | F3 |
| `GET /complaints/{ticket}` | resident | one of the resident's own reports with the notes meant for them; 404 for anything else | F3 |
| `GET /queue` | staff | the department's queue, oldest first, without who sent each report | F4 |

Every endpoint that needs a sign-in answers 401 first (no or unknown token), then 403 (wrong role).

## Data

| Table | Holds |
|---|---|
| `users` | email, password hash and salt, role (`resident` / `staff`), department (staff) |
| `complaints` | the resident, text, address, group, status, sent and last-change times, the app's request id, the department it is routed to (empty until routed) |
| `notes` | a staff note on a complaint, marked as for the resident or internal |

The ticket number is derived from the row id (`SM-1001` = row 1), so it is unique and never reused.

## App structure

| Path | Holds |
|---|---|
| `lib/main.dart` | the app and the first screen (Sign in); the theme comes from `theme.dart` |
| `lib/theme.dart` | the look in one place: brand colours, header and button gradients, the Material theme |
| `lib/config.dart` | the server address: `10.0.2.2` on Android (the emulator's name for the computer), `localhost` in a browser or on the desktop |
| `lib/navigation.dart` | the one `RouteObserver`, so My Reports reloads when a screen above it closes |
| `lib/screens/` | one file per screen: Sign in, My Reports, New Report, Confirmation, Report Details, Work Queue |
| `lib/models/` | plain data classes with `fromJson` (session, report summary and details, queue item) |
| `lib/services/api_service.dart` | the one class that does all HTTP calls and turns every failure into a message for the user |
| `lib/utils/` | time formatting and text direction (`format.dart`), the character limit counted like the server (`text_limit.dart`) |
| `lib/widgets/load_states.dart` | the failed-load message and the out-of-date banner shared by the list screens |
| `lib/widgets/design.dart` | the shared look: status pill and tracker (icon + colour + the word), group chip, gradient header, main button, message boxes, empty state |
| `android/app/src/main/res/` | the app icon: a vector adaptive icon (`mipmap-anydpi-v26`, `drawable/ic_launcher_*.xml`) |
| `test/` | widget tests with a fake server (`MockClient`), one file per area |

## Server structure

| File | Holds |
|---|---|
| `main.py` | the FastAPI app, the endpoints and the request checks |
| `database.py` | every SQL statement: tables, demo accounts, saving and reading complaints, the queue |
| `test_main.py` | the server tests (FastAPI `TestClient`, a fresh database file per test) |
| `requirements.txt` | exact package versions |
