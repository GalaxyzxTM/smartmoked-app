# F3 My Reports and Report Details - feature PRD

`F3 My Reports and Report Details · v1.0 · Approved · 2026-12-12 · app: SmartMoked · related to: FR-3, FR-29, FR-30, US-3`

Responsible for specification and development: TM

## 1. Context and problem

After sending a report (F2), a resident gets a ticket number, but nothing more. Residents describe city hotlines
as a "black hole": a report goes in and nothing comes back. They call again, report the same problem twice, or give
up.

This feature lets a signed-in resident see every report they sent, newest first, with its current status, and open
one report to see everything about it: what they wrote, where, its status, and any notes staff wrote for them. A
resident sees only their own reports.

## 2. User stories and acceptance criteria

**US-3 · As a resident, I want to see what is happening with my reports, so that I know they were not lost.**
(FR-3, FR-29, FR-30, FR-F3.1 to FR-F3.5)

- **AC-3.1 (normal path):** Given a complaint of mine has the status In progress and a staff note for me · When I
  open My Reports · Then the complaint shows "In progress", and Report Details shows the note. *(Staff set statuses
  and write notes in a later feature; until then this is checked with a status and a note put into the data
  directly.)*
- **AC-3.2 (no reports yet):** Given I have never reported · When I open My Reports · Then I see "No reports yet"
  and the "New report" button.
- **AC-F3.3 (list):** Given I sent SM-1001 and then SM-1002 · When I open My Reports · Then I see both, SM-1002
  first, each with its ticket number, status, the start of its text and the date of the last change.
- **AC-F3.4 (just sent):** Given I just sent a report · When I tap Done on Confirmation · Then My Reports shows the
  new report at the top, without me refreshing - also when the list was still loading when I left it.
- **AC-F3.5 (details):** Given I am on My Reports · When I tap SM-1001 · Then Report Details shows its ticket
  number, status, date sent, date of the last change, full text, address, group, category, department and the staff
  notes for me · And Back returns to My Reports.
- **AC-F3.6 (not yet assigned):** Given a complaint is In triage · When I open its details · Then category and
  department show "Not assigned yet", and notes show "No notes from staff yet".
- **AC-F3.7 (refresh):** Given My Reports is open and a status changed meanwhile · When I pull the list down or tap
  Refresh · Then the new status is shown.
- **AC-F3.8 (no connection):** Given the server cannot be reached · When My Reports or Report Details loads · Then
  within 10 seconds I see "Cannot load your reports – check your connection" (My Reports) or "Cannot load this
  report – check your connection" (Report Details) and a "Try again" button · And the app does not freeze or close.
- **AC-F3.9 (sign-in expired):** Given my sign-in is no longer valid · When My Reports or Report Details loads ·
  Then I see "Your sign-in has expired – please sign in again" on Sign in · And Back does not return.

**Server rules** (each for the list and for the details):

- **AC-F3.10 (only my own):** Given resident2 · When they ask for the list, or for SM-1001 which resident1 sent ·
  Then the list does not contain it and the details request answers "not found" (404) - the same answer as for a
  ticket that does not exist or is not a ticket number, so nobody learns which tickets exist.
- **AC-F3.11:** Given a staff account · When it asks for a resident's list or details · Then the server refuses it
  (403).
- **AC-F3.12:** Given no sign-in, or a sign-in ended by Sign out · When the list or details is asked for · Then the
  server refuses it (401).

## 3. Functional requirements

| ID | Requirement | User type | Priority |
|---|---|---|---|
| FR-3 | A resident can open only complaints they submitted. | Resident | Must |
| FR-29 | A resident sees a list of their complaints with ticket number, status and date of the last change, newest first (in the order they were sent). Category is added to the list once the AI sets it (F6); until then the start of the text identifies the report. | Resident | Must |
| FR-30 | A resident sees a complaint's full details: text, address, group, category, department, status, dates, and the staff notes written for them (oldest first; a rejection reason is one of these notes). | Resident | Must |
| FR-F3.1 | With no complaints, My Reports shows "No reports yet" and the "New report" button. | Resident | Must |
| FR-F3.2 | My Reports loads when it opens, after Done on Confirmation, on pull-down (in every state, also empty or failed) and on Refresh. A load asked for while one is running runs right after it, so the newest data always wins. | Resident | Must |
| FR-F3.3 | A failed load shows a message and "Try again". If a list is already shown, it stays, under a banner saying since when it is not up to date. | Resident | Must |
| FR-F3.4 | Anything not set yet is shown as "Not assigned yet" (category, department) or "No notes from staff yet" (notes), never as an empty space. | Resident | Must |
| FR-F3.5 | A complaint's "last change" time is set by the system when it is created; status changes (later features) update it too. | System | Must |

