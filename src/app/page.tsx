import type { Metadata } from "next";
import Link from "next/link";
import { SITE } from "@/lib/config/site";
import { routes } from "@/lib/routes";

export const metadata: Metadata = {
  alternates: { canonical: routes.home },
  openGraph: { url: routes.home },
};

const steps = [
  {
    title: "Cherchez",
    text: "Par quartier, par prix et par type de logement, sur la liste ou sur la carte. Aucun compte n'est nécessaire.",
  },
  {
    title: "Contactez sur WhatsApp",
    text: "Un bouton WhatsApp sur chaque annonce vous met en contact direct avec le propriétaire ou l'agence.",
  },
  {
    title: "Visitez",
    text: "Convenez d'une visite et vérifiez le logement sur place avant tout paiement.",
  },
];

// Milestone 1 shell. The search box, popular neighbourhoods and latest
// listings arrive with milestone 2 (public browsing).
export default function HomePage() {
  return (
    <div className="mx-auto max-w-5xl px-4">
      <section className="py-10 sm:py-16">
        <h1 className="max-w-2xl text-4xl font-extrabold tracking-tight sm:text-5xl">
          Trouvez votre logement à {SITE.defaultCity.name}
        </h1>
        <p className="mt-4 max-w-2xl text-lg leading-relaxed text-muted">
          Chambres, studios, appartements et villas à louer. Cherchez par quartier et par prix, puis contactez
          directement le propriétaire ou l&apos;agence sur WhatsApp.
        </p>
        <p
          role="status"
          className="mt-6 inline-block rounded-lg border border-line bg-brand-soft px-4 py-3 text-sm font-medium text-brand-strong"
        >
          Le site est en cours de construction. Les annonces arrivent bientôt.
        </p>
      </section>

      <section aria-labelledby="comment-ca-marche" className="border-t border-line py-10">
        <h2 id="comment-ca-marche" className="text-2xl font-bold tracking-tight">
          Comment ça marche
        </h2>
        <ol className="mt-6 grid gap-4 sm:grid-cols-3">
          {steps.map((step, index) => (
            <li key={step.title} className="rounded-xl border border-line bg-white p-5">
              <span
                aria-hidden="true"
                className="flex h-9 w-9 items-center justify-center rounded-full bg-brand text-base font-bold text-white"
              >
                {index + 1}
              </span>
              <h3 className="mt-3 text-lg font-semibold">{step.title}</h3>
              <p className="mt-1 leading-relaxed text-muted">{step.text}</p>
            </li>
          ))}
        </ol>
        <p className="mt-6">
          <Link
            href={routes.about}
            className="inline-flex min-h-11 items-center font-semibold text-brand-strong underline underline-offset-2"
          >
            En savoir plus sur le fonctionnement du site
          </Link>
        </p>
      </section>
    </div>
  );
}
