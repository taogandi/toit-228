-- toit228 · 05 · Functions and triggers.
--
-- Every function here has its EXECUTE privilege set explicitly in the security
-- migration. SECURITY DEFINER functions always pin their search_path.

-- ---------------------------------------------------------------------------
-- Who is calling? (used by RLS policies and triggers)
-- ---------------------------------------------------------------------------

-- True when the caller is an admin who is not suspended AND has passed a second
-- factor (Supabase MFA, aal2). An admin signed in with only a phone code has
-- no admin rights anywhere in the database.
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select auth.jwt()) ->> 'aal', '') = 'aal2'
    and exists (
      select 1
      from public.profiles p
      where p.id = (select auth.uid())
        and p.role = 'admin'
        and p.suspended_at is null
    );
$$;

-- True when the caller is signed in and not suspended.
create or replace function public.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.suspended_at is null
  );
$$;

create or replace function public.current_user_role()
returns public.user_role
language sql
stable
security definer
set search_path = ''
as $$
  select p.role from public.profiles p where p.id = (select auth.uid());
$$;

create or replace function public.is_agency_member(p_agency_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.agency_members m
    where m.agency_id = p_agency_id
      and m.profile_id = (select auth.uid())
  );
$$;

create or replace function public.is_agency_owner(p_agency_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.agency_members m
    where m.agency_id = p_agency_id
      and m.profile_id = (select auth.uid())
      and m.role = 'owner'
  );
$$;

-- True when the caller owns the listing, belongs to its agency, or is an admin.
create or replace function public.can_manage_listing(p_listing_id bigint)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select public.is_admin()
    or exists (
      select 1
      from public.listings l
      where l.id = p_listing_id
        and (
          l.owner_profile_id = (select auth.uid())
          or (
            l.agency_id is not null
            and exists (
              select 1
              from public.agency_members m
              where m.agency_id = l.agency_id
                and m.profile_id = (select auth.uid())
            )
          )
        )
    );
$$;

-- ---------------------------------------------------------------------------
-- Profiles follow auth.users
-- ---------------------------------------------------------------------------

-- Only a confirmed phone is copied, so profiles.phone is always a number the
-- user proved they control (claims by phone match rely on this).
create or replace function public.verified_phone(p_phone text, p_confirmed_at timestamptz)
returns text
language sql
immutable
set search_path = ''
as $$
  select case
    when p_confirmed_at is not null
      and regexp_replace(coalesce(p_phone, ''), '\D', '', 'g') ~ '^[1-9][0-9]{7,14}$'
    then regexp_replace(p_phone, '\D', '', 'g')
  end;
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, phone)
  values (new.id, public.verified_phone(new.phone, new.phone_confirmed_at))
  on conflict (id) do nothing;
  return new;
end;
$$;

create or replace function public.handle_user_phone_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.profiles
  set phone = public.verified_phone(new.phone, new.phone_confirmed_at)
  where id = new.id;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create trigger on_auth_user_phone_changed
  after update of phone, phone_confirmed_at on auth.users
  for each row
  when (
    old.phone is distinct from new.phone
    or old.phone_confirmed_at is distinct from new.phone_confirmed_at
  )
  execute function public.handle_user_phone_change();

-- Clients (the `authenticated` role) may edit their display name. Only admins,
-- the service role and trusted functions may change role or suspension.
create or replace function public.profiles_before_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user in ('anon', 'authenticated') and not public.is_admin() then
    if new.role is distinct from old.role
      or new.suspended_at is distinct from old.suspended_at then
      raise exception 'Only an admin can change a role or a suspension'
        using errcode = '42501';
    end if;
  end if;
  new.updated_at := now();
  return new;
end;
$$;

create trigger profiles_before_update
  before update on public.profiles
  for each row execute function public.profiles_before_update();

-- Anyone signed in can start publishing: renter -> owner. Free in year one.
create or replace function public.become_owner()
returns public.user_role
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_role public.user_role;
begin
  update public.profiles
  set role = 'owner'
  where id = (select auth.uid())
    and role = 'renter'
    and suspended_at is null;

  select p.role into v_role from public.profiles p where p.id = (select auth.uid());
  return v_role;
end;
$$;

create trigger agencies_set_updated_at
  before update on public.agencies
  for each row execute function public.set_updated_at();

create trigger listing_private_set_updated_at
  before update on public.listing_private
  for each row execute function public.set_updated_at();

