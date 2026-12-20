/**
 * Search filters and their URL form. All filter state lives in the URL, so
 * any search is a shareable link:
 *
 *   /location/lome?quartier=agoe,adidogome&prix_max=100000&type=villa&chambres=2,3
 *
 * Parsing is tolerant: an unknown or malformed value is ignored, never an
 * error, because these URLs are typed, shared and edited by hand.
 */

import { z } from "zod";
import { AMENITIES, PROPERTY_TYPES, type Amenity, type PropertyType } from "../listing/constants";

/** 4 means "4 or more". */
export const BEDROOM_CHOICES = [1, 2, 3, 4] as const;
export type BedroomChoice = (typeof BEDROOM_CHOICES)[number];

export const SEARCH_SORTS = ["newest", "price_asc", "price_desc"] as const;
export type SearchSort = (typeof SEARCH_SORTS)[number];

export const SEARCH_SORT_LABELS: Record<SearchSort, string> = {
  newest: "Plus récentes",
  price_asc: "Prix croissant",
  price_desc: "Prix décroissant",
};

/** [west, south, east, north] in degrees. */
export type BoundingBox = [number, number, number, number];

export type SearchFilters = {
  /** Neighbourhood slugs. */
  neighbourhoods: string[];
  minRent: number | null;
  maxRent: number | null;
  propertyTypes: PropertyType[];
  bedrooms: BedroomChoice[];
  /** null = no preference. */
  furnished: boolean | null;
  /** All must match. */
  amenities: Amenity[];
  maxAdvanceMonths: number | null;
  /** On by default. */
  withPhotosOnly: boolean;
  sort: SearchSort;
  page: number;
  /** Set by "Rechercher dans cette zone". */
  bbox: BoundingBox | null;
};

export const DEFAULT_SEARCH_FILTERS: SearchFilters = {
  neighbourhoods: [],
  minRent: null,
  maxRent: null,
  propertyTypes: [],
  bedrooms: [],
  furnished: null,
  amenities: [],
  maxAdvanceMonths: null,
  withPhotosOnly: true,
  sort: "newest",
  page: 1,
  bbox: null,
};

// French query-string keys, in canonical order.
const PARAM = {
  neighbourhoods: "quartier",
  minRent: "prix_min",
  maxRent: "prix_max",
  propertyTypes: "type",
  bedrooms: "chambres",
  furnished: "meuble",
  amenities: "equipements",
  maxAdvanceMonths: "avance_max",
  photos: "photos",
  sort: "tri",
  bbox: "zone",
  page: "page",
} as const;

const SORT_TO_PARAM: Record<SearchSort, string> = {
  newest: "recent",
  price_asc: "prix_croissant",
  price_desc: "prix_decroissant",
};

const MAX_RENT_FILTER = 100_000_000;

type RawParams = URLSearchParams | Record<string, string | string[] | undefined>;

function readParam(params: RawParams, key: string): string | undefined {
  if (params instanceof URLSearchParams) return params.get(key) ?? undefined;
  const value = params[key];
  return Array.isArray(value) ? value[0] : value;
}

function readList(value: string | undefined): string[] {
  if (!value) return [];
  return [
    ...new Set(
      value
        .split(",")
        .map((item) => item.trim())
        .filter(Boolean),
    ),
  ];
}

function readInteger(value: string | undefined, min: number, max: number): number | null {
  if (!value || !/^\d{1,9}$/.test(value.trim())) return null;
  const number = Number(value.trim());
  return number >= min && number <= max ? number : null;
}

function readBoundingBox(value: string | undefined): BoundingBox | null {
  if (!value) return null;
  const parts = value.split(",").map((part) => Number(part));
  if (parts.length !== 4 || parts.some((part) => !Number.isFinite(part))) return null;
  const [west, south, east, north] = parts as BoundingBox;
  const valid =
    west >= -180 && east <= 180 && south >= -90 && north <= 90 && west < east && south < north;
  return valid ? [west, south, east, north] : null;
}

/** Reads filters from a query string. Works with Next.js `searchParams` and `URLSearchParams`. */
export function parseSearchParams(params: RawParams): SearchFilters {
  let minRent = readInteger(readParam(params, PARAM.minRent), 0, MAX_RENT_FILTER);
  let maxRent = readInteger(readParam(params, PARAM.maxRent), 0, MAX_RENT_FILTER);
  if (minRent !== null && maxRent !== null && minRent > maxRent) {
    [minRent, maxRent] = [maxRent, minRent];
  }

  const furnishedParam = readParam(params, PARAM.furnished);
  const sortParam = readParam(params, PARAM.sort);
  const requestedTypes = readList(readParam(params, PARAM.propertyTypes));
  const requestedAmenities = readList(readParam(params, PARAM.amenities));
  const requestedBedrooms = readList(readParam(params, PARAM.bedrooms));

  return {
    neighbourhoods: readList(readParam(params, PARAM.neighbourhoods)).filter((slug) =>
      /^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug),
    ),
    minRent,
    maxRent,
    propertyTypes: PROPERTY_TYPES.filter((type) => requestedTypes.includes(type)),
    bedrooms: BEDROOM_CHOICES.filter((choice) => requestedBedrooms.includes(String(choice))),
    furnished: furnishedParam === "oui" ? true : furnishedParam === "non" ? false : null,
    amenities: AMENITIES.filter((amenity) => requestedAmenities.includes(amenity)),
    maxAdvanceMonths: readInteger(readParam(params, PARAM.maxAdvanceMonths), 0, 36),
    withPhotosOnly: readParam(params, PARAM.photos) !== "toutes",
    sort: SEARCH_SORTS.find((sort) => SORT_TO_PARAM[sort] === sortParam) ?? "newest",
    page: readInteger(readParam(params, PARAM.page), 1, 10_000) ?? 1,
    bbox: readBoundingBox(readParam(params, PARAM.bbox)),
  };
}

