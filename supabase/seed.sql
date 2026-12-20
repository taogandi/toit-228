-- toit228 · FAKE DEMO DATA for local development and previews.
--
-- NEVER run this against production. Everything here is invented:
--   * Phone numbers use the prefix 228 00 …, which is not a valid Togolese
--     range, so no real person can be reached. Local sign-in codes for these
--     numbers are fixed in supabase/config.jsonc (auth.sms.test_otp).
--   * Coordinates are rough approximations, good enough to put pins on a map.
--   * Photos are generated placeholders (supabase/seed-media).
--
-- Loaded automatically by `supabase db reset`. Expects a fresh database.

-- ---------------------------------------------------------------------------
-- Demo accounts (phone sign-in). Profiles are created by trigger.
-- ---------------------------------------------------------------------------

insert into auth.users (
  instance_id, id, aud, role, phone, phone_confirmed_at, encrypted_password,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
)
select
  '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated',
  u.phone, now(), '',
  '{"provider": "phone", "providers": ["phone"]}'::jsonb, '{}'::jsonb, now(), now(),
  '', '', '', ''
from (
  values
    ('00000000-0000-4000-a000-000000000001'::uuid, '22800000001'),
    ('00000000-0000-4000-a000-000000000002'::uuid, '22800000002'),
    ('00000000-0000-4000-a000-000000000003'::uuid, '22800000003'),
    ('00000000-0000-4000-a000-000000000004'::uuid, '22800000004')
) as u (id, phone);

insert into auth.identities (
  provider_id, user_id, identity_data, provider, last_sign_in_at, created_at, updated_at
)
select
  u.id::text, u.id,
  jsonb_build_object('sub', u.id::text, 'phone', u.phone, 'phone_verified', true),
  'phone', now(), now(), now()
from auth.users u
where u.id::text like '00000000-0000-4000-a000-%';

update public.profiles set role = 'admin', display_name = 'Admin (démo)'
where id = '00000000-0000-4000-a000-000000000001';
update public.profiles set role = 'owner', display_name = 'Kossi, propriétaire (démo)'
where id = '00000000-0000-4000-a000-000000000002';
update public.profiles set role = 'owner', display_name = 'Afi, Agence Démo (démo)'
where id = '00000000-0000-4000-a000-000000000003';
update public.profiles set role = 'renter', display_name = 'Locataire (démo)'
where id = '00000000-0000-4000-a000-000000000004';

-- ---------------------------------------------------------------------------
-- Demo agency
-- ---------------------------------------------------------------------------

insert into public.agencies (id, name, slug, description, whatsapp_number, verified)
values (
  '00000000-0000-4000-b000-000000000001',
  'Agence Démo Immobilier',
  'agence-demo',
  'Agence fictive utilisée pour le développement. Toutes ses annonces sont des données de démonstration.',
  '22800000010',
  true
);

insert into public.agency_members (agency_id, profile_id, role)
values (
  '00000000-0000-4000-b000-000000000001',
  '00000000-0000-4000-a000-000000000003',
  'owner'
);

-- ---------------------------------------------------------------------------
-- ~30 fake listings across quarters, prices and types
-- ---------------------------------------------------------------------------

do $$
declare
  v_owner constant uuid := '00000000-0000-4000-a000-000000000002';
  v_agent constant uuid := '00000000-0000-4000-a000-000000000003';
  v_agency constant uuid := '00000000-0000-4000-b000-000000000001';
  v_city smallint;
  v_listing_id bigint;
  v_index integer := 0;
  r record;
