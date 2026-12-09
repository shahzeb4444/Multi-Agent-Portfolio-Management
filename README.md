# Mizan · میزان

A portfolio manager for a **Pakistani** financial life, and the product surface for an FYP on
**faithfulness of explanations in multi-agent financial debate systems**.

This repository is the **Flutter web app**. It runs in two modes: **demo mode** (hard-coded demo data, no
keys, no network) and **Supabase mode** (sign-in and saved data, with everything entered by hand). Nothing is
connected to a real bank. With `MIZAN_API_URL` set, the Agents page can also ask the agent backend (separate
repo) a live question; no model runs inside this app.

## What works now

- **Demo mode** (no keys): the full proof of concept on demo data, including the fake MFA screen.
- **Supabase mode:** email and password sign-up and sign-in; a risk quiz on first visit; holdings (all 8 asset
  classes), liabilities, goals and a committee that you add, edit, delete and revalue by hand, each validated
  and logged in `activity_log`; "Load demo portfolio" for an empty account; "My rates" in Settings (gold, silver,
  USD/PKR, policy rate) with labelled sample-rate fallback; a daily net-worth snapshot that draws the Overview
  chart; loading, empty and error states, save errors rolled back with a visible message, and a return to
  sign-in when the session expires.
- **Live agent session** (plan step 9, with `MIZAN_API_URL`, in either mode): pick a ticker (from the backend's
  `GET /tickers`), an as-of date and a question; the app calls `POST /ask` and shows the answer, each claim with its
  cited evidence ids (tap one to read the evidence: type, source, date, text), a plain "Not enough evidence" state,
  and the model, timings and tokens with when and by whom each was measured. Loading shows elapsed time and Cancel
  (the app stops waiting at 120 s); every failure (backend not reachable, unknown ticker, answer rejected, model not
  running, timeout) is shown with the backend's own message. Checked with tests and a mocked backend only; not yet
  run against the real backend. Runs are not saved.
