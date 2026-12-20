-- toit228 · 06 · Row level security and privileges.
--
-- Two layers, both explicit:
--   1. GRANTs decide which tables, columns and functions each API role can
--      touch at all. Nothing is granted by default.
--   2. RLS policies decide which rows.
--
-- Rules in one place:
--   * Anyone reads live and rented listings and their media. Private location,
--     WhatsApp numbers and admin data are in separate tables they cannot read.
--   * Owners and agency members read and edit their own listings in any
--     status, but can never publish them (trigger listings_before_write).
--   * Admins (role admin + second factor) review, edit, suspend and import.
--   * Views, WhatsApp taps, reports and notifications are written by server
--     code with the service role, so endpoints can be rate limited.
--
-- When you add a table or function in a later migration, grant it here-style:
-- explicitly. New functions also need
--   revoke execute on function ... from public;

-- ---------------------------------------------------------------------------
-- 1. Start from zero
-- ---------------------------------------------------------------------------

-- Supabase may auto-grant new objects in `public` to the API roles. Turn that
-- off for objects created by migrations, then revoke whatever was granted.
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated;
alter default privileges for role postgres in schema public revoke all on functions from anon, authenticated;

revoke all on all tables in schema public from anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;

grant usage on schema public to anon, authenticated, service_role;

-- The service role is used only by server code and the import pipeline.
grant all on all tables in schema public to service_role;
grant all on all sequences in schema public to service_role;
grant execute on all functions in schema public to service_role;
alter default privileges for role postgres in schema public grant all on tables to service_role;
alter default privileges for role postgres in schema public grant all on sequences to service_role;
alter default privileges for role postgres in schema public grant execute on functions to service_role;

-- ---------------------------------------------------------------------------
-- 2. Enable RLS everywhere
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.agencies enable row level security;
alter table public.agency_members enable row level security;
alter table public.cities enable row level security;
alter table public.neighbourhoods enable row level security;
alter table public.app_settings enable row level security;
alter table public.listings enable row level security;
alter table public.listing_private enable row level security;
alter table public.listing_admin enable row level security;
alter table public.listing_media enable row level security;
alter table public.listing_events enable row level security;
alter table public.claims enable row level security;
alter table public.reports enable row level security;
alter table public.saved_searches enable row level security;
alter table public.notifications enable row level security;
alter table public.import_batches enable row level security;
alter table public.import_items enable row level security;

-- ---------------------------------------------------------------------------
-- 3. Functions
-- ---------------------------------------------------------------------------

-- Helpers used inside policies, triggers and public RPCs.
grant execute on function public.search_normalize(text) to anon, authenticated;
grant execute on function public.slugify(text) to anon, authenticated;
grant execute on function public.jsonb_text_array(jsonb) to anon, authenticated;
grant execute on function public.jsonb_int(jsonb) to anon, authenticated;
grant execute on function public.jsonb_int_array(jsonb) to anon, authenticated;
grant execute on function public.is_admin() to anon, authenticated;
grant execute on function public.is_active_user() to anon, authenticated;
grant execute on function public.current_user_role() to anon, authenticated;
grant execute on function public.is_agency_member(uuid) to anon, authenticated;
grant execute on function public.is_agency_owner(uuid) to anon, authenticated;
grant execute on function public.can_manage_listing(bigint) to anon, authenticated;

-- Public RPCs.
grant execute on function public.search_listings(jsonb, double precision[], text, integer, integer) to anon, authenticated;
grant execute on function public.search_neighbourhoods(text, text, integer) to anon, authenticated;

-- Signed-in RPCs.
grant execute on function public.become_owner() to authenticated;
grant execute on function public.set_listing_pin(bigint, double precision, double precision, text) to authenticated;
grant execute on function public.clear_listing_pin(bigint) to authenticated;

-- Service role only (granted above, listed here for the record):
--   apply_listing_pin, record_listing_view, record_whatsapp_tap.

-- ---------------------------------------------------------------------------
-- 4. Reference data: readable by everyone
-- ---------------------------------------------------------------------------

grant select on public.cities to anon, authenticated;
grant select on public.neighbourhoods to anon, authenticated;
grant select on public.app_settings to anon, authenticated;

