/** Product-wide constants. No framework imports: shared with the mobile app. */

export const SITE = {
  name: "toit228",
  domain: "toit228.com",
  productionUrl: "https://toit228.com",
  locale: "fr",
  tagline: "Locations à Lomé, contact direct sur WhatsApp",
  description:
    "Trouvez une chambre, un studio, un appartement ou une villa à louer à Lomé. Cherchez par quartier et par prix, puis contactez directement le propriétaire ou l'agence sur WhatsApp.",
  // V1: rentals in Lomé only. City and deal-type pickers stay hidden.
  defaultCity: { slug: "lome", name: "Lomé" },
} as const;

/**
 * The legal and "about" pages ship with placeholder text. While this is false
 * they show a visible "texte provisoire" notice and are kept out of search
 * engines. Set it to true once the texts have been reviewed.
 */
export const LEGAL_TEXT_REVIEWED = false;
