/**
 * Accent-insensitive text helpers. Mirror public.search_normalize() and
 * public.slugify() in the database: keep the two in sync.
 */

/** "Hédzranawoé" -> "hedzranawoe" */
export function searchNormalize(value: string): string {
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replaceAll("œ", "oe")
    .replaceAll("æ", "ae");
}

/** "Bè Kpota" -> "be-kpota", "Lomé 2" -> "lome-2" */
export function slugify(value: string): string {
  return searchNormalize(value)
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}
