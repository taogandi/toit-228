import type { NextRequest } from "next/server";
import { refreshSupabaseSession } from "@/supabase/proxy";

// Next.js 16 calls this file "proxy" (it used to be "middleware").
export async function proxy(request: NextRequest) {
  return refreshSupabaseSession(request);
}

export const config = {
  // Everything except static assets and image files.
  matcher: ["/((?!_next/static|_next/image|.*\\.(?:svg|png|jpg|jpeg|gif|webp|avif|ico|txt|xml|webmanifest)$).*)"],
};
