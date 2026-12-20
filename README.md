# toit228

Mobile-first, French-language rental listings for Lomé, Togo. Renters search by neighbourhood, price and type, on a list or a map, then contact the owner or the agency directly on WhatsApp.

The full product brief is in [AGENTS.md](AGENTS.md). The work is split into six milestones, one pull request each.

| Milestone | Status |
| --- | --- |
| 1. Foundation: scaffold, database, shared logic, tests, CI, site shell and static pages | done |
| 2. Public browsing: results, map, listing page, WhatsApp redirect, SEO | next |
| 3. Accounts and posting | |
| 4. Admin | |
| 5. Facebook import | |
| 6. Polish for soft launch | |

## Stack

- Next.js 16 (App Router, React 19, TypeScript strict), Tailwind CSS 4, pnpm
- Supabase: Postgres with PostGIS, Auth (phone one-time codes through Twilio, TOTP second factor for admins), Storage
- MapLibre GL JS with MapTiler vector tiles (from milestone 2)
- Vitest (unit and database tests), Playwright (end-to-end), GitHub Actions
- Hosting: Vercel

## Requirements

- Node.js 24.15 or newer (`.nvmrc` says 24)
- pnpm 11 (`corepack enable` picks the version pinned in `package.json`)
- Docker Desktop, or any Docker-compatible runtime, **only** to run Supabase locally. The site shell, the unit tests and the database tests run without it.

## Quick start

```bash
pnpm install
cp .env.example .env.local
pnpm dev
```

Open http://localhost:3000. The milestone 1 pages (home, `/a-propos`, `/conditions`, `/confidentialite`, `/contact`) do not need Supabase, so they work with an empty `.env.local`.

## Local Supabase

The Supabase CLI is a dev dependency: no global install is needed.

```bash
pnpm db:start     # start the local stack (first run downloads the Docker images)
pnpm db:reset     # drop the local database, re-apply every migration, then supabase/seed.sql
pnpm db:test      # run the row level security tests against the local database (needs psql)
pnpm db:types     # regenerate src/supabase/database.types.ts from the local database
pnpm db:stop
```

`pnpm db:start` prints the local URL and keys (`pnpm exec supabase status` prints them again). Copy them into `.env.local`:

| `.env.local` | Value printed by the CLI |
| --- | --- |
| `NEXT_PUBLIC_SUPABASE_URL` | API URL (`http://127.0.0.1:54321`) |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | Publishable key (or anon key) |
| `SUPABASE_SERVICE_ROLE_KEY` | Secret key (or service_role key) |

Supabase Studio runs at http://127.0.0.1:54323.

### Demo data

`supabase/seed.sql` loads fake data on the local database only: 30 listings in Lomé (24 live, the rest in the other statuses), one demo agency and four accounts. The phone numbers use the prefix `228 00`, which is not a real Togolese range, and the photos are generated placeholders (`pnpm seed:media` regenerates them).

| Account | Phone | Role |
| --- | --- | --- |
| Admin | +228 00 00 00 01 | `admin` |
| Kossi (owner) | +228 00 00 00 02 | `owner` |
| Afi (agent of the demo agency) | +228 00 00 00 03 | `owner`, member of the agency |
| Renter | +228 00 00 00 04 | `renter` |

On the local stack these four numbers sign in with the fixed code `123456` (`auth.sms.test_otp` in `supabase/config.jsonc`), so no Twilio account is needed. The sign-in page arrives with milestone 3.

To send real codes from the local stack, copy `supabase/.env.example` to `supabase/.env` and fill in a Twilio account.

## Environment variables

`.env.example` lists every variable with a comment. Summary:

| Variable | Where it is used | Notes |
| --- | --- | --- |
| `NEXT_PUBLIC_SITE_URL` | browser and server | `https://toit228.com` in production |
| `NEXT_PUBLIC_SUPABASE_URL` | browser and server | |
| `NEXT_PUBLIC_SUPABASE_ANON_KEY` | browser and server | publishable/anon key, row level security applies |
| `SUPABASE_SERVICE_ROLE_KEY` | **server only** | secret/service_role key, bypasses row level security |
| `NEXT_PUBLIC_MAPTILER_KEY` | browser | restrict it to the site's domains in MapTiler |
| `NEXT_PUBLIC_MAPTILER_STYLE_URL` | browser | vector style URL without the key |
| `NEXT_PUBLIC_CONTACT_EMAIL`, `NEXT_PUBLIC_CONTACT_WHATSAPP` | `/contact` | optional |
| `VISITOR_HASH_SALT` | server only | random secret for anonymous view counting (milestone 2) |
| `IMPORT_LLM_ENABLED`, `NOTIFY_WHATSAPP_ENABLED` | server only | optional feature flags, off by default |

