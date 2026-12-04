# Zakat feature: implementation spec (v1, Shafi'i)

Status: **approved for implementation.** This is the source of truth for the build.
The Arabic, human-readable version of the same decisions is `spec-shafii.md` in the project files. If the two disagree, ask before you build.

Language: the whole feature is **English only** (UI, locale strings, docs, code). Islamic terms are transliterated (Zakat, Nisab, Hawl) with a short English meaning on first use.

If anything in this spec is unclear, ASK. Don't guess. List your questions before planning.

Scope of v1: **Shafi'i madhhab only.** The design must let other madhhabs be added later as new rule classes, without changing the calculator.

---

## 1. Goals (from the hackathon brief)

1. Show each user their **expected zakat**, computed from their records in Sure.
2. **Explain every number**: the amount, the rule applied, and the source.
3. **Stay correct after add, edit, delete or import** of records, including backdated ones.
4. (Optional, planned) a **monthly breakdown**.

**Deliverables:** code, migrations, Minitest tests, and `docs/zakat.md` (rules, sources, assumptions, limits), all on a feature branch of the public fork.

---

## 2. Core Shafi'i rules (constants)

| Rule | Value / behavior | Source |
|---|---|---|
| Rate | 2.5% | Abu Dawud 1573 |
| Hawl | 1 **Hijri** year. Compute the due date as the same Hijri day and month in the next Hijri year (354–355 days) | Abu Dawud 1573 |
| Gold nisab | **85 g** of 24k gold | Jordan Iftaa 226525 |
| Silver nisab | 595 g | Abu Dawud 1573 |
| Cash nisab | 85 g × gold price per gram (**default**). The user can switch to 595 g × silver price | Jordan Iftaa 226525; SeekersGuidance (Badhib) |
| Nisab during hawl: cash, gold, silver, investment shares | Must stay **≥ nisab every day**. One day below breaks the hawl | NZF (Shafi'i/Hanbali position) |
| Nisab during hawl: trade goods | Checked **at the end of the hawl only** | Jordan Iftaa 226278 (Tuhfat al-Muhtaj) |
| Debts owed by the user | **Not deducted**, even if larger than the assets. Show them in the explanation table marked "not deducted (Shafi'i)" | al-Jaziri, *al-Fiqh ʿala al-Madhahib al-Arbaʿa*, vol. 1 |
| New money during the hawl | Starts **its own hawl** (lot tracking, §6.4) | Jordan Iftaa 226278; SeekersGuidance |
| Worn, permissible jewelry | Exempt. Hoarded or impermissible jewelry is zakatable | al-Jaziri, vol. 1 |
| Combining categories | **No combining.** Each category has its own nisab and hawl. Accounts inside one category are summed | User decision |
| Early payment | Allowed. "Pay everything now" counts as valid early payment | SeekersGuidance (Shafi'i) |

---

## 3. Zakat categories

Every account maps to **at most one** category, or to "exempt".

| Key | Includes | Nisab unit | Nisab check |
|---|---|---|---|
| `cash` | Depository accounts, `cash_management`, crypto, withdrawable retirement accounts, receivables from solvent debtors | money (gold or silver basis) | every day |
| `gold` | `gold_savings`, `hoarded_jewelry` | **grams of pure gold** | every day |
| `silver` | `silver_savings` | **grams of pure silver** | every day |
| `trade` | brokerage held for trading, property or vehicle bought with trade intent, `inventory` | money | end of hawl |
| `shares` | brokerage held long-term | money | every day |

---

## 4. Account rulings (Shafi'i)

Legend: ✅ zakatable · ❌ exempt · ⚙️ depends on a user setting · ➖ liability, shown but not deducted.

### 4.1 Depository → `cash`
- `cash`, `checking`, `savings`, `money_market`, `cd`: ✅ 100%. A CD is zakatable every year (Jordan Iftaa 228226).
- `hsa`: ⚙️ `withdrawable` true → ✅ at `zakatable_percent` (default 100%); false → ❌.

### 4.2 Investment
- `brokerage`: ⚙️ `intent`:
  - `trade` → `trade` category, 100% of market value.
  - `long_term` (**default**) → `shares` category, 100% of market value. If `company_zakatable_percent` is set, use that percent instead (IIFA resolution 28; Jordan Iftaa 226661, 228671).
- `cash_management`: ✅ 100% → `cash`.
- All retirement and education subtypes (`401k`, `roth_401k`, `403b`, `457b`, `tsp`, `ira`, `roth_ira`, `sep_ira`, `simple_ira`, `isa`, `lisa`, `sipp`, `workplace_pension_uk`, `tfsa`, `rrsp`, `fhsa`, `rdsp`, `dpsp`, `prpp`, `lira`, `rrif`, `lif`, `lrif`, `prif`, `rlif`, `529_plan`, `resp`, `ugma`, `utma`, and any other non-brokerage subtype): ⚙️ `withdrawable` (**default false**). False → ❌ (incomplete ownership). True → ✅ `cash` at `zakatable_percent` (default 100%; the user lowers it for tax and penalties). Source: Jordan Iftaa 228649.

### 4.3 Crypto → `cash`
- `wallet`, `exchange`: ✅ 100% of market value. Crypto is treated as currency (SeekersGuidance, Shafi'i).

### 4.4 Property
- Residential (`single_family_home`, `multi_family_home`, `condominium`, `townhouse`, `apartment`, `second_home`): ❌
- `investment_property`, `commercial`: ❌ on the property's value. Rent lands in bank accounts and is counted there.
- `agri_land`: ❌ (crop zakat is out of scope).
- `plot`, **and any property subtype**: apply the trade-intent rules in §4.6.

### 4.5 Vehicle
Default ❌ (personal use). Apply the trade-intent rules in §4.6. A work vehicle that earns income (taxi, truck, rental) stays ❌; its income is counted in cash.

### 4.6 Trade-intent rules (property and vehicle)

Settings: `acquisition_method` (`purchase` | `inheritance` | `gift`), `intent` (`trade` | `personal`), `intent_changed_on` (date), `new_intent`.

| Case | Result |
|---|---|
| `purchase` + `intent: trade` | ✅ `trade`. The hawl starts on the account's first balance date, or the user's hawl date |
| `inheritance` or `gift` | ❌ even with trade intent (no exchange) |
| `purchase` + `intent: personal` (default) | ❌ |
| trade → personal on date X | Zakatable until X−1. From X: ❌ and the hawl breaks |
| personal → trade on date X | Stays ❌. Show a note: "becomes trade goods only once sold and replaced with goods bought for trade" |

### 4.7 OtherAsset: new subtypes
Add `SUBTYPES` to `app/models/other_asset.rb`. No migration is needed, because `accounts.subtype` already exists.

| Subtype | Ruling | Category | Extra settings |
|---|---|---|---|
| `gold_savings` | ✅ | `gold` | `weight_grams`, `karat` (24/22/21/18) |
| `silver_savings` | ✅ | `silver` | `weight_grams`, `purity` (per mille, default 999) |
| `worn_jewelry` | ❌ | – | – |
| `hoarded_jewelry` | ✅ | `gold` | `weight_grams`, `karat` |
| `collectibles` | ❌ | – | – |
| `receivable` | ⚙️ `debtor_status: solvent` (default) → ✅ `cash` every year. `insolvent` → ❌ now, and when the balance drops (money collected) show an alert: "pay zakat for the past years on the collected amount" | `cash` | `debtor_status` |
| `inventory` | ✅ market value at end of hawl | `trade` | – |
| none (legacy) | ⚙️ `zakatable_percent`, **default ❌** until the user picks a subtype or a percent | – | – |

**Weight-based value.**
- Pure gold grams = `weight_grams × karat / 24`.
- Pure silver grams = `weight_grams × purity / 1000`.
- The nisab is checked on pure grams.
- Zakat = 2.5% × pure grams × price per gram (24k gold or pure silver) **on the calculation day**.
- If weight is missing, fall back to the account balance (money value) and show "add weight for accurate nisab".

### 4.8 Liabilities ➖
`CreditCard`, all `Loan` subtypes, and `OtherLiability` are shown in the table and **never deducted**.

### 4.9 Technical cases
- A negative asset balance counts as 0, with a warning on that line.
- Foreign currency: convert to the family currency at the **same day's** rate (`exchange_to(currency, date:)`, or a cached converter like `Goal::CurrencyConverter`).
- Status `disabled`, `pending_deletion` or `draft`: excluded.
- `exclude_from_reports`: **included**. Zakat is a religious duty, not a report, and the user can mark the account exempt.
- Account scope: `Current.user.finance_accounts` only.

---

## 5. User inputs

**Profile** (one per user):
- `madhhab` (`shafii`)
- `nisab_basis` (`gold` | `silver`, default `gold`)
- `gold_price_per_gram`, `silver_price_per_gram`, `price_currency` (default: the family currency)
- `hawl_start_date` (optional)

The gold and silver prices are **today's prices**, entered by the user. The system does not fetch prices. When a price is missing, show a call to action to enter it and do not compute the cash nisab.

**Per account** (all optional; defaults come from §4): `intent`, `acquisition_method`, `intent_changed_on`, `new_intent`, `withdrawable`, `zakatable_percent`, `company_zakatable_percent`, `debtor_status`, `weight_grams`, `karat`, `purity`.

---

## 6. Calculation algorithm

**Inputs:**
- daily balances from `balances` (`end_balance`, `currency`, `date`, `net_market_flows`);
- settings;
- today = `Date.current`.

The calculation is **compute-on-read**. Never store zakat results.

### 6.1 Daily series per category
For each zakatable account `a` and each day `d` in the window:
- `v(a,d) = max(end_balance(a,d), 0) × fx(a.currency → family, d) × pct(a, d)`
- `pct(a, d)` is 0 on days before an intent change takes effect (§4.6).
- A day with no balance row carries the previous row forward. A day before the first row counts as 0.
- Gold and silver use **pure grams**, constant over the days the account has a positive balance.

`W(c, d) = Σ v(a, d)` over the accounts in category `c`.

**Window:** from `today − 3 Hijri years` (about 1,063 days) to `today`. Load balances in **one query** for all accounts in the window, and cache FX rates per (currency, date). Avoid N+1.

### 6.2 Nisab
- `cash`, `trade`, `shares`: `N = 85 × gold_price_per_gram`, or `595 × silver_price_per_gram` when the basis is silver. N is constant across the window (documented limit).
- `gold`: 85 g pure. `silver`: 595 g pure.

### 6.3 Hawl start
- `cash`, `gold`, `silver`, `shares`: the day after the **last day in the window with `W < N`**. If no day is below, use the start of the window or the user's `hawl_start_date`, whichever is later.
  - If the user's `hawl_start_date` is set and no break followed it, use it.
  - If a break followed it, emit the alert: "hawl broke on X; new start Y".
- `trade`: the first day `W > 0` after the last day with `W = 0`. No mid-year break.
- Due date = Hijri anniversary of the hawl start (§6.7).

### 6.4 Lots (new money gets its own hawl): `cash`, `gold`, `silver`, `shares`
Walk the days from the hawl start to today:
1. Day 0: one lot = `W(hawl_start)`.
2. For each day, split the change into **flow** and **market**:
   - per-account flow, native currency: `f(a,d) = end_balance(d) − end_balance(d−1) − net_market_flows(d)`
   - converted: `F(c,d) = Σ f(a,d) × fx(d) × pct`
   - market: `M(c,d) = W(c,d) − W(c,d−1) − F(c,d)`. M covers FX moves and price moves.

   Transfers between accounts in the same category cancel out.
3. `F > 0` → a new lot (date d, amount F).
   `F < 0` → reduce the **newest lots first** (LIFO). This is a documented assumption: it protects the hawl of older money.
4. `M ≠ 0` → spread across the open lots in proportion to their size.
5. A hawl break resets everything (§6.3).

For `gold` and `silver` (weight-based), there is one lot per account, dated by the account's first positive balance or the hawl start, whichever is later.

### 6.5 Amounts
- **Due now** = Σ over lots that have completed one Hijri year: `2.5% × lot value today`.
- `trade`: if today ≥ the due date and `W(due date) ≥ N`, then `2.5% × W(due date)`. A day after the due date restarts the next hawl.
- **Upcoming:** each open lot with its due date and an estimate (`2.5% × current value`).
- **Pay everything now (early payment)** = `2.5% × W(today)` for every category with `W(today) ≥ N`.
- **Below nisab:** "No zakat on {category}: {N − W} short of nisab."

### 6.6 Paid zakat
- Add a default category **"Zakat"** (expense). Find it per family by a stable key, and create it on first visit if it is missing. Seeds and `Category.default_categories` include it.
- Paid = Σ of transactions in the "Zakat" category, from `finance_accounts`, dated from the earliest open hawl start to today, converted to the family currency.
- **Remaining** = max(due now − paid, 0). Overpayment is shown as "advance credit".

### 6.7 Hijri dates
`Zakat::HijriDate` implements the **tabular (arithmetic) Islamic calendar**:
- civil epoch, 16 July 622 Julian;
- 30-year cycle with leap years 2, 5, 7, 10, 13, 16, 18, 21, 24, 26 and 29;
- round trip Gregorian ↔ Hijri.

No new gem. It may differ by ±1 day from moon sighting, which is a documented limit.

### 6.8 Output (value objects)
- `Zakat::Result`:
  - totals: due, paid, remaining, early-payment;
  - `categories` (each with nisab, W today, hawl start, due date in Gregorian and Hijri, lots, status);
  - `line_items`;
  - `liabilities`;
  - `alerts`;
  - `monthly`.
- `Zakat::LineItem`: account, balance, currency, FX rate, category, rule key, percent, zakatable amount, source key.
- **Monthly breakdown:** the last 12 months. For each month: W at month end per category, nisab, lots that matured in the month, due, and paid.

---

## 7. Data model

**Migration 1: `zakat_profiles`**
- `user_id` uuid, FK, **unique**, not null
- `madhhab` string, not null, default `"shafii"`
- `nisab_basis` string, not null, default `"gold"`
- `gold_price_per_gram` decimal(19,4)
- `silver_price_per_gram` decimal(19,4)
- `price_currency` string
- `hawl_start_date` date
- timestamps

**Migration 2: `zakat_account_settings`**
- `zakat_profile_id` uuid, FK, not null
- `account_id` uuid, FK, not null
- unique index on (`zakat_profile_id`, `account_id`)
- `intent`, `acquisition_method`, `new_intent`, `debtor_status`: string
- `intent_changed_on`: date
- `withdrawable`: boolean
- `zakatable_percent`, `company_zakatable_percent`: decimal(5,2), each 0–100
- `weight_grams`: decimal(12,3)
- `karat`, `purity`: integer
- timestamps

Use the current migration version (`ActiveRecord::Migration[8.1]`), uuid primary keys like the rest of the schema, and DB-level null and unique constraints. Settings are per user, because the family members may each owe their own zakat.

**Models:**
- `ZakatProfile` (`belongs_to :user`, `has_many :account_settings`)
- `ZakatAccountSetting` (`belongs_to :zakat_profile`, `belongs_to :account`)
- `User has_one :zakat_profile`

---

## 8. Code layout

Follow the architecture guide: business logic in models and POROs, thin controllers.

```
app/models/zakat_profile.rb
app/models/zakat_account_setting.rb
app/models/zakat/calculator.rb        # entry: Zakat::Calculator.new(user:, profile:, today:).result
app/models/zakat/madhhab/shafii.rb    # §2–§4 rules: category/percent per account, nisab rules, debt rule
app/models/zakat/hawl_tracker.rb      # §6.1–§6.4 series, hawl start, lots
app/models/zakat/hijri_date.rb        # §6.7
app/models/zakat/result.rb, line_item.rb, lot.rb   # value objects (Data.define)
app/controllers/zakats_controller.rb  # show, update (profile)
app/controllers/zakat/account_settings_controller.rb  # update
app/views/zakats/…                    # DS components only, t() for all strings
config/locales/views/zakats/en.yml
docs/zakat.md                         # rules, sources, assumptions, limits (required deliverable)
```

**Routes:**
- `resource :zakat, only: %i[show update]`
- `namespace :zakat { resources :account_settings, only: :update }`

**Other edits:**
- `app/models/other_asset.rb`: `SUBTYPES`.
- The OtherAsset form gets a subtype select, with locale keys for the subtypes.
- `Category.default_categories` gets "Zakat", with its locale key.
- The sidebar nav gets a "Zakat" item through a helper like `portfolio_nav_item`, with icon `hand-coins` or a similar Lucide icon via the `icon` helper.
- **Not preview-gated**, so the demo shows it by default.

**Madhhab extensibility:** `Zakat::Calculator` asks `Zakat::Madhhab.for(profile.madhhab)` for:
- `category_for(account, setting)`
- `percent_for(account, setting, date)`
- `nisab_rule(category)`, either `:every_day` or `:end_of_hawl`
- `deduct_debts?`
- `lots?`

Adding Hanafi later means adding a class and nothing else.

---

## 9. Auto-update (no extra code expected)

- Entry create, update and destroy call `sync_account_later(window_start_date: earliest changed date)`. Imports sync the family.
- Sync rebuilds `balances`, and the zakat page reads from `balances`, so the page is always current, including for backdated records.
- Changes to zakat settings or "Zakat" category transactions apply immediately, because the page computes on read.
- While a family or account sync runs, show a banner: "Balances are updating; figures may change."
- **Test this explicitly** (§10, test 11).

---

## 10. UI (DS components, functional tokens, `t()`, `icon` helper)

1. **Summary cards:**
   - due now, with paid and remaining;
   - cash nisab, with W today;
   - nearest due date, Gregorian and Hijri.
2. **Alerts:** hawl broke, price missing, sync running, insolvent receivable collected, negative balance.
3. **Per-category cards:** status (above or below nisab), hawl start and due date, and lots with their due dates.
4. **"How we calculated it" table:** one row per account (§6.8), plus a liabilities section marked "not deducted (Shafi'i)".
5. **"Pay everything now" box** (early payment).
6. **Monthly breakdown table** (12 months).
7. **Settings form** (profile) and **per-account settings** (an inline row edit or a dialog).
8. **Rules, sources and limits** (a disclosure section) with the links from §12.

---

## 11. Tests (Minitest + fixtures)

Model tests go under `test/models/zakat/`, plus a controller test and a sync integration test. Keep fixtures minimal. Build edge cases inside each test, for example with `EntriesTestHelper`.

1. Below nisab → no zakat.
2. Above nisab, hawl not complete → expected due date, Gregorian and Hijri.
3. Above nisab all year → 2.5%.
4. Dropped below nisab mid-year → hawl breaks and restarts.
5. Lots: salary mid-year gets its own due date. A withdrawal reduces the newest lot first.
6. Debts are not deducted.
7. No combining: cash below nisab + gold below nisab → 0, even if the sum is above.
8. House and personal car → 0. Long-term shares 100%, or `company_zakatable_percent` when set.
9. Locked retirement → 0. Withdrawable → `zakatable_percent`.
10. FX at the same day's rate; a negative balance counts as 0.
11. **A backdated transaction plus sync changes the result.**
12. Permissions: a user never sees another member's unshared accounts. The settings update rejects a foreign account.
13. Worn jewelry → 0. 100 g of 21k gold = 87.5 g pure → above nisab.
14. Receivable: solvent counts, insolvent doesn't.
15. Trade inventory: below nisab mid-year and above at hawl end → zakatable.
16. Trade intent: car or land bought for trade ✅; inherited ❌; trade→personal stops on the date; personal→trade stays ❌.
17. A "Zakat" category transaction reduces the remaining amount.
18. Hijri conversion (tabular, civil epoch): 1 Ramadan 1447 = 2026-02-18; 1 Muharram 1447 = 2025-06-27; round trip is identity.
19. Disabled, draft and pending-deletion accounts are excluded. `exclude_from_reports` is included.

---

## 12. Assumptions, limits and sources (copy into `docs/zakat.md`)

**Assumptions:**
- Gold and silver prices are entered by the user and used for the whole window.
- Withdrawals come from the newest lot first.
- The Hijri calendar is tabular (±1 day).
- Crypto is treated as cash.
- The gold nisab is 85 g (the Shafi'i *al-Fiqh al-Manhaji* cites 96 g).
- The weight of gold and silver is constant since the account's first positive balance.

**Not supported:**
- crops, livestock and rikaz;
- full company zakat;
- zakat al-fitr;
- automatic metal prices;
- historical metal prices;
- moon sighting;
- other madhhabs (planned).

**Sources:**
- Abu Dawud 1573: https://sunnah.com/abudawud:1573
- al-Jaziri, vol. 1 (debts, jewelry, receivables): https://shamela.ws/book/9849/538 , https://shamela.ws/book/9849/545
- Jordan Iftaa (Shafi'i):
  - nisab of gold (226525): https://islamqa.org/shafii/darul-iftaa-jordan/226525/sharia-basis-for-nissab-of-gold-and-its-assessment-in-modern-weights/
  - paper money = gold/silver (228780): https://islamqa.org/shafii/darul-iftaa-jordan/228780/paper-currency-takes-the-rulings-of-gold-and-silver/
  - provident fund (228649): https://islamqa.org/shafii/darul-iftaa-jordan/228649/zakat-due-on-staff-savings-in-the-staff-provident-fund/
  - deposits (228226): https://islamqa.org/shafii/darul-iftaa-jordan/228226/how-to-pay-the-zakah-on-deposited-funds/
  - shares (226661): https://islamqa.org/shafii/darul-iftaa-jordan/226661/how-should-the-zakah-of-shares-be-calculated/
  - shares by kind (228671): https://islamqa.org/shafii/darul-iftaa-jordan/228671/zakah-of-shares-is-based-on-their-kind/
  - profits get a new hawl (226278): https://islamqa.org/shafii/darul-iftaa-jordan/226278/zakah-of-profits-should-be-calculated-in-a-new-lunar-year/
- SeekersGuidance (Shafi'i):
  - crypto: https://seekersguidance.org/answers/halal-and-haram/is-zakat-payable-on-cryptocurrencies/
  - bank savings: https://seekersguidance.org/answers/zakat/how-is-zakat-calculated-on-savings-held-in-banks/
  - additions and early payment: https://seekersguidance.org/answers/zakat/should-zakat-be-calculated-from-the-original-investment-date-or-from-the-date-of-the-additional-contribution
  - cash nisab: https://seekersguidance.org/answers/shafii-fiqh/how-is-zakat-on-wealth-calculated-shaykh-dr-muhammad-abu-bakr-badhib/
  - early payment: https://seekersguidance.org/answers/shafii-fiqh/what-is-the-ruling-on-giving-zakat-before-its-due-time/
- NZF, fluctuations during the hawl: https://nzf.org.uk/knowledge/are-the-fluctuations-in-net-wealth-throughout-the-year-taken-into-consideration-for-zakat-payment/
