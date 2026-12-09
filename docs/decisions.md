# Decisions log

Each entry: the decision, who made it and when, the reason, and how it is enforced. Mark lines written by Claude from a session as "team to confirm".

## D1. Supabase for the database and sign-in (Shahzeb, 2026-10-15)
- **Decision:** use Supabase (Auth + Postgres) as the app's database.
- **Reason:** named by the user; it gives sign-in, a hosted database and row-level security without writing a server.
- **Enforced by:** `supabase/migrations/`, CLAUDE.md rule 6.

## D2. Manual entry only; auto-capture is out of scope (Shahzeb, 2026-10-15)
- **Decision:** no SMS, email or notification reading for now. It belongs to the data-ingestion layer in the project slides and comes later.
- **Consequence:** no `signals` table; the Inbox stays on demo data and is labelled "coming later".

## D3. Demo mode stays (Claude proposal, team to confirm)
- **Decision:** without `--dart-define` keys the app runs on demo data as today.
- **Reason:** existing tests and a fallback demo need no network.

## D4. Model and agent work stay in the backend repo (Shahzeb, 2026-10-15)
- **Decision:** Qwen3 deployment and the API live in the backend repo on a separate branch; this repo only calls the API later (plan step 9).
- **Open point:** agree this scope with Isam before starting (the backend CLAUDE.md says no agents or API for now).

## D5. Fake MFA is demo-mode only (Shahzeb, 2026-10-15)
- **Decision:** the fake MFA screen is kept in demo mode only. In Supabase mode the flow is landing, email sign-in, onboarding, app shell. Real MFA is out of scope.
- **Reason:** the demo MFA accepts a fixed code and proves nothing; real sign-in replaces it.
- **Enforced by:** plan step 3 (auth gate).

## D6. Risk profile and Shariah choice stored on `profiles` (Shahzeb, 2026-10-15)
- **Decision:** the risk profile is stored as `profiles.risk_profile`; the onboarding Shariah choice maps to `profiles.islamic_only`.
- **Reason:** otherwise a returning user would see the quiz every session.
- **Enforced by:** `supabase/migrations/`, docs/data-model.md.

## D7. View density stored on `profiles` (Shahzeb, 2026-10-15)
- **Decision:** `viewDensity` is stored as `profiles.view_density`.

## D8. "Reset the demo" hidden in Supabase mode (Shahzeb, 2026-10-15)
- **Decision:** the "Reset the demo" control is hidden when the app runs against Supabase.
- **Reason:** it overwrites in-memory state and would disagree with saved data.

## D9. Repository refactor shape (Shahzeb, 2026-10-15)
- **Decision:** step 2 routes Goals, Committees and Liabilities through `AppState`, makes write methods async, and makes the repository an optional constructor argument (default `DemoRepository`) so tests that call `AppState()` still compile.
- **Reason:** CLAUDE.md rule 4, rollback on save failure (rule 7), and the 32 existing tests.

## D10. "My rates": user-entered reference rates instead of a live feed (Shahzeb, 2026-10-15)
- **Decision:** gold and silver (PKR per tola), USD/PKR and the SBP policy rate are entered by the user in Settings
  ("My rates") and stored on `profiles` (`gold_per_tola`, `silver_per_tola`, `usd_pkr`, `policy_rate`,
  `rates_updated_at`). All are optional; a rate the user has not set falls back to the built-in sample value in
  `Rates` and is labelled "Sample rate" wherever it is shown.
- **Reason:** there is no free, reliable PKR rates API to call, and the team scope is manual entry only (D2).
  A typed rate is dated and attributed to the user, which keeps rule 5 honest.
- **Enforced by:** `supabase/migrations/20261015000003_profile_rates.sql` (checks: prices `> 0`, policy rate
  0-100), validation in `lib/data/validation.dart`, `AppState.effectiveRates`.

## D11. One net-worth snapshot per user per day, upserted by the app (Shahzeb, 2026-10-15)
- **Decision:** the app writes one row to `net_worth_snapshots` per user per calendar day (`AppState.today`),
  as an upsert on `(user_id, snapshot_date)`, after a load and after each successful holding or liability write,
  when the portfolio is not empty. The Overview chart draws these rows in Supabase mode.
- **Reason:** nothing stored past totals, so the chart could only show demo data or a placeholder. One row per day
  is enough for a history chart and keeps the table small; the last write of the day wins.
- **Consequence:** a snapshot save failing never blocks or rolls back the user's write; it goes to the debug log
  only. History starts the day the user first loads with holdings; there is no backfill. There is no delete
  policy, so snapshots stay until the account is deleted.