Never commit secrets. Every `.env*` file is git-ignored except the two `.env.example` files. Twilio credentials are entered in the Supabase dashboard, not in this app.

## Tests

```bash
pnpm lint
pnpm typecheck
pnpm test          # Vitest: unit tests + database tests
pnpm test:unit     # only src/**/*.test.ts
pnpm test:db       # only tests/db
pnpm test:e2e      # Playwright, builds the site and tests it on a 360 px phone and a desktop
```

The first Playwright run needs a browser: `pnpm exec playwright install chromium`.

**Database tests without Docker.** `pnpm test:db` applies the real migrations and seed to PGlite (Postgres compiled to WebAssembly, with PostGIS) behind a small stand-in for Supabase's `auth` and `storage` schemas (`tests/db/supabase-stub.sql`). It then runs `supabase/tests/rls.sql`, about a hundred checks of what each role can and cannot read or write. It is fast and runs anywhere, but it is not Supabase's exact Postgres image.

**Database tests on the real stack.** `pnpm db:test` runs the same `supabase/tests/rls.sql` against the local Supabase database. The test is one transaction that rolls back, so it leaves no data behind.

**CI** (`.github/workflows/ci.yml`) runs three jobs on every pull request: lint, typecheck, Supabase config validation, Vitest and build; Playwright; and a `database` job that starts a real Supabase stack, applies the migrations and the seed, and runs the row level security tests.

## Project layout

```
src/app/            Next.js routes (French URLs), layout, metadata
src/components/     UI components
src/lib/            Domain logic shared with the future mobile app.
                    No Next.js or React imports (ESLint enforces it).
  money.ts          formatFcfa() and FCFA parsing: the only way prices are shown
  phone.ts          phone normalisation (digits with country code, no "+")
  whatsapp.ts       wa.me links and the pre-filled French message
  routes.ts         every URL of the site
  listing/          vocabularies, French labels, Zod schemas
  search/           search filters <-> URL <-> search_listings() arguments
  config/           site constants, rent presets
src/supabase/       Supabase clients: browser, server (user session), public
                    (cacheable, no cookies), admin (service role, server only)
src/proxy.ts        Session refresh ("proxy" is the Next.js 16 name of middleware)
src/env.ts          Environment variables
supabase/
  config.jsonc      Local stack configuration
  migrations/       Schema, enums, indexes, functions, RLS, storage buckets, reference data
  seed.sql          Fake demo data (local only)
  tests/rls.sql     Row level security tests
tests/db/           Vitest harness that runs the migrations on PGlite
e2e/                Playwright tests
```

## Database notes

Reference data that production needs (cities and the 47 Lomé quarters) lives in a migration. Demo data lives in `supabase/seed.sql` and is never applied to production.

Security model:

- Row level security is enabled on every table, and **nothing is exposed by default**: default privileges are revoked, so each new table, column, sequence or function needs an explicit `grant`. New functions also need `revoke execute ... from public`.
- Anonymous visitors can read only cities, neighbourhoods, agencies, the public settings row, live (and recently rented) listings and their media.
- The exact map pin, the landmark and the contact WhatsApp number are in `listing_private`, which only the listing's owner or agency and admins can read. The browser receives `public_point`, an offset of 50 to 150 m computed once by `set_listing_pin()` and kept when the pin barely moves.
- Views, WhatsApp taps and reports are written by server code with the service role, so the endpoints can be rate limited.
- `is_admin()` is true only for an admin whose session passed the second factor (`aal2`).

Decisions taken where the brief left room (also listed in the milestone 1 pull request):

- `listing_private` replaces the brief's `listing_private_location` and also holds `contact_whatsapp`, so phone numbers cannot be scraped from the listings table.
- `review_flags`, `source_url`, `source_imported_at` and the original post text are in an admin-only `listing_admin` table rather than on `listings`.
- Listings have short numeric ids: `/annonce/123-studio-meuble-adidogome`.
- A renter becomes an owner with `become_owner()` the first time they post. Admins are promoted by hand (see below).
- An owner's edit to a live listing keeps it live for now. To revisit in milestone 3.
- How long a rented listing stays visible is a setting: `app_settings.rented_visible_days`, default 7.
- `plan_tier` has one value, `free`. `featured_until` already sorts featured listings first.
- Email sign-in is disabled. Phone numbers are stored as digits with the country code (`22890123456`), the format used by Supabase Auth and wa.me.
- Storage buckets have no client policies: uploads will use signed upload URLs created by the server.
- Neighbourhood centroids are empty: coordinates were not invented. The quarter list must be checked with the partner agency.

