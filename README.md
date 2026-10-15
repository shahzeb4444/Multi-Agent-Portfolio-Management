# Mizan · میزان

A portfolio manager for a **Pakistani** financial life, and the product surface for an FYP on
**faithfulness of explanations in multi-agent financial debate systems**.

This repository is a **front-end proof of concept**: Flutter web, demo data throughout, no backend
and nothing connected to a real bank.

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

```bash
flutter pub get
flutter run -d chrome          # demo mode: no keys, hard-coded demo data
flutter build web --release    # ~830 KB gzipped app bundle
```

Supabase mode: pass the project URL and anon key at run time. Never put real keys in any file.

```bash
flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
```

With either key missing the app runs in demo mode. If Supabase is configured but fails to initialise, an error screen shows the message.

In Supabase mode the entry flow is landing, email and password sign-in (or create account), then the risk quiz on a first visit, then the app. The fake MFA screen is demo mode only (D5). The session is kept in the browser, so a refresh stays signed in; Settings has a "Sign out" button. Until the Supabase repository lands (plan step 4) the signed-in app still shows demo data and saves nothing, and Settings says so.

## Tests

```bash
flutter test                                  # 32 tests: formatting, state, layout, journeys
flutter test --tags golden --update-goldens   # regenerate the reference renders
```

`test/layout_test.dart` pumps every page at five widths in both themes and fails on any overflow or
unbounded-constraint error — the class of bug otherwise only found by resizing a browser by hand.
`test/goldens/` holds reference renders for looking at; they are excluded from the default run
because they depend on the local Flutter version and fonts.

## Not built (deliberately)

Live agent sessions, the manual-entry form body, field editing before commit, and any backend. The
three debate sessions are pre-run with their full transcripts and harness results.

The choice between hosted LLMs and local models is still open. The agents talk to one provider
interface so it stays a swap rather than a rewrite — and the faithfulness harness is how that
decision gets made with evidence instead of taste.
