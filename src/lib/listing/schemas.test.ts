import { describe, expect, it } from "vitest";
import { rentPresetsFor } from "../config/rent-presets";
import {
  fcfaAmountSchema,
  listingDraftSchema,
  listingPinSchema,
  listingSubmitSchema,
  otpCodeSchema,
  phoneSchema,
  reportSchema,
} from "./schemas";

const complete = {
  property_type: "villa",
  title: "Villa 4 chambres à Agoè",
  description: null,
  rent_fcfa: 350000,
  advance_months: 6,
  deposit_months: 2,
  agency_fee_fcfa: 350000,
  bedrooms: 4,
  bathrooms: 3,
  furnished: false,
  amenities: ["parking", "eau"],
  neighbourhood_id: 5,
};

describe("fcfaAmountSchema", () => {
  it("accepts whole positive amounts only", () => {
    expect(fcfaAmountSchema.safeParse(150000).success).toBe(true);
    expect(fcfaAmountSchema.safeParse(150000.5).success).toBe(false);
    expect(fcfaAmountSchema.safeParse(0).success).toBe(false);
    expect(fcfaAmountSchema.safeParse(-5).success).toBe(false);
    expect(fcfaAmountSchema.safeParse("150000").success).toBe(false);
  });
});

describe("listing schemas", () => {
  it("accepts a complete listing and orders amenities canonically", () => {
    const parsed = listingSubmitSchema.parse(complete);
    expect(parsed.amenities).toEqual(["eau", "parking"]);
    expect(parsed.rent_fcfa).toBe(350000);
  });

  it("lets a draft be saved with only a type and a title", () => {
    expect(listingDraftSchema.safeParse({ property_type: "studio", title: "Studio à Tokoin" }).success).toBe(true);
    expect(listingDraftSchema.safeParse({ title: "Studio à Tokoin" }).success).toBe(false);
  });

  it("requires a price and a neighbourhood to submit", () => {
    expect(listingSubmitSchema.safeParse({ ...complete, rent_fcfa: null }).success).toBe(false);
    expect(listingSubmitSchema.safeParse({ ...complete, neighbourhood_id: null }).success).toBe(false);
  });

  it("rejects unknown types, unknown amenities and decimal rents, in French", () => {
    const result = listingSubmitSchema.safeParse({
      ...complete,
      property_type: "chateau",
      amenities: ["piscine"],
      rent_fcfa: 1500.5,
    });
    expect(result.success).toBe(false);
    const messages = result.error!.issues.map((issue) => issue.message);
    expect(messages).toContain("Choisissez un type de bien.");
    expect(messages).toContain("Équipement inconnu.");
    expect(messages).toContain("Le montant doit être un nombre entier de francs.");
  });

  it("keeps the pin inside Togo", () => {
    expect(listingPinSchema.safeParse({ lat: 6.13, lng: 1.22 }).success).toBe(true);
    expect(listingPinSchema.safeParse({ lat: 48.85, lng: 2.35 }).success).toBe(false);
  });
});

describe("phoneSchema", () => {
  it("outputs the canonical format", () => {
    expect(phoneSchema.parse("90 12 34 56")).toBe("22890123456");
    expect(phoneSchema.parse("+228 90 12 34 56")).toBe("22890123456");
  });

  it("explains an invalid number in French", () => {
    const result = phoneSchema.safeParse("12");
    expect(result.success).toBe(false);
    expect(result.error!.issues[0].message).toContain("Numéro de téléphone invalide");
  });
});

describe("otpCodeSchema", () => {
  it("accepts six digits", () => {
    expect(otpCodeSchema.parse(" 123456 ")).toBe("123456");
    expect(otpCodeSchema.safeParse("12345").success).toBe(false);
    expect(otpCodeSchema.safeParse("12345a").success).toBe(false);
  });
});

describe("reportSchema", () => {
  it("accepts the four reasons", () => {
    for (const reason of ["deja_loue", "arnaque", "infos_fausses", "autre"]) {
      expect(reportSchema.safeParse({ listing_id: 1, reason }).success).toBe(true);
    }
    expect(reportSchema.safeParse({ listing_id: 1, reason: "spam" }).success).toBe(false);
  });
});

describe("rent presets", () => {
  it("offers the four V1 ranges with formatted labels", () => {
    expect(rentPresetsFor("lome").map((preset) => preset.label)).toEqual([
      "Moins de 50 000 FCFA",
      "50 000 à 100 000 FCFA",
      "100 000 à 250 000 FCFA",
      "Plus de 250 000 FCFA",
    ]);
  });

  it("falls back to the default presets for a city without its own", () => {
    expect(rentPresetsFor("kara")).toEqual(rentPresetsFor("lome"));
  });
});