create policy "Cities are public" on public.cities
  for select to anon, authenticated using (true);

create policy "Neighbourhoods are public" on public.neighbourhoods
  for select to anon, authenticated using (true);

create policy "Settings are public" on public.app_settings
  for select to anon, authenticated using (true);

-- ---------------------------------------------------------------------------
-- 5. Profiles
-- ---------------------------------------------------------------------------

grant select on public.profiles to authenticated;
-- role and suspended_at are further restricted to admins by profiles_before_update.
grant update (display_name, role, suspended_at) on public.profiles to authenticated;

create policy "Users read their own profile" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()));

create policy "Admins read all profiles" on public.profiles
  for select to authenticated
  using ((select public.is_admin()));

create policy "Users update their own profile" on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

create policy "Admins update any profile" on public.profiles
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- ---------------------------------------------------------------------------
-- 6. Agencies
-- ---------------------------------------------------------------------------

grant select on public.agencies to anon, authenticated;
-- slug and verified are changed by server code after an admin check.
grant update (name, description, logo_path, whatsapp_number) on public.agencies to authenticated;

create policy "Agencies are public" on public.agencies
  for select to anon, authenticated using (true);

create policy "Agency owners and admins update the agency" on public.agencies
  for update to authenticated
  using (
    (select public.is_admin())
    or ((select public.is_active_user()) and public.is_agency_owner(id))
  )
  with check (
    (select public.is_admin())
    or ((select public.is_active_user()) and public.is_agency_owner(id))
  );

grant select on public.agency_members to authenticated;

create policy "Members see their agency's members" on public.agency_members
  for select to authenticated
  using (
    profile_id = (select auth.uid())
    or public.is_agency_member(agency_id)
    or (select public.is_admin())
  );

-- ---------------------------------------------------------------------------
-- 7. Listings
-- ---------------------------------------------------------------------------

grant select on public.listings to anon, authenticated;

-- Clients can only write these columns. Slug, public point, counters,
-- timestamps, featured_until and plan_tier are never client-writable.
grant insert (
  property_type, title, description, rent_fcfa, advance_months, deposit_months,
  agency_fee_fcfa, bedrooms, bathrooms, furnished, amenities, city_id,
  neighbourhood_id, status, owner_profile_id, agency_id
) on public.listings to authenticated;

grant update (
  property_type, title, description, rent_fcfa, advance_months, deposit_months,
  agency_fee_fcfa, bedrooms, bathrooms, furnished, amenities, neighbourhood_id,
  status
) on public.listings to authenticated;

grant delete on public.listings to authenticated;

create policy "Anyone reads live and rented listings" on public.listings
  for select to anon, authenticated
  using (status in ('live', 'rented'));

create policy "Owners and agency members read their listings" on public.listings
  for select to authenticated
  using (
    owner_profile_id = (select auth.uid())
    or (agency_id is not null and public.is_agency_member(agency_id))
  );

create policy "Admins read all listings" on public.listings
  for select to authenticated
  using ((select public.is_admin()));

-- The creator is always recorded; an agency listing also needs membership.
create policy "Owners create listings" on public.listings
  for insert to authenticated
  with check (
    (select public.is_active_user())
    and (select public.current_user_role()) in ('owner', 'admin')
    and owner_profile_id = (select auth.uid())
    and (agency_id is null or public.is_agency_member(agency_id))
    and status in ('draft', 'pending_review')
  );

create policy "Owners and agency members update their listings" on public.listings
  for update to authenticated
  using (
    (select public.is_active_user())
    and (
      owner_profile_id = (select auth.uid())
      or (agency_id is not null and public.is_agency_member(agency_id))
    )
  )
  with check (
    (select public.is_active_user())
    and (
      owner_profile_id = (select auth.uid())
      or (agency_id is not null and public.is_agency_member(agency_id))
    )
  );

create policy "Admins update any listing" on public.listings
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

create policy "Admins delete listings" on public.listings
  for delete to authenticated
  using ((select public.is_admin()));

-- Private data: owner / agency members / admins only. Never anon.
grant select on public.listing_private to authenticated;
-- exact_point is written only through set_listing_pin().
grant update (landmark, contact_whatsapp) on public.listing_private to authenticated;

