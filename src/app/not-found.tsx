import type { Metadata } from "next";
import Link from "next/link";
import { routes } from "@/lib/routes";

export const metadata: Metadata = {
  title: "Page introuvable",
  robots: { index: false },
};

export default function NotFound() {
  return (
    <div className="mx-auto max-w-2xl px-4 py-16 text-center">
      <h1 className="text-3xl font-extrabold tracking-tight">Page introuvable</h1>
      <p className="mt-3 text-lg text-muted">
        Cette page n&apos;existe pas ou n&apos;est plus disponible. L&apos;annonce a peut-être été retirée.
      </p>
      <p className="mt-6">
        <Link
          href={routes.home}
          className="inline-flex min-h-12 items-center rounded-lg bg-brand px-5 font-semibold text-white hover:bg-brand-strong"
        >
          Retour à l&apos;accueil
        </Link>
      </p>
    </div>
  );
}
