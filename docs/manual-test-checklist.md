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

## N. AI models and saved debates (plan step 11, D15; needs migration 000005 and the debate service)
Setup once: apply `supabase/migrations/20261205000005_model_backend_and_debates.sql` in the Supabase SQL editor. Create a
test user (Authentication, Add user, e.g. `test1@example.com`, auto-confirm). Run the debate service with the Claude and
Codex CLIs signed in (backend `docs/integration.md`, "Model backends"), then
`flutter run -d chrome --web-port 5000 --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... --dart-define=MIZAN_API_URL=http://localhost:8000 --dart-define=MIZAN_DEBATE_URL=http://localhost:8001`.
- [ ] N1. Sign in as the test user. Side menu, bottom: "AI models" shows Local selected.
- [ ] N2. Settings, "AI models for debates": each option says "Set up: ..." or "Not set up: ..." as the service reports.
- [ ] N3. Pick Claude in the side menu. Reload the page: Claude is still selected. In SQL: `select model_backend from profiles;` gives `claude`.
- [ ] N4. Agents page: the debate form says "Runs on Claude models". Run OGDC, 2 days, L1. Run details show `claude_cli` and the model.
- [ ] N5. "Saved debates (1)": the row says Claude; Open shows it again. In SQL: `select ticker, backend, provider, model, final_direction from debate_sessions;` has the row.
- [ ] N6. Pick Codex and run again: the new row says Codex and `codex_cli`.
- [ ] N7. Add a PSX stock holding (Portfolio, Add holding, Equities): it is in `holdings` after a reload.
- [ ] N8. Second test user: sees none of the first user's debates, holdings or choice (RLS).
- [ ] N9. Sign the Claude CLI out on the backend machine (`claude /logout`) and run a debate on Claude: a readable 503 that says how to sign in.

## O. Two search bars (plan step 12, D16; needs the debate service with a signed-in Codex or Claude CLI)
- [ ] O1. AI models: Codex. Agents page, Market data: "OGDC closing price last 5 days", Look up. Prices have dates, ids and a source; the model answer's ids are blue tags; anything the model knows itself is in "Model knowledge, not from our data".
- [ ] O2. Market data: "Should I sell OGDC now?". A card says it is an analysis and nothing was looked up. "Send to analysis" runs the debate on OGDC with that question.
- [ ] O3. Analysis: "What was HBL high and low last week?". It is answered under Market data, with "Moved here from the analysis bar".
- [ ] O4. Analysis: "According to my stocks, what should I do?" with the ticker field empty. "Which stock?" lists your stocks first; a pick runs the debate.
- [ ] O5. Market data: "ZZZZ price" gives a readable error; stopping the debate service gives "Backend not reachable".

