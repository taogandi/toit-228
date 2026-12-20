/**
 * Phone helpers.
 *
 * Canonical format everywhere (database, Supabase Auth, wa.me links): digits
 * only, with the country code and without the leading "+".
 *   "+228 90 12 34 56" -> "22890123456"
 */

export const DEFAULT_COUNTRY_CODE = "228"; // Togo
const TOGO_LOCAL_DIGITS = 8;
const CANONICAL_PHONE = /^[1-9]\d{7,14}$/;

export function isCanonicalPhone(value: string): boolean {
  return CANONICAL_PHONE.test(value);
}

/**
 * Turns what a person types into the canonical format, or null when it cannot
 * be a phone number. An 8-digit number is read as a local Togolese number.
 */
export function normalizePhone(input: string, defaultCountryCode = DEFAULT_COUNTRY_CODE): string | null {
  const trimmed = input.trim();
  if (trimmed === "" || /[^\d\s().+-]/.test(trimmed)) return null;

  const hasPlus = trimmed.startsWith("+");
  let digits = trimmed.replace(/\D/g, "");

  if (!hasPlus) {
    if (digits.startsWith("00")) {
      digits = digits.slice(2);
    } else if (digits.length === TOGO_LOCAL_DIGITS) {
      digits = defaultCountryCode + digits;
    }
  }

  if (!isCanonicalPhone(digits)) return null;

  // A Togolese number is exactly 228 + 8 digits.
  if (digits.startsWith(DEFAULT_COUNTRY_CODE) && digits.length !== DEFAULT_COUNTRY_CODE.length + TOGO_LOCAL_DIGITS) {
    return null;
  }

  return digits;
}

/** "22890123456" -> "+228 90 12 34 56". Other countries: "+<digits>". */
export function formatPhone(canonical: string): string {
  if (!isCanonicalPhone(canonical)) return canonical;

  if (
    canonical.startsWith(DEFAULT_COUNTRY_CODE) &&
    canonical.length === DEFAULT_COUNTRY_CODE.length + TOGO_LOCAL_DIGITS
  ) {
    const local = canonical.slice(DEFAULT_COUNTRY_CODE.length);
    return `+${DEFAULT_COUNTRY_CODE} ${local.match(/\d{2}/g)!.join(" ")}`;
  }

  return `+${canonical}`;
}
