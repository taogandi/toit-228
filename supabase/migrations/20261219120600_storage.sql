-- toit228 · 07 · Storage buckets.
--
--   listing-media      public   WebP display + thumb variants, and videos
--   listing-originals  private  original uploads (may carry GPS metadata)
--   agency-logos       public   agency logos
--   imports            private  .zip folders uploaded on /admin/import
--
-- There are no client-side storage policies on purpose: uploads use signed
-- upload URLs issued by server code after a permission check, and the server
-- (service role) writes the generated variants. Public buckets are readable
-- through their public URL without a policy.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  (
    'listing-media', 'listing-media', true, 31457280,
    array['image/webp', 'video/mp4', 'video/webm', 'video/quicktime']
  ),
  (
    'listing-originals', 'listing-originals', false, 52428800,
    array[
      'image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif',
      'video/mp4', 'video/webm', 'video/quicktime'
    ]
  ),
  (
    'agency-logos', 'agency-logos', true, 2097152,
    array['image/webp', 'image/png', 'image/jpeg']
  ),
  (
    'imports', 'imports', false, null,
    array['application/zip', 'application/x-zip-compressed']
  )
on conflict (id) do nothing;
