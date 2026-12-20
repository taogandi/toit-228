import Link from "next/link";
import { StaticPage, staticPageMetadata } from "@/components/static-page";
import { SITE } from "@/lib/config/site";
import { routes } from "@/lib/routes";

export const metadata = staticPageMetadata({
  title: "Comment ça marche",
  description:
    "toit228 réunit des annonces de location à Lomé. Cherchez par quartier et par prix, puis contactez directement le propriétaire ou l'agence sur WhatsApp.",
  path: routes.about,
});

export default function AboutPage() {
  return (
    <StaticPage
      title="Comment ça marche"
      intro={`${SITE.name} réunit des annonces de location à ${SITE.defaultCity.name} et vous met en contact direct avec le propriétaire ou l'agence sur WhatsApp.`}
    >
      <h2>Vous cherchez un logement</h2>
      <ul>
        <li>
          <strong>Aucun compte n&apos;est nécessaire</strong> pour consulter les annonces, chercher et contacter.
        </li>
        <li>Cherchez par quartier, par prix, par type de logement, sur la liste ou sur la carte.</li>
        <li>
          Sur chaque annonce, le bouton <strong>WhatsApp</strong> ouvre une conversation avec le propriétaire ou
          l&apos;agence. Il n&apos;y a pas de messagerie sur le site.
        </li>
        <li>
          Si vous le souhaitez, connectez-vous avec votre numéro de téléphone pour enregistrer une recherche et
          être prévenu des nouvelles annonces qui correspondent.
        </li>
      </ul>

      <h2>Vous louez un bien</h2>
      <ul>
        <li>Propriétaires et agences se connectent avec un numéro de téléphone et un code à usage unique.</li>
        <li>Ajoutez le type de bien, le quartier, le loyer, des photos et les détails du logement.</li>
        <li>
          <strong>Chaque annonce est vérifiée</strong> par notre équipe avant d&apos;être publiée.
        </li>
        <li>La publication d&apos;annonces est gratuite pendant la première année.</li>
      </ul>

      <h2>Une position approximative sur la carte</h2>
      <p>
        Pour protéger les propriétaires et les occupants, la carte n&apos;affiche jamais l&apos;adresse exacte
        d&apos;un logement, seulement une zone d&apos;environ 300 mètres. L&apos;emplacement précis vous est
        communiqué par le propriétaire ou l&apos;agence au moment de la visite.
      </p>

      <h2>Restez prudent</h2>
      <ul>
        <li>Visitez toujours le logement avant de payer une avance, une caution ou une commission.</li>
        <li>Ne versez jamais d&apos;argent à distance à une personne que vous n&apos;avez pas rencontrée.</li>
        <li>
          Une annonce vous paraît fausse ou le logement est déjà loué ? Utilisez le lien « Signaler » de
          l&apos;annonce : notre équipe la vérifiera.
        </li>
      </ul>

      <h2>Une question ?</h2>
      <p>
        Écrivez-nous depuis la page <Link href={routes.contact}>Contact</Link>.
      </p>
    </StaticPage>
  );
}
