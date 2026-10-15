-- Mizan: seed_demo_portfolio() copies the demo portfolio from lib/data/demo_data.dart
-- (28 holdings, 2 liabilities, 1 committee, 4 goals) into the signed-in user's account.
-- It runs only for auth.uid(), relies on row-level security (security invoker), and does
-- nothing if the user already has any holdings. last_priced is stored relative to now()
-- so staleness badges look the same as in demo mode. Rows keep the Dart id in demo_key.
-- Generated from demo_data.dart (Rates.goldPerTola = 462136, Rates.usdPkr = 291.40 inlined as unit prices);
-- regenerate if the demo data changes.

create or replace function public.seed_demo_portfolio()
returns jsonb
language plpgsql
security invoker
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    raise exception 'seed_demo_portfolio: not signed in' using errcode = '42501';
  end if;

  if exists (select 1 from public.holdings h where h.user_id = uid) then
    return jsonb_build_object('seeded', false, 'reason', 'portfolio is not empty');
  end if;

  insert into public.holdings (user_id, demo_key, name, subtitle, asset_class, value, invested, valuation_source, liquidity, last_priced, quantity, unit, unit_price, day_change_pct, shariah, zakatable, zakat_basis_note, institution, notes, income_per_month, value_low, value_high, tags) values
    (uid, 'cash-meezan', 'Meezan Bank — Current', 'A/c ••••8820', 'cash', 842400, 842400, 'market', 'instant', now() - interval '3 hours', null, null, null, 0, 'compliant', true, null, 'Meezan Bank', null, 0, null, null, array['Primary', 'Raast enabled']::text[]),
    (uid, 'cash-hbl', 'HBL — Savings', 'A/c ••••4471 · profit 9.25% p.a.', 'cash', 1150340, 1150340, 'market', 'instant', now() - interval '6 hours', null, null, null, 0, 'nonCompliant', true, 'Interest-bearing — profit portion should be purified, not spent.', 'Habib Bank', null, 8867, null, null, array['Idle']::text[]),
    (uid, 'cash-alfalah', 'Bank Alfalah — Salary', 'A/c ••••2109', 'cash', 318600, 318600, 'market', 'instant', now() - interval '2 hours', null, null, null, 0, 'notApplicable', true, null, 'Bank Alfalah', null, 0, null, null, '{}'::text[]),
    (uid, 'cash-sadapay', 'SadaPay', 'Freelance receiving wallet', 'cash', 61200, 61200, 'market', 'instant', now() - interval '9 hours', null, null, null, 0, 'notApplicable', true, null, 'SadaPay (EMI)', null, 0, null, null, '{}'::text[]),
    (uid, 'cash-easypaisa', 'Easypaisa', 'Day-to-day wallet', 'cash', 24500, 24500, 'market', 'instant', now() - interval '5 hours', null, null, null, 0, 'notApplicable', true, null, 'Telenor Microfinance Bank', null, 0, null, null, '{}'::text[]),
    (uid, 'eq-mebl', 'MEBL', 'Meezan Bank Ltd', 'equity', 462720, 288000, 'market', 'days', now() - interval '2 hours', 1200, 'shares', 385.60, 1.24, 'compliant', true, null, 'AKD Securities · CDC ••••0447', null, 4800, null, null, array['KMI-30']::text[]),
    (uid, 'eq-luck', 'LUCK', 'Lucky Cement Ltd', 'equity', 423600, 398400, 'market', 'days', now() - interval '2 hours', 300, 'shares', 1412.00, -0.62, 'compliant', true, null, 'AKD Securities · CDC ••••0447', null, 0, null, null, array['KSE-30', 'Bought 8 Sep']::text[]),
    (uid, 'eq-ogdc', 'OGDC', 'Oil & Gas Development Co', 'equity', 429600, 352500, 'market', 'days', now() - interval '2 hours', 1500, 'shares', 286.40, 0.41, 'compliant', true, null, 'AKD Securities · CDC ••••0447', null, 6250, null, null, array['State-linked']::text[]),
    (uid, 'eq-sys', 'SYS', 'Systems Ltd', 'equity', 304020, 396000, 'market', 'days', now() - interval '2 hours', 1800, 'shares', 168.90, -1.85, 'compliant', true, null, 'AKD Securities · CDC ••••0447', 'Down 23% on cost. Held 19 months — past the 12-month CGT step.', 0, null, null, array['Tech', 'Loss position']::text[]),
    (uid, 'eq-ffc', 'FFC', 'Fauji Fertilizer Co', 'equity', 316470, 241500, 'market', 'days', now() - interval '2 hours', 700, 'shares', 452.10, 0.28, 'compliant', true, null, 'AKD Securities · CDC ••••0447', null, 11667, null, null, array['High yield']::text[]),
    (uid, 'eq-hubc', 'HUBC', 'Hub Power Co', 'equity', 282000, 264000, 'market', 'days', now() - interval '2 hours', 1600, 'shares', 176.25, 0.74, 'review', true, null, 'AKD Securities · CDC ••••0447', 'Interest income to total revenue sits just under the 5% screen.', 8000, null, null, '{}'::text[]),
    (uid, 'eq-ubl', 'UBL', 'United Bank Ltd', 'equity', 186250, 152000, 'market', 'days', now() - interval '2 hours', 500, 'shares', 372.50, 1.02, 'nonCompliant', true, null, 'AKD Securities · CDC ••••0447', 'Conventional bank — fails the business-activity screen outright.', 6875, null, null, array['Flagged']::text[]),
    (uid, 'fund-mif', 'Meezan Islamic Fund', 'Islamic equity · Al Meezan', 'funds', 1840000, 1350000, 'market', 'days', now() - interval '20 hours', 18240.52, 'units', 100.87, 0.66, 'compliant', true, null, 'Al Meezan Investments', null, 0, null, null, array['NAV from MUFAP']::text[]),
    (uid, 'fund-rozana', 'Meezan Rozana Amdani', 'Islamic money market · daily payout', 'funds', 1268400, 1180000, 'market', 'instant', now() - interval '20 hours', 24515.30, 'units', 51.74, 0.03, 'compliant', true, null, 'Al Meezan Investments', null, 11380, null, null, array['Cash alternative']::text[]),
    (uid, 'fund-nbp', 'NBP Islamic Sarmaya Izafa', 'Asset allocation fund', 'funds', 640000, 600000, 'market', 'days', now() - interval '20 hours', null, null, null, 0, 'compliant', true, null, 'NBP Fund Management', null, 0, null, null, '{}'::text[]),
    (uid, 'fund-vps', 'Meezan Tahaffuz Pension Fund', 'Voluntary Pension Scheme · 60/30/10', 'funds', 1120000, 840000, 'market', 'locked', now() - interval '20 hours', null, null, null, 0, 'compliant', false, 'Not accessible before 60 — most scholars defer zakat until withdrawal.', 'Al Meezan Investments', 'Contributions carry a tax credit under s.63 of the Income Tax Ordinance.', 0, null, null, array['Tax credit']::text[]),
    (uid, 'nss-dsc', 'Defence Savings Certificate', '10 year · 10.24% p.a. · CDNS', 'savings', 1500000, 1200000, 'contractual', 'weeks', now() - interval '8 days', null, null, null, 0, 'nonCompliant', true, 'Principal is zakatable. Profit is riba-based — purification applies.', 'Central Directorate of National Savings', 'Encashable early with a profit penalty.', 0, null, null, '{}'::text[]),
    (uid, 'nss-ric', 'Regular Income Certificate', '5 year · 11.52% p.a. · monthly profit', 'savings', 1000000, 1000000, 'contractual', 'weeks', now() - interval '8 days', null, null, null, 0, 'nonCompliant', true, null, 'Central Directorate of National Savings', null, 9600, null, null, '{}'::text[]),
    (uid, 'td-alfalah', 'Alfalah Term Deposit', '1 year · 10.75% · matures 14 Feb 2027', 'savings', 800000, 800000, 'contractual', 'locked', now() - interval '14 days', null, null, null, 0, 'nonCompliant', true, null, 'Bank Alfalah', null, 0, null, null, '{}'::text[]),
    (uid, 'pb-premium', 'Premium Prize Bonds', '6 × Rs 40,000 · registered to CNIC', 'savings', 240000, 240000, 'contractual', 'weeks', now() - interval '21 days', 6, 'bonds', 40000, 0, 'notApplicable', true, null, 'Central Directorate of National Savings', 'Bi-annual profit plus quarterly draw. Face value never moves.', 2100, null, null, array['Next draw 10 Sep']::text[]),
    (uid, 'gold-physical', 'Physical gold', '8.00 tola · 22K bangles and coins', 'gold', 3697088, 2080000, 'market', 'days', now() - interval '4 hours', 8, 'tola', 462136, -0.22, 'notApplicable', true, 'Jewellery for personal use is still zakatable in the Hanafi position.', 'Home safe · Lahore', 'Priced at the Karachi Saraafa rate. Sale realises 3–6% below quote.', 0, null, null, array['Inflation hedge']::text[]),
    (uid, 'gold-digital', 'Digital gold', '1.50 tola · vaulted, monthly instalment', 'gold', 693204, 540000, 'market', 'days', now() - interval '4 hours', 1.5, 'tola', 462136, -0.22, 'notApplicable', true, null, 'Vaulted gold plan', null, 0, null, null, array['Rs 25,000/mo']::text[]),
    (uid, 'prop-dha', '10 Marla plot file', 'DHA Phase 9 Prism, Block D · Lahore', 'property', 18500000, 11200000, 'estimated', 'weeks', now() - interval '96 days', null, null, null, 0, 'notApplicable', true, 'Bought to resell, so the full market value enters the zakat base.', 'File · transfer pending balloting', 'Estimated from 11 comparable asking prices. No transacted-price feed exists.', 0, 17200000, 19800000, array['Illiquid', 'Estimate is 96 days old']::text[]),
    (uid, 'prop-gulberg', '2-bed apartment', 'Gulberg III, Lahore · tenanted', 'property', 24000000, 17500000, 'manual', 'weeks', now() - interval '210 days', null, null, null, 0, 'notApplicable', false, 'Held to rent, not to trade — the capital is exempt, the rent is not.', 'Own name · registered', 'Yield 7.25% gross. Lease renews 01 Jan 2027.', 145000, null, null, array['Rented', 'Valuation 7 months old']::text[]),
    (uid, 'bc-modeltown', 'Ladies Committee — Model Town', 'Rs 50,000 × 20 · month 9 of 20', 'committee', 400000, 400000, 'contractual', 'locked', now() - interval '6 days', null, null, null, 0, 'notApplicable', true, null, 'Organised by Zainab M.', 'Your slot is month 14. Payout Rs 10,00,000.', 0, null, null, array['5 months to payout']::text[]),
    (uid, 'fx-meezan-fcy', 'Foreign currency account', 'USD 6,000 · Meezan FCY', 'foreign', 1748400, 1602000, 'market', 'instant', now() - interval '3 hours', 6000, 'USD', 291.40, 0.11, 'notApplicable', true, null, 'Meezan Bank', 'Export proceeds. Retention rules apply to the freelance portion.', 0, null, null, array['Rupee hedge']::text[]),
    (uid, 'fx-wise', 'Wise balance', 'USD 4,200 · client receipts', 'foreign', 1223880, 1180000, 'market', 'instant', now() - interval '3 hours', 4200, 'USD', 291.40, 0.11, 'notApplicable', true, null, 'Wise', null, 0, null, null, array['Freelance']::text[]),
    (uid, 'fx-btc', 'Bitcoin', '0.045 BTC · self-custody', 'foreign', 1442430, 890000, 'market', 'instant', now() - interval '40 minutes', 0.045, 'BTC', null, 2.31, 'review', true, null, 'Hardware wallet', 'Banking channels for crypto remain restricted in Pakistan. Held and declared at your own risk — we track it, we do not move it.', 0, null, null, array['Regulatory grey area']::text[]);

  insert into public.liabilities (user_id, demo_key, name, institution, outstanding, monthly_payment, rate_pct, ends_on, is_islamic, zakat_deductible) values
    (uid, 'lia-ijarah', 'Car Ijarah — Honda City', 'Meezan Bank', 1850000, 62400, 12.4, date '2028-05-01', true, true),
    (uid, 'lia-card', 'Credit card', 'HBL', 184300, 18430, 43.5, date '2027-03-01', false, true);

  insert into public.committees (user_id, demo_key, name, monthly_amount, members, current_month, my_payout_month, organiser, started_on) values
    (uid, 'bc-modeltown', 'Ladies Committee — Model Town', 50000, 20, 9, 14, 'Zainab M.', date '2026-01-05');

  insert into public.goals (user_id, demo_key, name, icon, target_today, saved, target_date, monthly, inflation_pct, note) values
    (uid, 'goal-hajj', 'Hajj for two', '🕋', 3600000, 1420000, date '2029-05-01', 55000, 11, 'Package cost tracks the rupee more than local inflation.'),
    (uid, 'goal-emergency', 'Emergency fund', '🛡️', 2100000, 1890000, date '2027-03-01', 40000, 7.05, '6 months of household outgoings. Must stay same-day liquid.'),
    (uid, 'goal-education', 'Hania''s university', '🎓', 8500000, 960000, date '2038-08-01', 35000, 12, 'Private university fees have outrun CPI every year since 2019.'),
    (uid, 'goal-house', 'Home upgrade — down payment', '🏡', 6000000, 2450000, date '2028-12-01', 70000, 9, null);

  insert into public.activity_log (user_id, message)
  values (uid, 'Loaded the demo portfolio');

  return jsonb_build_object(
    'seeded', true,
    'holdings',    (select count(*) from public.holdings    h where h.user_id = uid),
    'liabilities', (select count(*) from public.liabilities l where l.user_id = uid),
    'committees',  (select count(*) from public.committees  c where c.user_id = uid),
    'goals',       (select count(*) from public.goals       g where g.user_id = uid)
  );
end;
$$;

revoke execute on function public.seed_demo_portfolio() from public, anon;
grant execute on function public.seed_demo_portfolio() to authenticated;
