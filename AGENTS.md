You are building **toit228.com**, a mobile-first, French-language rental listings website for Lomé, Togo. Renters search listings on a map and by filters, then contact the owner or agent directly on WhatsApp. Think a light, simple Zillow for Togo. A native mobile app (React Native / Expo) will later reuse the same Supabase backend, so keep business logic and types in shared, framework-agnostic modules.

Work in the milestones at the end of this brief. **Do milestone 1 now**, open a pull request, and stop. Each later milestone is a separate task and pull request.

## 1. Product rules (do not deviate)

- **Language:** all user-facing text in French. No i18n framework, no English UI. Code, comments and commit messages in English.
- **Money:** prices in FCFA (XOF), stored as whole integers, never decimals or floats. Display as whole francs with a space as thousands separator: `150 000 FCFA / mois`. Write one `formatFcfa()` helper and use it everywhere.
- **Scope V1:** rentals only, Lomé only. But the data model must already carry `deal_type` (`rent` | `sale` | `land`, only `rent` used now) and `city` (only Lomé seeded now; Kara, Sokodé, Kpalimé, Atakpamé come in V2) so no migration rewrite is needed later. Hide city and deal-type pickers in the UI for now.
- **Renters never need an account** to browse, search or contact. Optional phone + one-time-code sign-in lets a renter save searches and get notified of new matching listings.
- **Owners, agents and admins** sign in with phone number + one-time code (Supabase phone auth via Twilio, WhatsApp channel preferred, SMS fallback). Admins also need a second factor (Supabase MFA, TOTP).
- **Contact:** a big WhatsApp button on every listing. It goes through `/api/wa/[listingId]`, which records a WhatsApp tap and redirects to `https://wa.me/<number>?text=<prefilled French message with the listing title and URL>`. No in-site messaging.
- **Location privacy:** the exact pin is stored but never sent to the browser for public pages. Public maps show a ~300 m circle around a point randomly offset (up to ~150 m) from the real pin. Compute the offset point once when the pin is saved and store it, so it is stable across page loads. A free-text landmark ("derrière la pharmacie…") is stored privately and shown only on the owner's and admin's screens.
- **Listings without a pin** appear in list results but not on the map.
- **Every new or imported listing passes admin review** before going live.
- **Free in year one**, but the model carries future monetisation fields: `featured_until` (date) and `plan_tier` (enum), empty and hidden for now. Count **views** and **WhatsApp taps** per listing from day one.
- **Audience:** mostly Android phones on slow, expensive mobile data. Performance is a feature (see section 7).

## 2. Stack

- **Next.js** (latest stable, App Router, TypeScript strict, server components by default), hosted on **Vercel**.
- **Tailwind CSS** for styling. No heavy UI kit; small hand-written components (shadcn/ui-style is fine).
- **Supabase**: Postgres + **PostGIS**, Auth (phone OTP, MFA for admins), Storage for media. Use `@supabase/ssr` for server/client clients. Row Level Security on every table.
- **Map:** MapLibre GL JS with OpenStreetMap-based vector tiles from MapTiler (style URL and key from env vars). Load the map bundle only when the map is shown.
- **Validation:** Zod schemas shared between forms, server actions and the import pipeline.
- **Images:** compress on the phone before upload (e.g. `browser-image-compression`); on the server generate WebP variants with `sharp`: a ~400 px thumbnail for result cards and a ~1280 px display size; keep the original.
- **Tests:** Vitest for units (price parsing, extraction, formatting, permissions helpers), Playwright for key flows.
- **Package manager:** pnpm. Database changes only as SQL migrations in `supabase/migrations/`, plus `supabase/seed.sql`.
- Provide `.env.example` with every variable (Supabase URL/anon/service keys, MapTiler key, site URL, Twilio is configured inside Supabase, optional feature flags). Never commit secrets.

## 3. Data model (Postgres)

Design the tables below with sensible columns, foreign keys, indexes (GIST on geography columns, btree on filter columns) and RLS. Adjust names if needed but keep the concepts.

