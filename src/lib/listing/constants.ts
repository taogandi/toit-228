/**
 * Domain vocabulary with its French labels. The value lists mirror the
 * Postgres enums and check constraints: tests/db/schema.test.ts fails if they
 * drift apart.
 */

export const USER_ROLES = ["renter", "owner", "admin"] as const;
export type UserRole = (typeof USER_ROLES)[number];

// Only "rent" is used in V1.
export const DEAL_TYPES = ["rent", "sale", "land"] as const;
export type DealType = (typeof DEAL_TYPES)[number];

export const PROPERTY_TYPES = [
  "chambre",
  "studio",
  "appartement",
  "villa",
  "maison",
  "boutique",
  "bureau",
] as const;
export type PropertyType = (typeof PROPERTY_TYPES)[number];

export const PROPERTY_TYPE_LABELS: Record<PropertyType, string> = {
  chambre: "Chambre",
  studio: "Studio",
  appartement: "Appartement",
  villa: "Villa",
  maison: "Maison",
  boutique: "Boutique",
  bureau: "Bureau",
};

export const AMENITIES = [
  "eau",
  "compteur",
  "groupe_electrogene",
  "climatisation",
  "parking",
  "gardiennage",
  "carrele",
  "cloture",
] as const;
export type Amenity = (typeof AMENITIES)[number];

export const AMENITY_LABELS: Record<Amenity, string> = {
  eau: "Eau",
  compteur: "Compteur personnel",
  groupe_electrogene: "Groupe électrogène",
  climatisation: "Climatisation",
  parking: "Parking",
  gardiennage: "Gardiennage",
  carrele: "Carrelé",
  cloture: "Clôture",
};

export const LISTING_STATUSES = ["draft", "pending_review", "live", "rented", "archived", "rejected"] as const;
export type ListingStatus = (typeof LISTING_STATUSES)[number];

export const LISTING_STATUS_LABELS: Record<ListingStatus, string> = {
  draft: "Brouillon",
  pending_review: "En attente de vérification",
  live: "En ligne",
  rented: "Loué",
  archived: "Archivée",
  rejected: "Refusée",
};

/** Statuses anyone can see. Everything else is for the owner and admins. */
export const PUBLIC_LISTING_STATUSES = ["live", "rented"] as const satisfies readonly ListingStatus[];

export const PLAN_TIERS = ["free"] as const;
export type PlanTier = (typeof PLAN_TIERS)[number];

export const MEDIA_TYPES = ["photo", "video"] as const;
export type MediaType = (typeof MEDIA_TYPES)[number];

export const REVIEW_FLAGS = ["no_price", "no_photo", "possible_duplicate"] as const;
export type ReviewFlag = (typeof REVIEW_FLAGS)[number];

export const REVIEW_FLAG_LABELS: Record<ReviewFlag, string> = {
  no_price: "Prix manquant",
  no_photo: "Aucune photo",
  possible_duplicate: "Doublon possible",
};

export const REPORT_REASONS = ["deja_loue", "arnaque", "infos_fausses", "autre"] as const;
export type ReportReason = (typeof REPORT_REASONS)[number];

export const REPORT_REASON_LABELS: Record<ReportReason, string> = {
  deja_loue: "Déjà loué",
  arnaque: "Arnaque",
  infos_fausses: "Informations fausses",
  autre: "Autre",
};

export const CLAIM_STATUSES = ["pending", "approved", "rejected"] as const;
export type ClaimStatus = (typeof CLAIM_STATUSES)[number];

export const CLAIM_METHODS = ["phone_match", "manual"] as const;
export type ClaimMethod = (typeof CLAIM_METHODS)[number];

/** Sanity limits shared by forms, server actions and the import pipeline. */
export const LISTING_LIMITS = {
  titleMin: 3,
  titleMax: 140,
  descriptionMax: 5000,
  landmarkMax: 300,
  maxAmountFcfa: 100_000_000,
  maxMonths: 36,
  maxRooms: 20,
} as const;
