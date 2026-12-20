-- toit228 · 08 · Reference data: cities and Lomé's quarters.
--
-- This is reference data every environment needs, so it lives in a migration
-- (seed.sql only holds fake demo data for local development and previews).

insert into public.cities (slug, name, is_active)
values
  ('lome', 'Lomé', true),
  -- V2 cities: seeded inactive, hidden in the UI.
  ('kara', 'Kara', false),
  ('sokode', 'Sokodé', false),
  ('kpalime', 'Kpalimé', false),
  ('atakpame', 'Atakpamé', false)
on conflict (slug) do nothing;

-- Lomé quarters. TO VERIFY WITH THE PARTNER AGENCY: names, spelling and
-- whether any quarter is missing. Centroids and boundaries are left empty
-- until they are sourced from a verified dataset.
insert into public.neighbourhoods (city_id, name, slug)
select c.id, q.name, public.slugify(q.name)
from public.cities c
cross join (
  values
    ('Adakpamé'),
    ('Adidogomé'),
    ('Adéwui'),
    ('Agbalépédogan'),
    ('Agoè'),
    ('Agoè Assiyéyé'),
    ('Agoè Nyivé'),
    ('Agoè Zongo'),
    ('Akodessewa'),
    ('Amoutivé'),
    ('Anfamé'),
    ('Assivito'),
    ('Atikoumé'),
    ('Attiégou'),
    ('Avédji'),
    ('Avépozo'),
    ('Baguida'),
    ('Bè'),
    ('Bè Kpota'),
    ('Cacavéli'),
    ('Démakpoè'),
    ('Djidjolé'),
    ('Doumassessé'),
    ('Forever'),
    ('Gbossimé'),
    ('Hédzranawoé'),
    ('Kagomé'),
    ('Kanyikopé'),
    ('Kégué'),
    ('Klikamé'),
    ('Kodjoviakopé'),
    ('Kpogan'),
    ('Légbassito'),
    ('Lomé 2'),
    ('Nukafu'),
    ('Nyékonakpoè'),
    ('Sagbado'),
    ('Sanguéra'),
    ('Ségbé'),
    ('Super Taco'),
    ('Togblékopé'),
    ('Tokoin'),
    ('Tokoin Hôpital'),
    ('Tokoin Wuiti'),
    ('Totsi'),
    ('Vakpossito'),
    ('Zanguéra')
) as q (name)
where c.slug = 'lome'
on conflict (city_id, slug) do nothing;
