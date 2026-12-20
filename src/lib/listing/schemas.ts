/**
 * Zod schemas shared by forms, server actions and the import pipeline.
 * Field names match the database columns, so a parsed object can be written
 * as is. Messages are in French: they are shown to users.
 */

import { z } from "zod";
import { normalizePhone } from "../phone";
import {
  AMENITIES,
  LISTING_LIMITS,
  PROPERTY_TYPES,
  REPORT_REASONS,
  REVIEW_FLAGS,
} from "./constants";

const { titleMin, titleMax, descriptionMax, landmarkMax, maxAmountFcfa, maxMonths, maxRooms } = LISTING_LIMITS;

/** Whole FCFA, strictly positive. Never a decimal. */
export const fcfaAmountSchema = z
  .int("Le montant doit être un nombre entier de francs.")
  .positive("Le montant doit être supérieur à zéro.")
  .max(maxAmountFcfa, "Ce montant est trop élevé.");

const monthsSchema = z
  .int("Indiquez un nombre de mois entier.")
  .min(0, "Le nombre de mois ne peut pas être négatif.")
  .max(maxMonths, `Le maximum est de ${maxMonths} mois.`);

const roomsSchema = z
  .int("Indiquez un nombre entier.")
  .min(0, "Ce nombre ne peut pas être négatif.")
  .max(maxRooms, `Le maximum est de ${maxRooms}.`);

/** Accepts what a person types and outputs the canonical format (digits, no "+"). */
export const phoneSchema = z.string().transform((value, ctx) => {
  const phone = normalizePhone(value);
  if (phone === null) {
    ctx.issues.push({
      code: "custom",
      message: "Numéro de téléphone invalide. Exemple : 90 12 34 56.",
      input: value,
    });
    return z.NEVER;
  }
  return phone;
});

export const otpCodeSchema = z
  .string()
  .trim()
  .regex(/^\d{6}$/, "Le code contient 6 chiffres.");

const amenitiesSchema = z
  .array(z.enum(AMENITIES, "Équipement inconnu."))
  .transform((values) => AMENITIES.filter((amenity) => values.includes(amenity)));

/** Every editable field of a listing. */
export const listingFieldsSchema = z.object({
  property_type: z.enum(PROPERTY_TYPES, "Choisissez un type de bien."),
  title: z
    .string()
    .trim()
    .min(titleMin, "Le titre est trop court.")
    .max(titleMax, `Le titre ne peut pas dépasser ${titleMax} caractères.`),
  description: z
    .string()
    .trim()
    .max(descriptionMax, `La description ne peut pas dépasser ${descriptionMax} caractères.`)
    .nullable(),
  rent_fcfa: fcfaAmountSchema.nullable(),
  advance_months: monthsSchema.nullable(),
  deposit_months: monthsSchema.nullable(),
  agency_fee_fcfa: z
    .int("Le montant doit être un nombre entier de francs.")
    .min(0, "Le montant ne peut pas être négatif.")
    .max(maxAmountFcfa, "Ce montant est trop élevé.")
    .nullable(),
  bedrooms: roomsSchema.nullable(),
  bathrooms: roomsSchema.nullable(),
  furnished: z.boolean().nullable(),
  amenities: amenitiesSchema,
  neighbourhood_id: z.int().positive().nullable(),
});

export type ListingFields = z.infer<typeof listingFieldsSchema>;

/** Saving a draft: only the type and a title are needed, the rest can wait. */
export const listingDraftSchema = listingFieldsSchema
  .partial()
  .required({ property_type: true, title: true });

export type ListingDraft = z.infer<typeof listingDraftSchema>;

/** Sending a listing to review: price and neighbourhood are required. */
export const listingSubmitSchema = listingFieldsSchema.extend({
  rent_fcfa: fcfaAmountSchema,
  neighbourhood_id: z.int("Choisissez un quartier.").positive("Choisissez un quartier."),
});

export type ListingSubmission = z.infer<typeof listingSubmitSchema>;

/** The private map pin. Bounds match public.apply_listing_pin(): Togo with a margin. */
export const listingPinSchema = z.object({
  lat: z.number().min(5.9, "La position doit être au Togo.").max(11.3, "La position doit être au Togo."),
  lng: z.number().min(-0.3, "La position doit être au Togo.").max(2.0, "La position doit être au Togo."),
  landmark: z
    .string()
    .trim()
    .max(landmarkMax, `Le repère ne peut pas dépasser ${landmarkMax} caractères.`)
    .optional(),
});

export type ListingPin = z.infer<typeof listingPinSchema>;

export const reportSchema = z.object({
  listing_id: z.int().positive(),
  reason: z.enum(REPORT_REASONS, "Choisissez un motif."),
  message: z.string().trim().max(1000, "Le message ne peut pas dépasser 1000 caractères.").optional(),
});

export type ReportInput = z.infer<typeof reportSchema>;

export const claimSchema = z.object({
  listing_id: z.int().positive(),
  notes: z.string().trim().max(1000, "Le message ne peut pas dépasser 1000 caractères.").optional(),
});

export type ClaimInput = z.infer<typeof claimSchema>;

/**
 * Fields the import extractor reads from a Facebook post. Everything is
 * nullable: a missing value becomes a review flag, never a guess.
 */
export const extractedListingSchema = z.object({
  property_type: z.enum(PROPERTY_TYPES).nullable(),
  rent_fcfa: fcfaAmountSchema.nullable(),
  bedrooms: roomsSchema.nullable(),
  bathrooms: roomsSchema.nullable(),
  neighbourhood_slug: z.string().nullable(),
  furnished: z.boolean().nullable(),
  amenities: amenitiesSchema,
  advance_months: monthsSchema.nullable(),
  deposit_months: monthsSchema.nullable(),
  agency_fee_fcfa: z.int().min(0).max(maxAmountFcfa).nullable(),
});

export type ExtractedListing = z.infer<typeof extractedListingSchema>;

export const reviewFlagsSchema = z.array(z.enum(REVIEW_FLAGS));
