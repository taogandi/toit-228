import { describe, expect, it } from "vitest";
import { formatPhone, isCanonicalPhone, normalizePhone } from "./phone";

describe("normalizePhone", () => {
  it("reads Togolese numbers however they are typed", () => {
    expect(normalizePhone("90 12 34 56")).toBe("22890123456");
    expect(normalizePhone("90123456")).toBe("22890123456");
    expect(normalizePhone("+228 90 12 34 56")).toBe("22890123456");
    expect(normalizePhone("00228 90-12-34-56")).toBe("22890123456");
    expect(normalizePhone("22890123456")).toBe("22890123456");
    expect(normalizePhone("(+228) 90.12.34.56")).toBe("22890123456");
  });

  it("keeps foreign numbers given with their country code", () => {
    expect(normalizePhone("+233 24 123 4567")).toBe("233241234567");
    expect(normalizePhone("0033 6 12 34 56 78")).toBe("33612345678");
  });

  it("rejects what cannot be a phone number", () => {
    expect(normalizePhone("")).toBeNull();
    expect(normalizePhone("abc")).toBeNull();
    expect(normalizePhone("90 12 34")).toBeNull();
    expect(normalizePhone("90 12 34 56 78 90 12 34 56")).toBeNull();
    expect(normalizePhone("+228 90 12 34")).toBeNull();
    expect(normalizePhone("+228 90 12 34 56 7")).toBeNull();
    expect(normalizePhone("appelez le 90123456")).toBeNull();
  });
});

describe("formatPhone", () => {
  it("formats Togolese numbers in pairs", () => {
    expect(formatPhone("22890123456")).toBe("+228 90 12 34 56");
  });

  it("falls back to a plain international format", () => {
    expect(formatPhone("233241234567")).toBe("+233241234567");
    expect(formatPhone("not a phone")).toBe("not a phone");
  });
});

describe("isCanonicalPhone", () => {
  it("accepts digits with a country code only", () => {
    expect(isCanonicalPhone("22890123456")).toBe(true);
    expect(isCanonicalPhone("+22890123456")).toBe(false);
    expect(isCanonicalPhone("090123456")).toBe(false);
    expect(isCanonicalPhone("")).toBe(false);
  });
});
