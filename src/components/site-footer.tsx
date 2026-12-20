import Link from "next/link";
import { SITE } from "@/lib/config/site";
import { routes } from "@/lib/routes";

const links = [
  { href: routes.about, label: "Comment ça marche" },
  { href: routes.terms, label: "Conditions d'utilisation" },
  { href: routes.privacy, label: "Confidentialité" },
  { href: routes.contact, label: "Contact" },
];

export function SiteFooter() {
  return (
    <footer className="mt-12 border-t border-line bg-surface">
      <div className="mx-auto max-w-5xl px-4 py-8">
        <nav aria-label="Liens de pied de page">
          <ul className="flex flex-col gap-1 text-sm sm:flex-row sm:flex-wrap sm:gap-x-4">
            {links.map((link) => (
              <li key={link.href}>
                <Link
                  href={link.href}
                  className="inline-flex min-h-11 items-center text-muted underline-offset-2 hover:text-ink hover:underline"
                >
                  {link.label}
                </Link>
              </li>
            ))}
          </ul>
        </nav>
        <p className="mt-4 text-sm text-muted">
          {SITE.name} · Locations à {SITE.defaultCity.name}, Togo. Contact direct sur WhatsApp.
        </p>
      </div>
    </footer>
  );
}
