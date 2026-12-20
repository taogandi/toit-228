-- toit228 · Checks of the main row level security rules.
--
-- Self-contained: creates its own fixtures, raises on the first failed check,
-- and rolls everything back. It does not depend on seed.sql.
--
-- Run against a local Supabase database:
--   psql "$DB_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls.sql
-- or, without Docker, through the in-process test:
--   pnpm test:db

begin;

create schema tests;
grant usage on schema tests to anon, authenticated, service_role;

-- Identity switching -------------------------------------------------------

create function tests.as_postgres() returns void language plpgsql as $$
begin
  reset role;
  perform set_config('request.jwt.claims', '', true);
end;
$$;

create function tests.as_anon() returns void language plpgsql as $$
begin
  reset role;
  perform set_config('request.jwt.claims', '{"role": "anon"}', true);
  set local role anon;
end;
$$;

create function tests.as_service() returns void language plpgsql as $$
begin
  reset role;
  perform set_config('request.jwt.claims', '{"role": "service_role"}', true);
  set local role service_role;
end;
$$;

create function tests.as_user(p_user uuid, p_aal text default 'aal1') returns void language plpgsql as $$
begin
  reset role;
  perform set_config(
    'request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', p_aal)::text,
    true
  );
  set local role authenticated;
end;
$$;

-- Assertions ----------------------------------------------------------------

create function tests.ok(p_condition boolean, p_label text) returns void language plpgsql as $$
begin
  if p_condition is not true then
    raise exception 'FAIL: %', p_label;
  end if;
  raise notice 'ok - %', p_label;
end;
$$;

-- The statement must return this single integer.
create function tests.returns(p_sql text, p_expected bigint, p_label text) returns void language plpgsql as $$
declare
  v_actual bigint;
begin
  execute p_sql into v_actual;
  if v_actual is distinct from p_expected then
    raise exception 'FAIL: % (expected %, got %)', p_label, p_expected, v_actual;
  end if;
  raise notice 'ok - %', p_label;
end;
$$;

-- The statement must touch exactly this many rows.
create function tests.affects(p_sql text, p_expected bigint, p_label text) returns void language plpgsql as $$
declare
  v_actual bigint;
begin
  execute p_sql;
  get diagnostics v_actual = row_count;
  if v_actual is distinct from p_expected then
    raise exception 'FAIL: % (expected % rows, got %)', p_label, p_expected, v_actual;
  end if;
  raise notice 'ok - %', p_label;
end;
$$;

-- The statement must fail (permission denied, policy violation, trigger…).
create function tests.throws(p_sql text, p_label text) returns void language plpgsql as $$
begin
  begin
    execute p_sql;
  exception when others then
    raise notice 'ok - % [%]', p_label, sqlerrm;
    return;
  end;
  raise exception 'FAIL: % (the statement succeeded)', p_label;
end;
$$;

grant execute on all functions in schema tests to anon, authenticated, service_role;

-- Fixtures ------------------------------------------------------------------

create table tests.ids (key text primary key, id bigint not null);
grant select on tests.ids to anon, authenticated, service_role;

-- Values remembered between two checks.
create table tests.snapshots (key text primary key, point extensions.geography);
grant select, insert on tests.snapshots to anon, authenticated, service_role;

insert into auth.users (
  instance_id, id, aud, role, phone, phone_confirmed_at, encrypted_password,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
)
select
  '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated',
  u.phone, u.confirmed_at, '', '{}'::jsonb, '{}'::jsonb, now(), now(), '', '', '', ''
