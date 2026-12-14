# F4 Work Queue - feature PRD

`F4 Work Queue · v1.0 · Approved · 2026-12-12 · app: SmartMoked · related to: FR-4, FR-20, FR-24`

Responsible for specification and development: TM

## 1. Context and problem

Residents can now send reports (F2) and follow them (F3), but on the city's side nobody sees them: a staff member
who signs in gets an empty Work Queue. Reports pile up unseen, which is exactly the "black hole" this product is
meant to end.

This feature fills Work Queue with the complaints the signed-in staff member's department must deal with, oldest
first, so the oldest waiting report is the first one seen. The triage team sees every complaint still In triage;
any other department sees the complaints routed to it or in progress with it. Staff see what they need to act on -
the report itself - and nothing about who sent it.

Opening a complaint to act on it (Triage Review, Handle Report), urgency and AI suggestions are later features.

## 2. User stories and acceptance criteria

**US-F4.1 · As a staff member, I want to see the complaints my department must handle, oldest first, so that none is
forgotten.** (FR-4, FR-20, FR-24, FR-F4.1 to FR-F4.4)

- **AC-F4.1 (triage queue):** Given residents sent SM-1001 and then SM-1002, both In triage · When a Triage staff
  member opens Work Queue · Then both are shown, SM-1001 first, each with its ticket number, status, date sent,
  group, address and the start of its text.
- **AC-F4.2 (from every resident):** Given resident1 and resident2 each sent a report · When Triage opens Work
  Queue · Then both reports are in the queue.
- **AC-F4.3 (department queue):** Given SM-1003 is Routed to Roads and SM-1004 is In progress with Roads · When a
  Roads staff member opens Work Queue · Then both are shown and no In triage complaint is. *(Routing is done by
  triage staff in a later feature; until then this is checked with data put in directly.)*
- **AC-F4.4 (empty):** Given nothing waits for my department · When I open Work Queue · Then I see "No reports in
  your queue".
- **AC-F4.5 (refresh):** Given Work Queue is open and a resident sent a report meanwhile · When I pull the list down
  or tap Refresh · Then the new report is shown at the end.
- **AC-F4.6 (no connection):** Given the server cannot be reached · When Work Queue loads · Then within 10 seconds I
  see "Cannot load the queue – check your connection" and "Try again" · And the app does not freeze or close. If a
  queue was already shown, it stays, under "Could not refresh – showing the queue as of 15:59".
- **AC-F4.7 (sign-in expired):** Given my sign-in is no longer valid · When Work Queue loads · Then I see "Your
  sign-in has expired – please sign in again" on Sign in · And Back does not return.

**Server rules:**

- **AC-F4.8 (only staff):** Given a resident account · When it asks for the queue · Then the server refuses it
  (403).
- **AC-F4.9:** Given no sign-in, or a sign-in ended by Sign out · When the queue is asked for · Then the server
  refuses it (401).
- **AC-F4.10 (no resident identity):** Given any queue · When it is returned · Then no item carries the resident's
  email, account or request id.

## 3. Functional requirements

| ID | Requirement | User type | Priority |
|---|---|---|---|
| FR-4 | A staff member sees only complaints of their own department: Triage staff see complaints In triage; other departments see complaints Routed to them or In progress with them. | Staff | Must |
| FR-20 | Triage staff see In triage complaints oldest first. *(Urgency first, and flags, come with AI classification, F6.)* | Staff | Must |
| FR-24 | Department staff see their department's complaints oldest first. *(Urgency first comes with F6.)* | Staff | Must |
| FR-F4.1 | Each queue item shows ticket number, status, date sent, group, address and up to 3 lines of the text. | Staff | Must |
| FR-F4.2 | With nothing waiting, Work Queue shows "No reports in your queue". | Staff | Must |
| FR-F4.3 | Work Queue loads when it opens, on pull-down (in every state) and on Refresh; one load at a time, and a load asked for meanwhile runs right after it. | Staff | Must |
| FR-F4.4 | A failed load shows a message and "Try again"; a queue already shown stays, under a banner saying since when it is not up to date. | Staff | Must |
| FR-F4.5 | A complaint carries the department it is routed to (empty until routed). | System | Must |

