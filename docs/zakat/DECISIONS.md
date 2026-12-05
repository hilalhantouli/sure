# Zakat: decisions log

Small decisions made while building the zakat feature where the spec was
silent or unclear. Religious rulings are never decided here: they come from
the spec ([`SPEC.md`](SPEC.md) and [`madhhabs/`](madhhabs/)) or from the
project owner, and are marked **(owner)** below. Everything else is a
technical choice made from the spec, marked **(build)**.

`SPEC.md` §13 and `docs/zakat.md` ("Assumptions") summarize the decisions
that change results.

## Rulings confirmed by the project owner

| # | Decision | Where |
|---|---|---|
| R1 | Investment subtypes are mapped by their nature: share-like → shares; deposit-like (FD, RD, bonds) → cash; gold, gold ETF, gold fund, SGB → gold. Only true retirement and pension subtypes are locked and exempt. **(owner)** | `Zakat::Madhhab::Shafii` investment groups |
| R2 | An HSA is not withdrawable by default; the user can change that. **(owner)** | `Shafii#depository_ruling` |
| R3 | Jewelry stays exempt by default. Hoarded jewelry is set by hand with the asset type. **(owner)** | `OtherAsset::SUBTYPES` |
| R4 | Manual value updates (valuations) count as market moves, not new money. **(owner)** | `Calculator#series_for` |
| R5 | Prices entered in another currency are converted at today's rate. **(owner)** | `Calculator#price_per_gram` |
| R6 | Karat 14 is allowed, as well as 24, 22, 21 and 18. **(owner)** | `ZakatAccountSetting::KARATS` |
| R7 | Users with no accounts still see the page, with an empty state. **(owner)** | `zakats/show` |
| R8 | Cash, gold, silver and shares work like trade goods: once a hawl completes, zakat stays owed at the value on the due date, even if the money is spent later. **(owner)** | `HawlTracker#every_day_outcome` |
| R9 | Each completed year is owed separately; recorded Zakat category payments are subtracted. **(owner)** | `Calculator#result`, `#paid_from` |

## Technical decisions

### Data and scope
| # | Decision | Why |
|---|---|---|
| T1 | The "Zakat" category is found by its translated name (like `Category.fees`), with no key column and no third migration. It is created on the first visit if missing. **(owner)** | No category key column exists. |
| T2 | Zakat settings are removed with their account by a DB foreign-key cascade; `Account` is not edited. **(owner)** | Keeps changes outside the feature small. |
| T3 | Only active accounts count. Disabled, draft and pending-deletion accounts are left out; accounts excluded from reports are included. **(build)** | Spec §4.9. |
| T4 | Balances are read in the account's own currency only (`balances.currency = accounts.currency`). **(build)** | `balances` is unique on (account, date, currency); other currencies would double count. |
| T5 | Payments are read from all of the user's finance accounts, from the start of the earliest hawl still owed or running. When no hawl exists, from one Hijri year back. Each payment is converted on its own date. **(build)** | Spec §6.6, extended for R9. |

### Rules class
| # | Decision | Why |
|---|---|---|
| T6 | A blank "how you got it" (acquisition method) counts as a purchase. **(build)** | The common case; inheritance and gift must be picked explicitly. |
| T7 | An "other asset" with no type but with a zakatable percent counts as cash at that percent. **(build)** | Spec §4.7, "none (legacy)". |
| T8 | Investment subtypes whose nature is unclear (PPF, SSY, EPF, NPS, APY, life insurance, PEA, assurance vie, pillar 3a, Riester, trust, other) are treated as locked unless marked withdrawable. NSC, KVP, POMIS and SCSS count as deposit-like; angel counts as share-like. **(build, from R1)** | Spec §4.2: "any other non-brokerage subtype" uses the withdrawable rule. |
| T9 | Trade → personal: zakatable until the day before the change, 0 from the change date. **(build)** | Follows the trade-intent table (§4.6), which is more specific than the wording in §6.1. |
| T10 | Rulings without a spec source (house, personal car, inheritance, collectibles, other asset with a percent) show "No source" rather than a guessed citation. **(build)** | Never invent sources. |
| T11 | Added a `Zakat::Ruling` value object (category, percent, rule, source, notes); it is not in the spec's file list. **(build)** | One object carries a ruling to the calculator and the table. |
| T12 | The settings form shows only the fields that can change an account's ruling (`Shafii#setting_fields`). **(build)** | Keeps domain logic out of ERB. |