from (
  values
    ('11111111-1111-4111-8111-000000000001'::uuid, '22800009901', now()),  -- admin
    ('11111111-1111-4111-8111-000000000002'::uuid, '22800009902', now()),  -- owner A
    ('11111111-1111-4111-8111-000000000003'::uuid, '22800009903', now()),  -- owner B
    ('11111111-1111-4111-8111-000000000004'::uuid, '22800009904', now()),  -- agency member
    ('11111111-1111-4111-8111-000000000005'::uuid, '22800009905', now()),  -- renter
    ('11111111-1111-4111-8111-000000000006'::uuid, '22800009906', now()),  -- suspended owner
    ('11111111-1111-4111-8111-000000000007'::uuid, '22800009907', null::timestamptz)  -- phone not confirmed
) as u (id, phone, confirmed_at);

update public.profiles set role = 'admin' where id = '11111111-1111-4111-8111-000000000001';
update public.profiles set role = 'owner'
where id in (
  '11111111-1111-4111-8111-000000000002',
  '11111111-1111-4111-8111-000000000003',
  '11111111-1111-4111-8111-000000000004'
);
update public.profiles set role = 'owner', suspended_at = now()
where id = '11111111-1111-4111-8111-000000000006';

insert into public.agencies (id, name, slug, whatsapp_number)
values ('22222222-2222-4222-8222-000000000001', 'Agence Test', 'agence-test-rls', '22800009910');

insert into public.agency_members (agency_id, profile_id, role)
values ('22222222-2222-4222-8222-000000000001', '11111111-1111-4111-8111-000000000004', 'owner');

do $$
declare
  v_city smallint;
  v_quarter integer;
  v_id bigint;
begin
  select c.id into v_city from public.cities c where c.slug = 'lome';
  select n.id into v_quarter from public.neighbourhoods n where n.city_id = v_city and n.slug = 'tokoin';

  insert into public.listings (property_type, title, rent_fcfa, city_id, neighbourhood_id, status, owner_profile_id)
  values ('studio', 'RLS A live', 100000, v_city, v_quarter, 'live', '11111111-1111-4111-8111-000000000002')
  returning id into v_id;
  insert into tests.ids values ('a_live', v_id);
  perform public.apply_listing_pin(v_id, 6.1460, 1.2160, 'Repère privé de test');
  insert into public.listing_media (listing_id, type, original_path, thumb_path)
  values (v_id, 'photo', 'tests/a-live.jpg', 'tests/a-live-thumb.webp');
  insert into public.listing_admin (listing_id, review_flags, source_text)
  values (v_id, '{possible_duplicate}', 'Texte source de test');

  insert into public.listings (property_type, title, rent_fcfa, city_id, neighbourhood_id, status, owner_profile_id)
  values ('chambre', 'RLS A draft', 20000, v_city, v_quarter, 'draft', '11111111-1111-4111-8111-000000000002')
  returning id into v_id;
  insert into tests.ids values ('a_draft', v_id);
  insert into public.listing_media (listing_id, type, original_path, thumb_path)
  values (v_id, 'photo', 'tests/a-draft.jpg', 'tests/a-draft-thumb.webp');

  insert into public.listings (property_type, title, rent_fcfa, city_id, neighbourhood_id, status, owner_profile_id)
  values ('villa', 'RLS B pending', 300000, v_city, v_quarter, 'pending_review', '11111111-1111-4111-8111-000000000003')
  returning id into v_id;
  insert into tests.ids values ('b_pending', v_id);

  insert into public.listings (property_type, title, rent_fcfa, city_id, neighbourhood_id, status, owner_profile_id, agency_id)
  values ('bureau', 'RLS agency draft', 200000, v_city, v_quarter, 'draft', null, '22222222-2222-4222-8222-000000000001')
  returning id into v_id;
  insert into tests.ids values ('agency_draft', v_id);

  insert into public.listings (property_type, title, rent_fcfa, city_id, neighbourhood_id, status, owner_profile_id, rented_at)
  values ('studio', 'RLS B rented long ago', 90000, v_city, v_quarter, 'rented', '11111111-1111-4111-8111-000000000003', now() - interval '60 days')
  returning id into v_id;
  insert into tests.ids values ('b_rented_old', v_id);

  insert into public.reports (listing_id, reason) select id, 'arnaque' from tests.ids where key = 'a_live';
  insert into public.notifications (profile_id, type, listing_id)
  select '11111111-1111-4111-8111-000000000005', 'new_match', id from tests.ids where key = 'a_live';
  insert into public.saved_searches (profile_id, name, filters)
  values ('11111111-1111-4111-8111-000000000005', 'Recherche test', '{"city": "lome"}');
