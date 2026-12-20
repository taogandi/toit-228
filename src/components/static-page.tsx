import type { Metadata } from "next";
import type { ReactNode } from "react";
import { LEGAL_TEXT_REVIEWED } from "@/lib/config/site";

/**
 * Metadata for a static page. While the placeholder texts are not reviewed
 * (LEGAL_TEXT_REVIEWED = false) the pages are kept out of search engines.
 */
export function staticPageMetadata(page: { title: string; description: string; path: string }): Metadata {
  return {
    title: page.title,
    description: page.description,
    alternates: { canonical: page.path },
    openGraph: { title: page.title, description: page.description, url: page.path },
    robots: LEGAL_TEXT_REVIEWED ? undefined : { index: false, follow: true },
  };
}

/** Shown on every placeholder text until it has been reviewed. */
function DraftNotice() {
  if (LEGAL_TEXT_REVIEWED) return null;
  return (
    <p
      role="note"
      className="mt-4 rounded-lg border border-amber-300 bg-amber-50 px-4 py-3 text-sm font-medium text-amber-950"
    >
      Texte provisoire : cette page doit être relue et validée avant la mise en ligne du site.
    </p>
  );
}

export function StaticPage({ title, intro, children }: { title: string; intro?: string; children: ReactNode }) {
  return (
    <article className="mx-auto max-w-2xl px-4 py-8 sm:py-12">
      <h1 className="text-3xl font-extrabold tracking-tight">{title}</h1>
      {intro ? <p className="mt-3 text-lg leading-relaxed text-muted">{intro}</p> : null}
      <DraftNotice />
      <div className="prose-page">{children}</div>
    </article>
  );
}
