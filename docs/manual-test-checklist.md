# Manual test checklist (run before merging to main)

Status: NOT RUN YET. Tick each box only after you have seen it work in the browser against the real Supabase project.

Run Supabase mode: `flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`
Run demo mode: `flutter run -d chrome` (no keys).

## A. Demo mode (no keys)
- [ ] Landing, fake MFA (code 123456), onboarding, app shell all load.
- [ ] Overview, Holdings, Liabilities, Goals, Committee, Activity pages open with sample data.
- [ ] "My rates" panel is hidden. Reset demo works.

## B. Auth (Supabase mode)
- [ ] Sign up with a new email and password. No email confirmation step. Lands on onboarding.
- [ ] Wrong password shows a clear error, not a crash.
- [ ] Sign out, sign in again, you land in the app (onboarding skipped once risk profile exists).
- [ ] Refresh the browser tab while signed in: session is restored.

## C. Onboarding and settings
- [ ] Pick risk profile; it is still set after sign out and sign in.
- [ ] Change view density in Settings; it persists after a refresh.

## D. Holdings
- [ ] Add a holding; it appears and survives a refresh.
- [ ] Edit it; the change survives a refresh.
- [ ] Delete it; it stays gone after a refresh.
- [ ] Totals on Overview update.

## E. Liabilities
- [ ] Add, edit, delete one liability; each survives a refresh. Net worth changes accordingly.

## F. Goals
- [ ] Add, edit, delete one goal; each survives a refresh.

## G. Committee and activity log
- [ ] Change the committee setup; it persists after a refresh.
- [ ] Activity log shows entries for your adds and edits, and is not editable or deletable.

## H. My rates (Settings)
- [ ] Enter gold, silver, USD/PKR and policy rate; save; values persist after a refresh.
- [ ] Labels show "Your rate" for set rates and "Sample rate" for unset ones.
- [ ] Saving a different setting (for example density) does not wipe the rates.
- [ ] Invalid values (zero, negative, policy rate above 100) are rejected.

## I. Net worth history
- [ ] After adding holdings, Overview chart shows a point for today; with only one day it shows the single-point state.
- [ ] Changing a holding the same day updates today's point, no duplicate point.
- [ ] A day with no data history shows the empty state, not a broken chart.

## J. Data isolation (needs two accounts)
- [ ] Account B cannot see account A's holdings, liabilities, goals or history.

## K. Failure behaviour
- [ ] Turn off the network, add a holding: "Not saved" banner appears and the change rolls back.
- [ ] Turn the network back on; a retry or reload works.

## L. Labelling
- [ ] Inbox auto-capture says "coming later". Agents page shows "Pre-run example". KIBOR, CPI, KSE-100 are labelled sample.

## M. Live agent session (plan step 9; needs the backend running)
Start the backend (separate repo) on port 8000, then run
`flutter run -d chrome --web-port 5000 --dart-define=MIZAN_API_URL=http://localhost:8000`
(add the two Supabase defines for signed-in mode). The backend must allow requests from `http://localhost:5000`
(CORS); if it does not, every call fails with "Backend not reachable".
- [ ] Agents page shows "Agents · live", "Backend: http://localhost:8000" and "Reachable · checked HH:MM".
- [ ] The ticker menu lists the backend's tickers with company names.
- [ ] Ask a question for a listed ticker and today's date: loading panel with elapsed seconds and Cancel; after about
      25 to 45 s the answer, claims with id chips, evidence list and run details (model, timings, tokens) appear.
- [ ] Tap an id chip: the evidence opens with type, source, date and text.
- [ ] Cancel during a run: "Cancelled" shows at once; asking again works.
- [ ] Failure demo 1, insufficient evidence: press "As of 01 Sep 2026", then Ask. Expect "Not enough evidence" (amber),
      no claims.
- [ ] Failure demo 2, unknown ticker: press "Unknown ticker" (fills ZZZZ), then Ask. Expect "Unknown ticker" with the
      backend's own text under "Backend said (HTTP 404)".
- [ ] Failure demo 3, backend stopped: stop the backend, press "Check again" (status turns red), then Ask. Expect
      "Backend not reachable" with the URL; the app does not crash. Start it again, "Check again", "Try again" works.
- [ ] Model not running: stop only the model. Expect "Model not running" (HTTP 503) on Check again and on Ask.
- [ ] Without `MIZAN_API_URL` (plain `flutter run -d chrome`), the Agents page is the old demo: no live bar, and the
      browser's network tab shows no call to port 8000.