## 4. Non-functional requirements

| ID | Area | Requirement |
|---|---|---|
| NFR-F3.1 | Speed | My Reports loads within 2 seconds with up to 200 complaints on the same network; the list carries only the first 200 characters of each text. |
| NFR-F3.2 | No server | With no answer within 8 seconds the message of AC-F3.8 appears (so always within 10 seconds). |
| NFR-F3.3 | Privacy | The system returns only the signed-in resident's complaints and only the notes meant for the resident; another resident's ticket gets the same "not found" as a missing one. |
| NFR-F3.4 | Accessibility | Status is always a word, never colour alone; every list row is one button read out as "ticket, status, last change, text"; the out-of-date banner is read out with its time; text scales without being cut. |
| NFR-F3.5 | Layout | Long text shows two lines in the list (ending in "…") and in full in the details; both screens scroll on a small phone and in landscape. |
| NFR-F3.6 | Language | Hebrew text is shown right to left; times are shown in the phone's time zone. |

## 5. AI behaviour

Not applicable - this feature has no AI component. Category and department stay "Not assigned yet" until AI
classification (F6) or triage staff set them.

## 6. Flow and screens

```
Sign in -> My Reports --tap a row--> Report Details --Back--> My Reports
              |  ^
              |  +-- Done on Confirmation (list reloads)
              +-- "New report" --> New Report (F2)
              +-- pull down / Refresh --> reload
              +-- load fails --> message + Try again (or banner over the old list)
              +-- sign-in expired --> Sign in (all screens cleared)
```

| Screen | Purpose | Actions | Goes to |
|---|---|---|---|
| My Reports (S2) | The resident's reports | Open a report, New report, Refresh, Sign out | Report Details, New Report, Sign in |
| Report Details (S5) | One report in full | Back, Try again | My Reports |

The wireframes show layout and content; the finished look is in the README's screenshots.

My Reports:

```
+--------------------------------------+
| My Reports            [⟳]  Sign out  |
| 2 reports · newest first             |
|--------------------------------------|
| SM-1002                  In triage   |
| The drain on the corner is blocked   |
| Last change: 12 Dec 2026, 16:01      |
|--------------------------------------|
| SM-1001                  In triage   |
| The streetlight next to building 12  |
| has been out for three days          |
| Last change: 12 Dec 2026, 15:59      |
|--------------------------------------|
|                     [+ New report]   |
+--------------------------------------+
```

When a refresh fails with a list on screen, a banner is pinned above the list (it stays visible when the list is
scrolled):
`Could not refresh – showing your reports as of 15:59   [Try again]`.

Report Details:

```
+--------------------------------------+
| <- SM-1001                           |
| Status                               |
| (●) In triage - ( ) Routed -         |
|                 ( ) In progress      |
| Sent          12 Dec 2026, 15:59     |
| Last change   12 Dec 2026, 15:59     |
|                                      |
| What you wrote                       |
| The streetlight next to building 12  |
| has been out for three days          |
| Address       Herzl 12               |
| Group         Not sure               |
| Category      Not assigned yet       |
| Department    Not assigned yet       |
|                                      |
| Notes from staff                     |
| No notes from staff yet              |
+--------------------------------------+
```

## 7. Data

| Field | Shown where | Rules |
|---|---|---|
| Ticket number | List, details | As set in F2 (SM-1001); a ticket is `SM-` followed by a number of 1001 or more, written with 4 to 9 digits 0-9 and no leading zero |
| Status | List, details | One of Received, In triage, Routed, In progress, Resolved, Rejected; always a word. New reports are In triage; staff change it in later features |
| Text | List (first 200 characters, 2 lines), details (full) | As the resident wrote it |
| Address, group | Details | As the resident sent them |
| Category, department | Details | Empty until set later; shown as "Not assigned yet" |
| Date sent | Details | Set by the system when the complaint is saved |
| Last change | List, details | Set by the system at creation; status changes update it (later features) |
| Notes for the resident | Details, oldest first | Text up to 500 characters with its time; only notes marked for the resident; a rejection reason is such a note; written by staff in a later feature |
| Order | List | Newest sent first (send order; no ties) |

