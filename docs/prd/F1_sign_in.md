# F1 Sign in and sign out - feature PRD

`F1 Sign in and sign out · v1.1 · Approved · 2026-12-12 · app: SmartMoked · related to: FR-1, FR-2, US-13, NFR-2`

Responsible for specification and development: TM

## 1. Context and problem

SmartMoked has two kinds of users: **residents**, who report problems, and **staff**, who handle them. Each staff
member belongs to one department; the Triage department is the staff that sorts unclear reports. Each group needs
its own area, and each user may see only their own data: a resident must never see another resident's reports.

The problem: without knowing who is using the app, it cannot open the right area or protect anyone's data. This
feature is the door to the app. Every later feature (new report, my reports, work queue) depends on it.

## 2. User stories and acceptance criteria

**US-13 · As a user, I want to sign in once and land in the right area, so that I can start working at once.**
(FR-1, FR-2, FR-F1.3, FR-F1.4)

- **AC-13.1 (resident):** Given a resident account · When I sign in with the correct email and password · Then
  My Reports opens.
- **AC-13.1b (staff):** Given a staff account · When I sign in with the correct email and password · Then Work
  Queue opens, with my department's name in its title.
- **AC-13.2 (wrong details):** Given I am on Sign in · When I enter a wrong email or a wrong password · Then I see
  "Email or password is incorrect" · And the message does not say which of the two was wrong.
- **AC-13.3 (no server):** Given the server cannot be reached · When I tap Sign in · Then within 10 seconds I see
  "Cannot connect – check your connection and try again" · And the app does not close.
- **AC-13.4 (empty fields):** Given the email or the password is empty · When I tap Sign in · Then I see "Enter your
  email and password" · And nothing is sent to the server.
- **AC-13.5 (sign out):** Given I am signed in · When I tap Sign out · Then Sign in opens · And the Back button does
  not return to the previous area · And my earlier sign-in can no longer be used.
- **AC-13.6 (sign out, no server):** Given I am signed in and the server cannot be reached · When I tap Sign out ·
  Then Sign in still opens.

## 3. Functional requirements

| ID | Requirement | User type | Priority |
|---|---|---|---|
| FR-1 | A user signs in with an email address and a password; the account's role opens the resident area (My Reports) or the staff area (Work Queue). | All | Must |
| FR-2 | A user can sign out from My Reports and from Work Queue; after signing out, no data is shown until the next sign-in. | All | Must |
| FR-F1.3 | A failed sign-in shows one message for a wrong email and for a wrong password alike. | All | Must |
| FR-F1.4 | The app is delivered with ready demo accounts: two residents, one Triage staff member and one Roads staff member. | All | Must |

## 4. Non-functional requirements

| ID | Area | Requirement |
|---|---|---|
| NFR-F1.1 | Speed | Sign-in answers within 2 seconds when the server is reachable on the same network. |
| NFR-F1.2 | No server | If the server does not answer within 8 seconds, the user sees the "Cannot connect" message (so always within 10 seconds); the app never freezes or closes. |
| NFR-F1.3 | Privacy | Passwords are stored on the server only as salted hashes, never as plain text, and never stored in the app. |
| NFR-F1.4 | Privacy | The sign-in pass is kept only while the app is open; closing the app means signing in again. |
| NFR-F1.5 | Accessibility | The password field hides what is typed, with an eye button to show it; the email field opens the email keyboard and its Next key moves to the password; error messages are read out by screen readers; password managers can fill both fields. |
| NFR-F1.6 | Privacy | A wrong email and a wrong password take the same time to answer, so timing does not reveal which emails have accounts. |
| NFR-F1.7 | Robustness | Email is at most 254 characters and password at most 128; longer input is refused, so no request can make the server do huge work. |
| NFR-F1.8 | Layout | Sign in fits every screen: on a small phone, in landscape or with the keyboard open, the form scrolls instead of being cut off. |

## 5. AI behaviour

Not applicable - this feature has no AI component.

## 6. Flow and screens

```
App starts -> Sign in --(resident)--> My Reports --Sign out--> Sign in
                      --(staff)-----> Work Queue --Sign out--> Sign in
                      --(error)-----> stays on Sign in, shows the message
```