- `profiles`: one per auth user. `role` (`renter` | `owner` | `admin`), display name, phone, `suspended_at`.
- `agencies`: name, slug, logo, description, WhatsApp number, verified flag. `agency_members` links profiles to agencies (role `owner` | `member`). The partner rental company is the first agency. A future agent subscription attaches to the agency.
- `cities`: slug, name, active flag. Seed Lomé active; seed Kara, Sokodé, Kpalimé, Atakpamé inactive.
- `neighbourhoods`: city_id, slug, name, optional centroid point, optional polygon. Seed Lomé's quarters (list in section 9). Accent-insensitive search on name (use `unaccent` + trigram).
- `listings`:
  - `deal_type` (enum, default `rent`), `property_type` (enum: `chambre`, `studio`, `appartement`, `villa`, `maison`, `boutique`, `bureau`), title, description.
  - `rent_fcfa` int, `advance_months` int, `deposit_months` int, `agency_fee_fcfa` int (all nullable except rent when live).
  - bedrooms, bathrooms, furnished bool, `amenities` text[] from a fixed set: `eau`, `compteur`, `groupe_electrogene`, `climatisation`, `parking`, `gardiennage`, `carrele`, `cloture`.
  - city_id, neighbourhood_id.
  - `public_point` geography(Point) (offset point, public). Exact point and landmark live in a separate `listing_private_location` table readable only by the listing's owner/agency and admins.
  - `status` enum: `draft`, `pending_review`, `live`, `rented`, `archived`, `rejected`.
  - owner: `owner_profile_id` and/or `agency_id` (nullable while unclaimed), `contact_whatsapp`.
  - import fields: `source_url`, `source_imported_at`, `source_text` (original post text), `import_item_id`.
  - `review_flags` text[] (`no_price`, `no_photo`, `possible_duplicate`), admin-only.
  - `featured_until` date, `plan_tier` enum (`free` default), future use.
  - `views_count`, `whatsapp_taps_count`, created/updated/published timestamps, slug.
- `listing_media`: listing_id, type (`photo` | `video`), storage paths for original/display/thumb, width, height, position (0 = cover), perceptual hash for photos.
- `listing_events`: append-only views and WhatsApp taps (listing_id, type, created_at, hashed visitor id). Increment counters via a security-definer function; de-duplicate views per visitor per day.
- `claims`: listing_id, claimant profile, status (`pending` | `approved` | `rejected`), method (`phone_match` | `manual`), notes.
- `reports`: listing_id, reason enum (`deja_loue`, `arnaque`, `infos_fausses`, `autre`), message, optional reporter, status.
- `saved_searches`: profile_id, name, serialized filter params, last_notified_at.
- `notifications`: profile_id, type, listing_id, read_at. (In-app delivery in V1; build a `Notifier` interface so a WhatsApp/Twilio channel can be added behind a flag later.)
- `import_batches` and `import_items`: batch status and counts (imported, skipped, merged, flagged, failed); per item: raw text, parsed fields JSON, decision, error, resulting listing_id.

RLS summary: anyone can read `live` and `rented` listings and their media (without private location). Owners/agency members can read and edit their own listings in any status, but cannot set status to `live`. Only admins approve, reject, edit any listing, merge, suspend, and run imports. Write a SQL test or script that checks the main RLS rules.

Search: a Postgres function `search_listings(filters jsonb, bbox, sort, page)` returning listing cards (id, slug, title, rent, type, bedrooms, neighbourhood name, cover thumb URL, public point, featured flag). Filters: neighbourhood(s), min/max rent, property types, bedrooms (1, 2, 3, 4+), furnished, amenities (all must match), max advance months, with photos only (default on), bounding box. Sort: newest (default), price ascending, price descending. Featured listings (when `featured_until >= today`) float to the top with a label, ready for later.

## 4. Pages (14, French URLs)

| Page | URL | Who | What |
|---|---|---|---|
| Home | `/` | Everyone | Search box (neighbourhood suggestions), popular neighbourhoods, latest listings |
| Results | `/location/lome?…` | Everyone | List + map with filters. All filter state lives in the URL so any search is a shareable link |
| Neighbourhood | `/location/lome/[quartier]` | Everyone | Results for one quarter, with an SEO intro paragraph and proper metadata |
| Listing | `/annonce/[id]-[slug]` | Everyone | Photo gallery, price, details, approximate map circle, WhatsApp button, "Signaler" link, agency card, similar listings |
| Agency profile | `/agence/[slug]` | Everyone | Agency details and its live listings |
| Sign in | `/connexion` | Owners/agents, optional for renters | Phone number + code. Renters then reach `/mes-recherches` (saved searches and notifications) |
| My listings | `/mon-compte/annonces` | Owners/agents | Status, views, WhatsApp taps, edit, mark as rented |
| Create/edit listing | `/mon-compte/annonces/nouvelle` and `/mon-compte/annonces/[id]` | Owners/agents | Step form (section 5) |
| Claim a listing | `/annonce/[id]/revendiquer` | Owners/agents | Claim an imported listing |
| Admin: review queue | `/admin/revue` | Admins | Approve, edit, reject drafts and flagged/reported listings |
| Admin: claims | `/admin/revendications` | Admins | Approve or reject claims |
| Admin: import | `/admin/import` | Admins | Run an import batch, see summary and per-item results |
| Admin: accounts | `/admin/comptes` | Admins | Users and agencies, suspend accounts |
| Static | `/a-propos`, `/conditions`, `/confidentialite`, `/contact` | Everyone | How it works, terms, privacy, contact (French placeholder text, clearly marked to be reviewed) |

