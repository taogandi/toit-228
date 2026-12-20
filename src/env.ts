/**
 * Environment access for the Next.js app.
 *
 * NEXT_PUBLIC_ values are inlined at build time, so each one is read with a
 * literal `process.env.NAME`. Getters throw only when a value is actually
 * needed: pages that do not touch Supabase build and run without it.
 */

function required(name: string, value: string | undefined): string {
  if (!value) {
    throw new Error(`Missing environment variable ${name}. Copy .env.example to .env.local and fill it in.`);
  }
  return value;
}

export const env = {
  get supabaseUrl(): string {
    return required("NEXT_PUBLIC_SUPABASE_URL", process.env.NEXT_PUBLIC_SUPABASE_URL);
  },
  get supabaseAnonKey(): string {
    return required("NEXT_PUBLIC_SUPABASE_ANON_KEY", process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY);
  },
  /** Server only. Never import this value into client code. */
  get supabaseServiceRoleKey(): string {
    return required("SUPABASE_SERVICE_ROLE_KEY", process.env.SUPABASE_SERVICE_ROLE_KEY);
  },
  get maptilerKey(): string {
    return required("NEXT_PUBLIC_MAPTILER_KEY", process.env.NEXT_PUBLIC_MAPTILER_KEY);
  },
  get maptilerStyleUrl(): string {
    return required("NEXT_PUBLIC_MAPTILER_STYLE_URL", process.env.NEXT_PUBLIC_MAPTILER_STYLE_URL);
  },
  /** Server only. Secret used to hash visitor identifiers before counting views and WhatsApp taps. */
  get visitorHashSalt(): string {
    return required("VISITOR_HASH_SALT", process.env.VISITOR_HASH_SALT);
  },
  /** Optional public contact details, shown on /contact when set. */
  contactEmail: process.env.NEXT_PUBLIC_CONTACT_EMAIL || null,
  contactWhatsapp: process.env.NEXT_PUBLIC_CONTACT_WHATSAPP || null,
  /** Optional feature flags, all off unless set to "true". */
  flags: {
    /** Facebook import: let an LLM fill the fields the rules missed. */
    importLlm: process.env.IMPORT_LLM_ENABLED === "true",
    /** Also send notifications on WhatsApp through Twilio. */
    notifyWhatsapp: process.env.NOTIFY_WHATSAPP_ENABLED === "true",
  },
};

/**
 * Absolute base URL of the site, without a trailing slash. Used for canonical
 * URLs, Open Graph tags and the links put in WhatsApp messages.
 */
export function getSiteUrl(): string {
  const explicit = process.env.NEXT_PUBLIC_SITE_URL;
  if (explicit) return explicit.replace(/\/+$/, "");
  // Vercel: the production domain in production, the deployment URL in previews.
  if (process.env.VERCEL_ENV === "production" && process.env.VERCEL_PROJECT_PRODUCTION_URL) {
    return `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}`;
  }
  if (process.env.VERCEL_URL) return `https://${process.env.VERCEL_URL}`;
  return "http://localhost:3000";
}