## 4. Non-functional requirements

| ID | Area | Requirement |
|---|---|---|
| NFR-F4.1 | Speed | Work Queue loads within 2 seconds with up to 200 complaints on the same network; each item carries only the first 200 characters of its text. |
| NFR-F4.2 | No server | With no answer within 8 seconds the message of AC-F4.6 appears (so always within 10 seconds). |
| NFR-F4.3 | Privacy | The queue never includes who sent a complaint (email, account id) or the app's request id; a resident cannot read the queue. |
| NFR-F4.4 | Accessibility | Status is always a word; each item is read out as one unit, "ticket, status, sent date, group, address, text"; messages and the banner are read out; text scales without being cut. |
| NFR-F4.5 | Layout | Long text shows three lines and "…"; the screen scrolls on a small phone and in landscape. |
| NFR-F4.6 | Language | Hebrew text and addresses are shown right to left; times in the phone's time zone. |

## 5. AI behaviour

Not applicable - this feature has no AI component. Sorting by urgency and the AI flags are added by F6.

## 6. Flow and screens

```
Sign in (staff) -> Work Queue
                     +-- pull down / Refresh --> reload
                     +-- load fails --> message + Try again (or banner over the old queue)
                     +-- sign-in expired --> Sign in (all screens cleared)
                     +-- Sign out --> Sign in
```

| Screen | Purpose | Actions | Goes to |
|---|---|---|---|
| Work Queue (S6) | The department's complaints, oldest first | Refresh, Sign out | Sign in |

The wireframe shows layout and content; the finished look is in the README's screenshots.

```
+--------------------------------------+
| [Staff]                              |
| Work Queue – Triage    [⟳]  Sign out |
| 2 reports · oldest first             |
|--------------------------------------|
| SM-1001                  In triage   |
| [Infrastructure]  Sent: 12 Dec 15:59 |
| Herzl 12                             |
| The streetlight next to building 12  |
| has been out for three days          |
| Sender hidden                        |
|--------------------------------------|
| SM-1002                  In triage   |
| [Not sure]        Sent: 12 Dec 16:01 |
| Weizmann 3                           |
| The drain on the corner is blocked   |
| Sender hidden                        |
+--------------------------------------+
```

## 7. Data