end;
$$;

-- ---------------------------------------------------------------------------
-- 0. Setup sanity (as postgres)
-- ---------------------------------------------------------------------------

select tests.returns(
  $$ select count(*) from public.profiles where id::text like '11111111-1111-4111-8111-%' $$,
  7, 'a profile is created for every auth user');
select tests.returns(
  $$ select count(*) from public.profiles where id = '11111111-1111-4111-8111-000000000007' and phone is null $$,
  1, 'an unconfirmed phone is not copied to the profile');
select tests.returns(
  $$ select count(*) from public.listing_private lp join tests.ids i on i.id = lp.listing_id
     where i.key = 'a_live' and lp.contact_whatsapp = '22800009902' $$,
  1, 'the WhatsApp number defaults to the owner''s verified phone');
select tests.returns(
  $$ select count(*) from public.listing_private lp join tests.ids i on i.id = lp.listing_id
     where i.key = 'agency_draft' and lp.contact_whatsapp = '22800009910' $$,
  1, 'the WhatsApp number defaults to the agency number');
select tests.returns(
  $$ select count(*) from public.listings l join public.listing_private lp on lp.listing_id = l.id
     join tests.ids i on i.id = l.id
     where i.key = 'a_live'
       and extensions.st_distance(l.public_point, lp.exact_point) between 49.5 and 150.5 $$,
  1, 'the public point is 50 to 150 m away from the real pin');

-- ---------------------------------------------------------------------------
-- 1. Anonymous visitors
-- ---------------------------------------------------------------------------

select tests.as_anon();

select tests.returns(
  $$ select count(*) from public.listings where title like 'RLS %' and status not in ('live', 'rented') $$,
  0, 'anon cannot read drafts or listings pending review');
select tests.returns(
  $$ select count(*) from public.listings where title like 'RLS %' $$,
  2, 'anon reads live and rented listings');
select tests.returns(
  $$ select count(*) from public.listing_media where original_path like 'tests/%' $$,
  1, 'anon reads media of public listings only');
select tests.returns(
  $$ select count(*) from public.neighbourhoods $$,
  47, 'anon reads the 47 Lomé quarters');
select tests.returns(
  $$ select count(*) from public.search_listings('{"neighbourhoods": ["tokoin"]}'::jsonb) where title like 'RLS %' $$,
  1, 'anon search returns the live listing and hides the one rented long ago');
select tests.returns(
  $$ select count(*) from public.search_listings('{}'::jsonb, array[1.20, 6.13, 1.23, 6.16]) where title = 'RLS A live' $$,
  1, 'anon search by bounding box finds the pinned listing');
select tests.throws(
  $$ select * from public.listing_private $$,
  'anon cannot read private locations and WhatsApp numbers');
select tests.throws(
  $$ select * from public.listing_admin $$,
  'anon cannot read admin data');
select tests.throws(
  $$ select * from public.profiles $$,
  'anon cannot read profiles');
select tests.throws(
  $$ select * from public.reports $$,
  'anon cannot read reports');
select tests.throws(
  $$ select * from public.listing_events $$,
  'anon cannot read listing events');
select tests.throws(
  $$ select * from public.record_whatsapp_tap((select id from tests.ids where key = 'a_live'), 'visitor-hash') $$,
  'anon cannot call record_whatsapp_tap directly');
select tests.throws(
  $$ select public.apply_listing_pin((select id from tests.ids where key = 'a_live'), 6.2, 1.2) $$,
  'anon cannot call apply_listing_pin');
