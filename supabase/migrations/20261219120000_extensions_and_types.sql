-- toit228 · 01 · Extensions, enums and text helpers.
--
-- Conventions used by every migration:
--   * Extensions live in the `extensions` schema (Supabase convention).
--   * Money is whole FCFA (XOF) stored as integers. Never decimals or floats.
--   * Phone numbers are stored as digits only, with country code and without
--     the leading "+" (e.g. 22890123456). This is the format Supabase Auth
--     stores and the format wa.me links expect.
--   * Nothing in `public` is reachable by the API roles (`anon`,
--     `authenticated`) unless a migration grants it explicitly. See the
--     security migration.

create schema if not exists extensions;

create extension if not exists postgis with schema extensions;
create extension if not exists unaccent with schema extensions;
create extension if not exists pg_trgm with schema extensions;

-- ---------------------------------------------------------------------------
-- Enums
-- ---------------------------------------------------------------------------

create type public.user_role as enum ('renter', 'owner', 'admin');
create type public.agency_member_role as enum ('owner', 'member');

-- Only `rent` is used in V1. `sale` and `land` exist so V2 needs no rewrite.
create type public.deal_type as enum ('rent', 'sale', 'land');

create type public.property_type as enum (
  'chambre', 'studio', 'appartement', 'villa', 'maison', 'boutique', 'bureau'
);

create type public.listing_status as enum (
  'draft', 'pending_review', 'live', 'rented', 'archived', 'rejected'
);

-- Future monetisation. Paid tiers are added later with ALTER TYPE ... ADD VALUE.
create type public.plan_tier as enum ('free');

create type public.media_type as enum ('photo', 'video');
create type public.listing_event_type as enum ('view', 'whatsapp_tap');
create type public.claim_status as enum ('pending', 'approved', 'rejected');
create type public.claim_method as enum ('phone_match', 'manual');
create type public.report_reason as enum ('deja_loue', 'arnaque', 'infos_fausses', 'autre');
create type public.report_status as enum ('open', 'resolved', 'dismissed');
create type public.notification_type as enum (
  'new_match', 'listing_approved', 'listing_rejected', 'claim_approved', 'claim_rejected'
);
create type public.import_batch_status as enum (
  'uploaded', 'processing', 'completed', 'failed', 'cancelled'
);
create type public.import_item_decision as enum (
  'pending', 'imported', 'skipped', 'merged', 'failed'
);

-- ---------------------------------------------------------------------------
-- Text helpers
-- ---------------------------------------------------------------------------

-- Lower-cased, accent-free text for search ("Hédzranawoé" -> "hedzranawoe").
-- unaccent() is only STABLE; naming the dictionary explicitly makes this
-- wrapper safe to declare IMMUTABLE, so it can be used in indexes.
create or replace function public.search_normalize(value text)
returns text
language sql
immutable
strict
parallel safe
set search_path = ''
as $$
  select lower(extensions.unaccent('extensions.unaccent'::regdictionary, value));
$$;

-- URL slug ("Bè Kpota" -> "be-kpota"). Mirrors slugify() in src/lib/slug.ts.
create or replace function public.slugify(value text)
returns text
language sql
immutable
strict
parallel safe
set search_path = ''
as $$
  select trim(both '-' from regexp_replace(public.search_normalize(value), '[^a-z0-9]+', '-', 'g'));
$$;

-- Generic updated_at stamp.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;
