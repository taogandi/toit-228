import { describe, expect, it } from "vitest";
import {
  countActiveFilters,
  DEFAULT_SEARCH_FILTERS,
  parseSearchParams,
  searchRpcFiltersSchema,
  serializeSearchFilters,
  toSearchRpcArgs,
  type SearchFilters,
} from "./filters";

describe("parseSearchParams", () => {
  it("returns the defaults for an empty query", () => {
    expect(parseSearchParams(new URLSearchParams())).toEqual(DEFAULT_SEARCH_FILTERS);
    expect(parseSearchParams({})).toEqual(DEFAULT_SEARCH_FILTERS);
  });

  it("reads every filter from the French keys", () => {
    const filters = parseSearchParams(
      new URLSearchParams(
        "quartier=agoe,be-kpota&prix_min=50000&prix_max=100000&type=villa,studio&chambres=2,4" +
          "&meuble=oui&equipements=parking,eau&avance_max=6&photos=toutes&tri=prix_croissant" +
          "&zone=1.2000,6.1300,1.2300,6.1600&page=3",
      ),
    );

    expect(filters).toEqual({
      neighbourhoods: ["agoe", "be-kpota"],
      minRent: 50000,
      maxRent: 100000,
      propertyTypes: ["studio", "villa"],
      bedrooms: [2, 4],
      furnished: true,
      amenities: ["eau", "parking"],
      maxAdvanceMonths: 6,
      withPhotosOnly: false,
      sort: "price_asc",
      page: 3,
      bbox: [1.2, 6.13, 1.23, 6.16],
    } satisfies SearchFilters);
  });

  it("accepts the Next.js searchParams object, including repeated keys", () => {
    const filters = parseSearchParams({ quartier: ["tokoin", "ignored"], meuble: "non", page: undefined });
    expect(filters.neighbourhoods).toEqual(["tokoin"]);
    expect(filters.furnished).toBe(false);
    expect(filters.page).toBe(1);
  });

  it("ignores malformed values instead of failing", () => {
    const filters = parseSearchParams(
      new URLSearchParams(
        "quartier=Agoè,../etc,agoe&prix_min=abc&prix_max=-5&type=chateau&chambres=0,9,x" +
          "&meuble=peut-etre&equipements=piscine&avance_max=99&tri=hasard&zone=1,2,3&page=0",
      ),
    );
    expect(filters).toEqual({ ...DEFAULT_SEARCH_FILTERS, neighbourhoods: ["agoe"] });
  });

  it("swaps a reversed price range", () => {
    const filters = parseSearchParams(new URLSearchParams("prix_min=200000&prix_max=50000"));
    expect([filters.minRent, filters.maxRent]).toEqual([50000, 200000]);
  });
});

describe("serializeSearchFilters", () => {
  it("leaves defaults out, so the default search has a clean URL", () => {
    expect(serializeSearchFilters(DEFAULT_SEARCH_FILTERS).toString()).toBe("");
    expect(serializeSearchFilters({}).toString()).toBe("");
  });

  it("writes a canonical query string", () => {
    const query = serializeSearchFilters({
      sort: "price_desc",
      amenities: ["parking", "eau"],
      neighbourhoods: ["tokoin", "agoe"],
      maxRent: 100000,
      page: 2,
    }).toString();
    expect(query).toBe("quartier=agoe%2Ctokoin&prix_max=100000&equipements=eau%2Cparking&tri=prix_decroissant&page=2");
  });

  it("round-trips through parseSearchParams", () => {
    const filters: SearchFilters = {
      neighbourhoods: ["adidogome", "agoe"],
      minRent: 50000,
      maxRent: 250000,
      propertyTypes: ["appartement", "villa"],
      bedrooms: [1, 3],
      furnished: false,
      amenities: ["eau", "compteur"],
      maxAdvanceMonths: 3,
      withPhotosOnly: false,
      sort: "price_desc",
      page: 4,
      bbox: [1.15, 6.12, 1.3, 6.25],
    };
    expect(parseSearchParams(serializeSearchFilters(filters))).toEqual(filters);
  });
});

describe("countActiveFilters", () => {
  it("counts filter groups, not sort or page", () => {
    expect(countActiveFilters(DEFAULT_SEARCH_FILTERS)).toBe(0);
    expect(
      countActiveFilters({
        ...DEFAULT_SEARCH_FILTERS,
        minRent: 1,
        maxRent: 2,
        bedrooms: [1, 2],
        sort: "price_asc",
        page: 5,
      }),
    ).toBe(2);
  });
});

describe("toSearchRpcArgs", () => {
  it("builds the arguments of search_listings()", () => {
    const args = toSearchRpcArgs(
      { ...DEFAULT_SEARCH_FILTERS, neighbourhoods: ["agoe"], maxRent: 100000, bedrooms: [2, 4], sort: "price_asc" },
      "lome",
    );
    expect(args).toEqual({
      filters: { city: "lome", with_photos: true, neighbourhoods: ["agoe"], bedrooms: [2, 4], max_rent: 100000 },
      bbox: null,
      sort: "price_asc",
      page: 1,
    });
    expect(searchRpcFiltersSchema.safeParse(args.filters).success).toBe(true);
  });
});