select tests.throws(
  $$ insert into public.listings (property_type, title, city_id) values ('studio', 'RLS anon insert', 1) $$,
  'anon cannot create a listing');
select tests.throws(
  $$ insert into public.reports (listing_id, reason) select id, 'autre' from tests.ids where key = 'a_live' $$,
  'anon cannot insert reports directly (server code does, rate limited)');

-- ---------------------------------------------------------------------------
-- 2. Owner A
-- ---------------------------------------------------------------------------

select tests.as_user('11111111-1111-4111-8111-000000000002');

select tests.returns(
  $$ select count(*) from public.listings where title like 'RLS A %' $$,
  2, 'an owner reads their own listings in any status');
select tests.returns(
  $$ select count(*) from public.listings where title in ('RLS B pending', 'RLS agency draft') $$,
  0, 'an owner cannot read someone else''s non-public listings');
select tests.returns(
  $$ select count(*) from public.listing_private lp join tests.ids i on i.id = lp.listing_id $$,
  2, 'an owner reads private data of their own listings only');
select tests.returns(
  $$ select count(*) from public.listing_media where original_path like 'tests/%' $$,
  2, 'an owner reads media of their own draft');
select tests.returns(
  $$ select count(*) from public.listing_admin $$,
  0, 'an owner cannot read admin data');
select tests.returns(
  $$ select count(*) from public.profiles $$,
  1, 'a user reads only their own profile');

select tests.affects(
  $$ insert into public.listings (property_type, title, rent_fcfa, neighbourhood_id, status, owner_profile_id)
     select 'studio', 'RLS A new draft', 50000, n.id, 'draft', '11111111-1111-4111-8111-000000000002'
     from public.neighbourhoods n where n.slug = 'tokoin' $$,
  1, 'an owner creates a draft (the city follows the neighbourhood)');
select tests.returns(
  $$ select count(*) from public.listings where title = 'RLS A new draft' and slug = 'rls-a-new-draft' $$,
  1, 'the slug is generated from the title');
select tests.throws(
  $$ insert into public.listings (property_type, title, rent_fcfa, neighbourhood_id, status, owner_profile_id)
     select 'studio', 'RLS A sneaky live', 50000, n.id, 'live', '11111111-1111-4111-8111-000000000002'
     from public.neighbourhoods n where n.slug = 'tokoin' $$,
  'an owner cannot create a listing that is already live');
select tests.throws(
  $$ insert into public.listings (property_type, title, rent_fcfa, neighbourhood_id, status, owner_profile_id)
     select 'studio', 'RLS A for B', 50000, n.id, 'draft', '11111111-1111-4111-8111-000000000003'
     from public.neighbourhoods n where n.slug = 'tokoin' $$,
  'an owner cannot create a listing in someone else''s name');
select tests.throws(
  $$ insert into public.listings (property_type, title, rent_fcfa, neighbourhood_id, status, owner_profile_id, agency_id)
     select 'studio', 'RLS A for agency', 50000, n.id, 'draft', '11111111-1111-4111-8111-000000000002', '22222222-2222-4222-8222-000000000001'
     from public.neighbourhoods n where n.slug = 'tokoin' $$,
  'an owner cannot attach a listing to an agency they do not belong to');

select tests.affects(
  $$ update public.listings set title = 'RLS A draft edited', rent_fcfa = 25000 where id = (select id from tests.ids where key = 'a_draft') $$,
  1, 'an owner edits their own listing');
select tests.affects(
  $$ update public.listings set status = 'pending_review' where id = (select id from tests.ids where key = 'a_draft') $$,
  1, 'an owner submits a draft for review');
select tests.throws(
  $$ update public.listings set status = 'live' where id = (select id from tests.ids where key = 'a_draft') $$,
  'an owner cannot publish their own listing');
select tests.throws(
  $$ update public.listings set status = 'rejected' where id = (select id from tests.ids where key = 'a_draft') $$,
  'an owner cannot set the rejected status');
