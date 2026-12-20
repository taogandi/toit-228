/**
 * Money helpers. Prices are whole FCFA (XOF) stored as integers: never
 * decimals, never floats. Every price shown in the product goes through
 * formatFcfa().
 */

export const CURRENCY_LABEL = "FCFA";

function assertWholeFcfa(amount: number): void {
  if (!Number.isSafeInteger(amount) || amount < 0) {
    throw new RangeError(`Expected a whole, non-negative FCFA amount, received ${amount}`);
  }
}

function groupThousands(amount: number): string {
  return String(amount).replace(/\B(?=(\d{3})+(?!\d))/g, " ");
}

/**
 * 150000 -> "150 000 FCFA"
 * 150000, { perMonth: true } -> "150 000 FCFA / mois"
 *
 * The separators are plain spaces, so the text is safe in WhatsApp messages,
 * page titles and URLs. Use `whitespace-nowrap` in the UI to keep a price on
 * one line.
 */
export function formatFcfa(amount: number, options: { perMonth?: boolean } = {}): string {
  assertWholeFcfa(amount);
  const base = `${groupThousands(amount)} ${CURRENCY_LABEL}`;
  return options.perMonth ? `${base} / mois` : base;
}

/** 50000, 100000 -> "50 000 à 100 000 FCFA" */
export function formatFcfaRange(min: number, max: number): string {
  assertWholeFcfa(min);
  assertWholeFcfa(max);
  return `${groupThousands(min)} à ${groupThousands(max)} ${CURRENCY_LABEL}`;
}

function frenchDecimal(value: number): string {
  return String(value).replace(".", ",");
}

/** Short form for map price bubbles: 150000 -> "150k", 1500000 -> "1,5M". */
export function formatFcfaCompact(amount: number): string {
  assertWholeFcfa(amount);
  if (amount < 1_000) return String(amount);

  const thousands = Math.round(amount / 100) / 10;
  if (thousands < 1_000) return `${frenchDecimal(thousands)}k`;

  const millions = Math.round(amount / 100_000) / 10;
  return `${frenchDecimal(millions)}M`;
}

/**
 * Reads an amount typed in a form field: "150 000", "150.000", "150000 FCFA".
 * Returns null when the text is not a whole number of francs. Free-text
 * extraction from posts ("150mil", "150 000f/mois") belongs to the import
 * extractor, not here.
 */
export function parseFcfaInput(input: string): number | null {
  const cleaned = input
    .trim()
    .replace(/\s*(f\s*cfa|cfa|xof|f)\.?$/i, "")
    .replace(/[\s\u00a0\u202f]/g, "");

  let digits: string;
  if (/^\d+$/.test(cleaned)) {
    digits = cleaned;
  } else if (/^\d{1,3}(\.\d{3})+$/.test(cleaned)) {
    digits = cleaned.replaceAll(".", "");
  } else {
    return null;
  }

  const amount = Number(digits);
  return Number.isSafeInteger(amount) ? amount : null;
}
