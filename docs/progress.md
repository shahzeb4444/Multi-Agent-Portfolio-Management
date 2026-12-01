# Progress

Update this file at the end of every task, then commit. A new Claude Code session should read it first.
Be honest: "done" means it was run and checked, and the check is written here.

Last updated: 2026-12-01 by Shahzeb (with Claude Code), after step 10 (live debate view, FaithfulTrader integration) on branch `claude/project-thread-5s7d6l`. Before that: 2026-10-16, after the app side of step 9 (live agent session). Pull request #2 (`feature/supabase-auth-db`) was merged into `main` (merge commit 78e6ca1); step 9 is on `feature/live-agent-session` (local commits, not pushed).

## Status by plan step
| # | Step | Status | How it was checked / notes |
|---|---|---|---|
| 0 | Setup | done (checked) | 2026-10-15: `flutter pub get` ok; `flutter analyze` "No issues found"; `flutter test` "All tests passed!" = 32 passed, 1 skipped (golden suite, tagged). Survey below. |
| 1 | Supabase package and config | done (checked, see notes) | 2026-10-15: `supabase_flutter` 2.18.3 pinned; `AppConfig` in `lib/core/config.dart`; `main.dart` initialises Supabase only when both keys are set, else error screen on failure. `flutter analyze` no issues; `flutter test` 36 passed, 1 skipped (32 old + 4 new in `test/config_test.dart`); `flutter build web` compiles in demo mode. **Not checked:** the app was not launched in a browser, and Supabase mode was not run against a real project (no keys yet), so the error screen is untested. |
| 2 | Repository layer | done (checked, see notes) | 2026-10-15: `PortfolioRepository` + `DemoRepository` (`lib/data/repository.dart`); `AppState({repository})` defaults to demo (D9), `load()` with `loadState`/`loadError`, `isDemoMode`, `goals`/`committees`/instance `liabilities`; manual holding, revalue, settings, risk profile and their activity entries are optimistic with rollback and `saveError`; Goals and committee pages read `AppState`; `LoadGate` (loading / error + retry) before onboarding and the shell; "Reset the demo" hidden outside demo mode (Settings and palette). `flutter analyze` no issues; `flutter test` 56 passed, 1 skipped (36 old + 20 new in `test/repository_test.dart`); `flutter build web` compiles in demo mode. **Not checked:** not launched in a browser; the loading and error screens are only covered by widget tests (demo data loads instantly). |
| 3 | Sign-in | done (checked with fakes only, see notes) | 2026-10-15: `AuthService` / `SupabaseAuthService` / `FakeAuthService` and `describeAuthError` in `lib/core/auth_service.dart`; `SignInPage` (sign in / create account, inline validation, loading, errors, confirm-email notice); gate in `main.dart`: demo flow unchanged, Supabase mode = landing, sign-in if no session, then onboarding or shell decided after `AppState` has loaded; sign-out or an expired session returns to landing with a fresh `AppState` and closes open dialogs; Settings account panel (email, Sign out, "data is not saved yet" note while on `DemoRepository`). `flutter analyze` no issues; `flutter test` 77 passed, 1 skipped (56 old + 21 new in `test/auth_test.dart`); `flutter build web` compiles in demo mode. **Not checked:** no real Supabase project was used. Not run: `SupabaseAuthService` against a server, the error codes Supabase actually returns, the confirm-email flow end to end, and session restore after a browser refresh (relies on supabase_flutter's local-storage persistence, not observed). The app was not launched in a browser in either mode. |
| 4 | Supabase repository | done (checked with fakes only, see notes) | 2026-10-15: `docs/data-model.md` matches the applied SQL. `PortfolioRepository` gains add/update/delete for holdings, liabilities, goals, committees and `seedDemoPortfolio()`, with `RepositoryException`; `DemoRepository` implements them. `lib/data/supabase_mappers.dart` (pure row/model mapping + validation mirroring the check constraints) and `lib/data/supabase_repository.dart` (`SupabaseRepository` on a `SupabaseGateway`; `SupabaseClientGateway` is the real one; `describeDataError`). `main.dart` uses `SupabaseRepository` in Supabase mode and loads per signed-in user; onboarding saves `risk_profile` (and `islamic_only`) in one write; empty Overview with "Load demo portfolio" (RPC, then reload) and a disabled "Add manually" (tooltip "Coming in the next update"); landing button "Get started" in Supabase mode; `FakeAuthService` moved to `test/support/`. `flutter analyze` no issues; `flutter test` 149 passed, 1 skipped (77 old + 72 new: 9 in `repository_test.dart`, 53 in `supabase_mappers_test.dart` + `supabase_repository_test.dart`, 10 in `supabase_mode_test.dart`); `flutter build web` compiles in demo mode. **Not tested against the real project:** no anon key was used, so `SupabaseClientGateway` never ran: not the real queries, ordering, `.single()`/`.maybeSingle()` behaviour, the PostgREST error codes actually returned, RLS from the app, the `seed_demo_portfolio()` call or its JSON reply, how numerics and timestamps really come back, or session restore after a refresh. All repository and gate tests use an in-memory fake gateway that does not enforce constraints or RLS. The app was not launched in a browser in either mode. |
| 5 | Manual-entry forms | done (checked with tests only, see notes) | 2026-10-15: `lib/data/validation.dart` (field validators mirroring the check constraints; `holdingProblem` etc. moved here from `supabase_mappers.dart`, which re-exports them). `AppState` gains add/update/delete for holdings, liabilities, goals and committees: optimistic, rolled back with the "Not saved" banner on failure, an invalid model refused before anything changes, and an activity entry for each add, edit and delete. Forms in `lib/widgets/` (`entry_form.dart` shared kit, `holding_form.dart` incl. revalue, `liability_form.dart`, `goal_form.dart`, `committee_form.dart`): dialogs in the app's style, inline errors, delete asks for confirmation. Holding form shows quantity/unit/unit price for equities, gold, funds and foreign; low/high range when "Estimated"; no income line for gold or a committee. Entry points: "Add manually" on the empty Overview (enabled), "Add holding" and "Add liability" on Portfolio, tap a liability to edit, new "Your committee" panel, "Edit" and a real "Revalue" form on the holding page (which now follows edits and shows the save banner), "Add goal" and tap a goal on Goals. `flutter analyze` no issues; `flutter test` 213 passed, 1 skipped (149 old + 64 new: 17 `validation_test.dart`, 16 `entry_state_test.dart`, 11 `entry_form_test.dart`, 20 in `layout_test.dart`; one step-4 test in `supabase_mode_test.dart` changed from "Add manually is disabled" to "opens the holding form"); `flutter build web` compiles. **Not checked:** nothing was opened in a browser, so real fonts, the date picker, keyboard Tab order, screen-reader output and touch on a phone were not seen (layout is only checked by widget tests, which use a test font); no write went to the real Supabase project. |
| 6 | Failure and empty states | done (checked with tests only, see notes) | 2026-10-15: `AppState.today` (demo date in demo mode, clock otherwise, injectable for tests) replaces every `kToday` read outside `demo_data.dart`. Demo-only content in Supabase mode replaced or labelled (list below). Landing copy for Supabase mode. Timeouts on every `SupabaseRepository` call (15 s) and every `SupabaseAuthService` call (20 s) with a clear message; session errors (PGRST301/303, 401, "JWT expired", signed out) get one code, and `AppState.sessionExpired` makes the gate sign out and show sign-in with a message; a session ended elsewhere also goes to sign-in with a message; the user's own sign-out still goes to the landing page. Empty states with an Add action for Goals, Liabilities, Committee (panel and class view) and Portfolio (all and per class). `flutter analyze` no issues; `flutter test` 276 passed, 1 skipped (213 old + 63 new: 19 `failure_states_test.dart`, 16 `supabase_content_test.dart`, 4 `auth_test.dart`, 4 `supabase_mode_test.dart`, 20 `layout_test.dart`); one step-3 test changed on purpose (an expired session now expects sign-in with a message, not the landing page); `flutter build web` compiles. **Not checked in a browser:** nothing was opened in Chrome in either mode, so the new copy, labels and empty states were only seen by widget tests (test font); timeouts, a real expired or revoked token, real offline behaviour of supabase_flutter, and how `onAuthStateChange` reports a failed refresh were not observed against the real project. |
| 6b | My rates and net-worth history | done (checked with tests only, see notes) | 2026-10-15: D10, D11, data-model and plan updated (commit 055e108). **My rates:** `UserProfile` gains `goldPerTola`, `silverPerTola`, `usdPkr`, `policyRate`, `ratesUpdatedAt`; `profileFromRow` reads the new columns (missing = not set); `ratesToRow` + `PortfolioRepository.saveRates` write only the rate columns (a settings write never sends them); `profileProblem`, `validateRatePrice`, `validatePolicyRate` mirror the SQL checks. `AppState.effectiveRates` (`lib/core/effective_rates.dart`): user value or the `Rates` sample, flagged per rate; nisab, zakat page, Overview nisab line, market rail (gold, USD/PKR, policy rate) and the Portfolio gold/savings/foreign tags read it and say "Your rate" or "Sample rate"; the zakat and Overview nisab lines say "Nisab from your silver rate" or "from a sample ... rate, not yours". Settings "My rates" panel (`lib/widgets/rates_panel.dart`, Supabase mode only): four inputs, inline validation, save through `AppState.saveRates` (optimistic, rolled back with the banner and an inline "Not saved" message), "Last updated", a label per rate. **Snapshots:** `loadSnapshots()` / `saveTodaySnapshot()` (upsert on `user_id,snapshot_date` in `SupabaseRepository`, in memory in `DemoRepository`); in Supabase mode `AppState` saves today's totals after a load (and after "Load demo portfolio") and after each saved holding or liability add/edit/delete/revalue, when there is a holding; a failed save goes to `debugPrint` only. Overview chart in Supabase mode: 2+ snapshots drawn with real dates, 1 = value and "History builds daily", 0 = placeholder, history load failed = message. `flutter analyze` no issues; `flutter test` 345 passed, 1 skipped (276 old + 69 new: 30 `my_rates_test.dart`, 19 `net_worth_history_test.dart`, 20 `layout_test.dart`); no existing test was changed (the test fakes gained the new methods, `upserts`, `upsertError`, `failingSelects`); `flutter build web` compiles. **Not checked in a browser:** nothing was opened in Chrome, so the panel, labels and chart were only seen by widget tests (test font). **Not checked against the real project:** no call reached Supabase, so the real upsert (PostgREST `on_conflict` with `user_id` left to its default, the update policy it needs), how the rate numerics and `rates_updated_at` come back, and the check constraints refusing a bad rate were not observed. |
| 7 | Docs and AI log | done (docs only) | 2026-10-15: README (what works, both run modes, analyze/test/build, Known limitations), `docs/data-model.md` re-read against the four migration files, `supabase/README.md` lists all four migrations, plan and progress statuses set, D1 to D11 checked present, AI log row added. No change to `lib/` or `test/`. Re-ran `flutter analyze` (no issues) and `flutter test` (345 passed, 1 skipped). The docs describe the code and SQL as written; nothing in them was verified against the live project. |
| 8 | PR and review | in progress (PR prepared, not merged) | 2026-10-15: `docs/pr-summary.md` written; `docs/manual-test-checklist.md` added (status NOT RUN YET) and is the remaining step before merge. Re-ran `flutter analyze` (no issues), `flutter test` (345 passed, 1 skipped) and `flutter build web` (built). No change to `lib/` or `test/`. Not reviewed or merged. |
| 9 | Live agent session | in progress (app side done, checked with fakes and a mocked backend only; not run against the real backend or in a browser) | 2026-10-16: **Config:** `AppConfig.mizanApiUrl` / `hasAgentApi` / `agentApiBase` from `--dart-define=MIZAN_API_URL`; no default URL, missing or non-http = demo (D13; CLAUDE.md and D12 updated). **Client:** `http` 1.6.0 pinned (the version supabase_flutter already resolved; lock file changed only from transitive to direct); `lib/models/ask.dart` (`AskRequest`, `AskResult`, `Claim`, `EvidenceItem`, `AskTimings`, `AgentTicker`; strict parsing, a missing field is an error naming it); `lib/services/mizan_api.dart` (`MizanApi`; `HttpMizanApi` for `POST /ask`, `GET /tickers`, `GET /health` with a 120 s ask timeout, 15 s lookups, cancel aborting the request; `DemoMizanApi`, offline, demo equities as tickers; `MizanApiFailure` with kinds notConfigured, unreachable, timeout, cancelled, unknownTicker 404, badRequest 422, answerRejected 502, modelUnavailable 503, server, badResponse, keeping the backend's `detail` text). **State:** `AppState(agentApi:)` defaults to `DemoMizanApi` (D9 pattern); ask status, request, result, failure and real-clock start/finish times; `ask`, `cancelAsk` (stops at once, a late reply is dropped), `clearAsk`, `loadAgentTickers`, `checkAgentBackend`; `main.dart` builds `HttpMizanApi` only when the URL is set, in both modes. **UI:** `lib/widgets/live_ask.dart` on the Agents page when live (the old free-text box is replaced; the three pre-run sessions stay below as examples): backend status with "Check again", ticker field with the backend's list, as-of date (calendar capped at the real today), question; empty, loading (elapsed seconds, Cancel), error (title, what to do, backend's own text and HTTP status, Try again) and answer states; claims with id chips opening the evidence (type, source, date, ticker, text); ids cited but not returned marked "missing"; "Not enough evidence" callout; run details labelled "reported by the backend" or "measured by this app". **Failure demo:** buttons "As of 01 Sep 2026" and "Unknown ticker" (fills ZZZZ), health check for a stopped backend; manual checklist section M. `flutter analyze` no issues; `flutter test` 429 passed, 1 skipped (345 old + 84 new: 4 `config_test.dart`, 26 `mizan_api_test.dart` (real `HttpMizanApi` over `MockClient`), 21 `agent_state_test.dart`, 18 `live_ask_test.dart`, 5 `live_failure_demo_test.dart` (page + real client + scripted mock backend), 10 `layout_test.dart` (live Agents page in 9 states at 5 widths x 2 themes, scrolled through, plus the evidence dialog)); no existing test was changed; `flutter build web --release --dart-define=MIZAN_API_URL=http://localhost:8000` built. **Not checked:** no call reached the real backend (not run against it), so the real reply shapes, `detail` texts, timings, CORS from `http://localhost:5000`, and the 2026-09-01 insufficient-evidence case on real data were not observed; nothing was opened in Chrome; request abort in the browser was not observed. **Not done:** storing runs in `debate_sessions` (optional part 7, skipped by the team's choice; no migration written). |
| 10 | Live debate view (FaithfulTrader integration, D14) | done (checked with recorded replies and fakes only; not run against a real model, real data or in a browser) | 2026-12-01, branch `claude/project-thread-5s7d6l`: **Config:** optional `MIZAN_DEBATE_URL` (`AppConfig.mizanDebateUrl`, `debateApiBase`), falls back to `MIZAN_API_URL`, ignored without it. **Client:** `lib/models/debate.dart` (`DebateRequest` with horizon 1/2/5 and level L0/L1/L2, `DebateResult`, `DebateRun`, `AgentArgument`, `DebateClaim`, `ClaimVerdict`, `JudgeDecision`, `DebatePrediction`, `FaithReport`, `FaithCheck`, `FaithIssue`, `FaithfulnessResult`); `MizanApi.debate` / `faithfulness` / `debateUrl`; `HttpMizanApi(debateUrl:, debateTimeout: 10 min)`; `MizanApiFailure.fromDebateStatus` with new kinds `debateServiceMissing` (404 "Not Found": no debate route at that URL) and `reportMissing`; `DemoMizanApi` sends nothing. **State:** `AppState.runDebate`, `cancelDebate`, `clearDebate`, `loadStoredReport`, debate status/request/result/failure/times. **UI:** `lib/widgets/live_debate.dart` on the Agents page under the live ask, when live only: ticker, optional as-of, horizon, level, optional focus; empty, running (Cancel), error (title, what to do, backend text, Try again) and result states; result = the backend's AI warning, plain vs final (and re-checked) prediction cards, contested and hold callouts, the policy's actions, the four checks with score bars or "Not run at L0: it needs level L2" (no invented score), issues per check, bull and bear claims with evidence ids, kind and the judge's verdict on each, the judge's decision, run details and "Check the stored report". **Tests:** `flutter analyze` no issues; `flutter test` 472 passed, 1 skipped (429 old + 43 new: 24 `debate_api_test.dart` on recorded replies over `MockClient`, 19 `live_debate_test.dart` widget tests incl. 8 failure cases and a 390 px layout); no existing test changed (the test fake gained the new methods). `flutter build web --release --dart-define=MIZAN_API_URL=http://localhost:8000 --dart-define=MIZAN_DEBATE_URL=http://localhost:8001` built. **Browser check (headless Chromium, 1400 px, dark theme):** the build served on port 5000 against both backend APIs started with uvicorn on a synthetic Mizan snapshot (the debate service with a scripted fake model and `CORS_ORIGINS` including port 5000): the live ask showed the Mizan API as reachable, and a debate for OGDC as of 2026-10-09 at L1 rendered the warning, plain Down vs final Hold, the hold callout, the four checks (flip "Not run at L1: it needs level L2") with issues, both sides' claims with evidence ids and verdicts, the judge and the run details. Found there: the debate service allows only port 3000 by default, so `CORS_ORIGINS` must include the Flutter origin (documented in the backend's `.env.example` and `docs/integration.md`). **Not checked:** no real model (Qwen3-8B), so real debate time, real reply texts and whether L1/L2 fit the 10-minute timeout are unknown; no real data; a real Chrome on Windows, light theme and phone widths were not opened (390 px is covered by a widget test only); storing debates in Supabase not done. |

Status values: not started, in progress, done (checked), blocked. Steps 1 to 6b are "done" on the strength of fakes, widget
tests and `flutter build web`, as each row says; none was run in a browser or against the real Supabase project.

## Known limitations
- The Supabase calls, the error codes the real project returns, and the session-refresh restore were only tested
  against fakes, not the live project. `SupabaseClientGateway`, `SupabaseAuthService`, the upserts, RLS from the app
  and `seed_demo_portfolio()` have never been called from this app.
- No browser run has been done (Chrome, demo or Supabase mode). The manual test checklist (`docs/manual-test-checklist.md`, status NOT RUN YET) is the remaining step before merge. Layout is checked by widget tests with a test font.
- The Supabase advisor warning "Leaked Password Protection Disabled" is a dashboard setting we have not enabled.
- Manual entry only; SMS and email auto-capture are out of scope (D2).
- The model runs only behind the backend (D4, D12). The app's live agent session (step 9) has only been tested
  against fakes and a mocked backend; it has never called the real backend, and live runs are not saved.

## What is NOT dynamic (still demo or sample content)
- Inbox auto-capture: demo data in demo mode, "coming later" in Supabase mode (D2).
- Agents page debate sessions: three pre-run sessions in `agents.dart`. With `MIZAN_API_URL` set, a live ask to the
  backend is added above them (step 9); live runs are kept in memory only (no `debate_sessions` table).
- Faithfulness lab scores: pre-run sample values.
- KIBOR, CPI and KSE-100 values (and the demo-only "Real return" tag): sample values, labelled in Supabase mode.
- Fake MFA: demo mode only (D5); Supabase mode uses real sign-in.
- Settings "connected sources": demo content; replaced by "Auto-capture: coming later" in Supabase mode.
- Gold, silver, USD/PKR and policy rate: entered by the user in "My rates" (D10), sample values until set; the
  panel is hidden in demo mode.

## Baseline (before any change)
- Commits on `main`: "Initial clean Flutter web skeleton", "initial structure of app".
- Tests at baseline: 32 (formatting, state, layout, journeys), per README. Record the real `flutter test` result here after step 0.
- Everything runs on demo data in `lib/data/demo_data.dart` and `lib/data/agents.dart`; no backend.

## Session log
| Date | Who | What was done | Tests run and result |
|---|---|---|---|
| 2026-10-15 | Shahzeb + Claude Code | Step 0: ran baseline checks, stopped tracking `test/failures/` (commit fe1a512), read-only code survey, added Commits rule to CLAUDE.md. No change to `lib/` or `test/`. | analyze: no issues; test: 32 passed, 1 skipped |
| 2026-10-15 | Shahzeb + Claude Code | Part A: decisions D5-D9, data-model and plan updates (commit 615a1d9). Part B: step 1, Supabase package, `AppConfig`, `main.dart`, config test, README run commands. | analyze: no issues; test: 36 passed, 1 skipped |
| 2026-10-15 | Shahzeb + Claude Code | Step 2: repository layer, async optimistic writes with rollback, load/loading/error states, pages rerouted through `AppState`, repository/load/rollback tests. | analyze: no issues; test: 56 passed, 1 skipped |
| 2026-10-15 | Shahzeb + Claude Code | Step 3: auth service, sign-in page, auth gate, sign-out in Settings, gate and sign-in tests on `FakeAuthService`. | analyze: no issues; test: 77 passed, 1 skipped |
| 2026-10-15 | Shahzeb + Claude Code | Step 4: data-model doc aligned with the SQL; repository add/update/delete/seed; Supabase mappers and repository on a fake gateway; Supabase mode wired in `main.dart`; empty Overview; landing label; `FakeAuthService` moved to `test/support/`. | analyze: no issues; test: 149 passed, 1 skipped; build web ok |
| 2026-10-15 | Shahzeb + Claude Code | Step 6: `AppState.today`; demo-only content replaced or labelled in Supabase mode; landing copy; timeouts and session-expiry handling; empty states; layout test now lays out every destination (it only ever rendered the Overview) and the overflows it found are fixed. | analyze: no issues; test: 276 passed, 1 skipped; build web ok |
| 2026-10-15 | Shahzeb + Claude Code | Step 6b: D10/D11 docs; My rates (profile fields, separate rates write, validation, `effectiveRates` on every rate use, Settings panel, zakat/nisab source lines); daily net-worth snapshots and the Overview chart from them; tests and layout coverage. | analyze: no issues; test: 345 passed, 1 skipped; build web ok |
| 2026-10-15 | Shahzeb + Claude Code | Step 5: validation module, `AppState` add/edit/delete with rollback for all four kinds, holding (incl. revalue), liability, goal and committee forms, entry points on Overview, Portfolio and Goals, tests and layout coverage. | analyze: no issues; test: 213 passed, 1 skipped; build web ok |
| 2026-10-15 | Shahzeb + Claude Code | Step 9 prep, docs only: CLAUDE.md scope now allows the backend HTTP API through `lib/services/mizan_api.dart` (`MIZAN_API_URL`), plan step 9 updated, decision D12, AI log row. Merge of PR #2 recorded. No change to `lib/`, `test/`, `supabase/` or `pubspec.yaml`. | analyze: no issues; test: 345 passed, 1 skipped (run before the edits) |
| 2026-10-16 | Shahzeb + Claude Code | Step 9, app side (team-approved for this session): config and D13, `http` pinned, ask models and client, `AppState` agent state, live ask UI on the Agents page, failure demo buttons and checklist section M, tests and layout coverage. Optional `debate_sessions` storage skipped. Six commits, analyze and test after each. Not run against the real backend. | analyze: no issues; test: 429 passed, 1 skipped; build web (with `MIZAN_API_URL`) ok |

## Known issues and open questions
Step 7 removed items that later steps resolved (delete methods, `kToday` outside demo mode, empty states, the expired-session message, landing copy, the README flow). What is left is still open or is a choice for the team to confirm.
- `Supabase.initialize` takes the key as `publishableKey` because `anonKey` is deprecated in 2.18.3; the dart-define name stays `SUPABASE_ANON_KEY` per CLAUDE.md. Team to confirm.
- Adding the plugin changed generated registrant files for linux, macos and windows (committed; normal for a new plugin).
- `CLAUDE.md` pointed to `docs/decisions.md.md`; the file is `docs/decisions.md`. Reference corrected in step 0.
- `pubspec` has 5 packages with newer incompatible versions (cupertino_icons, material_color_utilities, meta, test_api, vector_math). Not acted on.
- Step 2 choices for the team to confirm:
  - The settings enums (`ExplanationMode`, `CaptureMode`, `NisabBasis`, `RiskProfile`, `ViewDensity`) moved to `lib/models/profile.dart` with a new `UserProfile` and `ActivityEntry`; `app_state.dart` re-exports them, so imports did not change.
  - Inbox signal actions (confirm, dismiss, file as miscellaneous) still change holdings and the activity list in memory only; they are not saved, since the Inbox is demo data (D2). Only manual entries, revaluations and settings are saved.
  - `_postAuthStage` reads `riskProfile` before a non-demo load may have finished; step 3 must decide onboarding vs shell after load. (Resolved in step 3, see below.)
  - If a save fails after a later setting change, only the newest change wins (each setter saves the whole profile).
- Step 3 choices for the team to confirm:
  - The `_postAuthStage` open point is resolved: onboarding vs shell is now decided inside the `LoadGate`, after load. The explicit onboarding stage is only used for "Retake" from Settings.
  - Until step 4, Supabase mode still uses `DemoRepository`, so the risk profile is not saved: every refresh or new sign-in shows the quiz again, and "Reset the demo" is still visible (D8 hides it once the repository is not the demo one).
  - On sign-out the gate replaces `AppState` with a fresh one, so the next account in the same tab does not see the last one's in-memory state. Step 4 should load per user on sign-in.
  - Sign-up validation is only "at least 6 characters" (Supabase's default minimum); a stricter project rule comes back as the server's weak-password message.
  - `FakeAuthService` lives in `lib/core/auth_service.dart` (as asked), so it ships in the app bundle; it is small and unused outside tests. Could move to `test/` if the team prefers.
  - Fixed on the way: a dialog open when the user leaves (auto-log prompt, palette) would have stayed on top of the landing page; the gate now closes them.
  - Step 4 status of these: risk profile is now saved (refresh skips the quiz); "Reset the demo" and the "not saved yet" note are hidden on `SupabaseRepository`; data loads per user on sign-in, and a different user gets a fresh `AppState`; `FakeAuthService` moved to `test/support/fake_auth_service.dart` (it used only public types, so the move was simple); the landing button says "Get started" in Supabase mode.
- Step 4 choices and open points for the team to confirm:
  - Ids: a loaded row's Dart id is its uuid. Update and delete refuse a non-uuid id ("not saved yet"); `saveX` inserts for a non-uuid id and updates for a uuid. After an add, `AppState` swaps the optimistic holding for the stored one with the database id.
  - Inbox signals target demo ids (`eq-mebl`), so in Supabase mode confirming a signal does not find the seeded holding (those have uuids; the demo id is in `demo_key`, which the app does not read). The Inbox stays demo (D2). The first-run auto-log prompts now only arm in demo mode, so a real account is not told a demo signal was "added".
  - `activity_log.created_at` is left to the server clock (the app sends only `message`); the in-memory entry shows the device time until the next load.
  - Validation before sending mirrors the check constraints (non-blank names, `value >= 0`, `target_today > 0`, committee `members > 1`, payout month within members, `value_low <= value_high`, finite numbers). `DemoRepository` does not validate, so demo mode behaves as before; step 5 forms should validate on their own too.
  - Not validated before sending: numeric precision and range (`numeric(6,2)` rate and inflation, `numeric(18,2)` money). Postgres rounds extra decimals; an out-of-range number comes back as "A number is too large to save."
  - Profile writes are queued in `SupabaseRepository` so they reach the server in order.
  - A missing `profiles` row is an error with a retry (the sign-up trigger should always create it); it is not created by the app, since there is no insert policy.
  - `revalue` stamps `lastPriced` with the real clock outside demo mode. (Staleness and zakat days use `AppState.today` since step 6.)
  - Landing copy for Supabase mode was rewritten in step 6. On a phone the nav button says "Start" (short label), the hero and final buttons say "Get started".
- Step 5 choices and open points for the team to confirm:
  - Forms are centred dialogs (like the existing manual-entry and auto-log dialogs) at every width, not side panels or bottom sheets.
  - Forms are optimistic: Save closes the dialog at once; a failed save removes or restores the item and shows the "Not saved" banner (in the shell, and now also on the holding page, which covers the shell).
  - Validation goes slightly beyond the database where the request asked for "non-negative amounts": quantity, unit price and monthly income must be >= 0 (no check in SQL). The estimated range must have both ends when the source is "Estimated". Goal inflation may be negative (no sign check in SQL). Amounts accept `1,50,000`, spaces and a `PKR`/`Rs` prefix. Dates are typed as `YYYY-MM-DD` or picked from a calendar.
  - Valuation source in the form: "You entered" or "Estimated" only. A seeded holding with a live or scheduled price keeps that source while edited, but becomes "You entered" (and is dated now) once its value changes, so a typed number never claims a feed. `lastPriced` is unchanged when an edit does not touch the value or range.
  - New-holding defaults (user can change): liquidity per class as in the demo data; Shariah "Needs review" for cash, equities, funds, savings and foreign, "Does not apply" for property, gold and committee; unit `shares`/`tola`/`units`. Quantity x unit price fills in the value.
  - Revalue now asks for the new value (it used to add a fixed 3.8%, which would have saved an invented number in Supabase mode).
  - Fixed on the way: the liabilities callout read `liabilities.last` (crashed with none; now names the highest-rate debt and hides when nothing is owed); a goal with a past target date divided by zero months; the Portfolio summary divided by zero with no holdings; the committee callout said "Organised by ." with no organiser; the goals warning hard-coded "four goals" and "2038".
  - Only one committee is managed (the panel offers "Add committee" only when there is none), as the schema allows more.
  - The Inbox "Add manually" dialog is unchanged (still the stub "Start entry"), since the Inbox stays demo (D2). It could open the holding form later.
  - Activity messages still use the demo persona's initials (`AT`) in Supabase mode, as before.
  - Deleting a committee does not touch a committee-class holding; they are separate rows.
  - The "pages with nothing entered" layout test covers Portfolio and Goals with no liabilities, goals or committee; other pages with an empty portfolio are step 6.

- Step 6 choices and open points for the team to confirm:
  - **Where demo-made content appeared in Supabase mode, and what was done** (demo mode is unchanged in every case):
    | Place | Choice |
    |---|---|
    | Overview net worth chart, 6M/1Y/2Y switch, growth % and "Real return" tag, "step in Nov 2025" note | Replaced by "Your history builds as you add data" (no demo numbers; nothing stores past totals yet). |
    | Overview "n found, waiting for you" strip and the "Inbox clear" message | "Auto-capture: coming later" (D2). |
    | Inbox page (detected messages, sources count, confirm buttons) | "Auto-capture: coming later" with "Add a holding" and "Open portfolio". `AppState` holds no demo signals outside demo mode, so nothing can act on holdings; no Inbox badge. |
    | Command palette "Confirm all high-confidence entries" | Hidden. |
    | Overview market rail (KSE-100, USD/PKR, gold, KIBOR...) | Kept, labelled "Sample data". |
    | Overview insights ("What the agents noticed") | Replaced by "Insights on your holdings: coming later" (they were written about the demo holdings). |
    | Overview agent brief | Kept, titled "Example brief", labelled "Pre-run example" with "Run on the sample portfolio, not on your holdings". |
    | Agents page sessions | Kept, "Pre-run examples" callout at the top. |
    | Zakat date (fixed 21 Oct 2026, persona's "12 Ramadan" note) | Labelled "Sample date"; outside demo mode it is carried forward 354 days at a time so it is never in the past. The user cannot set a hawl date yet (no column). |
    | Zakat nisab (gold and silver prices) | Kept, labelled "Sample rates". |
    | Zakat tax section (dividends, rent, NSS profit, export receipts, gains) | Kept, "Sample data" callout ("not worked out from your entries"); the "FFC dividend" sentence is demo-only; FBR year and tax year come from `today`. |
    | Zakat "Most of this bill is gold and one plot"; "Above the nisab, so zakat is due" | First is demo-only; second now says "Below the nisab, so no zakat is due" when that is true. Nisab basis note handles a base below or between the thresholds. |
    | Portfolio class panels: gold per tola, SBP/KIBOR/CPI, USD/PKR | Kept, labelled "Sample data". |
    | Portfolio: "Your Defence Savings Certificate at 10.24%", "1 holding flagged" (crypto), rent "we can verify from your bank messages" | Demo-only; rent says "is what you entered". The equity filer sentence now follows the user's filer setting. |
    | Goals liquidity warning ("covers that several times over", "emergency fund is the only liquid goal") | Demo-only wording; a real account sees its own net worth instead. |
    | Settings "Connected sources" (demo sources, "Add a source") and capture-mode switch | Replaced by "Auto-capture: coming later". The capture-mode setting is still saved in `profiles` but not shown outside demo mode. |
    | Settings privacy points (SMS parsed on device...) | Replaced by what is true for a saved account (only what you enter, only you can read it, every change logged). |
    | Top bar avatar (persona "AT", name, city, job) | Generic account icon. |
    | Nav rail footer "Demo data..." | "Saved to your account. Nothing here is connected to a real bank." |
    | Activity messages "AT added..." | "You added..." outside demo mode. Overview log titled "Recent activity". |
    | Shell heading date "Tuesday, 09 September 2026" | `Dates.full(app.today)`. The old hard-coded weekday was wrong (09 Sep 2026 is a Wednesday); demo mode now shows "Wednesday". |
  - **Landing page in Supabase mode** (`LandingPage(accounts: true)`): hero says holdings are entered by hand and capture is coming later; hero card titled "Capture preview · coming later" instead of "Live capture"; How it works steps describe manual entry, dated values and pre-run agent examples; the first "Why Pakistan" tile's check line says "SMS + email capture: coming later"; trust row lists sign-in, row ownership, manual entry, capture coming later; final band "Start with your own numbers." without "No sign-up" or "front end only"; footer says rates and agent debates are samples. The "Why Pakistan" tile text still explains that the product reads messages (it describes the approach), and the faithfulness band is unchanged.
  - Failures: load failure = error screen with retry (now also tested with a timeout); save failure = rolled back with the "Not saved" banner for every holding, liability, goal, committee, revalue, setting and activity write (tested offline per kind). Seeding failure is shown in the empty Overview callout next to the button, which stays usable for a retry (not in the banner, so the message is next to the retry). Timeouts: 15 s per repository call, 20 s per auth call; the timeout message says a change may still have been saved and to reload to check. A timed-out write is rolled back on screen even if the server did save it.
  - Session: a refused session during a load or save (or the gateway's "signed out") sets `AppState.sessionExpired`; the gate signs out and shows sign-in with "Your session has expired... a change you were making just then was not saved." If that happens while the landing page shows (restored session), the message waits for the sign-in page. A session ended elsewhere shows "You were signed out because your session expired or was ended on another device."
  - Found and fixed on the way: `test/layout_test.dart` "every destination" only ever laid out the Overview (AppShell kept its state between pumps); with that fixed it found pre-existing phone overflows on Agents (the composer flexed inside the scroll view; a heading row) and a `Tag` that could not wrap (Inbox at tablet width, an empty gold class view at 340 px). `Tag` labels now wrap.
  - Not done: the Inbox "Add manually" stub dialog in demo mode is unchanged; the onboarding quiz and the MFA page were not reviewed for demo-only text (MFA is demo-only by D5).

- Step 6b choices and open points for the team to confirm:
  - **Demo mode:** the "My rates" panel is hidden (demo mode reads the sample rates the demo text is written around, and
    the brief said demo mode keeps today's behaviour). Every rate label and source line is also hidden in demo mode.
  - **Demo chart not labelled "sample":** the brief asked for the demo series "labelled as sample", but it had no such
    label, and an existing test (`supabase_content_test.dart`, "demo mode is unchanged") asserts the demo Overview shows
    no `SampleLabel`. Left unlabelled rather than change that test; the team should decide.
  - **Where the rates were used, and what was done:** nisab (`AppState.nisab`, zakat "Which nisab" panel and basis
    note, Overview zakat card) uses the effective silver/gold price; Portfolio gold tag, savings policy-rate tag and
    foreign USD/PKR tag show the effective rate with "Your rate" or "Sample rate"; the market rail shows the user's gold,
    USD/PKR and policy rate marked "yours", and its label becomes "Sample data, except your rates". There was no gold or
    foreign-currency *conversion* outside demo data: the only one is the demo holdings' `unitPrice: Rates.usdPkr` in
    `demo_data.dart`, left as demo data. The holding form does not prefill a unit price from the rates.
  - Still samples (no "My rates" field): KIBOR, CPI (and the demo-only "Real return" tag), KSE-100. Demo Inbox and agent
    text that quotes 291.40 or a gold price is demo content and unchanged.
  - Rates are saved with their own write (`saveRates`, rate columns only) so a settings save cannot overwrite them and
    the existing test pinning `profileToRow`'s columns did not need to change. Clearing every field saves nulls and
    clears `rates_updated_at`. A rates save adds no activity entry (other settings do not either).
  - The rates fields have no "PKR" prefix: `EntryField.prefixText` (unused until now) triggered a Flutter semantics
    assertion (`node.isMergedIntoParent`) inside its `MergeSemantics` when the field had text; the label says
    "PKR per tola" instead. Not investigated further.
  - Snapshots are written after every load with holdings, even if nothing changed (one upsert per load), and after
    "Load demo portfolio". A snapshot that runs while another write is still in flight counts that optimistic change.
    The day is the device's local date of `AppState.today`. A snapshot failure, even a refused session, is only
    logged; the next user write or load will surface a session problem. No backfill: history starts on the first
    load with holdings.
  - Not done: a way to delete snapshots (no delete policy, D11); range switch (6M/1Y/2Y) on the real chart.

- Step 9 choices and open points for the team to confirm:
  - **No default `MIZAN_API_URL` (D13).** Chosen by the team in this session; CLAUDE.md said it defaulted to
    `http://localhost:8000`. Both CLAUDE.md and D12 now say there is no default. The agent API is independent of
    the Supabase keys: a live ask works in demo mode too.
  - **Contract source.** The app mirrors the contract as given in the step 9 brief; the backend repo's
    `docs/api-guide.md` and `docs/api-plan.md` were not read from here. Not specified there, so handled loosely
    [to confirm]: the shape of `GET /tickers` (accepted: list of objects with `ticker`/`symbol` and
    `name`/`company`/`company_name`, list of strings, map of ticker to name, or any of those under `tickers`), the
    body of `GET /health` (only HTTP 200 and an optional `status` field are read), and the type of `context` (shown
    as a number, short text, or "N characters/items/entries"). Required fields of `POST /ask` missing from a 200
    reply are an error ("Unexpected reply from the backend"), including `cited_ids` and each claim's `evidence_ids`.
  - **Dates.** The as-of default, the date picker's last day and the "asked at" stamps use the real clock even in
    demo mode (the demo date 2026-09-09 would send a wrong date to a real backend). The picker's first day is
    2000-01-01 (arbitrary). A future as-of date is refused in the form.
  - **Cancel and timeout** abort the request in the app (`AbortableRequest`); the backend may still finish running
    the model, and that reply is dropped. A timed-out or cancelled ask is not retried automatically.
  - **Failure demo buttons** ("As of 01 Sep 2026", "Unknown ticker" filling `ZZZZ`) and the "Check again" health
    check are shown to every user in live mode, under "Try a failure case". The team may want them hidden before a
    real release. Whether 2026-09-01 gives insufficient evidence for every ticker depends on the backend's data.
  - **What replaced what.** In live mode the old free-text box (which matched the three pre-run sessions) is gone;
    the sessions stay below under "Pre-run examples" with the Simple/Technical switch and suggestions. Without the
    URL the page is unchanged (`find.text` on the old hint is tested).
  - **Honesty rules.** Ids a claim cites that the backend did not return are shown in red as "missing" (with a
    "Cited but not returned" callout), and a claim with no ids gets "No evidence cited". Every run number says
    whether the backend reported it or this app measured it, and the answer says which model, which backend URL,
    when it was asked and the as-of date.
  - **Not saved.** The last ask lives in `AppState` memory only and is gone after a refresh or sign-out.
    `debate_sessions` (optional part 7) was skipped by the team's choice; no migration was written, so the
    "Supabase offline" failure message in CLAUDE.md rule 9 does not apply yet.
  - **Pre-existing test warning seen:** the step 6b "My rates lay out cleanly" layout test prints "tap() ... would
    not hit test" for `rates-save` at phone widths (it still passes). Not changed in this step.

## Baseline code survey
Read-only, taken 2026-10-15 at `fe1a512` on `feature/supabase-auth-db`. Only facts from the code unless marked (guess).
`git diff 06b5c0c..HEAD --stat` (first POC commit to now): 18 files, +2381/-268, mostly agents_page, dashboard_page, and the new mfa_page and onboarding_page.

### (a) Startup flow (`lib/main.dart`)
`main()` runs `MizanApp` with no async init and no config. `_Stage` = landing, mfa, onboarding, app; it starts at `landing`.
1. **Landing** (`LandingPage`) `onEnter`: goes to `_postAuthStage` if `_state.isAuthenticated`, else to **mfa**.
2. **MFA** (`MfaVerification`) `onVerified`: `_state.completeAuthentication()`, then `_postAuthStage`.
3. `_postAuthStage` is **onboarding** if `_state.riskProfile == null`, else **app**.
4. **Onboarding** (`RiskOnboardingFlow`): `completeOnboarding(profile)` and `setIslamicOnly(...)`, then **app**. "Skip for now" completes with `balanced` and `islamicOnly = true`.
5. **App** (`AppShell`, 7 destinations). `onExit` returns to landing; `onRetakeRiskQuiz` returns to onboarding.
First run: landing, MFA, onboarding, shell. A same-session return skips MFA, and skips onboarding once a profile exists. There is no username, password or session.

### (b) What onboarding and MFA hold; persistence
- **MFA** (`lib/pages/mfa_page.dart`): fake. Accepts only the constant `_demoCode = '123456'` (shown in the error text). "Sending" is a 900 ms `Future.delayed`, verify is a 700 ms delay, resend is a 30 s timer, and the biometric path is a timed mime (1.4 s + 0.5 s) that always succeeds. The masked phone is `Persona.phoneMasked`. Widget-local state only: digit controllers, stage, error, timer. Only `onVerified` leaves the widget.
- **Onboarding** (`lib/pages/onboarding_page.dart`): 4 risk questions (scores 0-3; sum <=4 conservative, <=8 balanced, else growth) plus one Shariah-screen question. Widget-local state: step, scores, Islamic choice. Output is `(RiskProfile, bool islamicOnly)`.
- **In `AppState`:** `_authenticated` (bool), `_riskProfile` (nullable), `_autoLogPromptPending` (one-shot flag set on first onboarding completion).
- **Persisted:** nothing. I found no storage code in either file, and `AppState` is created in `_MizanAppState` and lives in memory. A browser refresh therefore restarts at landing and loses it all (inferred from the code, not run). All of it is fake or session-only.

### (c) Added to `AppState` since `06b5c0c`
- Enums: `RiskProfile` (conservative/balanced/growth), `ViewDensity` (simple/detailed).
- Fields: `_riskProfile`, `_viewDensity` (default simple), `_autoLogPromptPending`, `_authenticated`.
- Getters: `riskProfile`, `viewDensity`, `isAuthenticated`.
- Methods: `completeAuthentication()`, `setViewDensity()`, `completeOnboarding()`, `consumeAutoLogPrompt()`, `logAsMiscellaneous(id)`.
- Related: `SignalStatus.miscellaneous` added to the model; `Persona.phoneMasked` added; `AppShell` and `SettingsPage` take `onRetakeRiskQuiz`.
- Unchanged but relevant: `liabilities` still returns the global `demoLiabilities` (not instance state); `_activity` is a list of strings, in memory only.

### (d) Mapping to `docs/data-model.md`
| State | Table / column | Note |
|---|---|---|
| `_holdings` | `holdings` | Maps. `addManualHolding` and `revalue` are the existing write paths. |
| `liabilities` (`demoLiabilities`) | `liabilities` | Maps; must become instance state first. |
| `demoGoals` (read directly by `goals_page.dart`) | `goals` | Maps; no state holder yet. |
| `demoCommittee` (read directly by `portfolio_page.dart`) | `committees` | Maps; no state holder yet. |
| `_activity` | `activity_log` | Maps; today plain strings, table has `message`, `created_at`. |
| `_explanationMode`, `_captureMode`, `_nisabBasis`, `_islamicOnly`, `_isFiler` | `profiles` | Columns exist. |
| `_riskProfile` | none | **No column.** Would need e.g. `risk_profile` on `profiles` (decision needed). |
| `_viewDensity` | none | **No column.** Looks like a UI preference; could stay local (guess). |
| `_authenticated` | none | Would be replaced by the Supabase Auth session, not a table. |
| `_autoLogPromptPending` | none | Session-only flag. |
| `_signals`, `SignalStatus.miscellaneous`, `logAsMiscellaneous` | none (D2: no `signals` table) | Inbox stays demo. Confirming a demo signal still changes `_holdings` via `_adjust`. |
| `AppPrefs` (theme prefs, held in `MizanApp`) | none | UI-only, not in `AppState`. |
No table and none planned: `demoQuotes`, `demoNetWorthHistory`, `demoSources`, `demoInsights`, the agent sessions.

### (e) Risks and conflicts for Supabase sign-in and a repository layer
1. **Fake MFA vs real Auth.** Landing, MFA, onboarding, shell must be reconciled with plan step 3 (landing, sign-in, shell). What happens to the demo MFA screen in demo and in Supabase mode is undecided. `AppState.isAuthenticated` would duplicate the Supabase session.
2. **Onboarding has no home in the schema.** `riskProfile` is not in `profiles`; `_postAuthStage` keys on `riskProfile == null`, so a returning Supabase user would see the quiz every session unless it is stored.
3. **`AppState()` has a no-argument constructor** used directly in 15 places in tests (`widget_test.dart`, `layout_test.dart`, `golden_test.dart`), and `MizanApp()` is built without arguments. The repository must be optional with a `DemoRepository` default or the 32 tests break.
4. **Everything is synchronous.** `AppState` reads demo lists in its constructor. Async loading adds loading and error states no page has today, and the first frame needs a defined value.
5. **Pages read demo data directly**, bypassing `AppState`: `goals_page.dart` (`demoGoals`), `portfolio_page.dart` (`demoCommittee`), plus `liabilities`. This conflicts with rule 4 and must be routed through `AppState` first.
6. **`kToday` is fixed (2026-09-09 16:20)** and drives staleness, `daysToZakat` (`zakatDate` hard-coded 2026-10-21) and "last priced". The AppShell heading hard-codes "Tuesday, 09 September 2026". Rule 5 needs a decision on when `kToday` stops being used in Supabase mode.
7. **Ids.** `holdingById` and `Signal.targetHoldingId` use string ids from demo data; tables use uuid. `resetSignal` and `resetDemo` assume the demo lists.
8. **"Reset the demo"** (palette action, `resetDemo`) overwrites in-memory state; in Supabase mode it needs to be hidden or redefined (guess: hide).
9. **Mutations are synchronous** (`addManualHolding`, `revalue`). Rollback on save failure (rule 7) requires making them async.
10. **Inbox is demo but mutates the portfolio** (see (d)); in Supabase mode confirmations would change holdings in memory only.
11. **Test coupling:** journey tests tap by visible text ('Technical', 'Faithfulness lab', 'Simple'), and `widget_test.dart` types MFA code `123456` and taps 'Skip for now'. The entry flow must stay as is in demo mode.