create trigger listing_admin_set_updated_at
  before update on public.listing_admin
  for each row execute function public.set_updated_at();

create trigger app_settings_set_updated_at
  before update on public.app_settings
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Listings: slug, status rules and timestamps
-- ---------------------------------------------------------------------------

-- Status rules for owners and agency members (admins and the service role are
-- not restricted):
--   * a new listing starts as `draft` or `pending_review`;
--   * they can never set `live` or `rejected`: every listing passes admin review;
--   * `rented` is only reachable from `live` (one-tap "mark as rented").
create or replace function public.listings_before_write()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_privileged boolean := current_user not in ('anon', 'authenticated') or public.is_admin();
begin
  if tg_op = 'INSERT' then
    if not v_privileged and new.status not in ('draft', 'pending_review') then
      raise exception 'A new listing must be a draft or pending review'
        using errcode = '42501';
    end if;

    -- The city follows the neighbourhood when only the neighbourhood is given.
    if new.city_id is null and new.neighbourhood_id is not null then
      select n.city_id into new.city_id
      from public.neighbourhoods n
      where n.id = new.neighbourhood_id;
    end if;

    new.slug := coalesce(nullif(trim(both '-' from left(public.slugify(new.title), 80)), ''), 'annonce');
    if new.status = 'live' then
      new.published_at := coalesce(new.published_at, now());
    end if;
    if new.status = 'rented' then
      new.rented_at := coalesce(new.rented_at, now());
    end if;
    return new;
  end if;

  -- UPDATE
  if new.status is distinct from old.status then
    if not v_privileged then
      if new.status in ('live', 'rejected') then
        raise exception 'Only an admin can publish or reject a listing'
          using errcode = '42501';
      end if;
      if new.status = 'rented' and old.status <> 'live' then
        raise exception 'Only a live listing can be marked as rented'
          using errcode = '42501';
      end if;
    end if;

    if new.status = 'live' then
      if not exists (
        select 1
        from public.listing_private lp
        where lp.listing_id = new.id
          and lp.contact_whatsapp is not null
      ) and not exists (
        select 1
        from public.agencies a
        where a.id = new.agency_id
          and a.whatsapp_number is not null
      ) then
        raise exception 'A listing needs a WhatsApp number before it can go live'
          using errcode = '23514';
      end if;
      new.published_at := now();
    end if;

    if new.status = 'rented' then
      new.rented_at := now();
    else
      new.rented_at := null;
    end if;
  end if;

  if new.title is distinct from old.title then
    new.slug := coalesce(nullif(trim(both '-' from left(public.slugify(new.title), 80)), ''), 'annonce');
  end if;

  new.updated_at := now();
  return new;
end;
$$;

-- The column list keeps counter updates (views, WhatsApp taps) from touching
-- updated_at.
create trigger listings_before_write
  before insert or update of
    deal_type, property_type, title, description, rent_fcfa, advance_months,
    deposit_months, agency_fee_fcfa, bedrooms, bathrooms, furnished, amenities,
    city_id, neighbourhood_id, public_point, status, owner_profile_id, agency_id
  on public.listings
  for each row execute function public.listings_before_write();

-- Every listing gets its private row. The WhatsApp number defaults to the
-- agency's number, else the owner's verified phone.
create or replace function public.listings_after_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.listing_private (listing_id, contact_whatsapp)
  values (
    new.id,
    coalesce(
      (select a.whatsapp_number from public.agencies a where a.id = new.agency_id),
      (select p.phone from public.profiles p where p.id = new.owner_profile_id)
    )
  )
  on conflict (listing_id) do nothing;
  return null;
end;
$$;

create trigger listings_after_insert
  after insert on public.listings
  for each row execute function public.listings_after_insert();

-- ---------------------------------------------------------------------------
-- Map pin and location privacy
-- ---------------------------------------------------------------------------

-- Stores the real pin privately and derives the public point: 50 to 150 m away
-- in a random direction. The offset is computed once and kept while the pin
-- stays within 15 m, so the public point is stable across page loads and
-- re-saving the same pin cannot be used to average out the real position.
--
-- Internal worker with no permission check: callable only by the service role
-- (import pipeline, server code). Clients go through set_listing_pin().
create or replace function public.apply_listing_pin(
  p_listing_id bigint,
  p_lat double precision,
  p_lng double precision,
  p_landmark text default null
)
returns void
language plpgsql
set search_path = public, extensions
as $$
declare
  v_exact extensions.geography;
  v_previous extensions.geography;
  v_has_public boolean;
  -- null = leave the landmark unchanged, '' = clear it.
  v_landmark text := nullif(btrim(p_landmark), '');
