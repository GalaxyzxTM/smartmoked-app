# F2 New Report and Confirmation - feature PRD

`F2 New Report and Confirmation · v1.0 · Approved · 2026-12-12 · app: SmartMoked · related to: FR-5 to FR-13, US-1, US-4`

Responsible for specification and development: TM

## 1. Context and problem

A resident who sees a problem in the city (a broken streetlight, a blocked drain, a lifted sidewalk) needs a quick
way to report it in their own words, without knowing which department owns it. After sending, they need proof that
the report arrived: a ticket number they can refer to later.

The problem: today a report is a phone call or a form with a long category list; residents do not know where a
problem belongs, and a report sent on a weak network may be lost or sent twice. This feature lets a signed-in
resident write the report, send it once, and get a ticket number at once.

Until AI classification exists (F6), every new report goes to the triage team, who route it by hand.

## 2. User stories and acceptance criteria

**US-1 · As a resident, I want to describe a problem in my own words, so that it reaches the right team without me
knowing who is responsible.** (FR-5, FR-6, FR-7, FR-9, FR-10, FR-12, FR-13, FR-F2.1 to FR-F2.6)

- **AC-1.1 (normal path):** Given I am signed in as a resident and on New Report · When I write "The streetlight
  next to building 12 has been out for three days", type the address "Herzl 12" and tap Send · Then within 10
  seconds I see Confirmation with a ticket number in the form SM-#### and "Sent to the triage team".
- **AC-1.2 (short text):** Given the description has fewer than 10 characters, or only spaces · When I tap Send ·
  Then nothing is sent and I see "Please describe the problem in at least 10 characters".
- **AC-1.3 (long text):** Given I am on New Report · When I type or paste more than 1000 characters · Then the
  counter shows 1000/1000, the extra characters are not accepted · And Send still works.
- **AC-1.4 (no address):** Given the address has fewer than 5 characters · When I tap Send · Then nothing is sent
  and I see "Add an address of at least 5 characters".
- **AC-1.5 (double tap):** Given I filled in a valid report · When I tap Send twice quickly · Then exactly one report
  and one ticket number are created.
- **AC-F2.6 (no connection):** Given the server cannot be reached · When I tap Send · Then within 10 seconds I see
  "No connection – your report was not sent" · And my text, address and group are still on the screen.
- **AC-F2.7 (retry after a timeout):** Given my report reached the server but the answer was lost · When I tap Send
  again without changing anything · Then I get the same ticket number and no second report is created.
- **AC-F2.8 (retry after a change):** Given a send failed · When I change the text, address or group and tap Send ·
  Then the changed report is the one saved.
- **AC-F2.9 (sign-in expired):** Given my sign-in is no longer valid · When I tap Send · Then I see "Your sign-in has
  expired – please sign in again" and Sign in opens · And Back does not return to the signed-in area.
- **AC-F2.10 (after Confirmation):** Given I am on Confirmation · When I tap Done or Back · Then My Reports opens ·
  And the report is not sent again.
- **AC-F2.11 (leaving by mistake):** Given I typed something on New Report · When I press Back · Then I am asked
  "Discard this report?" · And Keep writing returns me to the form with my text, Discard leaves it.
- **AC-F2.12 (Hebrew):** Given I write the report in Hebrew · When I send it · Then it is saved exactly as typed.

**US-4 · As a resident, I want to know the app is not for emergencies, so that I call for help when someone is in
danger.** (FR-8, FR-11)

- **AC-4.1:** Given I am signed in as a resident with the phone upright · When I open New Report · Then the notice
  "Not for emergencies – if anyone is at risk, call emergency services" is visible without scrolling.
- **AC-F2.13:** Given I sent a report · When Confirmation opens · Then it shows "If anyone is at risk, call
  emergency services now", because the report's urgency has not been assessed yet.

