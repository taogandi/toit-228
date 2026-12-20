/**
 * The site's French URLs, in one place. Shared with the future mobile app for
 * deep links.
 */

import { slugify } from "./slug";

export const routes = {
  home: "/",
  results: (citySlug: string) => `/location/${citySlug}`,
  neighbourhood: (citySlug: string, neighbourhoodSlug: string) => `/location/${citySlug}/${neighbourhoodSlug}`,
  listing: (id: number, slug: string) => `/annonce/${id}-${slug}`,
  claimListing: (id: number) => `/annonce/${id}/revendiquer`,
  agency: (slug: string) => `/agence/${slug}`,
  whatsappRedirect: (listingId: number) => `/api/wa/${listingId}`,
  signIn: "/connexion",
  savedSearches: "/mes-recherches",
  myListings: "/mon-compte/annonces",
  newListing: "/mon-compte/annonces/nouvelle",
  editListing: (id: number) => `/mon-compte/annonces/${id}`,
  adminReview: "/admin/revue",
  adminClaims: "/admin/revendications",
  adminImport: "/admin/import",
  adminAccounts: "/admin/comptes",
  about: "/a-propos",
  terms: "/conditions",
  privacy: "/confidentialite",
  contact: "/contact",
} as const;

/**
 * Reads the `[id]-[slug]` segment of a listing URL. Only the id identifies the
 * listing; the slug is there for readers and search engines, so a stale slug
 * still resolves (the page then redirects to the canonical URL).
 */
export function parseListingParam(param: string): { id: number; slug: string } | null {
  const match = /^([1-9]\d{0,14})(?:-(.*))?$/.exec(param);
  if (!match) return null;
  return { id: Number(match[1]), slug: slugify(match[2] ?? "") };
}