begin
  select id into v_city from public.cities where slug = 'lome';

  for r in
    select *
    from (
      values
        -- by, type, title, rent, advance, deposit, fee, beds, baths, furnished, amenities, quarter, status, days ago, lat, lng, photos, landmark
        ('agency', 'villa', 'Villa 4 chambres avec jardin à Agoè', 350000, 6, 2, 350000, 4, 3, false, '{eau,compteur,parking,cloture,carrele,gardiennage}', 'agoe', 'live', 1, 6.2300, 1.2050, 3, 'Derrière la pharmacie (repère fictif)'),
        ('agency', 'appartement', 'Appartement 2 chambres salon à Hédzranawoé', 120000, 6, 1, 120000, 2, 1, false, '{eau,compteur,carrele}', 'hedzranawoe', 'live', 2, 6.1710, 1.2410, 2, null),
        ('agency', 'studio', 'Studio meublé climatisé à Tokoin', 150000, 3, 1, 75000, 1, 1, true, '{eau,compteur,climatisation,carrele,groupe_electrogene}', 'tokoin', 'live', 3, 6.1460, 1.2160, 3, 'À côté de l''école (repère fictif)'),
        ('owner', 'appartement', 'Chambre salon sanitaire à Bè Kpota', 45000, 6, 1, null, 1, 1, false, '{eau,compteur,carrele}', 'be-kpota', 'live', 4, 6.1550, 1.2650, 2, null),
        ('owner', 'chambre', 'Entrée couchée carrelée à Agbalépédogan', 20000, 6, 1, null, 1, null, false, '{compteur,carrele}', 'agbalepedogan', 'live', 5, 6.1860, 1.1960, 1, null),
        ('agency', 'villa', 'Villa duplex 5 chambres à Lomé 2', 600000, 12, 2, 600000, 5, 4, false, '{eau,compteur,parking,cloture,carrele,gardiennage,groupe_electrogene,climatisation}', 'lome-2', 'live', 6, 6.1760, 1.2210, 3, null),
        ('agency', 'boutique', 'Boutique en bordure de route à Adidogomé', 60000, 12, 2, 60000, null, null, null, '{compteur,carrele}', 'adidogome', 'live', 7, 6.1780, 1.1550, 1, 'Au bord du goudron (repère fictif)'),
        ('agency', 'bureau', 'Bureau 3 pièces climatisé à Kodjoviakopé', 250000, 6, 2, 250000, null, 1, false, '{eau,compteur,climatisation,parking,carrele}', 'kodjoviakope', 'live', 8, 6.1250, 1.2020, 2, null),
        ('owner', 'maison', 'Maison 3 chambres salon à Baguida', 150000, 6, 2, null, 3, 2, false, '{eau,compteur,cloture,parking}', 'baguida', 'live', 9, 6.1650, 1.3220, 2, null),
        ('agency', 'appartement', 'Appartement meublé 3 chambres à Kégué', 400000, 3, 1, 200000, 3, 2, true, '{eau,compteur,climatisation,parking,gardiennage,carrele,groupe_electrogene}', 'kegue', 'live', 10, 6.1960, 1.2460, 3, null),
        ('owner', 'chambre', 'Chambre simple à Tokoin Wuiti', 15000, 3, 1, null, 1, null, false, '{compteur}', 'tokoin-wuiti', 'live', 11, 6.1650, 1.2300, 1, null),
        ('agency', 'studio', 'Studio moderne à Avédji', 70000, 6, 1, 70000, 1, 1, false, '{eau,compteur,carrele,cloture}', 'avedji', 'live', 12, 6.1900, 1.1720, 2, null),
        ('agency', 'villa', 'Villa 3 chambres avec garage à Baguida', 250000, 6, 2, 250000, 3, 3, false, '{eau,compteur,parking,cloture,carrele}', 'baguida', 'live', 13, 6.1670, 1.3180, 3, null),
        ('owner', 'appartement', '2 chambres salon à Djidjolé', 80000, 6, 1, null, 2, 1, false, '{eau,compteur,carrele}', 'djidjole', 'live', 14, 6.1700, 1.1900, 2, null),
        ('agency', 'appartement', 'Appartement 2 chambres salon à Agoè Nyivé', 65000, 6, 1, 65000, 2, 1, false, '{eau,compteur,carrele,cloture}', 'agoe-nyive', 'live', 15, null, null, 2, null),
        ('agency', 'maison', 'Maison 4 chambres à Zanguéra', 100000, 12, 2, 100000, 4, 2, false, '{compteur,cloture,parking}', 'zanguera', 'live', 16, 6.2300, 1.1300, 2, null),
        ('owner', 'studio', 'Studio meublé à Nyékonakpoè', 120000, 3, 1, null, 1, 1, true, '{eau,compteur,climatisation,carrele}', 'nyekonakpoe', 'live', 17, 6.1290, 1.2090, 2, null),
        ('agency', 'boutique', 'Grande boutique à Assivito', 150000, 12, 3, 150000, null, 1, null, '{compteur,carrele,gardiennage}', 'assivito', 'live', 18, 6.1260, 1.2250, 1, null),
        ('agency', 'bureau', 'Plateau de bureau à Tokoin', 300000, 6, 2, 300000, null, 2, false, '{eau,compteur,climatisation,parking,gardiennage,groupe_electrogene}', 'tokoin', 'live', 20, 6.1480, 1.2130, 2, null),
        ('owner', 'appartement', 'Chambre salon à Akodessewa', 35000, 6, 1, null, 1, 1, false, '{compteur,carrele}', 'akodessewa', 'live', 21, null, null, 1, null),
        ('agency', 'villa', 'Villa meublée avec piscine à Avépozo', 800000, 3, 1, 400000, 4, 4, true, '{eau,compteur,climatisation,parking,gardiennage,cloture,carrele,groupe_electrogene}', 'avepozo', 'live', 22, 6.1750, 1.3520, 3, null),
        ('agency', 'appartement', 'Appartement 3 chambres à Totsi', 110000, 6, 1, 110000, 3, 2, false, '{eau,compteur,carrele,parking}', 'totsi', 'live', 24, 6.1780, 1.1800, 2, null),
        -- Live but without photo: hidden by the default "avec photos" filter.
        ('owner', 'chambre', 'Entrée couchée à Bè', 18000, 6, 1, null, 1, null, false, '{compteur}', 'be', 'live', 26, 6.1340, 1.2450, 0, null),
        ('agency', 'maison', 'Maison 2 chambres salon à Cacavéli', 90000, 6, 2, 90000, 2, 1, false, '{eau,compteur,cloture,carrele}', 'cacaveli', 'live', 28, 6.1960, 1.1960, 2, null),
        -- Recently rented: still visible for a few days with a "Loué" badge.
        ('agency', 'studio', 'Studio à Adéwui', 55000, 6, 1, 55000, 1, 1, false, '{eau,compteur,carrele}', 'adewui', 'rented', 30, 6.1600, 1.2150, 2, null),
        -- Not public: one of each remaining status.
        ('owner', 'appartement', '2 chambres salon à Légbassito', 40000, 6, 1, null, 2, 1, false, '{compteur,cloture}', 'legbassito', 'pending_review', 0, 6.2700, 1.1600, 1, 'Après le marché (repère fictif)'),
        ('owner', 'villa', 'Villa 3 chambres à Sagbado', 130000, 6, 2, null, 3, 2, false, '{eau,compteur,cloture}', 'sagbado', 'draft', 0, null, null, 0, null),
        ('agency', 'appartement', 'Appartement à Togblékopé', 50000, 6, 1, 50000, 2, 1, false, '{compteur}', 'togblekope', 'rejected', 0, null, null, 1, null),
        ('agency', 'boutique', 'Boutique à Amoutivé', 40000, 12, 2, 40000, null, null, null, '{compteur}', 'amoutive', 'archived', 0, 6.1380, 1.2230, 1, null),
        -- Imported from a (fake) Facebook post, not claimed yet, flagged for review.
        ('unclaimed', 'appartement', 'Chambre salon à Klikamé', null, 6, null, null, 1, 1, null, '{}', 'klikame', 'pending_review', 0, null, null, 0, null)
    ) as t (
      posted_by, property_type, title, rent, advance, deposit, fee, beds, baths,
      furnished, amenities, quarter, status, days_ago, lat, lng, photos, landmark
    )
  loop
    v_index := v_index + 1;

    insert into public.listings (
      property_type, title, description, rent_fcfa, advance_months, deposit_months,
      agency_fee_fcfa, bedrooms, bathrooms, furnished, amenities, city_id,
      neighbourhood_id, status, owner_profile_id, agency_id, published_at,
      rented_at, views_count, whatsapp_taps_count
    )
    values (
      r.property_type::public.property_type,
      r.title,
      'Annonce de démonstration. ' || r.title || '. Les informations, le prix et le contact sont fictifs.',
      r.rent, r.advance, r.deposit, r.fee, r.beds, r.baths, r.furnished,
      r.amenities::text[],
      v_city,
      (select n.id from public.neighbourhoods n where n.city_id = v_city and n.slug = r.quarter),
      r.status::public.listing_status,
      case r.posted_by when 'owner' then v_owner when 'agency' then v_agent end,
      case when r.posted_by in ('agency', 'unclaimed') then v_agency end,
      case when r.status in ('live', 'rented') then now() - make_interval(days => r.days_ago) end,
      case when r.status = 'rented' then now() - interval '2 days' end,
      case when r.status in ('live', 'rented') then 20 + (v_index * 37) % 300 else 0 end,
      case when r.status in ('live', 'rented') then (v_index * 7) % 25 else 0 end
    )
    returning id into v_listing_id;

    if r.lat is not null then
      perform public.apply_listing_pin(v_listing_id, r.lat, r.lng, r.landmark);
    end if;

    insert into public.listing_media (
      listing_id, type, original_path, display_path, thumb_path, width, height, position
    )
    select
      v_listing_id,
      'photo',
      format('seed/demo-%s-original.jpg', 1 + (v_index + p) % 6),
      format('seed/demo-%s-display.webp', 1 + (v_index + p) % 6),
      format('seed/demo-%s-thumb.webp', 1 + (v_index + p) % 6),
      1280, 960, p
    from generate_series(0, r.photos - 1) as p;

    if r.posted_by = 'unclaimed' then
      insert into public.listing_admin (
        listing_id, review_flags, source_url, source_imported_at, source_text
      )
      values (
        v_listing_id,
        '{no_price,no_photo}',
        'https://www.facebook.com/example/posts/0000000000',
        now(),
        'A LOUER (exemple fictif) : chambre salon, WC douche interne, cour commune, à Klikamé. 6 mois d''avance. Prix à discuter. Contact WhatsApp.'
      );

      -- The demo owner says this imported listing is theirs.
      insert into public.claims (listing_id, claimant_profile_id, notes)
      values (v_listing_id, v_owner, 'Demande de démonstration : « C''est mon logement. »');
    end if;
  end loop;
end;
$$;

-- A report and a saved search, so the admin queue and the renter pages have data.
insert into public.reports (listing_id, reason, message)
select l.id, 'deja_loue', 'Signalement de démonstration : le logement serait déjà loué.'
from public.listings l
where l.title = 'Chambre salon sanitaire à Bè Kpota';

insert into public.saved_searches (profile_id, name, filters)
values (
  '00000000-0000-4000-a000-000000000004',
  'Agoè et Adidogomé, moins de 100 000 FCFA',
  '{"city": "lome", "neighbourhoods": ["agoe", "adidogome"], "max_rent": 100000}'::jsonb
);