Results layout: on phones the list is the default with a sticky "Carte" toggle and a "Filtres" bottom sheet; from ~1024 px wide, map and list sit side by side. Map: clustered pins at city zoom, price bubbles (e.g. "150k") when zoomed in, and a "Rechercher dans cette zone" button after the map moves. Use pagination or "Voir plus", not heavy infinite scroll.

Rent filter presets: under 50 000, 50 000 to 100 000, 100 000 to 250 000, over 250 000 FCFA, plus free min/max. Keep presets in one config file (they will be tuned and may vary by city).

## 5. Flows

**Create a listing (owner/agent):** sign in → property type, neighbourhood, rent → photos (at least one, compressed on the phone, reorderable, first is cover) and an optional video (max ~60 s and a size cap) → map pin (map opens centred on the chosen neighbourhood, "Utiliser ma position" button, plus the private landmark field) → details (bedrooms, bathrooms, furnished, amenities, advance, deposit, agency fee) → submit. Status becomes `pending_review`; show "Votre annonce sera visible après vérification". Save progress so a dropped connection does not lose the form.

**Claim an imported listing:** if the signed-in user's verified phone equals the listing's `contact_whatsapp`, approve immediately; otherwise create a `pending` claim for an admin to confirm by phone. The partner agency account can claim all of its imported listings in one action. After claiming, prompt the owner to drop the map pin.

**Mark as rented:** one tap from My listings; rented listings stay visible for a short period with a "Loué" badge, then are hidden from search (keep the period configurable).

**Saved searches:** a signed-in renter can save the current results URL. When a listing goes live, match it against saved searches and create in-app notifications. Show unread count in the header.

**Reports:** anyone can report a listing; reports appear in the admin review queue.

## 6. Facebook import pipeline

The partner rental company supplies a **folder of its Facebook posts** (text, photos, videos). There is no Meta API. Support two input formats behind a common adapter interface:

1. **Meta "Download your information" export of a Page** (JSON). Find the posts JSON and resolve media paths relative to the export root. Note: Facebook JSON exports encode UTF-8 text as Latin-1 escaped sequences (mojibake such as `Ã©` for `é`). Detect and fix this before parsing.
2. **Simple folder layout**: one subfolder per post containing `post.txt`, optional `meta.json` (`{ "date": "...", "url": "..." }`) and media files.

The admin uploads the folder as a `.zip` on `/admin/import` (upload straight to Supabase Storage with a signed upload URL, not through a Vercel function, because of body size limits). Processing then runs in resumable chunks (a few posts per request) so no function times out, with a progress view. Also provide an equivalent CLI: `pnpm import:folder <path> --agency <slug>` for large batches.

For each post:
1. Read text, media and link.
2. Skip non-rentals (greetings, promotions, "loué", sales) using keyword rules; record the reason.
3. Extract from the French text, keeping the original text: rent, property type, bedrooms, bathrooms, neighbourhood, furnished, amenities, advance and deposit months, agency fee. Write a well-tested pure-TypeScript extractor that understands local phrasing, e.g. `150.000F`, `150 000 FCFA`, `150mil`, `150 000f/mois`, `loyer`, `chambre salon` (one bedroom + living room), `2 chambres salon`, `entrée couchée` (single room), `villa`, `meublé`, `3 mois d'avance`, `caution`, `commission`, `compteur personnel`, `forage`. Match neighbourhoods against the seeded list with accent-insensitive fuzzy matching. Include at least 30 realistic test cases.
4. Optionally, behind an env flag that is off by default, allow an LLM to fill fields the rules missed. Rules must work fully without it.
5. Compress media to WebP variants and store it.
6. Detect duplicates (same property reposted): perceptual hash of photos plus text similarity plus same price/neighbourhood. Merge into one listing, keeping the newest price and the union of photos.
7. Flag `no_price` and `no_photo`.
8. Save as `pending_review` on the partner's agency account with the partner's WhatsApp number, source link and date.

