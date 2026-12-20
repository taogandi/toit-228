import Link from "next/link";
import { routes } from "@/lib/routes";
import { Logo } from "./logo";

// Later milestones add: Annonces, Publier une annonce, Connexion.
const navigation = [
  { href: routes.about, label: "Comment ça marche" },
  { href: routes.contact, label: "Contact" },
];

export function SiteHeader() {
  return (
    <header className="border-b border-line bg-white">
      <div className="mx-auto flex min-h-14 max-w-5xl flex-wrap items-center justify-between gap-x-1 px-3 sm:px-4">
        <Link href={routes.home} aria-label="toit228, retour à l'accueil" className="inline-flex min-h-11 items-center">
          <Logo />
        </Link>
        <nav aria-label="Navigation principale">
          <ul className="flex items-center text-sm font-medium">
            {navigation.map((item) => (
              <li key={item.href}>
                <Link
                  href={item.href}
                  className="inline-flex min-h-11 items-center whitespace-nowrap rounded-lg px-2 text-muted hover:bg-surface hover:text-ink sm:px-3"
                >
                  {item.label}
                </Link>
              </li>
            ))}
          </ul>
        </nav>
      </div>
    </header>
  );
}