- **Live debate** (plan step 10, D14, with `MIZAN_API_URL` and optionally `MIZAN_DEBATE_URL`): pick a ticker, an
  optional as-of date, a horizon (1, 2 or 5 days) and a faithfulness level (L0 to L2); the app calls the FaithfulTrader
  debate service (`POST /debate`, Shahzeb's earlier app, now in the backend repo under `trader/`) and shows the AI
  warning, the plain and the final prediction, the four faithfulness scores (or why one did not run), contested and
  hold states, the bull's and bear's claims with their evidence ids and the judge's verdict on each, and the judge's
  decision. Checked with replies recorded from the real debate service with a fake model, and once in headless Chromium
  against both backend APIs (fake model, synthetic data); not run against a real model.
- **Advisor onboarding** (plan F1, D18-D22, branch `feature/advisor`): after the risk and Shariah questions, goal, horizon,
  amount to invest, monthly top-up and experience; then "Suggest a starter portfolio" (with the debate service: the plan
  from code at once, the final one when the debates finish, every price dated and sourced, the AI warning, safer and
  riskier variants; Accept adds the picks as equity holdings and stores the proposal), "I already own stocks" (holding
  form with a PSX ticker), "Load PSX demo stocks" (seven stocks at dated service prices, else labelled demo prices) or
  "Skip for now". Checked with recorded replies and fakes only; migration 000006 is not applied yet.
- **Advisor Q2 and Q3** (plan F2, D23-D28, branch `feature/advisor`, with the debate service): on the Agents page under the
  Analysis bar, "Advice on one stock" (`POST /advise/stock`) and "Review my portfolio" (`POST /advise/portfolio`), each with
  its own risk, goal, horizon and new cash. The answer from code comes at once, then the final one when the debates finish;
  every option shows its trades with dated, sourced prices and fees, new weights, risk band, range and chance of a loss, each
  stock's debate or "Not debated", the rules trace, the explanation's source and the AI warning. Only equities with a PSX
  ticker are sent; the rest are listed as not analysed. The review's recommended portfolio can be applied as holding changes
  (rolled back on failure). Checked with recorded replies and fakes only.
- **Not dynamic** (still demo or sample content): Inbox auto-capture, the three pre-run debate sessions, the
  faithfulness lab scores, KIBOR, CPI and KSE-100 values, the fake MFA (demo mode only) and Settings "connected
  sources". See `docs/progress.md` for the full list.

---

## The two bets

**1. Pakistan has no Plaid, so read the messages instead.**
The State Bank has no open-banking framework, so no aggregator can hand an app a user's accounts.
But almost every financial event here still leaves a trace: a bank SMS, an AMC email, a broker's
contract note. Mizan parses those on the device and *proposes* portfolio entries. Every proposal
shows the message it came from, the exact substring each field was read out of, and a confidence
score. The user confirms. Manual entry is a first-class path, not a fallback — National Savings
sends no alerts at all, and neither does a committee.

**2. An explanation is worth what it can survive.**
A multi-agent system will always produce reasons. The open question is whether those reasons caused
the decision or were written after it. The **faithfulness lab** applies counterfactual perturbations
— flip a fact, delete an argument, shuffle the speaking order, insert content-free filler — re-runs
the pipeline and reports whether the decision and the explanation moved the way they logically
should. The score sits next to the advice.

---

## What is modelled that a foreign app misses

| | |
|---|---|
| **Asset classes** | Plot files and committees (BC / kameti) alongside PSX equities, mutual funds and VPS, National Savings certificates, prize bonds, gold **by the tola**, foreign currency and crypto |
| **Money** | South Asian digit grouping (`1,23,45,678`) and lakh/crore, switchable |
| **Land** | Marla and kanal |
| **Zakat** | Lunar-year hawl, silver *and* gold nisab, per-holding zakatability with the reasoning shown (a plot held to resell is in the base; the flat you rent out is not; an inaccessible pension is not) |
| **Tax** | July–June tax year, CGT by holding period, filer/ATL status with the cost of being off it, dividend withholding at 15% vs 30%, the 0.25% final tax regime for IT export receipts |
| **Shariah** | A screen that flags conventional banks and borderline interest-income ratios as a hard constraint |
| **Valuation honesty** | Every number is dated and attributed — live price, contractual, your estimate, or a modelled range. Property carries a range because Pakistan has no transacted-price feed |

## Screens

`Overview` · `Inbox` (auto-capture) · `Portfolio` · `Agents` · `Zakat & tax` · `Goals` ·
`Sources & settings`, plus a short landing page.

## Interaction & accessibility

- **Answer / Show working** toggle in the top bar — a first-class control, not a debug flag.
- **Command palette** on `Ctrl/Cmd + K`; `Alt + 1…7` jumps between pages.
- Every interactive element is keyboard-reachable with a visible focus ring and a semantics label.
- Light and dark are both designed, not inverted.
- Reduce-motion (OS or in-app) collapses every animation to zero; larger-text scales the whole UI.
- Chart colour never carries identity alone — every mark has a text label. The categorical palette
  was machine-checked for colour-vision separation against both surfaces; liquidity uses a
  single-hue ordinal ramp because it is an order, not a set of categories.

## Running it

Requires Flutter (Dart `^3.13.2`). Commands are for Windows PowerShell.

**Demo mode** (no keys, demo data, nothing saved):

```
flutter pub get
flutter run -d chrome
```

**Supabase mode:** pass the project URL and anon key at run time with `--dart-define`. They are never written
into any file and must not be committed. The service-role key is never used by this app.

```
flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

**Live agent session** (plan step 9): pass the agent backend's base URL. Without it the Agents page shows only the
three pre-run sessions and makes no network call. It works with or without the Supabase keys.

```
flutter run -d chrome --web-port 5000 --dart-define=MIZAN_API_URL=http://localhost:8000
flutter run -d chrome --web-port 5000 --dart-define=MIZAN_API_URL=http://localhost:8000 --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

**Live debate** (plan step 10): the debate service runs as its own API (port 8001 in the backend's
`docs/integration.md`). Pass its URL as well; without `MIZAN_DEBATE_URL` debates go to `MIZAN_API_URL`.

```
flutter run -d chrome --web-port 5000 --dart-define=MIZAN_API_URL=http://localhost:8000 --dart-define=MIZAN_DEBATE_URL=http://localhost:8001
```

With either key missing the app runs in demo mode. If Supabase is configured but fails to initialise, an error
screen shows the message. In Supabase mode the flow is landing, sign-in (or create account), the risk quiz on a
first visit, then the app; the fake MFA screen is demo mode only (D5). Email confirmation is on by default in
Supabase Auth, so a new account must click the email link before signing in. Settings has "Sign out".

**Checks and build:**

```
flutter analyze
flutter test                      # golden tests are skipped by default
flutter build web --release
```

At the last run (2026-12-09): `flutter analyze` reported no errors or warnings (only the `material.dart` deprecation
notice of Flutter 3.50) and `flutter test` reported 670 passed, 1 skipped (the golden suite).

## Tests

```
flutter test --tags golden --update-goldens   # regenerate the reference renders
```

The tests cover formatting, state, repositories, validation, auth, the sign-in gate, failure states and
journeys. Supabase-mode tests use in-memory fakes, not the live project (see Known limitations).
`test/layout_test.dart` lays out every page at five widths in both themes and fails on any overflow or
unbounded-constraint error. `test/goldens/` holds reference renders for looking at; they are excluded from the
default run because they depend on the local Flutter version and fonts.

## More documentation

- `docs/` : `plan.md` (steps), `progress.md` (status, how each step was checked, open points),
  `data-model.md` (tables, RLS, seed function), `decisions.md` (D1 to D13 with reasons), `ai_usage_log.md`,
  `manual-test-checklist.md` (section M is the live agent demo script).
- `supabase/README.md` and `supabase/migrations/`: the Supabase project notes and the SQL schema.

## Known limitations

- The Supabase calls, the error codes the real project returns, and restoring a session after a browser refresh
  were only tested against fakes, not the live project.
- The app has not been run in a browser yet (no Chrome run in either mode); the manual test checklist (`docs/manual-test-checklist.md`, status NOT RUN YET) is the remaining step before merge. Layout was checked by widget tests with a test font only.
- The Supabase advisor warning "Leaked Password Protection Disabled" is a dashboard setting we have not enabled.
- Manual entry only. SMS and email auto-capture are out of scope.
- The live agent session has only been tested against fakes and a mocked backend (`MockClient`); it has not called
  the real backend, and CORS from the browser is untested. The exact shapes of `GET /tickers` and `GET /health`
  replies are not in the contract the app was given, so several shapes are accepted. Live runs are not saved
  (`debate_sessions` has no migration yet). Without `MIZAN_API_URL` the Agents page shows pre-run examples only.
- The live debate has only been tested on replies recorded from the debate service with a scripted fake model on a
  synthetic snapshot, and once in headless Chromium. How long a real debate takes on the local model (the app waits up
  to 10 minutes) is unknown. The debate service must list the app's origin in `CORS_ORIGINS` (its default is port 3000
  only), or the browser blocks the call and the app says "Backend not reachable".

## Not built (deliberately)

SMS and email capture, and any model inside this app (the model runs only behind the backend, a separate repo).
Saving live agent runs (`debate_sessions`) is not built yet. The three debate sessions are pre-run with their full
transcripts and harness results.

The choice between hosted LLMs and local models is still open. The agents talk to one provider
interface so it stays a swap rather than a rewrite — and the faithfulness harness is how that
decision gets made with evidence instead of taste.
