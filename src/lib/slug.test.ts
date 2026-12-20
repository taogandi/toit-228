import { describe, expect, it } from "vitest";
import { parseListingParam, routes } from "./routes";
import { searchNormalize, slugify } from "./slug";
import { buildListingInquiryMessage, buildWhatsAppUrl } from "./whatsapp";

describe("slugify", () => {
  it("drops accents and joins words with hyphens", () => {
    expect(slugify("Bè Kpota")).toBe("be-kpota");
    expect(slugify("Lomé 2")).toBe("lome-2");
    expect(slugify("Agoè Assiyéyé")).toBe("agoe-assiyeye");
    expect(slugify("Hédzranawoé")).toBe("hedzranawoe");
    expect(slugify("Nyékonakpoè")).toBe("nyekonakpoe");
  });

  it("cleans titles", () => {
    expect(slugify("  Villa 4 chambres, avec jardin à Agoè !  ")).toBe("villa-4-chambres-avec-jardin-a-agoe");
    expect(slugify("Chambre salon — WC/douche")).toBe("chambre-salon-wc-douche");
    expect(slugify("!!!")).toBe("");
  });
});

describe("searchNormalize", () => {
  it("lower-cases and strips accents", () => {
    expect(searchNormalize("Hédzranawoé")).toBe("hedzranawoe");
    expect(searchNormalize("TOKOIN HÔPITAL")).toBe("tokoin hopital");
  });
});

describe("routes", () => {
  it("builds the French URLs", () => {
    expect(routes.results("lome")).toBe("/location/lome");
    expect(routes.neighbourhood("lome", "be-kpota")).toBe("/location/lome/be-kpota");
    expect(routes.listing(42, "villa-agoe")).toBe("/annonce/42-villa-agoe");
    expect(routes.whatsappRedirect(42)).toBe("/api/wa/42");
  });

  it("reads the id from a listing URL segment", () => {
    expect(parseListingParam("42-villa-agoe")).toEqual({ id: 42, slug: "villa-agoe" });
    expect(parseListingParam("42")).toEqual({ id: 42, slug: "" });
    expect(parseListingParam("42-")).toEqual({ id: 42, slug: "" });
    expect(parseListingParam("villa-agoe")).toBeNull();
    expect(parseListingParam("0-villa")).toBeNull();
    expect(parseListingParam("-42")).toBeNull();
    expect(parseListingParam("")).toBeNull();
  });
});

describe("WhatsApp links", () => {
  it("builds a wa.me link with a prefilled French message", () => {
    const message = buildListingInquiryMessage({
      title: "Villa 4 chambres à Agoè",
      url: "https://toit228.com/annonce/42-villa-4-chambres-a-agoe",
    });
    expect(message).toContain("« Villa 4 chambres à Agoè »");
    expect(message).toContain("https://toit228.com/annonce/42-villa-4-chambres-a-agoe");

    const url = new URL(buildWhatsAppUrl("22890123456", message));
    expect(url.origin + url.pathname).toBe("https://wa.me/22890123456");
    expect(url.searchParams.get("text")).toBe(message);
  });

  it("refuses numbers that are not in canonical format", () => {
    expect(() => buildWhatsAppUrl("+228 90 12 34 56")).toThrow(RangeError);
    expect(buildWhatsAppUrl("22890123456")).toBe("https://wa.me/22890123456");
  });
});
