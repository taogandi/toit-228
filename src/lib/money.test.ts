import { describe, expect, it } from "vitest";
import { formatFcfa, formatFcfaCompact, formatFcfaRange, parseFcfaInput } from "./money";

describe("formatFcfa", () => {
  it("groups thousands with a space and adds the currency", () => {
    expect(formatFcfa(150000)).toBe("150 000 FCFA");
    expect(formatFcfa(1500000)).toBe("1 500 000 FCFA");
    expect(formatFcfa(25000)).toBe("25 000 FCFA");
    expect(formatFcfa(999)).toBe("999 FCFA");
    expect(formatFcfa(1000)).toBe("1 000 FCFA");
    expect(formatFcfa(0)).toBe("0 FCFA");
  });

  it("can show a monthly rent", () => {
    expect(formatFcfa(150000, { perMonth: true })).toBe("150 000 FCFA / mois");
  });

  it("uses plain spaces only", () => {
    expect(formatFcfa(1234567)).toMatch(/^[\d FCA]+$/);
  });

  it("refuses decimals, negatives and non-numbers", () => {
    expect(() => formatFcfa(150000.5)).toThrow(RangeError);
    expect(() => formatFcfa(-1)).toThrow(RangeError);
    expect(() => formatFcfa(Number.NaN)).toThrow(RangeError);
    expect(() => formatFcfa(Number.POSITIVE_INFINITY)).toThrow(RangeError);
  });
});

describe("formatFcfaRange", () => {
  it("writes a range with one currency label", () => {
    expect(formatFcfaRange(50000, 100000)).toBe("50 000 à 100 000 FCFA");
  });
});

describe("formatFcfaCompact", () => {
  it("shortens amounts for map bubbles", () => {
    expect(formatFcfaCompact(150000)).toBe("150k");
    expect(formatFcfaCompact(75000)).toBe("75k");
    expect(formatFcfaCompact(15500)).toBe("15,5k");
    expect(formatFcfaCompact(1500000)).toBe("1,5M");
    expect(formatFcfaCompact(2000000)).toBe("2M");
    expect(formatFcfaCompact(800)).toBe("800");
  });

  it("rolls over to millions instead of showing 1000k", () => {
    expect(formatFcfaCompact(999950)).toBe("1M");
    expect(formatFcfaCompact(999900)).toBe("999,9k");
  });
});

describe("parseFcfaInput", () => {
  it("reads the ways people type an amount", () => {
    expect(parseFcfaInput("150000")).toBe(150000);
    expect(parseFcfaInput("150 000")).toBe(150000);
    expect(parseFcfaInput("150.000")).toBe(150000);
    expect(parseFcfaInput(" 150 000 FCFA ")).toBe(150000);
    expect(parseFcfaInput("150000F")).toBe(150000);
    expect(parseFcfaInput("1.500.000 F CFA")).toBe(1500000);
    expect(parseFcfaInput("150\u00a0000")).toBe(150000);
  });

  it("returns null for anything that is not a whole number of francs", () => {
    expect(parseFcfaInput("")).toBeNull();
    expect(parseFcfaInput("abc")).toBeNull();
    expect(parseFcfaInput("150,5")).toBeNull();
    expect(parseFcfaInput("150.5")).toBeNull();
    expect(parseFcfaInput("-150000")).toBeNull();
    expect(parseFcfaInput("150mil")).toBeNull();
  });
});