## 8. Edge cases and messages

| Case | What the user sees |
|---|---|
| No reports | "No reports yet" and the "New report" button; pull-down still works |
| Loading | A spinner; the list does not jump |
| No connection or no answer in 8 s, no list yet | "Cannot load your reports – check your connection" and "Try again"; pull-down still works |
| Same, with a list already shown | The list stays, under "Could not refresh – showing your reports as of 15:59" and "Try again" |
| Server error | "Something went wrong – try again" and "Try again" (or the banner over the list) |
| Sign-in expired | "Your sign-in has expired – please sign in again" on Sign in; Back does not return |
| Refresh tapped many times quickly | One load at a time; one more load right after, if asked for meanwhile |
| Done on Confirmation while the first load is still running | The list loads again after it; the new report is shown |
| Very long text | Two lines and "…" in the list; full in the details |
| Hebrew text | Right to left, in the list and the details |
| Another resident's ticket, a missing ticket, or text that is not a ticket | "This report was not found" on Report Details, with Back only |
| Report Details cannot load | "Cannot load this report – check your connection" and "Try again" |
| Many reports (200) | The list scrolls smoothly |
| Small phone, landscape | Both screens scroll; nothing is cut off |

## 9. Out of scope

- Search, filters, sorting by anything other than newest first, pages of results.
- Staff changing statuses or writing notes (later features); the status history timeline.
- Notifications when a status changes.
- Editing, cancelling or deleting a report.
- Showing the category in the list before the AI sets it (F6).

## 10. Success metric, risks and open questions

**Metric:** in the acceptance check, a resident finds the status of any of their reports in at most two taps from
signing in, and 0 reports of another resident are visible in the privacy checks.

| Risk | What we do |
|---|---|
| A resident sees another resident's reports | The system picks complaints by the signed-in account only; tests sign in as a second resident |
| Guessing ticket numbers to find other reports | Another resident's ticket, a missing ticket and a non-ticket get the same "not found" |
| An old list is mistaken for the current state | A failed refresh says since when the list is not up to date; the list reloads after every new report |
| Internal staff notes reach a resident | Every note is marked for the resident or not; only marked ones are shown |
| The data file from an earlier run lacks the new "last change" field | On start, the system adds it and fills it with the date sent, keeping every report |

Open questions: none.

## 11. Implementation

**Server** (`server/`):

| File | What | FR |
|---|---|---|
| `database.py` | `updated_at` column on `complaints`: for an older file, `PRAGMA table_info` check, `ADD COLUMN updated_at TEXT`, then filled from `created_at`; `create_complaint()` writes `updated_at = created_at`; `notes` table (id, complaint_id, text, for_resident, created_at); `list_complaints(user_id)` ordered by `id DESC`, text cut to 200; `get_complaint(user_id, complaint_id)` with the resident's notes ordered by `id`, or None when missing or not the user's (category is always empty until F6; department is filled once a complaint is routed, F4); `ticket_id()` accepts only `SM-([1-9]\d{0,8})` (ASCII digits, no leading zero) with a number ≥ 1001, else None | FR-3, FR-29, FR-30, FR-F3.5 |
| `main.py` | `current_resident()` (401, then 403); `GET /complaints` -> list of `{ticket, status, description, updated_at}`; `GET /complaints/{ticket}` -> full details with notes, or 404 "Report not found" | FR-3, FR-29, FR-30 |
| `test_main.py` | Tests listed below | - |

**App** (`frontend/lib/`):

