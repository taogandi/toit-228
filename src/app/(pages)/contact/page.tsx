import { StaticPage, staticPageMetadata } from "@/components/static-page";
import { env } from "@/env";
import { SITE } from "@/lib/config/site";
import { formatPhone, normalizePhone } from "@/lib/phone";
import { routes } from "@/lib/routes";
import { buildWhatsAppUrl } from "@/lib/whatsapp";

export const metadata = staticPageMetadata({
  title: "Contact",
  description: `Contacter l'équipe de ${SITE.domain} : une question, un problème avec une annonce, un partenariat.`,
  path: routes.contact,
});

// Contact details come from the environment (NEXT_PUBLIC_CONTACT_EMAIL,
// NEXT_PUBLIC_CONTACT_WHATSAPP) so nothing is invented here.
export default function ContactPage() {
  const whatsapp = env.contactWhatsapp ? normalizePhone(env.contactWhatsapp) : null;
  const email = env.contactEmail;

  return (
    <StaticPage title="Contact" intro="Une question, un problème avec une annonce, une suggestion ? Écrivez-nous.">
      <h2>Nous écrire</h2>
      {whatsapp || email ? (
        <ul>
          {whatsapp ? (
            <li>
              WhatsApp : <a href={buildWhatsAppUrl(whatsapp)}>{formatPhone(whatsapp)}</a>
            </li>
          ) : null}
          {email ? (
            <li>
              E-mail : <a href={`mailto:${email}`}>{email}</a>
            </li>
          ) : null}
        </ul>
      ) : (
        <p>Nos coordonnées seront indiquées ici très bientôt.</p>
      )}

      <h2>Signaler une annonce</h2>
      <p>
        Pour signaler une annonce fausse, une tentative d&apos;arnaque ou un logement déjà loué, utilisez le lien
        « Signaler » présent sur l&apos;annonce : c&apos;est le moyen le plus rapide.
      </p>

      <h2>Vous êtes une agence</h2>
      <p>
        Vous gérez plusieurs biens à {SITE.defaultCity.name} et souhaitez les publier sur {SITE.name} ?
        Contactez-nous pour créer le profil de votre agence.
      </p>
    </StaticPage>
  );
}
