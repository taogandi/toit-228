/**
 * Rent filter presets. This is the one place to tune them. They may vary by
 * city later: add an entry keyed by the city slug.
 */

import { formatFcfa, formatFcfaRange } from "../money";

export type RentPreset = {
  id: string;
  label: string;
  /** Inclusive bounds in whole FCFA. null = open-ended. */
  min: number | null;
  max: number | null;
};

function preset(min: number | null, max: number | null): RentPreset {
  if (min === null && max !== null) {
    return { id: `moins-de-${max}`, label: `Moins de ${formatFcfa(max)}`, min, max };
  }
  if (min !== null && max === null) {
    return { id: `plus-de-${min}`, label: `Plus de ${formatFcfa(min)}`, min, max };
  }
  if (min !== null && max !== null) {
    return { id: `${min}-${max}`, label: formatFcfaRange(min, max), min, max };
  }
  throw new RangeError("A rent preset needs at least one bound");
}

const DEFAULT_PRESETS: RentPreset[] = [
  preset(null, 50_000),
  preset(50_000, 100_000),
  preset(100_000, 250_000),
  preset(250_000, null),
];

const PRESETS_BY_CITY: Record<string, RentPreset[]> = {
  lome: DEFAULT_PRESETS,
};

export function rentPresetsFor(citySlug: string): RentPreset[] {
  return PRESETS_BY_CITY[citySlug] ?? DEFAULT_PRESETS;
}
