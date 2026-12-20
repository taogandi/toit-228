-- toit228 · 02 · Accounts (profiles, agencies) and places (cities, quarters).

-- ---------------------------------------------------------------------------
-- Profiles: one per auth user
-- ---------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  role public.user_role not null default 'renter',
  display_name text check (char_length(display_name) between 1 and 80),
  -- Verified phone only, copied from auth.users by trigger. Never set by clients.
  phone text unique check (phone ~ '^[1-9][0-9]{7,14}$'),
  suspended_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.profiles is 'One row per auth user. role: renter | owner | admin.';
comment on column public.profiles.phone is
  'Verified phone, digits only with country code, no "+". Synced from auth.users.';

create index profiles_role_idx on public.profiles (role);

-- ---------------------------------------------------------------------------
-- Agencies
-- ---------------------------------------------------------------------------

create table public.agencies (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 120),
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  logo_path text,
  description text check (char_length(description) <= 2000),
  whatsapp_number text check (whatsapp_number ~ '^[1-9][0-9]{7,14}$'),
  verified boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

comment on table public.agencies is
  'Rental agencies. The partner rental company is the first one. A future agent subscription attaches here.';

create table public.agency_members (
  agency_id uuid not null references public.agencies (id) on delete cascade,
  profile_id uuid not null references public.profiles (id) on delete cascade,
  role public.agency_member_role not null default 'member',
  created_at timestamptz not null default now(),
  primary key (agency_id, profile_id)
);

create index agency_members_profile_idx on public.agency_members (profile_id);

-- ---------------------------------------------------------------------------
-- Cities and neighbourhoods
-- ---------------------------------------------------------------------------

create table public.cities (
  id smallint generated always as identity primary key,
  slug text not null unique check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text not null,
  -- Only active cities are offered in the UI. V1: Lomé only.
  is_active boolean not null default false,
  centroid extensions.geography (Point, 4326),
  created_at timestamptz not null default now()
);

create table public.neighbourhoods (
  id integer generated always as identity primary key,
  city_id smallint not null references public.cities (id) on delete cascade,
  slug text not null check (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'),
  name text not null,
  centroid extensions.geography (Point, 4326),
  boundary extensions.geography (MultiPolygon, 4326),
  created_at timestamptz not null default now(),
  unique (city_id, slug),
  -- Lets listings reference (neighbourhood_id, city_id) so a listing can never
  -- point at a quarter of another city.
  unique (id, city_id)
);

create index neighbourhoods_city_idx on public.neighbourhoods (city_id);
create index neighbourhoods_centroid_gix on public.neighbourhoods using gist (centroid);
create index neighbourhoods_boundary_gix on public.neighbourhoods using gist (boundary);
-- Accent-insensitive fuzzy search on the name (unaccent + trigram).
create index neighbourhoods_name_trgm_idx on public.neighbourhoods
  using gin (public.search_normalize(name) extensions.gin_trgm_ops);

-- ---------------------------------------------------------------------------
-- App settings: a single row of tunable values
-- ---------------------------------------------------------------------------

create table public.app_settings (
  id boolean primary key default true check (id),
  -- How long a listing stays in search results, with a "Loué" badge, after
  -- being marked as rented.
  rented_visible_days smallint not null default 7 check (rented_visible_days between 0 and 90),
  updated_at timestamptz not null default now()
);

insert into public.app_settings default values;
