@AGENTS.md

# Zakat feature (FTS Hackathon), working rules for Claude

The repository rules in `AGENTS.md` (imported above) always apply. This section adds the rules for the Zakat build. If something here conflicts with `AGENTS.md`, follow `AGENTS.md` and tell the user.

## What we are building
A **Zakat page** in Sure that:
1. shows the user's **expected zakat**, calculated from their accounts and records;
2. **explains each amount**: how it was calculated, which rule applied, and the source;
3. **updates by itself** after add, edit, delete or import, including backdated records;
4. shows a **monthly breakdown** (optional in the brief, but planned).

**Source of truth: the spec in `docs/zakat/`.** Read it before writing code:
1. **Always** read [`docs/zakat/SPEC.md`](docs/zakat/SPEC.md) fully. It holds the shared parts: data model, engine, page, tests and general rules.
2. Then read **only** the madhhab file you are working on in [`docs/zakat/madhhabs/`](docs/zakat/madhhabs/):
   - `shafii.md`: Shafi'i (v1, built);
   - `hanbali.md`: Hanbali (next);
   - `hanafi.md`: Hanafi (later, from a teammate).

   Don't read the other madhhab files unless the user asks. Each madhhab is one `Zakat::Madhhab::<Name>` class.

## Submission requirements
- A public fork (`hilalhantouli/sure`) with a feature branch named **`feature/zakat`**, cut from `main`.
- The branch must contain: code, migrations, Minitest tests, and **`docs/zakat.md`** (rules, sources, assumptions, limits; copy §12 of `SPEC.md` and of the madhhab file, and expand it).
- A 5-minute live demo. The submission window is **Saturday 2026-12-05, 8:00–10:00 AM (Asia/Hebron)**. Aim to submit early.

## Before you start: ask, don't guess
**If anything is unclear, ASK. Don't guess. List your questions before planning.**
This applies to the spec, religious rulings, UI choices and anything about the code base. Put all open questions in one list first, wait for answers, then plan and build.

## Language
- **The whole system is in English:** UI text, `en.yml` strings, code, comments, tests, commit messages, `docs/zakat.md` and the demo.
- Do **not** add Arabic text to the app or to any locale file. Write Islamic terms in English transliteration with a short meaning the first time they appear, for example "Nisab (minimum threshold)", "Hawl (one lunar year)", "Zakat".
- Hijri dates in the UI use English month names (for example "14 Sha'ban 1448 AH").
- The chat with the user is **English too**: the VS Code terminal can't display Arabic (letters show reversed and broken).

## How to work with the user
- The user is **not very technical**. Reply in **simple, plain English only** (never Arabic): short sentences, explain technical terms briefly.
- **Explain before you change.** Before editing files, say in a few lines which files you will touch and why, then wait for "تمام" or "go". A whole milestone (below) can be approved at once.
- After each milestone, show a short summary and how to **see it in the browser**.
- Never invent religious rulings. If a case is not covered in the spec, stop and ask.

## Build order (milestones)
Do them in order. Each one ends with its tests green.
1. **Data:** the two migrations (`zakat_profiles`, `zakat_account_settings`), the models and associations, `OtherAsset::SUBTYPES`, and the "Zakat" default category. *Ask before running `bin/rails db:migrate`.*
2. **Rules:** `Zakat::Madhhab::Shafii`, which maps each account to a category and percent (`madhhabs/shafii.md` §2–§4), plus unit tests.
3. **Engine:** `Zakat::HijriDate`, `Zakat::HawlTracker` (series, hawl start, lots), `Zakat::Calculator`, and `Zakat::Result` / `LineItem` / `Lot`, plus the tests in `SPEC.md` §11 and the madhhab file §11.
4. **Page:** routes, `ZakatsController`, `Zakat::AccountSettingsController`, views (summary cards, alerts, explanation table, categories, monthly breakdown, settings, rules and sources), the nav item, and `en.yml`.
5. **Docs and polish:** `docs/zakat.md`, the sync banner, and empty states (no price entered, no accounts).
6. **Pre-push checklist** (below), then push.