- **Enforced by:** `supabase/migrations/20261015000004_net_worth_snapshots.sql`, `SupabaseRepository.saveTodaySnapshot`.

## D12. The backend API contract lives in the backend repo; the app only mirrors it (Shahzeb, 2026-10-15)
- **Decision:** the contract for the live agent session is owned by the backend repo (`docs/api-guide.md` and
  `docs/api-plan.md` in Muhammadisam-13/Multi_Agent_Portfolio_Management_Backend). The app mirrors it in one client file,
  `lib/services/mizan_api.dart`, with the base URL from the `MIZAN_API_URL` `--dart-define` (no default since
  D13). The app never calls Ollama directly.
- **Reason:** one owner of the contract; the model can move machines without an app change; the model stays out of the app.
- **Status:** `POST /ask` is proposed, not built [to confirm its final shape in the backend repo]. Those two backend docs were not read in this repo.
  Update 2026-10-16: the team reports `POST /ask`, `GET /health` and `GET /tickers` built and tested on the backend
  side; the app mirrors the contract as given in the step 9 brief (fields listed in `lib/models/ask.dart`). The
  backend docs were still not read from this repo.

## D13. No default agent API URL; missing means the Agents page stays on demo sessions (Shahzeb, 2026-10-16)
- **Decision:** `MIZAN_API_URL` has no default. When it is missing (or not an http(s) URL) the Agents page shows only
  the three pre-run sessions, exactly as before step 9, and makes no network call. It is independent of the Supabase
  keys: a live ask works in demo mode and in Supabase mode.
- **Reason:** "demo mode must keep working offline" (CLAUDE.md rule 9). A default of `http://localhost:8000` would make
  every plain `flutter run -d chrome` try the network. Replaces the default stated in D12 and the earlier CLAUDE.md line.
- **Enforced by:** `AppConfig.hasAgentApi` in `lib/core/config.dart`; `AppState` defaults to `DemoMizanApi`.

