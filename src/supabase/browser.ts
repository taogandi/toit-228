import { createBrowserClient } from "@supabase/ssr";
import { env } from "@/env";

/** Supabase client for Client Components. Uses the visitor's own session (RLS applies). */
export function createSupabaseBrowserClient() {
  return createBrowserClient(env.supabaseUrl, env.supabaseAnonKey);
}