/**
 * Writes filters as a canonical query string: fixed key order, defaults left
 * out. Two equal searches always produce the same URL.
 */
export function serializeSearchFilters(filters: Partial<SearchFilters>): URLSearchParams {
  const f = { ...DEFAULT_SEARCH_FILTERS, ...filters };
  const params = new URLSearchParams();

  if (f.neighbourhoods.length > 0) params.set(PARAM.neighbourhoods, [...f.neighbourhoods].sort().join(","));
  if (f.minRent !== null) params.set(PARAM.minRent, String(f.minRent));
  if (f.maxRent !== null) params.set(PARAM.maxRent, String(f.maxRent));
  if (f.propertyTypes.length > 0) {
    params.set(PARAM.propertyTypes, PROPERTY_TYPES.filter((type) => f.propertyTypes.includes(type)).join(","));
  }
  if (f.bedrooms.length > 0) {
    params.set(PARAM.bedrooms, BEDROOM_CHOICES.filter((choice) => f.bedrooms.includes(choice)).join(","));
  }
  if (f.furnished !== null) params.set(PARAM.furnished, f.furnished ? "oui" : "non");
  if (f.amenities.length > 0) {
    params.set(PARAM.amenities, AMENITIES.filter((amenity) => f.amenities.includes(amenity)).join(","));
  }
  if (f.maxAdvanceMonths !== null) params.set(PARAM.maxAdvanceMonths, String(f.maxAdvanceMonths));
  if (!f.withPhotosOnly) params.set(PARAM.photos, "toutes");
  if (f.sort !== "newest") params.set(PARAM.sort, SORT_TO_PARAM[f.sort]);
  if (f.bbox) params.set(PARAM.bbox, f.bbox.map((value) => value.toFixed(4)).join(","));
  if (f.page > 1) params.set(PARAM.page, String(f.page));

  return params;
}

/** How many filters differ from the defaults (for the "Filtres" button badge). */
export function countActiveFilters(filters: SearchFilters): number {
  return [
    filters.neighbourhoods.length > 0,
    filters.minRent !== null || filters.maxRent !== null,
    filters.propertyTypes.length > 0,
    filters.bedrooms.length > 0,
    filters.furnished !== null,
    filters.amenities.length > 0,
    filters.maxAdvanceMonths !== null,
    !filters.withPhotosOnly,
  ].filter(Boolean).length;
}

/**
 * The `filters` JSON understood by the search_listings() database function.
 * Saved searches store this same shape.
 */
export const searchRpcFiltersSchema = z.object({
  city: z.string().optional(),
  neighbourhoods: z.array(z.string()).optional(),
  property_types: z.array(z.enum(PROPERTY_TYPES)).optional(),
  bedrooms: z.array(z.union([z.literal(1), z.literal(2), z.literal(3), z.literal(4)])).optional(),
  min_rent: z.int().min(0).optional(),
  max_rent: z.int().min(0).optional(),
  furnished: z.boolean().optional(),
  amenities: z.array(z.enum(AMENITIES)).optional(),
  max_advance_months: z.int().min(0).max(36).optional(),
  with_photos: z.boolean().optional(),
});

export type SearchRpcFilters = z.infer<typeof searchRpcFiltersSchema>;

export type SearchRpcArgs = {
  filters: SearchRpcFilters;
  bbox: BoundingBox | null;
  sort: SearchSort;
  page: number;
};

/** Arguments for `supabase.rpc("search_listings", …)`. */
export function toSearchRpcArgs(filters: SearchFilters, citySlug: string): SearchRpcArgs {
  const rpcFilters: SearchRpcFilters = { city: citySlug, with_photos: filters.withPhotosOnly };

  if (filters.neighbourhoods.length > 0) rpcFilters.neighbourhoods = filters.neighbourhoods;
  if (filters.propertyTypes.length > 0) rpcFilters.property_types = filters.propertyTypes;
  if (filters.bedrooms.length > 0) rpcFilters.bedrooms = filters.bedrooms;
  if (filters.minRent !== null) rpcFilters.min_rent = filters.minRent;
  if (filters.maxRent !== null) rpcFilters.max_rent = filters.maxRent;
  if (filters.furnished !== null) rpcFilters.furnished = filters.furnished;
  if (filters.amenities.length > 0) rpcFilters.amenities = filters.amenities;
  if (filters.maxAdvanceMonths !== null) rpcFilters.max_advance_months = filters.maxAdvanceMonths;

  return { filters: rpcFilters, bbox: filters.bbox, sort: filters.sort, page: filters.page };
}