**Server rules** (the server never relies on the app's checks):

- **AC-F2.14:** Given a staff account · When it tries to send a report · Then the server refuses it (403).
- **AC-F2.15:** Given a request with an invalid description, address, group or request number, or one in the wrong
  shape (not JSON, a number instead of text, far too long) · When it reaches the server · Then the server refuses it
  (400) and nothing is saved.
- **AC-F2.16:** Given a request without a sign-in, or with a sign-in ended by Sign out · When it reaches the server
  · Then the server refuses it (401) (this also completes AC-13.5 of F1).

## 3. Functional requirements

| ID | Requirement | User type | Priority |
|---|---|---|---|
| FR-5 | A resident submits a complaint with a free-text description of 10 to 1000 characters (spaces at the start and end do not count). | Resident | Must |
| FR-6 | A complaint must have a typed address of 5 to 200 characters. | Resident | Must |
| FR-7 | A resident may choose a broad group – Infrastructure, Environment or Safety hazard – or leave the default, "Not sure". | Resident | Must |
| FR-8 | New Report shows, before sending, that the app is not for emergencies and that emergencies need a phone call to emergency services. | Resident | Must |
| FR-9 | When a complaint is sent, it is saved and the resident receives a unique ticket number (format SM-1001). | Resident | Must |
| FR-10 | Confirmation shows the ticket number and "Sent to the triage team". | Resident | Must |
| FR-11 | Confirmation tells the resident to call emergency services now if anyone is at risk, whenever the urgency has not been assessed. | Resident | Must |
| FR-12 | If there is no connection when sending, the resident sees "No connection – your report was not sent" and the text, group and address stay on the screen to try again. | Resident | Must |
| FR-13 | Tapping Send more than once, or retrying after a timeout, creates only one complaint; a report changed before the retry counts as a new one. | Resident | Must |
| FR-F2.1 | Only residents can send complaints; staff accounts are refused. | Staff | Must |
| FR-F2.2 | A new complaint always starts with the status "In triage"; its ticket number, status and time are set by the system, never by the app. | All | Must |
| FR-F2.3 | New Report asks the resident not to write names or phone numbers in the description. | Resident | Should |
| FR-F2.4 | My Reports has a "New report" button that opens New Report. | Resident | Must |
| FR-F2.5 | Leaving New Report with typed text asks for confirmation first. | Resident | Should |
| FR-F2.6 | When the sign-in is no longer valid, the app returns to Sign in and clears every signed-in screen. | Resident | Must |

## 4. Non-functional requirements

| ID | Area | Requirement |
|---|---|---|
| NFR-F2.1 | Speed | The ticket number appears within 2 seconds when the server is reachable on the same network. |
| NFR-F2.2 | No server | With no answer within 8 seconds the resident sees the "No connection" message (so always within 10 seconds); the app never freezes or closes, and nothing typed is lost. |
| NFR-F2.3 | Integrity | The server checks every rule of section 7 again, whatever the app sends, and the same report arriving twice at the same moment still creates one complaint. |
| NFR-F2.4 | Privacy | A complaint is linked to the resident's account; no other resident can see it (shown in F3). |
| NFR-F2.5 | Accessibility | The emergency notice is the first thing on the screen, with an icon and text (not colour alone); the description shows how many characters are used; messages are read out by screen readers. |
| NFR-F2.6 | Layout | New Report and Confirmation fit every screen: on a small phone, in landscape or with the keyboard open, they scroll instead of being cut off. |
| NFR-F2.7 | Language | Any language can be typed, including Hebrew; characters are counted the same way by the app and the system (each letter, digit or symbol counts once; some emoji count as several). |

## 5. AI behaviour

Not applicable - this feature has no AI component. Every new complaint goes to the triage team; AI classification
is a later feature (F6).

## 6. Flow and screens

```
My Reports --"New report"--> New Report --Send (valid)--> Confirmation --Done / Back--> My Reports
                                  |
                                  +-- invalid / no connection --> stays on New Report with a message
                                  +-- sign-in expired ----------> Sign in (all other screens closed)
                                  +-- Back with text -----------> "Discard this report?"
```

| Screen | Purpose | Actions | Goes to |
|---|---|---|---|
| My Reports | The resident's area | New report | New Report |
| New Report | Write and send a report | Type description and address, choose group, Send, Back | Confirmation, or stays with a message, or My Reports |
| Confirmation | Proof the report arrived | Done (or Back) | My Reports |

The wireframes show layout and content; the finished look is in the README's screenshots.

New Report:

```
+--------------------------------------+
| <- New Report                        |
| [!] Not for emergencies – if anyone  |
|     is at risk, call emergency       |
|     services                         |
|                                      |
| What is the problem?                 |
| [                                  ] |
| [                                  ] |
| Please do not write names or   0/1000|
| phone numbers                        |
|                                      |
| Address  [________________________] |
| Group                                |
| [ Not sure       ] [ Infrastructure ]|
| [ Environment    ] [ Safety hazard  ]|
|                                      |
| (error message, in red)              |
|            [   Send   ]              |
+--------------------------------------+
```

Confirmation:

```
+--------------------------------------+
| <- Report sent                       |
|                                      |
|             YOUR TICKET              |
|               SM-1001                |
|       Sent to the triage team        |
| (●) In triage - ( ) Routed -         |
|                 ( ) In progress      |
|                                      |
| [!] If anyone is at risk, call       |
|     emergency services now           |
|                                      |
|            [   Done   ]              |
+--------------------------------------+
```

## 7. Data

| Field | Entered or shown | Rules |
|---|---|---|
| Description | Entered | Required; 10 to 1000 characters after spaces at the start and end are removed; typing stops at 1000 |
| Address | Entered | Required; 5 to 200 characters after trimming; typing stops at 200 |
| Group | Chosen | One of: Not sure (default), Infrastructure, Environment, Safety hazard |
| Request number | Hidden, made by the app | Random, up to 64 characters; the same while the report sent (text, address, group) is the same, new when it differs |
| Ticket number | Shown | Set by the system: SM- followed by a number from 1001 up, never reused |
| Status | Shown in F3 | Set by the system: "In triage" for every new complaint |
| Time sent | Shown in F3 | Set by the system when the complaint is saved |

## 8. Edge cases and messages

| Case | What the user sees |
|---|---|
| Description shorter than 10 characters, or only spaces | "Please describe the problem in at least 10 characters" |
| Description reaches 1000 characters (typed or pasted) | Counter 1000/1000; the rest is not accepted |
| Full description, a word typed in the middle | The word is refused; the end of the report is never cut |
| Done on the keyboard in Address | The keyboard closes; nothing is sent until Send is tapped |
| A letter typed and deleted, or the same group picked again, before a retry | Still the same report: same ticket |
| Address shorter than 5 characters | "Add an address of at least 5 characters" |
| Send tapped twice quickly, or Enter and a tap together | One report; the button is locked while sending |
| Server off, or no network | "No connection – your report was not sent"; the form keeps what was typed |
| Answer lost, Send tapped again with nothing changed | Same ticket number; no second report |
| Answer lost, report changed, Send tapped again | The changed report is saved |
| Sign-in no longer valid | "Your sign-in has expired – please sign in again", then Sign in; Back does not return |
| Server answers with an error of its own | "Something went wrong – try again"; the form keeps what was typed |
| User types again after a message | The old message disappears |
| Back with typed text | "Discard this report?" - Keep writing / Discard |
| Back while the report is being sent | The question above; if the answer arrives meanwhile, Confirmation replaces both, and Done returns to My Reports |
| Discard chosen while the report is being sent | A sent report cannot be taken back, so the screen waits for the answer: saved -> Confirmation (the resident is told it was sent); not sent -> the screen closes. Back again while waiting does nothing |
| Largest system text size | The privacy hint and the group wrap or fit; nothing overflows the screen |
| A keyboard suggestion replaces a word in a full description | Only the new part is cut to the room left; the end of the report is kept |
| Back from Confirmation | My Reports; the report is not sent again |
| Small phone, landscape, or keyboard open | The form scrolls; nothing is cut off |
| Text in Hebrew, or with emoji | Saved and shown as typed, Hebrew right to left; some emoji count as several characters |

## 9. Out of scope

- Using the phone's location ("Use my location"), photos.
- Editing or cancelling a report after sending.
- AI classification, category, urgency, routing to a department (F6).
- Seeing the list of sent reports (F3).
- Limits on how many reports a resident may send.

## 10. Success metric, risks and open questions

**Metric:** in the acceptance check at the end of the sprint, 100% of valid reports get a ticket number within 2
seconds, and 0 duplicate reports are created in the double-tap and retry checks.

| Risk | What we do |
|---|---|
| A weak network sends the same report twice | Each report carries its own request number; the system returns the first ticket for a repeat |
| A changed report is retried with the old request number | The app makes a new request number whenever the report changes |
| Someone sends reports without the app, or with changed values | The system checks every rule again and sets the ticket, status and time itself |
| A resident writes personal details | New Report asks not to; masking comes with AI classification (F6) |
| A real emergency is reported in the app | The notice before sending and the warning after it |

Open questions: none.

## 11. Implementation

**Server** (`server/`):

| File | What | FR |
|---|---|---|
| `database.py` | `complaints` table (id, user_id, description, address, group_name, status, created_at, request_id; unique per user + request_id); `GROUPS`; `create_complaint()` returns the existing ticket for a repeated request id, also when two arrive at the same moment; `ticket_for(id)` = `SM-` + (1000 + id); `find_user_by_id()` | FR-9, FR-13, FR-F2.2, NFR-F2.3 |
| `main.py` | `current_user()` finds the user from the `Authorization: Bearer` header or answers 401; `check_complaint()` holds the rules of section 7; `POST /complaints` (description, address, group, request_id): 403 for staff, 400 for invalid values or a body in the wrong shape (size caps stop huge bodies early), 201 with `{ticket, status}` for a new complaint, 200 with the same ticket for a repeat; fields the app should not set are ignored | FR-5 to FR-7, FR-9, FR-13, FR-F2.1, FR-F2.2 |
| `test_main.py` | Tests listed below | - |

**App** (`frontend/lib/`):

| File | What | FR |
|---|---|---|
| `services/api_service.dart` | `createReport()`: POST with the token and a request id; 8 s timeout; 401 -> `SignInExpired`; no answer -> "No connection" message; `newRequestId()` | FR-9, FR-12, FR-13, FR-F2.6 |
| `utils/text_limit.dart` | `CodePointLimit`: counts characters as the server does (code points) and, when text is added to a full field, cuts only the new part, never splitting an emoji | FR-5, FR-6, NFR-F2.7 |
| `utils/format.dart` | `directionOf()`: right to left when the first letter is Hebrew (or Arabic) | NFR-F2.7 |
| `screens/new_report_screen.dart` | Scrollable form: emergency notice, description with code-point counter and limit (only new text is cut), privacy hint, address with limit, four group tiles, right-to-left for Hebrew; checks; one send at a time (locked while leaving too); a new request id only when the report sent differs; messages clear when typing; "Discard this report?" on Back; Confirmation replaces everything above My Reports; expired sign-in -> Sign in with all screens cleared | FR-5 to FR-8, FR-12, FR-13, FR-F2.3, FR-F2.5, FR-F2.6 |
| `screens/confirmation_screen.dart` | Ticket number, "Sent to the triage team", emergency warning, Done; scrollable | FR-10, FR-11 |
| `screens/my_reports_screen.dart` | "New report" button | FR-F2.4 |

**Acceptance criteria -> checks:**

| AC | Automatic test | Manual check on the running app |
|---|---|---|
| AC-1.1 | Server `test_create_complaint`; app `valid report opens Confirmation` | Send the streetlight report -> Confirmation |
| AC-1.2 | Server `test_complaint_short_text`; app `short description shows a message` | Send "too short" |
| AC-1.3 | Server `test_complaint_long_text`; app `description stops at 1000 characters`, `a full field refuses text inserted in the middle` | Paste a long text; counter stops at 1000 |
| AC-1.4 | Server `test_complaint_short_address`; app `short address shows a message` | Send with address "abc" |
| AC-1.5 | Server `test_same_request_id_same_ticket`; app `double tap sends one report` | Double-tap Send |
| AC-F2.6 | App `no connection keeps the text` | Stop the server, Send; the text stays |
| AC-F2.7 | Server `test_same_request_id_same_ticket`; app `retry uses the same request id`, `an edit that is undone keeps the request id` | - |
| AC-F2.8 | App `a changed report gets a new request id` | - |
| AC-F2.9 | App `expired sign-in opens Sign in` | Restart the server while signed in, Send |
| AC-F2.10 | App `valid report opens Confirmation` (Done), `back while sending still ends in My Reports` | Done and Back both open My Reports |
| AC-F2.11 | App `back with text asks to discard`, `back with an empty form leaves at once` | Type, press Back |
| AC-F2.12 | Server `test_hebrew_saved_exactly`; app `hebrew text is right to left` | Send a report in Hebrew |
| AC-4.1 | App `new report shows the emergency notice` | Open New Report |
| AC-F2.13 | App `valid report opens Confirmation` (warning shown) | Confirmation shows the warning |
| AC-F2.14 | Server `test_staff_cannot_create_complaint` | - |
| AC-F2.15 | Server `test_complaint_bad_group`, `test_complaint_bad_request_id`, `test_complaint_long_address`, `test_complaint_wrong_shape`, `test_broken_character_is_invalid_not_error`, `test_server_trims_like_the_app` | - |
| AC-F2.16 | Server `test_complaint_needs_sign_in`, `test_old_token_refused_after_logout`, `test_wrong_shape_still_checks_who_first` | - |
| FR-13 (per user) | Server `test_request_id_is_per_user` | - |
| FR-9 (unique) | Server `test_ticket_numbers_increase` | - |
| FR-F2.2 | Server `test_client_cannot_set_status_or_ticket` | - |
| NFR-F2.3 | Server `test_same_moment_repeat_gives_one_ticket` | - |
| NFR-F2.5 | App `screen readers name the fields` | - |
| NFR-F2.6 | App `new report fits in landscape with the keyboard open`, `privacy hint is not cut at large text` | Rotate, open the keyboard; largest text size |
| Section 8 | App `double tap sends one report`, `keyboard Done on Address does not send`, `discard while sending, then not sent: closes`, `discard while sending, then saved: Confirmation`, `a replaced word in a full field keeps the end`, `the limit never splits an emoji`; F1 `double tap on success signs in once` | - |