| File | What | FR |
|---|---|---|
| `models/report.dart` | `ReportSummary`, `ReportDetails`, `ReportNote` with `fromJson`; times parsed as UTC, shown in local time | FR-29, FR-30 |
| `services/api_service.dart` | `listReports()`, `getReport()`; 8 s timeout; 401 -> `SignInExpired`; 404 -> `ReportNotFound`; no answer -> the messages of AC-F3.8 | FR-F3.3 |
| `screens/my_reports_screen.dart` | Loads on open; spinner / message + Try again / "No reports yet" / list; banner pinned above an old list; pull-down in every state (always scrollable); Refresh; one load at a time, one queued load after it; reloads whenever a screen above it closes (Done or Back on Confirmation, Back from Details or New Report), told by a `RouteObserver`; every `setState` after a wait checks `mounted`; a row opens Report Details | FR-29, FR-F3.1 to FR-F3.3 |
| `navigation.dart`, `main.dart` | The one `RouteObserver`, registered in `MaterialApp.navigatorObservers` | AC-F3.4 |
| `screens/report_details_screen.dart` | Loads one report; all fields; "Not assigned yet" and "No notes from staff yet"; Try again on a failure, Back only on not found; scrolls | FR-30, FR-F3.4 |
| `screens/sign_in_screen.dart` | `goToSignInExpired()` shared by every screen that gets a 401 | AC-F3.9 |
| `widgets/load_states.dart` | `LoadMessage` (message + Try again) and `StaleBanner` (the out-of-date banner), shared with Work Queue (F4) | FR-F3.3 |
| `utils/format.dart` | `formatTime()` ("12 Dec 2026, 15:59", local time); `directionOf()` moved here from New Report | NFR-F3.6 |

**Acceptance criteria -> checks:**

| AC | Automatic test | Manual check on the running app |
|---|---|---|
| AC-3.1 | Server `test_details_show_status_and_notes` (status and notes put in directly; a note not for the resident stays hidden); app `list and details show In progress and the note` | Start with a new database; as `resident1@` open SM-1001: In progress, Roads, one staff note |
| AC-3.2 | Server `test_list_empty`; app `no reports shows the empty state` (pull-down works there) | Sign in as `resident2` before sending |
| AC-F3.3 | Server `test_list_newest_first`, `test_list_text_is_cut_to_200`; app `list shows ticket status text and date` | Two reports, newest on top |
| AC-F3.4 | App `list reloads after a new report`, `done on confirmation shows the new report`, `reload asked during a load runs after it` | Send, Done, the report is on top |
| AC-F3.5 | Server `test_details_own_complaint`; app `tapping a row opens the details` | Tap a row, Back |
| AC-F3.6 | App `tapping a row opens the details` (category and department "Not assigned yet") | Open an In triage report |
| AC-F3.7 | App `refresh shows the new status`, `refresh many taps makes one request` | - |
| AC-F3.8 | App `list load failure shows Try again`, `try again shows a spinner`, `failed refresh keeps the list under a banner`, `banner is seen when the list is scrolled down`, `empty list with a failed refresh keeps the empty text`, `server error shows Try again`, `details load failure shows Try again` | Stop the server, open My Reports |
| AC-F3.9 | App `expired sign-in on the list opens Sign in`, `expired sign-in on details opens Sign in` | Restart the server, Refresh |
| AC-F3.10 | Server `test_list_only_own`, `test_other_residents_complaint_not_found`, `test_unknown_ticket_not_found`, `test_bad_ticket_format_not_found` (SM-1000, SM-0999, Arabic-Indic digits, 20 digits, "abc"); app `not found shows Back only` | Sign in as `resident2` |
| AC-F3.11 | Server `test_staff_cannot_read_resident_reports` (list and details) | - |
| AC-F3.12 | Server `test_reading_needs_sign_in` (list and details, no token and old token) | - |
| FR-F3.5 | Server `test_new_complaint_has_updated_at`, `test_old_database_gets_updated_at`; status-change part tested with the staff feature | - |
| NFR-F3.1 | Server `test_list_200_is_fast` | - |
| NFR-F3.5 | App `my reports fits in landscape` | Rotate |
| NFR-F3.4 | App `both screens fit at the largest text size`, `refresh bar does not move the list`, `screen reader can open a row` | Largest text size |
| NFR-F3.3 | Server `test_other_residents_complaint_not_found`, `test_unknown_ticket_not_found`, `test_bad_ticket_format_not_found` | Sign in as resident2: none of resident1's reports |
| NFR-F3.6 | App `hebrew text in the list is right to left` | - |