## Rules for the code (summary; details in AGENTS.md and docs/llm-guides)
- Put business logic in `app/models/zakat/` POROs and models. Keep controllers thin. Don't create a `services/` folder.
- Use `Current.user` / `Current.family`. Get accounts **only** from `Current.user.finance_accounts`. Settings must reject accounts outside that scope.
- **Compute on read.** Never store zakat results. The page must stay correct after a sync.
- Money and currency:
  - Never add mixed currencies.
  - Convert with `exchange_to(currency, date:)` at the **same day** as the balance.
  - Cache rates per page, the way `Goal::CurrencyConverter` does.
- Performance: load balances for all accounts in **one query** over the window. No N+1 queries in views.
- Migrations: `ActiveRecord::Migration[8.1]`, uuid keys, and null and unique constraints in the database.
- UI:
  - Use **DS components** (`app/components/DS/`) and functional tokens such as `bg-container`, `text-primary` and `text-destructive`. No raw Tailwind palette classes and no hex.
  - Use the `icon` helper, never `lucide_icon` or raw SVG.
  - Put every user-facing string in `t()`, under `config/locales/views/zakats/en.yml`.
  - Don't add CSS to `sure-design-system.css` or `application.css` without asking.
- Tests:
  - Minitest + fixtures (keep them small), Mocha for stubs. No RSpec.
  - Build edge cases inside each test. Use `EntriesTestHelper` for entries.
  - When fixing failures, re-run only the failing files. Run the full suite once before pushing.
- No new gems. The Hijri calendar is a small arithmetic class.
- Comments explain *why* (for example, which Shafi'i rule applies), not the history of changes.

## Do not
- Start `rails server`, touch `tmp/restart.txt`, or run `rails credentials`. The user runs `bin/dev` themselves.
- Run migrations, seeds or `demo_data` without asking.
- Change existing behavior outside the zakat feature, except the small agreed edits:
  - `OtherAsset::SUBTYPES` and its form select;
  - the "Zakat" default category;
  - the nav item;
  - routes.
- Change a madhhab's rulings outside its own class and spec file. For Shafi'i: don't deduct debts, combine categories, or count worn jewelry (`madhhabs/shafii.md`). A new madhhab must not change Shafi'i results.
- Commit secrets, `.env.local`, logs, or `tmp/` files.

## Git
- Branch `feature/zakat`. Small commits, one per milestone or less.
- Commit subjects are imperative and at most 72 characters, for example `Add Shafi'i zakat calculator with hawl lots`.
- Push with `git push -u origin feature/zakat`. Ask the user before every push.

## Pre-push checklist (all must pass)
1. `bin/rails test`
2. `DISABLE_PARALLELIZATION=true bin/rails test:system` (if system tests were added or touched)
3. `bin/rubocop -f github -a`
4. `bundle exec erb_lint ./app/**/*.erb -a`
5. `npm run lint` (Biome), if JS was touched
6. `bin/brakeman --no-pager`

## Dev environment notes
- The app runs inside the devcontainer (`sure_devcontainer-app-1`). Run commands in the VS Code terminal inside the container.
- Log in with the demo user `user@example.com`. The user already knows the password.
- Demo data includes useful edge cases:
  - checking in USD and EUR;
  - a negative savings balance;
  - a brokerage account, an ISA in GBP, and a Roth IRA;
  - a crypto wallet;
  - a jewelry OtherAsset;
  - a house and cars;
  - a mortgage and credit cards.

## Definition of done
- `/zakat` shows due, paid and remaining amounts, with a per-account explanation and sources.
- A backdated transaction changes the result after sync.
- The monthly breakdown is visible.
- All tests from `SPEC.md` §11 and the madhhab file §11 pass, and the full checklist is green.
- `docs/zakat.md` is written.
- A 5-minute demo flow is ready:
  1. Open Zakat and explain the numbers.
  2. Add a backdated deposit and watch the result change.
  3. Mark the jewelry as worn and watch it become exempt.
  4. Set land to trade intent.
  5. Pay with the "Zakat" category and watch the remaining amount drop.