begin
  -- Sanity bounds: Togo, with a margin.
  if p_lat is null or p_lng is null
    or p_lat not between 5.9 and 11.3
    or p_lng not between -0.3 and 2.0 then
    raise exception 'The pin must be inside Togo' using errcode = '22023';
  end if;

  v_exact := st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography;

  insert into public.listing_private (listing_id)
  values (p_listing_id)
  on conflict (listing_id) do nothing;

  select lp.exact_point into v_previous
  from public.listing_private lp
  where lp.listing_id = p_listing_id
  for update;

  select l.public_point is not null into v_has_public
  from public.listings l
  where l.id = p_listing_id;

  if v_has_public is null then
    raise exception 'Listing % not found', p_listing_id using errcode = 'P0002';
  end if;

  update public.listing_private lp
  set exact_point = v_exact,
      landmark = case when p_landmark is null then lp.landmark else v_landmark end
  where lp.listing_id = p_listing_id;

  if v_has_public and v_previous is not null and st_dwithin(v_previous, v_exact, 15) then
    return;
  end if;

  update public.listings l
  set public_point = st_project(v_exact, 50 + random() * 100, radians(random() * 360))
  where l.id = p_listing_id;
end;
$$;

-- Client entry point: the caller must own the listing (or be an admin).
create or replace function public.set_listing_pin(
  p_listing_id bigint,
  p_lat double precision,
  p_lng double precision,
  p_landmark text default null
)
returns void
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  if not public.is_active_user() or not public.can_manage_listing(p_listing_id) then
    raise exception 'Not allowed to edit this listing' using errcode = '42501';
  end if;
  perform public.apply_listing_pin(p_listing_id, p_lat, p_lng, p_landmark);
end;
$$;

-- Removes the pin: the listing stays in list results but leaves the map.
create or replace function public.clear_listing_pin(p_listing_id bigint)
returns void
language plpgsql
security definer
set search_path = public, extensions
as $$
begin
  if not public.is_active_user() or not public.can_manage_listing(p_listing_id) then
    raise exception 'Not allowed to edit this listing' using errcode = '42501';
  end if;
  update public.listing_private set exact_point = null where listing_id = p_listing_id;
  update public.listings set public_point = null where id = p_listing_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- Views and WhatsApp taps (service role only: called from server code, so the
-- endpoints can be rate limited and the visitor hash is computed server-side)
-- ---------------------------------------------------------------------------

-- Counts one view per visitor per day. Returns true when the view was counted.
create or replace function public.record_listing_view(p_listing_id bigint, p_visitor_hash text)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_inserted integer;
begin
  if p_visitor_hash is null or char_length(p_visitor_hash) < 8 then
    return false;
  end if;

  insert into public.listing_events (listing_id, type, visitor_hash)
  select l.id, 'view', p_visitor_hash
  from public.listings l
  where l.id = p_listing_id
    and l.status = 'live'
  on conflict (listing_id, visitor_hash, day) where type = 'view' do nothing;

  get diagnostics v_inserted = row_count;

  if v_inserted > 0 then
    update public.listings
    set views_count = views_count + 1
    where id = p_listing_id;
  end if;

  return v_inserted > 0;
end;
$$;

-- Records a WhatsApp tap and returns what the redirect needs. Returns no row
-- when the listing is not live or has no number. This is the only way a
-- renter-facing code path reads a WhatsApp number.
create or replace function public.record_whatsapp_tap(p_listing_id bigint, p_visitor_hash text default null)
returns table (contact_whatsapp text, title text, slug text)
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_contact text;
  v_title text;
  v_slug text;
begin
  select coalesce(lp.contact_whatsapp, a.whatsapp_number), l.title, l.slug
  into v_contact, v_title, v_slug
  from public.listings l
  left join public.listing_private lp on lp.listing_id = l.id
  left join public.agencies a on a.id = l.agency_id
  where l.id = p_listing_id
    and l.status = 'live';

  if v_contact is null then
    return;
  end if;

  insert into public.listing_events (listing_id, type, visitor_hash)
  values (p_listing_id, 'whatsapp_tap', nullif(p_visitor_hash, ''));

  update public.listings l
  set whatsapp_taps_count = l.whatsapp_taps_count + 1
  where l.id = p_listing_id;

  return query select v_contact, v_title, v_slug;