| Field | Shown | Rules |
|---|---|---|
| Ticket number, status | Each item | As in F2 / F3; status always a word |
| Date sent | Each item | Set by the system when the complaint is saved; shown in local time |
| Group, address | Each item | As the resident sent them |
| Text | Each item, up to 3 lines | The first 200 characters |
| Department | Not shown (it is the queue's own) | New field on a complaint: empty until routed (later feature); an older data file gets it on start, empty, keeping every report |
| Order | Queue | Oldest sent first (send order; no ties) |
| Who sent it | Never | Not part of the queue |

## 8. Edge cases and messages

| Case | What the user sees |
|---|---|
| Nothing waiting | "No reports in your queue"; pull-down still works |
| Loading | A spinner; with a queue shown, a thin bar that does not move the list |
| No connection or no answer in 8 s, no queue yet | "Cannot load the queue – check your connection" and "Try again" |
| Same, with a queue shown | The queue stays, under "Could not refresh – showing the queue as of 15:59" and "Try again" |
| Server error | "Something went wrong – try again" (or the banner) |
| Sign-in expired | "Your sign-in has expired – please sign in again" on Sign in; Back does not return |
| Refresh tapped many times quickly | One load at a time; one more right after, if asked for meanwhile |
| Very long text or address | Text: 3 lines and "…"; address: 1 line and "…" |
| Hebrew text | Right to left |
| A department with no routed complaints yet (all of them, until routing exists) | "No reports in your queue" |
| A staff account without a department | The same empty queue; the title is "Work Queue" |
| Largest text size, landscape, small phone | Scrolls; nothing is cut off |

## 9. Out of scope

- Opening a complaint from the queue (Triage Review, Handle Report), changing statuses, notes, routing.
- Urgency, AI suggestions and flags (F6); sorting by anything other than oldest first.
- Search, filters, pages of results, a wide two-column layout.
- Showing who sent a complaint.

## 10. Success metric, risks and open questions

**Metric:** in the acceptance check, every In triage complaint appears in the Triage queue in send order, and 0
complaints appear in a queue that is not their department's.

| Risk | What we do |
|---|---|
| A department sees another department's complaints | The system picks by the signed-in account's department; tests use two departments |
| A resident reads the whole city's complaints | Only staff accounts get the queue (403 for residents) |
| Staff learn who complained | The queue carries no sender fields; a test checks every key of an item |
| The data file from an earlier run lacks the department field | On start, the system adds it, empty, keeping every report |

Open questions: none.

## 11. Implementation

**Server** (`server/`):

| File | What | FR |
|---|---|---|
| `database.py` | `department` column on `complaints` (added to an older file, empty); `TRIAGE`, `DEPARTMENT_STATUSES` (Routed, In progress); `list_queue(department)`: Triage -> status In triage, other -> department matches and status Routed or In progress; ordered by `id` (oldest first); text cut to 200; only ticket, status, description, address, group, created_at | FR-4, FR-20, FR-24, FR-F4.5 |
| `main.py` | `current_staff()` (401, then 403); `GET /queue` | FR-4 |
| `test_main.py` | Tests listed below | - |

**App** (`frontend/lib/`):

| File | What | FR |
|---|---|---|
| `models/report.dart` | `QueueItem` with `fromJson` | FR-F4.1 |
| `services/api_service.dart` | `listQueue()`; 8 s timeout; 401 -> `SignInExpired`; no answer -> the message of AC-F4.6 | FR-F4.4 |
| `widgets/load_states.dart` | The message with Try again and the out-of-date banner, shared by My Reports and Work Queue | FR-F4.4 |
| `screens/work_queue_screen.dart` | Loads on open; spinner / message + Try again / "No reports in your queue" / list; banner over an old queue; pull-down in every state; Refresh; one load at a time with one queued; every `setState` after a wait checks `mounted` | FR-F4.1 to FR-F4.4 |

**Acceptance criteria -> checks:**

| AC | Automatic test | Manual check on the running app |
|---|---|---|
| AC-F4.1 | Server `test_triage_queue_oldest_first`; app `queue shows items oldest first with their fields` | Sign in as `triage`, the oldest report on top |
| AC-F4.2 | Server `test_triage_queue_has_every_resident` | Send as `resident2`, Refresh as `triage` |
| AC-F4.3 | Server `test_department_queue_routed_and_in_progress` (data put in directly), `test_new_database_gets_demo_reports` | Start with a new database; sign in as `roads@`: SM-1001 (In progress) and SM-1002 (Routed) |
| AC-F4.4 | Server `test_department_queue_empty_until_routed`; app `empty queue shows the empty text` | Sign in as `roads` |
| AC-F4.5 | App `refresh shows a new report`, `refresh many taps makes one request` | Pull down |
| AC-F4.6 | App `queue load failure shows Try again`, `failed refresh keeps the queue under a banner`, `server error shows Try again` | Stop the server, Refresh |
| AC-F4.7 | App `expired sign-in on the queue opens Sign in` | Restart the server, Refresh |
| AC-F4.8 | Server `test_resident_cannot_read_queue` | - |
| AC-F4.9 | Server `test_queue_needs_sign_in` | - |
| AC-F4.10 | Server `test_queue_has_no_sender_fields` | - |
| FR-F4.5 | Server `test_old_database_gets_department` | - |
| NFR-F4.1 | Server `test_queue_200_is_fast` | - |
| NFR-F4.4 | App `queue fits at the largest text size`, `queue item is one screen-reader unit` | Largest text size |
| NFR-F4.5 | App `queue fits in landscape` | Rotate |
| NFR-F4.6 | App `hebrew text in the queue is right to left` | - |
| Section 8 | App `banner is seen when the queue is scrolled down`; server `test_staff_without_department_gets_empty_queue`, `test_queue_text_is_cut_to_200`; app `staff without a department see the plain title`, `a broken answer shows Try again, not a crash`, `empty queue with a failed refresh keeps the empty text`, `refresh bar does not move the queue` | - |