select tests.throws(
  $$ update public.listings set status = 'rented' where id = (select id from tests.ids where key = 'a_draft') $$,
  'only a live listing can be marked as rented');
select tests.affects(
  $$ update public.listings set title = 'hack' where id = (select id from tests.ids where key = 'b_pending') $$,
  0, 'an owner cannot edit someone else''s listing');
select tests.throws(
  $$ update public.listings set featured_until = current_date + 30 where id = (select id from tests.ids where key = 'a_live') $$,
  'an owner cannot feature their own listing');
select tests.throws(
  $$ update public.listings set views_count = 99999 where id = (select id from tests.ids where key = 'a_live') $$,
  'an owner cannot change counters');
select tests.throws(
  $$ update public.listings set public_point = null where id = (select id from tests.ids where key = 'a_live') $$,
  'an owner cannot write the public point directly');
select tests.throws(
  $$ update public.listing_private set exact_point = null where listing_id = (select id from tests.ids where key = 'a_live') $$,
  'an owner cannot write the exact point directly');
select tests.affects(
  $$ update public.listing_private set contact_whatsapp = '22800009999' where listing_id = (select id from tests.ids where key = 'a_live') $$,
  1, 'an owner changes the WhatsApp number of their listing');
select tests.affects(
  $$ delete from public.listings where id = (select id from tests.ids where key = 'a_draft') $$,
  0, 'an owner cannot delete a listing (they archive it)');

-- Map pin: only through set_listing_pin, and the offset is stable.
select tests.throws(
  $$ select public.set_listing_pin((select id from tests.ids where key = 'b_pending'), 6.15, 1.22) $$,
  'an owner cannot move the pin of someone else''s listing');
insert into tests.snapshots (key, point)
select 'pin_before', l.public_point from public.listings l join tests.ids i on i.id = l.id where i.key = 'a_live';
select public.set_listing_pin((select id from tests.ids where key = 'a_live'), 6.14604, 1.21603, 'Nouveau repère');
select tests.returns(
  $$ select count(*) from public.listings l join tests.ids i on i.id = l.id, tests.snapshots b
     where i.key = 'a_live' and b.key = 'pin_before'
       and extensions.st_equals(l.public_point::extensions.geometry, b.point::extensions.geometry) $$,
  1, 're-saving the pin a few metres away keeps the same public point');
select tests.returns(
  $$ select count(*) from public.listing_private lp join tests.ids i on i.id = lp.listing_id
     where i.key = 'a_live' and lp.landmark = 'Nouveau repère' $$,
  1, 'the landmark is saved with the pin');
select public.set_listing_pin((select id from tests.ids where key = 'a_live'), 6.1700, 1.2400);
select tests.returns(
  $$ select count(*) from public.listings l join public.listing_private lp on lp.listing_id = l.id
     join tests.ids i on i.id = l.id, tests.snapshots b
     where i.key = 'a_live' and b.key = 'pin_before'
       and not extensions.st_equals(l.public_point::extensions.geometry, b.point::extensions.geometry)
       and extensions.st_distance(l.public_point, lp.exact_point) between 49.5 and 150.5 $$,
  1, 'moving the pin computes a new offset public point');
select tests.throws(
  $$ select public.set_listing_pin((select id from tests.ids where key = 'a_live'), 48.85, 2.35) $$,
  'a pin outside Togo is refused');

select tests.affects(
  $$ update public.listings set status = 'rented' where id = (select id from tests.ids where key = 'a_live') $$,
  1, 'an owner marks a live listing as rented');
select tests.returns(
  $$ select count(*) from public.listings l join tests.ids i on i.id = l.id where i.key = 'a_live' and l.rented_at is not null $$,
  1, 'rented_at is stamped');

-- Account protection.
select tests.throws(
  $$ update public.profiles set role = 'admin' where id = '11111111-1111-4111-8111-000000000002' $$,
  'a user cannot make themselves admin');
