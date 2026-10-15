# Progress

Update this file at the end of every task, then commit. A new Claude Code session should read it first.
Be honest: "done" means it was run and checked, and the check is written here.

Last updated: 2026-10-15 by Shahzeb (with Claude Code)

## Status by plan step
| # | Step | Status | How it was checked / notes |
|---|---|---|---|
| 0 | Setup | done (checked) | 2026-10-15: `flutter pub get` ok; `flutter analyze` "No issues found"; `flutter test` "All tests passed!" = 32 passed, 1 skipped (golden suite, tagged). Survey below. |
| 1 | Supabase package and config | done (checked, see notes) | 2026-10-15: `supabase_flutter` 2.18.3 pinned; `AppConfig` in `lib/core/config.dart`; `main.dart` initialises Supabase only when both keys are set, else error screen on failure. `flutter analyze` no issues; `flutter test` 36 passed, 1 skipped (32 old + 4 new in `test/config_test.dart`); `flutter build web` compiles in demo mode. **Not checked:** the app was not launched in a browser, and Supabase mode was not run against a real project (no keys yet), so the error screen is untested. |
| 2 | Repository layer | done (checked, see notes) | 2026-10-15: `PortfolioRepository` + `DemoRepository` (`lib/data/repository.dart`); `AppState({repository})` defaults to demo (D9), `load()` with `loadState`/`loadError`, `isDemoMode`, `goals`/`committees`/instance `liabilities`; manual holding, revalue, settings, risk profile and their activity entries are optimistic with rollback and `saveError`; Goals and committee pages read `AppState`; `LoadGate` (loading / error + retry) before onboarding and the shell; "Reset the demo" hidden outside demo mode (Settings and palette). `flutter analyze` no issues; `flutter test` 56 passed, 1 skipped (36 old + 20 new in `test/repository_test.dart`); `flutter build web` compiles in demo mode. **Not checked:** not launched in a browser; the loading and error screens are only covered by widget tests (demo data loads instantly). |
| 3 | Sign-in | done (checked with fakes only, see notes) | 2026-10-15: `AuthService` / `SupabaseAuthService` / `FakeAuthService` and `describeAuthError` in `lib/core/auth_service.dart`; `SignInPage` (sign in / create account, inline validation, loading, errors, confirm-email notice); gate in `main.dart`: demo flow unchanged, Supabase mode = landing, sign-in if no session, then onboarding or shell decided after `AppState` has loaded; sign-out or an expired session returns to landing with a fresh `AppState` and closes open dialogs; Settings account panel (email, Sign out, "data is not saved yet" note while on `DemoRepository`). `flutter analyze` no issues; `flutter test` 77 passed, 1 skipped (56 old + 21 new in `test/auth_test.dart`); `flutter build web` compiles in demo mode. **Not checked:** no real Supabase project was used. Not run: `SupabaseAuthService` against a server, the error codes Supabase actually returns, the confirm-email flow end to end, and session restore after a browser refresh (relies on supabase_flutter's local-storage persistence, not observed). The app was not launched in a browser in either mode. |
| 4 | Supabase repository | done (checked with fakes only, see notes) | 2026-10-15: `docs/data-model.md` matches the applied SQL. `PortfolioRepository` gains add/update/delete for holdings, liabilities, goals, committees and `seedDemoPortfolio()`, with `RepositoryException`; `DemoRepository` implements them. `lib/data/supabase_mappers.dart` (pure row/model mapping + validation mirroring the check constraints) and `lib/data/supabase_repository.dart` (`SupabaseRepository` on a `SupabaseGateway`; `SupabaseClientGateway` is the real one; `describeDataError`). `main.dart` uses `SupabaseRepository` in Supabase mode and loads per signed-in user; onboarding saves `risk_profile` (and `islamic_only`) in one write; empty Overview with "Load demo portfolio" (RPC, then reload) and a disabled "Add manually" (tooltip "Coming in the next update"); landing button "Get started" in Supabase mode; `FakeAuthService` moved to `test/support/`. `flutter analyze` no issues; `flutter test` 149 passed, 1 skipped (77 old + 72 new: 9 in `repository_test.dart`, 53 in `supabase_mappers_test.dart` + `supabase_repository_test.dart`, 10 in `supabase_mode_test.dart`); `flutter build web` compiles in demo mode. **Not tested against the real project:** no anon key was used, so `SupabaseClientGateway` never ran: not the real queries, ordering, `.single()`/`.maybeSingle()` behaviour, the PostgREST error codes actually returned, RLS from the app, the `seed_demo_portfolio()` call or its JSON reply, how numerics and timestamps really come back, or session restore after a refresh. All repository and gate tests use an in-memory fake gateway that does not enforce constraints or RLS. The app was not launched in a browser in either mode. |
| 5 | Manual-entry forms | done (checked with tests only, see notes) | 2026-10-15: `lib/data/validation.dart` (field validators mirroring the check constraints; `holdingProblem` etc. moved here from `supabase_mappers.dart`, which re-exports them). `AppState` gains add/update/delete for holdings, liabilities, goals and committees: optimistic, rolled back with the "Not saved" banner on failure, an invalid model refused before anything changes, and an activity entry for each add, edit and delete. Forms in `lib/widgets/` (`entry_form.dart` shared kit, `holding_form.dart` incl. revalue, `liability_form.dart`, `goal_form.dart`, `committee_form.dart`): dialogs in the app's style, inline errors, delete asks for confirmation. Holding form shows quantity/unit/unit price for equities, gold, funds and foreign; low/high range when "Estimated"; no income line for gold or a committee. Entry points: "Add manually" on the empty Overview (enabled), "Add holding" and "Add liability" on Portfolio, tap a liability to edit, new "Your committee" panel, "Edit" and a real "Revalue" form on the holding page (which now follows edits and shows the save banner), "Add goal" and tap a goal on Goals. `flutter analyze` no issues; `flutter test` 213 passed, 1 skipped (149 old + 64 new: 17 `validation_test.dart`, 16 `entry_state_test.dart`, 11 `entry_form_test.dart`, 20 in `layout_test.dart`; one step-4 test in `supabase_mode_test.dart` changed from "Add manually is disabled" to "opens the holding form"); `flutter build web` compiles. **Not checked:** nothing was opened in a browser, so real fonts, the date picker, keyboard Tab order, screen-reader output and touch on a phone were not seen (layout is only checked by widget tests, which use a test font); no write went to the real Supabase project. |
| 6 | Failure and empty states | not started | |
| 7 | Docs and AI log | not started | |
| 8 | PR and review | not started | |
| 9 | Live agent session | later | blocked on backend API |

Status values: not started, in progress, done (checked), blocked.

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
| 2026-10-15 | Shahzeb + Claude Code | Step 5: validation module, `AppState` add/edit/delete with rollback for all four kinds, holding (incl. revalue), liability, goal and committee forms, entry points on Overview, Portfolio and Goals, tests and layout coverage. | analyze: no issues; test: 213 passed, 1 skipped; build web ok |

## Known issues and open questions
- `Supabase.initialize` takes the key as `publishableKey` because `anonKey` is deprecated in 2.18.3; the dart-define name stays `SUPABASE_ANON_KEY` per CLAUDE.md. Team to confirm.
- Adding the plugin changed generated registrant files for linux, macos and windows (committed; normal for a new plugin).
- `CLAUDE.md` pointed to `docs/decisions.md.md`; the file is `docs/decisions.md`. Reference corrected in step 0.
- `pubspec` has 5 packages with newer incompatible versions (cupertino_icons, material_color_utilities, meta, test_api, vector_math). Not acted on.
- README was not re-read for the onboarding/MFA flow; it may still describe the pre-MFA flow (not checked).
- Step 2 choices for the team to confirm:
  - The settings enums (`ExplanationMode`, `CaptureMode`, `NisabBasis`, `RiskProfile`, `ViewDensity`) moved to `lib/models/profile.dart` with a new `UserProfile` and `ActivityEntry`; `app_state.dart` re-exports them, so imports did not change.
  - Inbox signal actions (confirm, dismiss, file as miscellaneous) still change holdings and the activity list in memory only; they are not saved, since the Inbox is demo data (D2). Only manual entries, revaluations and settings are saved.
  - The repository has no delete methods yet; step 5 (delete holdings, liabilities, goals) needs them.
  - `revalue` still stamps `lastPriced` with the fixed demo `kToday` in all modes; activity `createdAt` uses the real clock. Survey risk 6 (`kToday` outside demo mode) is still open.
  - `_postAuthStage` reads `riskProfile` before a non-demo load may have finished; step 3 must decide onboarding vs shell after load. (Resolved in step 3, see below.)
  - If a save fails after a later setting change, only the newest change wins (each setter saves the whole profile).
  - With no committee, the committee schedule draws nothing; a proper empty state is step 6.
- Step 3 choices for the team to confirm:
  - The `_postAuthStage` open point is resolved: onboarding vs shell is now decided inside the `LoadGate`, after load. The explicit onboarding stage is only used for "Retake" from Settings.
  - Until step 4, Supabase mode still uses `DemoRepository`, so the risk profile is not saved: every refresh or new sign-in shows the quiz again, and "Reset the demo" is still visible (D8 hides it once the repository is not the demo one).
  - On sign-out the gate replaces `AppState` with a fresh one, so the next account in the same tab does not see the last one's in-memory state. Step 4 should load per user on sign-in.
  - An expired session goes straight to landing with no message; a visible "session expired" message is step 6.
  - Sign-up validation is only "at least 6 characters" (Supabase's default minimum); a stricter project rule comes back as the server's weak-password message.
  - `FakeAuthService` lives in `lib/core/auth_service.dart` (as asked), so it ships in the app bundle; it is small and unused outside tests. Could move to `test/` if the team prefers.
  - Landing page buttons still say "Open the demo" in Supabase mode (landing copy not changed).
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
  - `revalue` now stamps `lastPriced` with the real clock outside demo mode, so the database never stores the fixed demo date. Display code still measures staleness and zakat days from `kToday` (survey risk 6), so in Supabase mode seeded and revalued items may not show as stale. Not fixed here.
  - The Overview net worth chart, market rail and insights still use demo series (`demoNetWorthHistory` etc.) once a real account has holdings. Not changed in this step.
  - Landing copy still says "No sign-up, nothing connected to a real bank" and "Proof of concept · front end only" in Supabase mode; only the button labels changed. On a phone the nav button says "Start" (short label), the hero and final buttons say "Get started".
  - The empty state only covers the Overview. Other pages with no holdings, goals or committee were not checked (step 6).
  - `docs/data-model.md` keeps the earlier rule "`kToday` is used only in demo mode"; that is still the intent, not yet the behaviour (see above).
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
