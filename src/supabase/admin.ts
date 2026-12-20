import "server-only";

import { createClient } from "@supabase/supabase-js";
import { env } from "@/env";

/**
 * Service-role Supabase client. It bypasses row level security, so it is for
 * server code only (view and WhatsApp-tap counting, reports, media variants,
 * the import pipeline) and only after the caller's rights have been checked.
 * Never expose it, or the key, to the browser.
 */
export function createSupabaseAdminClient() {
  return createClient(env.supabaseUrl, env.supabaseServiceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
  });
}
