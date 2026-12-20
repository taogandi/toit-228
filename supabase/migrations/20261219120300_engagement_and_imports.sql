-- toit228 · 04 · Events, claims, reports, saved searches, notifications, imports.

-- ---------------------------------------------------------------------------
-- Listing events: append-only views and WhatsApp taps
-- ---------------------------------------------------------------------------

create table public.listing_events (
  id bigint generated always as identity primary key,
  listing_id bigint not null references public.listings (id) on delete cascade,
  type public.listing_event_type not null,
  -- Salted hash computed on the server. Never a raw IP address.
  visitor_hash text check (char_length(visitor_hash) between 8 and 128),
  -- UTC day, used to count one view per visitor per day. Togo is UTC+0.
  day date not null default ((now() at time zone 'utc')::date),
  created_at timestamptz not null default now()
);

create index listing_events_listing_idx on public.listing_events (listing_id, type, created_at desc);
create unique index listing_events_view_dedup_idx
  on public.listing_events (listing_id, visitor_hash, day)
  where type = 'view';

-- ---------------------------------------------------------------------------
-- Claims on imported listings
-- ---------------------------------------------------------------------------

create table public.claims (
  id bigint generated always as identity primary key,
  listing_id bigint not null references public.listings (id) on delete cascade,
  claimant_profile_id uuid not null references public.profiles (id) on delete cascade,
  status public.claim_status not null default 'pending',
  method public.claim_method not null default 'manual',
  notes text check (char_length(notes) <= 1000),
  decided_by uuid references public.profiles (id) on delete set null,
  decided_at timestamptz,
  created_at timestamptz not null default now()
);

create index claims_listing_idx on public.claims (listing_id);
create index claims_status_idx on public.claims (status, created_at);
-- One open claim per person per listing.
create unique index claims_one_pending_idx
  on public.claims (listing_id, claimant_profile_id)
  where status = 'pending';

-- ---------------------------------------------------------------------------
-- Reports ("Signaler")
-- ---------------------------------------------------------------------------

create table public.reports (
  id bigint generated always as identity primary key,
  listing_id bigint not null references public.listings (id) on delete cascade,
  reason public.report_reason not null,
  message text check (char_length(message) <= 1000),
  reporter_profile_id uuid references public.profiles (id) on delete set null,
  status public.report_status not null default 'open',
  resolved_by uuid references public.profiles (id) on delete set null,
  resolved_at timestamptz,
  created_at timestamptz not null default now()
);

create index reports_listing_idx on public.reports (listing_id);
create index reports_status_idx on public.reports (status, created_at);

-- ---------------------------------------------------------------------------
-- Saved searches and notifications (renters)
-- ---------------------------------------------------------------------------

create table public.saved_searches (
  id bigint generated always as identity primary key,
  profile_id uuid not null references public.profiles (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  -- Same shape as the `filters` argument of search_listings().
  filters jsonb not null default '{}'::jsonb check (jsonb_typeof(filters) = 'object'),
  last_notified_at timestamptz,
  created_at timestamptz not null default now()
);

create index saved_searches_profile_idx on public.saved_searches (profile_id);

create table public.notifications (
  id bigint generated always as identity primary key,
  profile_id uuid not null references public.profiles (id) on delete cascade,
  type public.notification_type not null,
  listing_id bigint references public.listings (id) on delete cascade,
  saved_search_id bigint references public.saved_searches (id) on delete set null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index notifications_profile_idx on public.notifications (profile_id, created_at desc);
create index notifications_unread_idx on public.notifications (profile_id) where read_at is null;

-- ---------------------------------------------------------------------------
-- Facebook import pipeline
-- ---------------------------------------------------------------------------

create table public.import_batches (
  id bigint generated always as identity primary key,
  agency_id uuid not null references public.agencies (id) on delete cascade,
  status public.import_batch_status not null default 'uploaded',
  source_format text check (source_format in ('meta_export', 'simple_folder')),
  -- Path of the uploaded .zip in the private `imports` bucket (null for CLI runs).
  storage_path text,
  original_filename text,
  total_items integer not null default 0 check (total_items >= 0),
  -- Resumable processing: index of the next item to process.
  next_position integer not null default 0 check (next_position >= 0),
  imported_count integer not null default 0 check (imported_count >= 0),
  skipped_count integer not null default 0 check (skipped_count >= 0),
  merged_count integer not null default 0 check (merged_count >= 0),
  flagged_count integer not null default 0 check (flagged_count >= 0),
  failed_count integer not null default 0 check (failed_count >= 0),
  error text,
  created_by uuid references public.profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  started_at timestamptz,
  finished_at timestamptz
);

create index import_batches_status_idx on public.import_batches (status, created_at desc);

create table public.import_items (
  id bigint generated always as identity primary key,
  batch_id bigint not null references public.import_batches (id) on delete cascade,
  position integer not null check (position >= 0),
  -- Post id or folder name in the source, for traceability.
  source_key text,
  source_url text,
  source_date timestamptz,
  raw_text text,
  -- Media file paths found for the post.
  media jsonb not null default '[]'::jsonb check (jsonb_typeof(media) = 'array'),
  -- Fields extracted from the text.
  parsed jsonb check (parsed is null or jsonb_typeof(parsed) = 'object'),
  decision public.import_item_decision not null default 'pending',
  skip_reason text,
  flags text[] not null default '{}' check (
    flags <@ array['no_price', 'no_photo', 'possible_duplicate']::text[]
  ),
  error text,
  listing_id bigint references public.listings (id) on delete set null,
  created_at timestamptz not null default now(),
  processed_at timestamptz,
  unique (batch_id, position)
);

create index import_items_decision_idx on public.import_items (batch_id, decision);
create index import_items_listing_idx on public.import_items (listing_id);

-- ---------------------------------------------------------------------------
-- Admin-only listing data: review flags and import source
-- ---------------------------------------------------------------------------

create table public.listing_admin (
  listing_id bigint primary key references public.listings (id) on delete cascade,
  review_flags text[] not null default '{}' check (
    review_flags <@ array['no_price', 'no_photo', 'possible_duplicate']::text[]
  ),
  source_url text,
  source_imported_at timestamptz,
  -- Original post text, kept so the admin corrects rather than retypes.
  source_text text,
  import_item_id bigint references public.import_items (id) on delete set null,
  updated_at timestamptz not null default now()
);

comment on table public.listing_admin is
  'Review flags and import source of a listing. Admins only.';

create index listing_admin_flags_gin on public.listing_admin using gin (review_flags);
create index listing_admin_import_item_idx on public.listing_admin (import_item_id);