end;
$$;

-- ---------------------------------------------------------------------------
-- Saved searches: a small cap per renter
-- ---------------------------------------------------------------------------

create or replace function public.saved_searches_before_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select count(*) from public.saved_searches s where s.profile_id = new.profile_id) >= 20 then
    raise exception 'Saved search limit reached (20)' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger saved_searches_before_insert
  before insert on public.saved_searches
  for each row execute function public.saved_searches_before_insert();

-- ---------------------------------------------------------------------------
-- Search
-- ---------------------------------------------------------------------------

-- Tolerant JSON readers: bad input means "no filter", never an error.
create or replace function public.jsonb_text_array(value jsonb)
returns text[]
language sql
immutable
set search_path = ''
as $$
  select case
    when jsonb_typeof(value) = 'array' and jsonb_array_length(value) > 0
    then array(select jsonb_array_elements_text(value))
  end;
$$;

create or replace function public.jsonb_int(value jsonb)
returns integer
language sql
immutable
set search_path = ''
as $$
  select case
    when jsonb_typeof(value) in ('number', 'string') and (value #>> '{}') ~ '^[0-9]{1,9}$'
    then (value #>> '{}')::integer
  end;
$$;

create or replace function public.jsonb_int_array(value jsonb)
returns integer[]
language sql
immutable
set search_path = ''
as $$
  select case
    when jsonb_typeof(value) = 'array' and jsonb_array_length(value) > 0
    then array(
      select public.jsonb_int(e.item)
      from jsonb_array_elements(value) as e (item)
      where public.jsonb_int(e.item) is not null
    )
  end;
$$;

-- Listing cards for the results page and the map.
--
--   filters  { city, deal_type, neighbourhoods[], property_types[], bedrooms[],
--              min_rent, max_rent, furnished, amenities[], max_advance_months,
--              with_photos }
--            neighbourhoods are slugs; bedrooms 4 means "4 or more"; amenities
--            must all match; with_photos defaults to true.
--   bbox     [west, south, east, north] in degrees. Listings without a pin are
--            in list results but never match a bounding box.
--   sort     newest (default) | price_asc | price_desc
--
-- Featured listings (featured_until >= today) float to the top. Rented
-- listings stay visible for app_settings.rented_visible_days.
-- SECURITY INVOKER: row level security applies, so only public rows come back.
create or replace function public.search_listings(
  filters jsonb default '{}'::jsonb,
  bbox double precision[] default null,
  sort text default 'newest',
  page integer default 1,
  page_size integer default 20
)
returns table (
  id bigint,
  slug text,
  title text,
  rent_fcfa integer,
  property_type public.property_type,
  bedrooms smallint,
  neighbourhood_name text,
  neighbourhood_slug text,
  cover_thumb_path text,
  lng double precision,
  lat double precision,
  is_featured boolean,
  status public.listing_status,
  published_at timestamptz,
  total_count bigint
)
language plpgsql
stable
set search_path = public, extensions
as $$
#variable_conflict use_column
declare
  v_filters jsonb := case
    when jsonb_typeof(search_listings.filters) = 'object' then search_listings.filters
    else '{}'::jsonb
  end;
  v_city text := coalesce(nullif(v_filters ->> 'city', ''), 'lome');
  v_deal text := coalesce(nullif(v_filters ->> 'deal_type', ''), 'rent');
  v_neighbourhoods text[] := public.jsonb_text_array(v_filters -> 'neighbourhoods');
  v_types text[] := public.jsonb_text_array(v_filters -> 'property_types');
  v_amenities text[] := public.jsonb_text_array(v_filters -> 'amenities');
  v_bedrooms integer[] := public.jsonb_int_array(v_filters -> 'bedrooms');
  v_min_rent integer := public.jsonb_int(v_filters -> 'min_rent');
  v_max_rent integer := public.jsonb_int(v_filters -> 'max_rent');
  v_max_advance integer := public.jsonb_int(v_filters -> 'max_advance_months');
  v_furnished text := v_filters ->> 'furnished';
  v_with_photos boolean := (v_filters ->> 'with_photos') is distinct from 'false';
  v_sort text := case
    when search_listings.sort in ('newest', 'price_asc', 'price_desc') then search_listings.sort
    else 'newest'
  end;
  v_page_size integer := least(greatest(coalesce(search_listings.page_size, 20), 1), 60);
  v_offset integer := (greatest(coalesce(search_listings.page, 1), 1) - 1) * v_page_size;
  v_envelope extensions.geography;
  v_rented_days integer;
begin
  select s.rented_visible_days into v_rented_days from public.app_settings s limit 1;
  v_rented_days := coalesce(v_rented_days, 7);

  if search_listings.bbox is not null then
    if cardinality(search_listings.bbox) <> 4
      or search_listings.bbox[1] >= search_listings.bbox[3]
      or search_listings.bbox[2] >= search_listings.bbox[4] then
      raise exception 'bbox must be [west, south, east, north]' using errcode = '22023';
    end if;
    v_envelope := st_makeenvelope(
      search_listings.bbox[1], search_listings.bbox[2],
      search_listings.bbox[3], search_listings.bbox[4], 4326
    )::geography;
  end if;

  return query
  select
    l.id,
    l.slug,
    l.title,
    l.rent_fcfa,
    l.property_type,
    l.bedrooms,
    n.name,
    n.slug,
    cover.thumb_path,
    st_x(l.public_point::geometry),
    st_y(l.public_point::geometry),
    (l.featured_until is not null and l.featured_until >= current_date),
    l.status,
    l.published_at,
    count(*) over ()
  from public.listings l
  join public.cities c on c.id = l.city_id
  left join public.neighbourhoods n on n.id = l.neighbourhood_id
  left join lateral (
    select m.id as media_id, m.thumb_path
    from public.listing_media m
    where m.listing_id = l.id
      and m.type = 'photo'
    order by m.position, m.id
    limit 1
  ) cover on true
  where c.slug = v_city
    and l.deal_type::text = v_deal
    and (
      l.status = 'live'
      or (l.status = 'rented' and l.rented_at > now() - make_interval(days => v_rented_days))
    )
    and (v_neighbourhoods is null or n.slug = any (v_neighbourhoods))
    and (v_types is null or l.property_type::text = any (v_types))
    and (v_min_rent is null or l.rent_fcfa >= v_min_rent)
    and (v_max_rent is null or l.rent_fcfa <= v_max_rent)
    and (
      v_bedrooms is null
      or l.bedrooms = any (v_bedrooms)
      or (4 = any (v_bedrooms) and l.bedrooms >= 4)
    )
    and (
      v_furnished is null
      or v_furnished not in ('true', 'false')
      or (v_furnished = 'true' and l.furnished is true)
      or (v_furnished = 'false' and l.furnished is not true)
    )
    and (v_amenities is null or l.amenities @> v_amenities)
    and (v_max_advance is null or l.advance_months <= v_max_advance)
    and (not v_with_photos or cover.media_id is not null)
    and (v_envelope is null or st_intersects(l.public_point, v_envelope))
  order by
    (l.featured_until is not null and l.featured_until >= current_date) desc,
    case when v_sort = 'price_asc' then l.rent_fcfa end asc nulls last,
    case when v_sort = 'price_desc' then l.rent_fcfa end desc nulls last,
    l.published_at desc nulls last,
    l.id desc
  limit v_page_size
  offset v_offset;
end;
$$;

-- Accent-insensitive, typo-tolerant neighbourhood suggestions for the search
-- box ("hedzra" and "hédzranawoe" both find Hédzranawoé).
create or replace function public.search_neighbourhoods(
  query text,
  city_slug text default 'lome',
  max_results integer default 8
)
returns table (id integer, slug text, name text, score real)
language sql
stable
set search_path = public, extensions
as $$
  with input as (
    select public.search_normalize(btrim(coalesce(search_neighbourhoods.query, ''))) as q
  )
  select
    n.id,
    n.slug,
    n.name,
    similarity(public.search_normalize(n.name), input.q) as score
  from public.neighbourhoods n
  join public.cities c on c.id = n.city_id
  cross join input
  where c.slug = search_neighbourhoods.city_slug
    and input.q <> ''
    and (
      public.search_normalize(n.name) like '%' || input.q || '%'
      or public.search_normalize(n.name) % input.q
    )
  order by
    (public.search_normalize(n.name) like input.q || '%') desc,
    score desc,
    n.name
  limit least(greatest(coalesce(search_neighbourhoods.max_results, 8), 1), 20);
$$;