| Screen | Purpose | Actions | Goes to |
|---|---|---|---|
| Sign in | Identify the user | Type email and password, tap Sign in | My Reports or Work Queue |
| My Reports | The resident's area (its list is built in F3) | Sign out | Sign in |
| Work Queue | The staff member's area (its list is built in F4) | Sign out | Sign in |

The wireframes show layout and content; the finished look is in the README's screenshots.

Sign in:

```
+------------------------------+
|          SmartMoked          |
| Report a city problem.       |
| Follow it to the fix.        |
|                              |
| Welcome back                 |
| Residents and city staff use |
| the same sign-in             |
|  Email    [_______________]  |
|  Password [_______________]  |
|                              |
|  (error message, in red)     |
|                              |
|        [   Sign in   ]       |
+------------------------------+
```

While the request is on its way the button shows a spinner and cannot be tapped again.

My Reports and Work Queue each have Sign out in their title bar; what they list is specified in F3 and F4.

```
+------------------------------+      +-------------------------------+
| My Reports          Sign out |      | Work Queue – Triage  Sign out |
|  (the resident's reports,    |      |  (the department's queue,     |
|   F3)                        |      |   F4)                         |
+------------------------------+      +-------------------------------+
```

## 7. Data

| Field | Entered or shown | Rules |
|---|---|---|
| Email | Entered | Required; at most 254 characters; spaces at the start and end are removed; capital letters do not matter |
| Password | Entered | Required; at most 128 characters; hidden while typed unless the eye button is on |
| Role | Shown (chooses the area) | Resident or Staff |
| Department | Shown in the Work Queue title | Staff only, e.g. Triage, Roads |

Demo accounts (invented data, password `demo1234` for all):

| Email | Role | Department |
|---|---|---|
| `resident1@smartmoked.test` | Resident | - |
| `resident2@smartmoked.test` | Resident | - |
| `triage@smartmoked.test` | Staff | Triage |
| `roads@smartmoked.test` | Staff | Roads |

## 8. Edge cases and messages

| Case | What the user sees |
|---|---|
| Wrong email or wrong password | "Email or password is incorrect" |
| Email or password empty | "Enter your email and password" |
| Server off, or no network | "Cannot connect – check your connection and try again" |
| Server answers with an error of its own | "Something went wrong – try again" |
| Email typed with capitals or spaces | Signs in normally |
| Sign in tapped twice quickly, or Enter and a tap together | One request only; the button is locked while waiting |
| Only one field filled, or an email of spaces only | "Enter your email and password" |
| A typo in the hidden password | The eye button shows what was typed |
| User types again after an error | The old message disappears at once |
| Email longer than 254 or password longer than 128 characters | Extra characters are not accepted |
| Small phone, landscape, or keyboard open | The form scrolls; nothing is cut off |
| Staff account without a department | The title shows "Work Queue" |
| Sign out with the server off | Sign in opens anyway |
| Back button after sign out | Does not return to the signed-in area |
| Server restarted while signed in | The old sign-in is no longer valid; the user signs in again |

## 9. Out of scope

- Creating an account in the app (accounts are ready-made).
- "Stay signed in" after the app is closed. The product PRD keeps the sign-in on the phone; this feature deliberately
  starts without it and keeps the pass in memory only (NFR-F1.4).
- Password reset or change.
- Locking an account after many failed tries.
- Sign-in passes that expire after a time.
- The content of My Reports (F3) and Work Queue (F4).

## 10. Success metric, risks and open questions

**Metric:** in the acceptance check, all 4 demo accounts (100%) land in the right area, and 100% of wrong-detail
attempts show the same message, measured at the end of the sprint.

| Risk | What we do |
|---|---|
| The phone emulator cannot reach the server on the same computer | The server address is set in one place in the app, with the emulator's own address for the computer (section 11) |
| A user's data leaks through another account | Every later request carries the sign-in pass; the server finds the user by it |
| Passwords leak if the data file is copied | Only salted hashes are stored |

Open questions: none.

## 11. Implementation

**Server** (`server/`, Python FastAPI + SQLite):