select tests.throws(
  $$ update public.profiles set phone = '22800000000' where id = '11111111-1111-4111-8111-000000000002' $$,
  'a user cannot change their verified phone');
select tests.affects(
  $$ update public.profiles set display_name = 'Owner A' where id = '11111111-1111-4111-8111-000000000002' $$,
  1, 'a user changes their display name');

-- Claims.
select tests.affects(
  $$ insert into public.claims (listing_id, claimant_profile_id, notes)
     select id, '11111111-1111-4111-8111-000000000002', 'C''est mon logement' from tests.ids where key = 'agency_draft' $$,
  1, 'a user files a manual claim for themselves');
select tests.throws(
  $$ insert into public.claims (listing_id, claimant_profile_id, status)
     select id, '11111111-1111-4111-8111-000000000002', 'approved' from tests.ids where key = 'b_pending' $$,
  'a user cannot file a claim that is already approved');
select tests.throws(
  $$ insert into public.claims (listing_id, claimant_profile_id)
     select id, '11111111-1111-4111-8111-000000000003' from tests.ids where key = 'b_pending' $$,
  'a user cannot file a claim for someone else');
select tests.affects(
  $$ update public.claims set status = 'approved' where claimant_profile_id = '11111111-1111-4111-8111-000000000002' $$,
  0, 'a user cannot approve their own claim');

select tests.returns($$ select count(*) from public.saved_searches $$, 0, 'saved searches of other users are hidden');
select tests.returns($$ select count(*) from public.notifications $$, 0, 'notifications of other users are hidden');
select tests.returns($$ select count(*) from public.reports $$, 0, 'reports are hidden from owners');
select tests.returns($$ select count(*) from public.import_batches $$, 0, 'import batches are hidden from owners');

-- ---------------------------------------------------------------------------
-- 3. Renter
-- ---------------------------------------------------------------------------

select tests.as_user('11111111-1111-4111-8111-000000000005');

select tests.returns($$ select count(*) from public.saved_searches $$, 1, 'a renter reads their saved searches');
select tests.returns($$ select count(*) from public.notifications where read_at is null $$, 1, 'a renter reads their notifications');
select tests.affects(
  $$ update public.notifications set read_at = now() $$,
  1, 'a renter marks a notification as read');
select tests.throws(
  $$ update public.notifications set type = 'listing_approved' $$,
  'a renter cannot rewrite a notification');
select tests.throws(
  $$ insert into public.listings (property_type, title, rent_fcfa, neighbourhood_id, status, owner_profile_id)
     select 'studio', 'RLS renter draft', 50000, n.id, 'draft', '11111111-1111-4111-8111-000000000005'
     from public.neighbourhoods n where n.slug = 'tokoin' $$,
  'a renter cannot create a listing before becoming an owner');
select tests.ok(public.become_owner() = 'owner', 'become_owner() upgrades a renter to owner');
select tests.affects(
  $$ insert into public.listings (property_type, title, rent_fcfa, neighbourhood_id, status, owner_profile_id)
     select 'studio', 'RLS renter draft', 50000, n.id, 'draft', '11111111-1111-4111-8111-000000000005'
     from public.neighbourhoods n where n.slug = 'tokoin' $$,
  1, 'the new owner creates a draft');

-- ---------------------------------------------------------------------------
-- 4. Agency member, and a non-member
-- ---------------------------------------------------------------------------

select tests.as_user('11111111-1111-4111-8111-000000000004');

select tests.returns(
  $$ select count(*) from public.listings where title = 'RLS agency draft' $$,
  1, 'an agency member reads the agency''s listings');
select tests.affects(
  $$ update public.listings set rent_fcfa = 210000 where id = (select id from tests.ids where key = 'agency_draft') $$,
  1, 'an agency member edits the agency''s listings');