create policy "Managers read private listing data" on public.listing_private
  for select to authenticated
  using (public.can_manage_listing(listing_id));

create policy "Managers update private listing data" on public.listing_private
  for update to authenticated
  using ((select public.is_active_user()) and public.can_manage_listing(listing_id))
  with check ((select public.is_active_user()) and public.can_manage_listing(listing_id));

-- Admin data.
grant select, insert, update, delete on public.listing_admin to authenticated;

create policy "Admins manage listing admin data" on public.listing_admin
  for all to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- Media is visible exactly when its listing is visible to the caller. Rows are
-- inserted by server code after the WebP variants are generated.
grant select on public.listing_media to anon, authenticated;
grant update (position) on public.listing_media to authenticated;
grant delete on public.listing_media to authenticated;

create policy "Media follows its listing" on public.listing_media
  for select to anon, authenticated
  using (
    exists (select 1 from public.listings l where l.id = listing_media.listing_id)
  );

create policy "Managers reorder media" on public.listing_media
  for update to authenticated
  using ((select public.is_active_user()) and public.can_manage_listing(listing_id))
  with check ((select public.is_active_user()) and public.can_manage_listing(listing_id));

create policy "Managers delete media" on public.listing_media
  for delete to authenticated
  using ((select public.is_active_user()) and public.can_manage_listing(listing_id));

-- listing_events: no grants. Written and read through the service role only.

-- ---------------------------------------------------------------------------
-- 8. Claims and reports
-- ---------------------------------------------------------------------------

grant select on public.claims to authenticated;
-- status and method keep their defaults (pending, manual) on client inserts.
-- Phone-match approval is done by a trusted function (milestone 3).
grant insert (listing_id, claimant_profile_id, notes) on public.claims to authenticated;
grant update (status, notes, decided_by, decided_at) on public.claims to authenticated;

create policy "Claimants read their claims" on public.claims
  for select to authenticated
  using (claimant_profile_id = (select auth.uid()));

create policy "Admins read all claims" on public.claims
  for select to authenticated
  using ((select public.is_admin()));

create policy "Users file a manual claim for themselves" on public.claims
  for insert to authenticated
  with check (
    (select public.is_active_user())
    and claimant_profile_id = (select auth.uid())
    and status = 'pending'
    and method = 'manual'
  );

create policy "Admins decide claims" on public.claims
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- Reports are created by server code (rate limited). Admins handle them.
grant select on public.reports to authenticated;
grant update (status, resolved_by, resolved_at) on public.reports to authenticated;

create policy "Admins read reports" on public.reports
  for select to authenticated
  using ((select public.is_admin()));

create policy "Admins resolve reports" on public.reports
  for update to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

-- ---------------------------------------------------------------------------
-- 9. Saved searches and notifications
-- ---------------------------------------------------------------------------

grant select, delete on public.saved_searches to authenticated;
grant insert (profile_id, name, filters) on public.saved_searches to authenticated;
grant update (name, filters) on public.saved_searches to authenticated;

create policy "Users read their saved searches" on public.saved_searches
  for select to authenticated
  using (profile_id = (select auth.uid()));

create policy "Users create their saved searches" on public.saved_searches
  for insert to authenticated
  with check ((select public.is_active_user()) and profile_id = (select auth.uid()));

create policy "Users update their saved searches" on public.saved_searches
  for update to authenticated
  using (profile_id = (select auth.uid()))
  with check (profile_id = (select auth.uid()));

create policy "Users delete their saved searches" on public.saved_searches
  for delete to authenticated
  using (profile_id = (select auth.uid()));

grant select on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;

create policy "Users read their notifications" on public.notifications
  for select to authenticated
  using (profile_id = (select auth.uid()));

create policy "Users mark their notifications as read" on public.notifications
  for update to authenticated
  using (profile_id = (select auth.uid()))
  with check (profile_id = (select auth.uid()));

-- ---------------------------------------------------------------------------
-- 10. Imports: admins only (the pipeline itself uses the service role)
-- ---------------------------------------------------------------------------

grant select, insert, update, delete on public.import_batches to authenticated;
grant select, insert, update, delete on public.import_items to authenticated;

create policy "Admins manage import batches" on public.import_batches
  for all to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

create policy "Admins manage import items" on public.import_items
  for all to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));