| File | What | FR |
|---|---|---|
| `database.py` | Opens the SQLite file (always next to `database.py`); creates the `users` table; adds the 4 demo accounts on first start; hashes passwords (PBKDF2-SHA256, random salt per user); finds a user by email, hashing a dummy password when the email is unknown | FR-1, FR-F1.4, NFR-F1.3, NFR-F1.6 |
| `main.py` | `POST /login` (email up to 254, password up to 128) -> 200 with token, role, department, or 401 "Email or password is incorrect", or 422 for over-long input; `POST /logout` (header `Authorization: Bearer <token>`, any capitals) removes the token; tokens kept in memory; CORS on so the web version can call it | FR-1, FR-2, FR-F1.3, NFR-F1.7 |
| `test_main.py` | Tests listed below; each test uses its own temporary database file | - |

**App** (`frontend/lib/`, Flutter):

| File | What | FR |
|---|---|---|
| `config.dart` | The server address, in one place (`10.0.2.2` on Android, `localhost` in a browser or on the desktop) | - |
| `models/session.dart` | `Session` (token, role, department) with `fromJson` | FR-1 |
| `services/api_service.dart` | All HTTP calls through one replaceable client (tests use a fake): `login`, `logout`; 8 s timeout; turns every failure into a message of section 8 | FR-1, FR-2, FR-F1.3, NFR-F1.2 |
| `utils/text_limit.dart` | `CodePointLimit`: the email (254) and password (128) limits, counted in characters the way the server counts them | NFR-F1.7 |
| `screens/sign_in_screen.dart` | The scrollable form, input limits, keyboard Next/Done, eye button, the empty-field check, one request at a time, the spinner (always stopped), messages that clear when typing; opens the right area with `pushReplacement`; `signOut()` shared by both areas (does not wait for the server) | FR-1, FR-2, FR-F1.3, NFR-F1.5, NFR-F1.8 |
| `screens/my_reports_screen.dart` | Resident area with Sign out (its list: F3) | FR-2 |
| `screens/work_queue_screen.dart` | Staff area with the department in the title and Sign out (its list: F4) | FR-2 |
| `main.dart` | The app starts on Sign in | FR-1 |
| `android/app/src/main/AndroidManifest.xml` | Internet permission; plain http allowed for the local server | FR-1 |

New package: `http` (app side).

**Acceptance criteria -> checks:**

| AC | Automatic test | Manual check on the running app |
|---|---|---|
| AC-13.1 | Server `test_login_resident`; app `resident opens My Reports` | Sign in as `resident1` -> My Reports |
| AC-13.1b | Server `test_login_staff`; app `staff open Work Queue with the department` | Sign in as `triage` -> "Work Queue – Triage" |
| AC-13.2 | Server `test_login_wrong_password`, `test_login_unknown_email`; app `wrong details show the shared message` | Wrong password, then unknown email: same message |
| AC-13.3 | App `no server shows Cannot connect`, `no answer in 8 seconds shows Cannot connect` | Server stopped -> message within 10 s |
| AC-13.4 | App `empty fields show a message`, `one empty field shows a message` (no request sent) | Tap Sign in with empty fields |
| AC-13.5 | Server `test_logout_ends_token`, `test_logout_accepts_any_capitals`, `test_old_token_refused_after_logout`; app `sign out opens Sign in and tells the server` (once, with the token; Back cannot return), `sign out during a load shows no expired message` | Sign out; Back does not return |
| AC-13.6 | App `sign out works with the server off` | Stop the server while signed in; Sign out still opens Sign in |
| NFR-F1.2 | App `no answer in 8 seconds shows Cannot connect` | - |
| NFR-F1.5 | App `eye button shows and hides the password` | Tap the eye button |
| NFR-F1.3 | `test_passwords_stored_hashed` | - |
| NFR-F1.6 | `test_unknown_email_still_hashes` | - |
| NFR-F1.7 | `test_login_too_long_password`, `test_login_too_long_email` | - |
| NFR-F1.8 | App `sign in fits in landscape with the keyboard open`, `sign in fits at the largest text size` | Rotate the emulator, open the keyboard; largest text size |
| Section 8 | App `double submit sends one request`, `double tap on success signs in once`, `typing clears the old message`, `server error shows Something went wrong`, `staff without a department see Work Queue`; server `test_db_path_is_next_to_the_code` | - |