**Admin review screen:** original post (text and media) on the left, editable extracted fields on the right, so the admin corrects rather than retypes. Flagged and possible duplicates sort first. Buttons: Approuver, Enregistrer, Rejeter, Fusionner avec… Batch summary shows imported, skipped, merged, flagged counts.

## 7. Performance, SEO, accessibility

- Mobile Lighthouse targets: Performance ≥ 90, Accessibility ≥ 95, SEO ≥ 95 on Home, Results and Listing.
- Keep client JavaScript small; map and gallery code load only when needed. Lazy-load images below the fold, `next/image` or equivalent with WebP thumbnails on cards. No web fonts beyond one system-friendly font (or the system stack).
- Server-render Home, Results, Neighbourhood, Listing and Agency pages. Per-page French titles and descriptions, canonical URLs, `sitemap.xml` (listings and neighbourhoods), `robots.txt`, JSON-LD for listings.
- **Open Graph images and tags on every listing** (cover photo, price, quarter), because most sharing happens in WhatsApp, which uses them for link previews.
- Large tap targets, readable contrast, form labels, works on a 360 px wide screen.
- Graceful empty states and error messages in French; offline-friendly messages when the network fails.

## 8. Engineering rules

- Keep domain logic (types, Zod schemas, price formatting, filter serialisation, extraction) in `src/lib/` or a `packages/shared` folder with no Next.js imports, so the Expo app can reuse it.
- Every server action and route checks the user's role server-side; never trust the client.
- Use the service-role key only in server code and the import pipeline.
- Seed script with ~30 realistic fake Lomé listings across quarters, prices and types (fake phone numbers clearly marked), one demo agency, one admin, one owner, for local development and previews.
- Write a `README.md` covering local setup (Supabase CLI), env vars, running tests, deploying to Vercel and configuring Supabase phone auth with Twilio.
- Small, reviewable commits. If something in this brief is ambiguous, pick the simplest option consistent with section 1, note it in the PR description, and continue.
- Out of scope now: other cities in the UI, sales and land, payments or featured-listing purchase, other languages, Meta API, the mobile app.

## 9. Lomé quarters to seed

Seed these as Lomé neighbourhoods (slugged, accent-insensitive). Mark the list in a comment as "to verify with the partner agency":

Adakpamé, Adidogomé, Adéwui, Agbalépédogan, Agoè, Agoè Assiyéyé, Agoè Nyivé, Agoè Zongo, Akodessewa, Amoutivé, Anfamé, Assivito, Atikoumé, Attiégou, Avédji, Avépozo, Baguida, Bè, Bè Kpota, Cacavéli, Démakpoè, Djidjolé, Doumassessé, Forever, Gbossimé, Hédzranawoé, Kagomé, Kanyikopé, Kégué, Klikamé, Kodjoviakopé, Kpogan, Légbassito, Lomé 2, Nukafu, Nyékonakpoè, Sagbado, Sanguéra, Ségbé, Super Taco, Togblékopé, Tokoin, Tokoin Hôpital, Tokoin Wuiti, Totsi, Vakpossito, Zanguéra.

## 10. Milestones (one pull request each)

1. **Foundation.** Save this entire brief to `AGENTS.md` at the repo root. Next.js + TypeScript + Tailwind + pnpm scaffold, Supabase client setup, full SQL schema with PostGIS, enums, indexes, RLS and seed data, `formatFcfa`, shared Zod schemas, `.env.example`, README, Vitest and Playwright set up, CI (GitHub Actions: lint, typecheck, unit tests, build). Site layout shell (header, footer, French metadata) and static pages.
2. **Public browsing.** Home, Results (list, filters bottom sheet, URL state, map with clusters and price bubbles, search this area), Neighbourhood pages, Listing page with gallery, approximate circle map, WhatsApp redirect with tap counting, view counting, reports, Agency page, SEO (sitemap, OG tags, JSON-LD).
3. **Accounts and owner tools.** Phone OTP sign-in, profiles and roles, My listings, create/edit flow with photo/video upload and server-side WebP variants, map pin with offset public point, mark as rented, claim flow, renter saved searches and in-app notifications.
4. **Admin.** Admin MFA, review queue (drafts, flags, reports), claims, accounts and agencies, suspend.
5. **Import.** Folder adapters (Meta export and simple layout), French extractor with tests, skip rules, media processing, duplicate detection and merge, admin import page with resumable processing and batch summary, CLI.
6. **Polish for soft launch.** Lighthouse pass against section 7 targets, Playwright e2e for: search → listing → WhatsApp tap; owner creates listing → admin approves → listing live; claim by phone match. Error pages, rate limiting on OTP, reports and WhatsApp endpoints, final README deploy checklist.