### Engine
| # | Decision | Why |
|---|---|---|
| T13 | The window is the last three Hijri years. A day without a balance row carries the previous row forward. The last row before the window seeds day one. **(build)** | Spec §6.1. |
| T14 | Flow on a day = balance change − market flows − valuation adjustments (R4). Across a negative balance, the visible (clamped) change counts as flow. **(build)** | Stops an overdraft recovery from inflating old lots. |
| T15 | The lots always add up to the day's wealth: the market move is whatever is left after the flows. If every lot was used up and wealth is still positive, a new lot opens that day. **(build)** | Keeps lots consistent with W. |
| T16 | Gold and silver use the same lot walk as cash. An account that turns positive brings new metal, and one that empties takes from the newest lots. **(build)** | Needed for R8 and R9. Replaces the spec's "one lot per account". |
| T17 | Weighed gold and silver are valued at pure grams × the price per gram entered (spec §4.7). Without a weight or a price, the balance is used. Gold without a weight is converted to grams at today's price for the nisab check. **(build)** | Spec §4.7. |
| T18 | A day without a stored exchange rate uses the latest earlier rate. If no rate is stored at all, today's rate is fetched once. Rates are loaded once per currency pair for the whole window. **(build)** | One query per pair; no N+1. |
| T19 | The "hawl broke" alert shows only when the user entered a hawl start date and a break came after it. **(build)** | Spec §6.3. |
| T20 | Money collected from an insolvent debtor is found from drops in the receivable's balance over the window. **(build)** | Spec §4.7 alert. |
| T21 | "Pay everything now" is 2.5% of today's value in every category at or above nisab. **(build)** | Spec §6.5. |
| T22 | The Hijri calendar is tabular with the civil epoch. Day 30 of a month that has 29 days in the target year becomes day 29. **(build)** | Spec §6.7. |

### Page
| # | Decision | Why |
|---|---|---|
| T23 | The Zakat nav item is not preview-gated, and it is desktop-only like Portfolio because the mobile bar is full. **(build)** | Spec §8. |
| T24 | Per-account settings are inline, one expandable card per account, rather than a dialog. The asset type is changed in the account's own edit form. **(build)** | No extra routes beyond spec §8. |
| T25 | The sync banner shows while the family or any of the user's finance accounts has a visible sync. **(build)** | Entry edits sync the account only, not the family. |
| T26 | A setting for an account outside `Current.user.finance_accounts` returns 404. **(build)** | Spec §11 test 12. |

### Process
| # | Decision | Why |
|---|---|---|
| T27 | Tests run one file at a time with `PARALLEL_WORKERS=1`. **(build)** | The dev container runs out of memory in parallel. |
| T28 | Rubocop runs without `-a` on the whole project, and ERB lint runs on the ERB files this branch changed. **(build)** | The working copy has CRLF line endings in thousands of untouched files. Autocorrect would rewrite them, and lint and snapshot tests fail on them. Those failures are not from this branch. |
| T29 | The full suite before pushing is the zakat tests plus the tests for every other file this branch changed. **(owner)** | Untouched files fail only because of CRLF. |

## Hanbali (branch `feature/zakat-hanbali`)

| # | Decision | Why |
|---|---|---|
| H1 | `Zakat::Madhhab::Hanbali` subclasses the Shafi'i class and overrides only what differs (sources, the daily trade check, debts, combined nisab, pooled lots, the `lowest` basis, the receivable note). **(build)** | `hanbali.md` §2 says the account mapping is the same as Shafi'i. A test compares the two mappings case by case, so drift shows up. |
| H2 | Shafi'i answers the new engine questions explicitly: `combined_nisab?` false, `pooled_lots?` false, `default_nisab_basis` "gold". **(build)** | `SPEC.md` §8: new options default to Shafi'i behavior. |
| H3 | Each Hanbali rule gets a Hanbali source. Modern assets with no classical text (deposits, retirement, long-term shares, crypto) show "No source" rather than a Shafi'i fatwa. **(build)** | `hanbali.md` scope rule: mu'tamad only. |
| H4 | Q1: every liability is deducted in full, due now or deferred. **(owner, 2026-12-05)** Q3: goods acquired by the owner's own act with trade intent are trade goods, purchase or accepted gift; only inheritance is excluded. **(owner, 2026-12-05)** Q2, Q4–Q6 follow the spec's recommendations: debts checked on the due date only, insolvent receivables paid for past years on collection, overpayment carried forward, modern assets as in the shared spec. **(spec recommendation)** | Rulings from the project owner and the spec. |
| H5 | Hanbali is in `Zakat::Madhhab::REGISTRY` but not yet in `ZakatProfile::MADHHABS`, so users cannot pick it until the calculator applies combining, pooled lots and debt deduction. **(build)** | Picking it now would show Shafi'i-style numbers under a Hanbali label. |
| H6 | The `lowest` basis is computed by the class, but the profile cannot store it yet: the database check allows only `gold` and `silver`, so it needs a migration with the engine step. **(build)** | No migrations without asking. |
