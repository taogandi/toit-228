-- toit228 · 03 · Listings, their private data and their media.
--
-- A listing is split by audience, so row level security alone decides who
-- sees what and no public query can ever leak private data:
--
--   listings          public-safe columns (what a card or listing page shows)
--   listing_private   exact map pin, landmark and WhatsApp number
--                     -> the listing's owner / agency members and admins
--   listing_admin     review flags and import source (created in migration 04)
--                     -> admins only

create table public.listings (
  id bigint generated always as identity primary key,
  slug text not null default '',

  deal_type public.deal_type not null default 'rent',
  property_type public.property_type not null,
  title text not null check (char_length(title) between 3 and 140),
  description text check (char_length(description) <= 5000),

  -- Money: whole FCFA, integers only.
  rent_fcfa integer check (rent_fcfa > 0),
  advance_months smallint check (advance_months between 0 and 36),
  deposit_months smallint check (deposit_months between 0 and 36),
  agency_fee_fcfa integer check (agency_fee_fcfa >= 0),

  bedrooms smallint check (bedrooms between 0 and 20),
  bathrooms smallint check (bathrooms between 0 and 20),
  -- null = not stated.
  furnished boolean,
  amenities text[] not null default '{}' check (
    amenities <@ array[
      'eau', 'compteur', 'groupe_electrogene', 'climatisation',
      'parking', 'gardiennage', 'carrele', 'cloture'
    ]::text[]
  ),

  city_id smallint not null references public.cities (id),
  neighbourhood_id integer,

  -- Public, approximate location: a point randomly offset from the real pin.
  -- Written only by apply_listing_pin(). The real pin is in listing_private.
  public_point extensions.geography (Point, 4326),

  status public.listing_status not null default 'draft',

  -- Both are null while an imported listing is unclaimed.
  owner_profile_id uuid references public.profiles (id) on delete set null,
  agency_id uuid references public.agencies (id) on delete set null,

  -- Future monetisation: empty and hidden in year one.
  featured_until date,
  plan_tier public.plan_tier not null default 'free',

  views_count integer not null default 0 check (views_count >= 0),
  whatsapp_taps_count integer not null default 0 check (whatsapp_taps_count >= 0),

  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz,
  rented_at timestamptz,

  constraint listings_neighbourhood_in_city_fk
    foreign key (neighbourhood_id, city_id)
    references public.neighbourhoods (id, city_id),
  -- A listing cannot be public without a price.
  constraint listings_public_needs_rent
    check (status not in ('live', 'rented') or rent_fcfa is not null)
);

comment on table public.listings is
  'Public-safe listing data. Private data: listing_private (owner) and listing_admin (admins).';
comment on column public.listings.public_point is
  'Approximate location shown on public maps: offset 50 to 150 m from the real pin, computed once when the pin is saved.';

-- GIST on geography, btree on filter columns, GIN on the amenities array.
create index listings_public_point_gix on public.listings using gist (public_point);
create index listings_search_idx on public.listings (city_id, deal_type, status, published_at desc);
create index listings_neighbourhood_idx on public.listings (neighbourhood_id);
create index listings_rent_idx on public.listings (rent_fcfa);
create index listings_property_type_idx on public.listings (property_type);
create index listings_bedrooms_idx on public.listings (bedrooms);
create index listings_amenities_gin on public.listings using gin (amenities);
create index listings_owner_idx on public.listings (owner_profile_id);
create index listings_agency_idx on public.listings (agency_id);
create index listings_featured_idx on public.listings (featured_until) where featured_until is not null;

-- ---------------------------------------------------------------------------
-- Private data: never sent to the browser on public pages
-- ---------------------------------------------------------------------------

create table public.listing_private (
  listing_id bigint primary key references public.listings (id) on delete cascade,
  -- The real pin. Written only by apply_listing_pin().
  exact_point extensions.geography (Point, 4326),
  -- Free-text landmark ("derrière la pharmacie…"), shown to owner and admins only.
  landmark text check (char_length(landmark) <= 300),
  -- Reached by renters only through the /api/wa/[listingId] redirect.
  contact_whatsapp text check (contact_whatsapp ~ '^[1-9][0-9]{7,14}$'),
  updated_at timestamptz not null default now()
);

comment on table public.listing_private is
  'Exact pin, landmark and WhatsApp number. Readable only by the listing owner / agency members and admins.';

create index listing_private_exact_point_gix on public.listing_private using gist (exact_point);
create index listing_private_contact_idx on public.listing_private (contact_whatsapp);

-- ---------------------------------------------------------------------------
-- Media
-- ---------------------------------------------------------------------------

create table public.listing_media (
  id bigint generated always as identity primary key,
  listing_id bigint not null references public.listings (id) on delete cascade,
  type public.media_type not null,
  -- Storage paths. Originals stay in a private bucket (they can carry GPS
  -- metadata); display and thumb variants are public WebP files.
  original_path text not null,
  display_path text,
  thumb_path text,
  width integer check (width > 0),
  height integer check (height > 0),
  duration_seconds smallint check (duration_seconds > 0),
  -- 0 = cover.
  position smallint not null default 0 check (position >= 0),
  -- 64-bit perceptual hash as 16 hex characters (photos only). Used to detect
  -- the same property reposted.
  phash text check (phash ~ '^[0-9a-f]{16}$'),
  created_at timestamptz not null default now()
);

create index listing_media_listing_idx on public.listing_media (listing_id, position, id);
create index listing_media_phash_idx on public.listing_media (phash) where phash is not null;