select tests.returns(
  $$ select count(*) from public.listing_private where listing_id = (select id from tests.ids where key = 'agency_draft') $$,
  1, 'an agency member reads the private data of the agency''s listings');
select tests.affects(
  $$ update public.agencies set description = 'Mise à jour' where id = '22222222-2222-4222-8222-000000000001' $$,
  1, 'an agency owner edits the agency profile');
select tests.throws(
  $$ update public.agencies set verified = true where id = '22222222-2222-4222-8222-000000000001' $$,
  'an agency owner cannot verify their own agency');

select tests.as_user('11111111-1111-4111-8111-000000000003');

select tests.returns(
  $$ select count(*) from public.listings where title = 'RLS agency draft' $$,
  0, 'a non-member cannot read the agency''s drafts');
select tests.affects(
  $$ update public.agencies set description = 'hack' where id = '22222222-2222-4222-8222-000000000001' $$,
  0, 'a non-member cannot edit the agency');
select tests.returns(
  $$ select count(*) from public.agency_members $$,
  0, 'a non-member cannot list agency members');

-- ---------------------------------------------------------------------------
-- 5. Suspended owner
-- ---------------------------------------------------------------------------

select tests.as_user('11111111-1111-4111-8111-000000000006');

select tests.throws(
  $$ insert into public.listings (property_type, title, rent_fcfa, neighbourhood_id, status, owner_profile_id)
     select 'studio', 'RLS suspended draft', 50000, n.id, 'draft', '11111111-1111-4111-8111-000000000006'
     from public.neighbourhoods n where n.slug = 'tokoin' $$,
  'a suspended account cannot create a listing');
select tests.throws(
  $$ update public.profiles set suspended_at = null where id = '11111111-1111-4111-8111-000000000006' $$,
  'a suspended account cannot lift its own suspension');

-- ---------------------------------------------------------------------------
-- 6. Admin
-- ---------------------------------------------------------------------------

-- Without a second factor an admin has no admin rights.
select tests.as_user('11111111-1111-4111-8111-000000000001', 'aal1');

select tests.returns(
  $$ select count(*) from public.listings where title = 'RLS B pending' $$,
  0, 'an admin without second factor cannot read listings pending review');
select tests.affects(
  $$ update public.listings set status = 'live' where id = (select id from tests.ids where key = 'b_pending') $$,
  0, 'an admin without second factor cannot publish');
select tests.returns($$ select count(*) from public.reports $$, 0, 'an admin without second factor cannot read reports');

select tests.as_user('11111111-1111-4111-8111-000000000001', 'aal2');

select tests.returns(
  $$ select count(*) from public.listings where title like 'RLS %' $$,
  7, 'an admin reads every listing');
select tests.returns(
  $$ select count(*) from public.reports where listing_id in (select id from tests.ids) $$,
  1, 'an admin reads reports');
select tests.returns(
  $$ select count(*) from public.listing_admin where listing_id in (select id from tests.ids) $$,
  1, 'an admin reads admin data');
select tests.returns(
  $$ select count(*) from public.profiles where id::text like '11111111-1111-4111-8111-%' $$,
  7, 'an admin reads all profiles');
select tests.returns(
  $$ select count(*) from public.claims where status = 'pending' and listing_id in (select id from tests.ids) $$,
  1, 'an admin reads pending claims');
select tests.returns($$ select (count(*) >= 0)::int from public.import_batches $$, 1, 'an admin can query import batches');

select tests.affects(
  $$ update public.listings set status = 'live' where id = (select id from tests.ids where key = 'b_pending') $$,
  1, 'an admin approves a listing');
select tests.returns(
  $$ select count(*) from public.listings l join tests.ids i on i.id = l.id where i.key = 'b_pending' and l.published_at is not null $$,
  1, 'published_at is stamped on approval');
select tests.affects(
  $$ update public.listings set status = 'rejected' where id = (select id from tests.ids where key = 'a_draft') $$,
  1, 'an admin rejects a listing');