## D14. The live debate view reads the FaithfulTrader debate service, through the same client file (Shahzeb, 2026-12-01)
- **Decision:** the Agents page gains a live debate section (bull, bear, judge, plain vs final prediction, the four
  faithfulness scores, contested and hold states). Its data comes from the FaithfulTrader API, Shahzeb's earlier debate
  and faithfulness app, which now lives inside the backend repo under `trader/` (backend decision D19, trader D40). The
  app calls `POST /debate` and `GET /debate/{id}/faithfulness` through `lib/services/mizan_api.dart` only. Debates go to
  `MIZAN_DEBATE_URL` when it is set (the FaithfulTrader API runs on its own port, 8001 in the backend's run guide), and
  otherwise to `MIZAN_API_URL`. `MIZAN_DEBATE_URL` alone does nothing: with no `MIZAN_API_URL` there are no live agents
  and no network call (D13 still holds).
- **Reason:** the two backend apps pin different FastAPI and Pydantic versions, so they run as two processes for now;
  one optional define keeps one client file and leaves demo mode untouched. The contract is owned by the backend repo
  (D12); the Dart classes in `lib/models/debate.dart` only read it, strictly where the view needs a field.
- **How it is checked:** the tests read replies recorded from the real FaithfulTrader API with a scripted fake model on
  a synthetic Mizan snapshot (`test/fixtures/debate/`, made by `trader/backend/tests/record_flutter_samples.py` in the
  backend repo), so a shape change on the backend side shows up as a failing test after re-recording. Not run against
  a real model or real data.
- **Enforced by:** `AppConfig.debateApiBase` in `lib/core/config.dart`; `MizanApi.debate` / `faithfulness`;
  `MizanApiFailure.fromDebateStatus` (404 "Not Found" = no debate route, 404 = unknown ticker or no report, 422, 502, 503).

## D15. A menu switch picks which models run the debate agents: Local, Claude or Codex; choice and debates saved per user (Shahzeb, 2026-12-05)
- **Decision:** an "AI models" switch (Local / Claude / Codex) at the bottom of the side menu (and the phone drawer), in
  Settings ("AI models for debates", with what the debate service has set up) and in the command palette. The choice is
  sent with every debate as `backend`; the backend (trader D41) runs bull, bear, judge and every faithfulness call on it.
  Claude and Codex run through the Claude Code and Codex CLI logins (Pro plans) on the machine that runs the debate
  service; the app never sees those credentials. Default: Local, so nothing changes for an existing user.
- **Storage:** `profiles.model_backend` and a new `debate_sessions` table (one row per finished debate: summary columns,
  the backend's whole reply in `payload`, RLS `user_id = auth.uid()`), migration `20261205000005`. Every finished debate is
  saved; "Saved debates (n)" on the Agents page opens them again or deletes them. In demo mode both live in memory.
- **Failures shown:** a choice that cannot be saved rolls back with "Not saved: ..."; a debate that cannot be saved is
  still shown with "This debate was not saved to your account: ..."; saved debates that cannot be loaded say so.
- **Checked:** 13 new tests (`test/model_backend_test.dart`), 485 passed overall; web build opened in headless Chromium:
  switch set to Claude, debate run against the real debate service with a stand-in Claude CLI, run details showing
  `claude_cli · sonnet`, "Saved debates (1)". **Not checked:** the migration was not applied to the real Supabase project
  from here, and no real Claude or Codex model answered.

## D16. Two search bars on the Agents page: Market data and Analysis, each sending the other kind of question across (Shahzeb, 2026-12-05)
- **Decision:** "Market data" (`POST /lookup` on the debate service, trader D42) answers data questions cheaply: dated prices
  with their evidence ids and source, announcements and results, a summary written by the backend's code, and one short model
  answer on the menu's AI models with each cited id checked (ids not in the data marked "Not in the data"). The model's own
  background knowledge is shown in its own box, "Model knowledge, not from our data". "Analysis" runs the bull / bear / judge
  debate with the faithfulness checks (D14) on the stock the question names, else the ticker field, else it asks which (the
  user's own stocks first).
- **Redirect:** the debate service decides with rules (`POST /route`, no model call). An analysis typed in Market data is not
  looked up; a card says why and offers "Send to analysis" (one click, because a debate costs several model calls) or
  "Answer from data anyway". A data question typed in Analysis is answered under Market data at once, with the reason shown.
- **Calls:** only through `lib/services/mizan_api.dart` (`route`, `lookup`), to the debate service URL; demo mode sends nothing.
- **Checked:** 22 tests (`test/search_test.dart`, on replies recorded from the real service); the web build in headless
  Chromium against the debate service with a stand-in Codex CLI. **Not checked:** no real Claude or Codex answer.


## D17. Codex reasoning effort selector (Shahzeb, 2026-12-08)
- **Decision:** when the AI-models switch is on Codex, an effort control (Default, Low, Medium, High) appears under it and in Settings. The value is sent as `effort` with each debate and each Market data lookup (Codex only; never with Claude or Local; "Default" sends nothing). It is kept for the session, not saved to the account (no migration). The run details already show the model the backend recorded, which now includes the effort.
- **Reason:** a high-effort Codex debate took about 160 s; lower effort is faster and cheaper, and the report can compare them.
- **Not checked:** against a real Codex; whether quality holds at low effort. Backend side: trader D43.

## D18. Investor answers after the risk questions, saved on `profiles`; a ticker on equity holdings (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** onboarding keeps the four risk questions and the Shariah question as they are, then asks goal (Growth / Income /
  Stability / Preserve), horizon (under 1 year / 1-3 years / 3 years or more), amount to invest (PKR, optional, more than zero
  and at most PKR 1 trillion), monthly top-up (optional, zero or more) and experience (Beginner / Intermediate / Expert). They
  are stored on `profiles` (`goal`, `horizon`, `investable_amount`, `monthly_topup`, `experience`, migration 000006, each
  nullable with a check constraint) with their own write, like "My rates" (D10), so a settings write never overwrites them.
  The ids are the ones `POST /advise/starter` accepts. The goal list has no `balanced` (the backend accepts it; the app does
  not offer it), so the constraint allows only the four. `holdings.ticker` holds the PSX symbol of an equity (upper case,
  1-12 letters or digits, `.` or `-` after the first; null for every other class, enforced by two check constraints).
- **Careful choices:** the amount is optional (a user who already owns stocks may not have cash to invest), but "Suggest a
  starter portfolio" needs it. The app sends `ticker` only in equity rows, so non-equity writes keep working on a project
  where migration 000006 is not applied yet; an equity write then fails with a visible "Not saved" message. The holding
  form gains an optional Ticker field for equities.
- **Not checked:** the migration was not applied to the real project; only the fake gateway ran.

## D19. The starter portfolio is followed as a job; Accept only once the job has finished (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** "Suggest a starter portfolio" sends `POST /advise/starter` (the onboarding answers, the risk profile under its
  app name, and the menu's AI-models backend) through `lib/services/mizan_api.dart`, shows the code answer at once, and checks
  `GET /advise/jobs/{id}` every 2 seconds until the job is done or failed, showing its stage, progress sentence and step.
  The app stops waiting after 20 minutes (the job keeps running on the backend; "Check again" resumes it).
- **Careful choices:** Accept is offered only when the job has finished, because the debates can swap picks out of the code
  answer (rule 6), and only when the shown plan is `recommended`. A failed check is not retried silently: the error is shown
  with the backend's text and a "Check again" button, and the code answer stays on screen marked "not final". A job that
  failed (for example on the model's quota) keeps its advice; it can be accepted, with the reason shown. "Risk for this preview
  only" sends the same request again at another risk level and never touches the profile. The safer and riskier variants from
  the same reply can be viewed and accepted; the proposal records which.
- **Reason:** the plan says the first answer is code and the final one comes from the job (advisor-starter-api.md); accepting
  a plan whose picks may still change would put stocks in the account that the advice later dropped.
- **Checked:** `test/advisor_api_test.dart` and `test/starter_state_test.dart` on the replies recorded from the debate service
  (`test/fixtures/advisor/starter_*.json`). Not run against the real debate service.

## D20. Accepting writes one equity per pick, all or none, and stores the proposal only on Accept (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** Accept writes, through `AppState` and the repository, one equity holding per pick in one insert (all or none):
  name = ticker (as the demo equities do), subtitle = company name, `ticker`, quantity = lots x lot size, unit "shares", unit
  price = the pick's close, value = quantity x price, invested = value + the backend's fee estimate, `last_priced` = the price
  date, valuation source "Live price" (market). The source is in the notes: the backend's price source, the price date, the
  debate service URL, the plan id, the lots and whether the lot size is assumed, and "Not bought yet: edit this holding with
  your real fills". Tags: "Starter plan", "Lot size assumed" when it is, "Not yet debated" for a pick without a passing debate.
  Shariah "Needs review", liquidity T+2. Then one `portfolio_proposals` row (`accepted` true, `accepted_at` now; `request` = the
  request as sent plus `accepted_variant` and `accepted_plan_id`; `reply` = the whole last reply as received), then one
  activity entry.
- **Careful choices:** "Not now" keeps nothing: no holding and no proposal row. If the holdings write fails, every pick is
  taken off the screen again and the "Not saved" banner says why; nothing else is written. If only the proposal row fails, the
  holdings stay (they were saved) and the banner says the record was not saved. The same plan cannot be accepted twice.
- **Reason:** a partial starter portfolio would not match the advice; a proposal that was not accepted is not the user's data.

## D21. "Load PSX demo stocks": the demo portfolio's seven PSX equities, at dated prices from the debate service, else labelled demo prices (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** the seven are OGDC, HUBC, LUCK, FFC, MEBL, SYS and UBL with the demo portfolio's fixed quantities (all seven
  are in the debate service's `universe.json`, read in the backend repo on 2026-12-09). Each is priced with
  `GET /tickers/{ticker}/prices?start=` on the debate service (an existing route in `trader/backend/app/api/quant.py`; the
  newest close in the last 45 days, with the source and snapshot it names). When the service is not configured, does not
  answer, or has no recent close, the demo data's unit price is used, dated with the demo date (2026-09-09), recorded as
  "You entered" (there is no "demo" valuation source and "Live price" would be false), tagged "Demo price", with the reason in
  the notes. Every price and its source is shown before anything is added. One insert, all or none, plus one activity entry.
  Stocks the account already holds (same ticker, or an equity with that name) are skipped, so demo mode (which holds all
  seven) adds nothing. The existing `seed_demo_portfolio()` (all asset classes) is unchanged.
- **Not checked:** the prices route has no recorded fixture; the tests use a hand-written reply in the shape of its
  `PricesOut` model. Not called against the real service.

## D22. The onboarding choices happen inside the onboarding flow, before the app opens (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** after the questions, the result screen shows the risk profile, the answers, and "What next?": (a) "Suggest a
  starter portfolio" (only when the debate service is configured, D19), (b) "I already own stocks: add them" (the holding
  form on Equities, now with a "PSX ticker" field), (c) "Load PSX demo stocks" (D21), (d) "Skip for now: enter Mizan". The
  starter preview, the PSX preview and the "Your stocks" list are screens of the onboarding flow; the risk profile and the
  answers are saved when the user leaves it (Accept, Add, Done or Skip), because saving the risk profile opens the app.
- **Careful choices:** "Not now" on the starter preview clears it and goes back to the choices (nothing kept, D20). Horizon and
  experience start from the risk answers that asked the same thing (when you might need the money; experience) and can be
  changed; goal starts empty. "Skip for now" on the five original questions does exactly what it did (balanced, Shariah
  screen on, nothing else saved); on the new questions it goes on to the choices with the answers given so far. The starter
  choice stays visible but says what it needs when goal, horizon, amount or experience is missing. "Retake the quiz" in
  Settings starts from the saved answers. The menu's AI-models switch is sent as `backend`; Codex effort is not sent.
- **Found on the way:** the onboarding page had no `Material` ancestor (text fields need one; it had none before) and its
  Back / Skip / Next row overflowed at 390 px; both fixed, found by the new layout test.
- **Checked:** `test/onboarding_starter_test.dart` (11 widget tests) and the layout group at 5 widths x 2 themes. Not opened
  in a browser.

## D23. Q2 and Q3 sit on the Agents page under the Analysis bar, each with its own risk, goal, horizon and new cash for that question (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** two new sections follow the Analysis bar and the debate on the Agents page (live mode only): "Advice on one stock"
  (Q2, `POST /advise/stock`) and "Review my portfolio" (Q3, `POST /advise/portfolio`). Each has "Risk for this question"
  (Conservative / Balanced / Growth, default the profile's, "Make this my default" saves it to `profiles.risk_profile` with
  rollback), goal chips (Growth, Income, Stability, Preserve; default the onboarding goal), horizon (default the onboarding
  horizon) and "New cash (PKR, optional)". Q2 has its own ticker field (your stocks with a ticker first, then the service's list).
- **Careful choices:** the Q2 section does not reuse the Analysis bar's ticker field, so a debate and a stock question never
  change each other's input. The app sends `cash_pkr` 0: it does not assume any of the user's bank cash is meant for shares; only
  the new cash typed in counts. Q2 needs a goal (the route requires one); Q3 leaves out a missing risk level, goal or horizon so the
  backend answers with its own questions, which the screen shows with the backend's options (including `balanced`, which the
  backend offers there). The menu's AI-models switch is sent as `backend`; Codex effort is not sent (as F1).
- **Reason:** the route contract (advisor-stock.md, advisor-portfolio.md) and advisor-plan-v2 section 2 (risk and goal per question,
  "make this my default").

## D24. Only equities with a ticker and a whole number of shares are sent; lots = shares (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** `AdvisorHoldings` (in `app_state.dart`) sends each equity holding that has a PSX ticker and a whole, positive number
  of shares as `{ticker, lots: shares, avg_cost_pkr: invested / shares}` (the unit price, then value / shares, when nothing invested
  is recorded). Every other equity is listed on screen as "not analysed (no ticker)" (or no number of shares, or not a whole number,
  or the ticker is on more than one holding); holdings of other classes are counted as "not stocks, not analysed".
- **Careful choices:** a ticker is never guessed from a holding's name, so the demo portfolio's equities (no ticker) are all "not
  analysed" until the user adds the ticker in the holding form. lots = shares because every recorded reply has a lot size of one share
  ("assumed", backend D38); if the backend changes its lot size this must change too [to confirm]. Two holdings with the same ticker
  are not summed (the backend refuses a repeated ticker); the user is asked to merge them. A holding sold to zero shares by a review
  (D27) is kept as a record and not sent.

## D25. Q2 and Q3 are followed as jobs like the starter: code answer at once, "full check running", then the final answer (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** the same job following as D19 (`GET /advise/jobs/{id}` every 2 s, Stop, Check again, 20-minute limit, a failed
  check shown with the backend's text). The code answer is shown at once and marked "not final; full check running" with the job's
  progress; options waiting for a debate say so and are never shown as recommended. A failed job (for example the model's quota)
  keeps its advice, shown with the reason. "Check these too" (`POST /advise/portfolio/{id}/check`) is offered only when the review
  finished and left trades not yet fully checked; a 409 is shown as "Nothing to check now".
- **Shown on every option and candidate:** trades (lots, shares, price with its date and source, value, fees), total fees, turnover
  (with its limit for Q3), cash after, weights before and after, the band label with its reason, the 80 % range and the chance of a
  loss (with the method note), the faithfulness of each stock involved (direction, confidence, composite, contested / abstained, or
  "not debated"), "titles only" / "prices only" evidence badges, the rules trace, the counterfactual note, the explanation with its
  source (model-checked or template, and why a model text was refused) and the AI warning. The recommended option is marked; when
  none is, the backend's reason is shown as it was sent.

## D26. Only the recommended portfolio of a finished review can be applied, on the holdings it was built from (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** "Apply" is offered on the recommended candidate only, once the job has finished, and only if the account's
  tickered equities still match what was sent (same tickers and shares). The other candidates are shown for comparison.
- **Careful choices:** trades not yet fully checked are not in a candidate's trades (the backend leaves them out), so they are never
  applied. A portfolio can be applied once per review. Nothing is applied for Q2 (the prompt asks for options only).
- **Reason:** as D19/D20: a portfolio whose trades may still change, or that was built on other holdings, would write numbers the
  advice no longer stands behind.

## D27. Applying writes each trade as a holding change; a full sale keeps the holding at zero shares; failures put everything back (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** a sale lowers the shares of the holding with that ticker, re-values the rest at the trade's dated close
  ("Live price", `last_priced` = the price date) and lowers the amount invested in proportion; a buy of a held ticker raises the shares
  and adds the value and fees to the amount invested; a buy of a new ticker adds an equity (name = ticker, subtitle = the backend's
  company name, Shariah "Needs review", T+2) like D20. Each change appends a note (shares, price, its date and source, the debate
  service URL, fees, the review id and candidate, "Not traded yet: edit with your real fills") and a "Portfolio review" tag. One
  activity entry per trade; the review is stored in `portfolio_proposals` (request with `kind` portfolio, `accepted_candidate`,
  `accepted_plan_id`; the whole reply).
- **Careful choices:** a full sale never deletes the holding (it stays at zero shares, tagged "Sold (portfolio review)", for the user
  to delete), so applying never removes data. Cash holdings are not touched: the app cannot know which account the money moves
  through, and the screen says so. Writes go one by one through the existing repository methods (updates first, then one all-or-none
  insert of new stocks), with no new migration; if one fails, the screen is rolled back and every update already saved is written
  back to its previous version. If that undo itself fails, the message names the holdings and asks for a reload.
- **Not checked:** against the real Supabase project.

## D28. A large top-up that the turnover limit leaves in cash is said plainly (Claude in auto mode for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** when new cash was sent and a candidate used its turnover limit (its turnover is within 0.5 points of the limit, or a
  trade says its budget was limited by the turnover limit), the card says that the new cash is more than one review can invest, that
  PKR (cash after) stays in cash, and that a later review can invest more (backend D52).

## D29. Stocks are grouped by PSX sector from a static map in the app; Isam to confirm (Claude for Shahzeb, 2026-12-09, team to confirm)
- **Decision:** `lib/data/psx_sectors.dart` maps a PSX ticker to a PSX sector name (`sectorOf`, "Other / unclassified" for a null,
  blank or unknown ticker). `lib/core/sector_groups.dart` groups any list by sector (largest subtotal first) and writes the
  concentration note ("Commercial Banks are 46% of your stocks.", shown only when one real sector is strictly over 40%; "Other /
  unclassified" is never called out). Shown: Portfolio, Equities class view (sector headings with subtotal and share of the
  equities total, existing rows unchanged); starter preview (sector tag on each pick, picks grouped by sector with subtotal, note
  from the plan's own pick values); Q2 and Q3 cards (sector tag on each stock line; Q3 and Q2 options get "Weights by sector,
  before -> after" summed from the backend's weights, and the note from the weights after the trades). No number is invented.
- **Which tickers are unclassified:** `PAEL` (Pak Elektron; not sure of its PSX sector), the failure-demo ticker `ZZZZ`, any ticker
  not in the map, and every holding without a ticker (so, in demo mode, all demo equities until a ticker is added with Edit,
  D24). `ENGRO` is mapped to Fertilizer but marked `// TO VERIFY` in the file.
- **Source and honesty:** the map was written from memory of the PSX sector list on 2026-12-09, for the 7 demo stocks and the
  other tickers in `test/fixtures/advisor/` and the Markets page. It was **not checked against PSX or by the team**.
  **Isam should confirm it**, and say whether the backend can send a `sector` field per ticker; the map is a single file so it can
  be replaced by that field later.
- **Checked:** `test/sectors_test.dart` (14 tests: known, unknown, null tickers; subtotals add up; note at the 40% threshold; grouped
  Portfolio view at 390 and 1280 px in both themes; demo mode) plus assertions in two existing advice and onboarding tests.
  Not opened in a browser.