At the end of each milestone, list in the PR description what was built, any decisions you made on ambiguous points, and anything Tao must configure by hand (Supabase project, Twilio, MapTiler key, Vercel env vars, domain).

---

# Implementation notes

The brief above is saved unchanged. This section records where the code differs from it and the rules that are easy to break. Keep it short and current; the README has the full detail.

## Commands

- `pnpm dev`, `pnpm build`, `pnpm lint`, `pnpm typecheck`
- `pnpm test` runs Vitest: unit tests (`src/**/*.test.ts`) and database tests (`tests/db`, real migrations on an in-process Postgres with PostGIS, no Docker needed)
- `pnpm test:e2e` runs Playwright against a production build
- `pnpm db:start`, `pnpm db:reset`, `pnpm db:test` need Docker (local Supabase stack)

## Where things live

- `src/lib/`: domain logic shared with the future mobile app. No Next.js, React or `@/app`, `@/components`, `@/supabase`, `@/env` imports (ESLint enforces it).
- `src/supabase/`: Supabase clients. `admin.ts` holds the service-role client: server code only.
- `src/proxy.ts`: Next.js 16 name for `middleware.ts`.
- `supabase/migrations/`: schema, RLS, functions, reference data. `supabase/seed.sql`: fake demo data only.
- `supabase/tests/rls.sql`: row level security tests in plain SQL.

## Differences from the data model in section 3

- `listing_private` replaces `listing_private_location`. It holds the exact point, the landmark **and** `contact_whatsapp`, so a phone number never sits in a table the browser can read. The public WhatsApp redirect reads it with the service role through `record_whatsapp_tap()`.
- `listing_admin` (admin only) holds `review_flags`, `source_url`, `source_imported_at`, the original post text and the import item link, instead of columns on `listings`.
- Listings have a short numeric id. URLs are `/annonce/123-slug`.
- The public point is set only through `set_listing_pin()` / `apply_listing_pin()`, which compute the offset once and keep it when the pin barely moves.
- `app_settings.rented_visible_days` (default 7) is the "louée" visibility period.
- `is_admin()` is true only for a session that passed MFA (`aal2`).

## Database rules

- Nothing is exposed by default: every new table, column, sequence or function needs an explicit `grant`, and new functions need `revoke execute ... from public`. Add a check to `supabase/tests/rls.sql` with every policy change.
- Views, WhatsApp taps, reports and notifications are written by server code with the service role (so the endpoints can be rate limited), never directly from the browser.
- A new enum value must also be added to `src/lib/listing/constants.ts`; `tests/db/schema.test.ts` fails when they drift.
- Phone numbers are stored as digits with the country code and no "+" (`22890123456`).
- Prices are whole FCFA integers, shown only through `formatFcfa()` in `src/lib/money.ts`.

<!-- BEGIN:nextjs-agent-rules -->

## This is NOT the Next.js you know

This version has breaking changes — APIs, conventions, and file structure may all differ from your training data. Read the relevant guide in `node_modules/next/dist/docs/` (resolved from this file's directory; in monorepos the `next` package may not be visible from the repo root) before writing any code. Heed deprecation notices.

This block is written and re-added by `next dev` — verify at `node_modules/next/dist/server/lib/generate-agent-files.js`. Removing it from a diff only re-creates the uncommitted change; committing it with your work keeps the tree clean.

<!-- END:nextjs-agent-rules -->

<!-- BEGIN:nextjs-agent-upgrade -->

## Next.js upgrade reminders

Upgrade reminders emitted by this project's installed Next.js CLI during `next dev` or `next build` are part of the `experimental.agentUpgrade` workflow. Follow these reminders' instructions while respecting user instructions declining upgrades.

<!-- END:nextjs-agent-upgrade -->