select tests.affects(
  $$ update public.listings set title = 'RLS agency draft (corrigé)' where id = (select id from tests.ids where key = 'agency_draft') $$,
  1, 'an admin edits any listing');
select tests.affects(
  $$ update public.claims set status = 'approved', decided_by = '11111111-1111-4111-8111-000000000001', decided_at = now()
     where status = 'pending' and listing_id in (select id from tests.ids) $$,
  1, 'an admin decides a claim');
select tests.affects(
  $$ update public.reports set status = 'resolved', resolved_at = now() where listing_id in (select id from tests.ids) $$,
  1, 'an admin resolves a report');
select tests.affects(
  $$ update public.profiles set suspended_at = now() where id = '11111111-1111-4111-8111-000000000003' $$,
  1, 'an admin suspends an account');

-- A listing cannot go live without a WhatsApp number.
select tests.affects(
  $$ update public.listing_private set contact_whatsapp = null where listing_id = (select id from tests.ids where key = 'a_draft') $$,
  1, 'an admin clears a WhatsApp number');
select tests.throws(
  $$ update public.listings set status = 'live' where id = (select id from tests.ids where key = 'a_draft') $$,
  'a listing without WhatsApp number cannot go live');
select tests.throws(
  $$ update public.listings set status = 'live', rent_fcfa = null where id = (select id from tests.ids where key = 'agency_draft') $$,
  'a listing without price cannot go live');

select tests.affects(
  $$ delete from public.listings where title = 'RLS renter draft' $$,
  1, 'an admin deletes a listing');

-- ---------------------------------------------------------------------------
-- 7. Service role: views and WhatsApp taps
-- ---------------------------------------------------------------------------

-- now() is constant inside a transaction, so give the listing a recognisable
-- old stamp: any trigger touching updated_at would overwrite it.
select tests.as_postgres();
update public.listings set updated_at = '2000-01-01T00:00:00Z'
where id = (select id from tests.ids where key = 'b_pending');

select tests.as_service();

select tests.ok(
  public.record_listing_view((select id from tests.ids where key = 'b_pending'), 'visitor-hash-1'),
  'the first view of the day is counted');
select tests.ok(
  not public.record_listing_view((select id from tests.ids where key = 'b_pending'), 'visitor-hash-1'),
  'the same visitor is not counted twice on the same day');
select tests.ok(
  public.record_listing_view((select id from tests.ids where key = 'b_pending'), 'visitor-hash-2'),
  'another visitor is counted');
select tests.ok(
  not public.record_listing_view((select id from tests.ids where key = 'agency_draft'), 'visitor-hash-1'),
  'views of a non-live listing are not counted');
select tests.returns(
  $$ select l.views_count from public.listings l join tests.ids i on i.id = l.id where i.key = 'b_pending' $$,
  2, 'views_count is incremented once per visitor per day');
select tests.returns(
  $$ select count(*) from public.listings l join tests.ids i on i.id = l.id
     where i.key = 'b_pending' and l.updated_at = '2000-01-01T00:00:00Z' $$,
  1, 'counting a view does not touch updated_at');
select tests.returns(
  $$ select count(*) from public.record_whatsapp_tap((select id from tests.ids where key = 'b_pending'), 'visitor-hash-1')
     where contact_whatsapp = '22800009903' and title = 'RLS B pending' $$,
  1, 'a WhatsApp tap returns the number and the title of a live listing');
select tests.returns(
  $$ select l.whatsapp_taps_count from public.listings l join tests.ids i on i.id = l.id where i.key = 'b_pending' $$,
  1, 'whatsapp_taps_count is incremented');
select tests.returns(
  $$ select count(*) from public.record_whatsapp_tap((select id from tests.ids where key = 'agency_draft')) $$,
  0, 'a WhatsApp tap on a non-live listing returns nothing');

reset role;

rollback;
