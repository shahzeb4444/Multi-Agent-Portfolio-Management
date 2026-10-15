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