## Deploying

### 1. Supabase project

1. Create a project at https://supabase.com/dashboard. Pick the region closest to Togo (a Western Europe region is usually the best choice) and keep the database password in a password manager.
2. Link the repo and apply the migrations:

   ```bash
   pnpm exec supabase login
   ```

   ```bash
   pnpm exec supabase link --project-ref <project-ref>
   ```

   ```bash
   pnpm exec supabase db push --remote --dry-run
   ```

   ```bash
   pnpm exec supabase db push --remote
   ```

   Do **not** pass `--include-seed`: `supabase/seed.sql` is fake demo data.
3. Do **not** run `supabase config push`: `supabase/config.jsonc` describes the local stack (localhost URLs, test phone numbers with a fixed code). Configure the hosted project in the dashboard as described below.
4. The migrations create the storage buckets (`listing-media`, `listing-originals`, `agency-logos`, `imports`). Nothing else to do for storage.
5. Copy the project URL, the publishable (anon) key and the secret (service_role) key from Project Settings > API. They go into Vercel (step 4).

### 2. Phone sign-in with Twilio

One-time codes are sent by Supabase Auth through Twilio. Supabase's guides: [phone login](https://supabase.com/docs/guides/auth/phone-login) and [Twilio](https://supabase.com/docs/guides/auth/phone-login/twilio).

1. Create a Twilio account. Note the **Account SID** and the **Auth Token**.
2. Create a **Messaging Service** and add a sender that can deliver to Togo (+228). For WhatsApp, the preferred channel, add an approved WhatsApp sender to the same service; WhatsApp requires an approved authentication template for the code message. Note the **Messaging Service SID**.
3. In the Supabase dashboard, open Authentication > Sign In / Providers > Phone and:
   - enable the Phone provider and choose Twilio,
   - enter the Account SID, the Auth Token and the Messaging Service SID,
   - keep **Confirm phone** enabled. The database trusts a phone number only once it is confirmed: profiles, and the "claim a listing by phone match" flow, depend on it.
   - set the message to `Votre code toit228 : {{ .Code }}`.
4. In Authentication > Sign In / Providers, disable Email sign-in (the app uses phone only).
5. In Authentication > Multi-Factor, enable TOTP (admins need it).
6. In Authentication > URL Configuration, set the Site URL to `https://toit228.com`.
7. In Authentication > Rate Limits and in Twilio (geo permissions limited to Togo, spending limit), set conservative limits: SMS pumping is the main cost risk of phone sign-in.

The app asks for the WhatsApp channel first and falls back to SMS (built in milestone 3).

### 3. First admin

Once the sign-in page exists (milestone 3), sign in once with your own phone number, then run this in the Supabase SQL editor with your number, digits only with the country code:

```sql
update public.profiles set role = 'admin' where phone = '228XXXXXXXX';
```

The admin area then asks you to enrol an authenticator app (milestone 4). Until the second factor is verified, the database treats the session as a normal user.

### 4. Vercel

1. Import the GitHub repository in Vercel. Next.js and pnpm are detected automatically.
2. In Project Settings > Environment Variables, add every variable from `.env.example` for Production (and Preview if you use it), with the hosted Supabase values. `SUPABASE_SERVICE_ROLE_KEY` and `VISITOR_HASH_SALT` must not have a `NEXT_PUBLIC_` name.
3. In Project Settings, use Node.js 24.x and set the Functions region to the one closest to the Supabase project.
4. Deploy.

### 5. MapTiler (needed from milestone 2)

Create a key at https://cloud.maptiler.com, restrict it to `toit228.com` (and the Vercel preview domain if needed), and set `NEXT_PUBLIC_MAPTILER_KEY` and `NEXT_PUBLIC_MAPTILER_STYLE_URL` in Vercel.

### 6. Domain

In Vercel, Project Settings > Domains, add `toit228.com` and `www.toit228.com` and create the DNS records Vercel shows at your registrar. Then check that `NEXT_PUBLIC_SITE_URL` and the Supabase Site URL are both `https://toit228.com`.

## Before launch

- The texts of `/a-propos`, `/conditions`, `/confidentialite` and `/contact` are placeholders. They show a "Texte provisoire" notice and are hidden from search engines until `LEGAL_TEXT_REVIEWED` is set to `true` in `src/lib/config/site.ts`. Fill in the items marked `[à compléter]` (publisher, data controller, retention periods) first.
- Check the list of Lomé quarters (`supabase/migrations/20261219120700_reference_data.sql`) with the partner agency.
- Set `NEXT_PUBLIC_CONTACT_EMAIL` and/or `NEXT_PUBLIC_CONTACT_WHATSAPP`.
