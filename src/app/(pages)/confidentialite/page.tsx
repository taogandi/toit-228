import Link from "next/link";
import { StaticPage, staticPageMetadata } from "@/components/static-page";
import { SITE } from "@/lib/config/site";
import { routes } from "@/lib/routes";

export const metadata = staticPageMetadata({
  title: "Confidentialité",
  description: `Quelles données ${SITE.domain} collecte, pourquoi, et comment exercer vos droits.`,
  path: routes.privacy,
});

// PLACEHOLDER TEXT. To be reviewed by the owner (and ideally a lawyer) before launch.
// Facts marked [à compléter] must be filled in: they are not known yet.
export default function PrivacyPage() {
  return (
    <StaticPage
      title="Confidentialité"
      intro="Nous collectons le moins de données possible. Voici lesquelles, et pourquoi."
    >
      <h2>Si vous consultez les annonces</h2>
      <ul>
        <li>Aucun compte n&apos;est nécessaire et nous ne vous demandons aucune information personnelle.</li>
        <li>
          Nous comptons les consultations d&apos;annonces et les clics sur le bouton WhatsApp, à l&apos;aide
          d&apos;un identifiant technique anonymisé. Ces chiffres servent aux statistiques des annonces.
        </li>
        <li>
          Lorsque vous cliquez sur le bouton WhatsApp, la conversation se déroule sur WhatsApp, selon les règles
          de ce service.
        </li>
      </ul>

      <h2>Si vous créez un compte</h2>
      <ul>
        <li>
          <strong>Votre numéro de téléphone</strong>, pour vous connecter avec un code à usage unique.
        </li>
        <li>Vos recherches enregistrées et les notifications associées, si vous utilisez cette fonction.</li>
      </ul>

      <h2>Si vous publiez une annonce</h2>
      <ul>
        <li>Le contenu de l&apos;annonce : description, loyer, photos, vidéo.</li>
        <li>Le numéro WhatsApp de contact, utilisé par le bouton WhatsApp de l&apos;annonce.</li>
        <li>
          <strong>L&apos;emplacement exact du logement n&apos;est jamais publié.</strong> La carte affiche
          seulement une zone approximative d&apos;environ 300 mètres. L&apos;emplacement exact et le repère que
          vous indiquez ne sont visibles que par vous et par notre équipe.
        </li>
      </ul>

      <h2>Partage des données</h2>
      <p>
        Nous ne vendons pas vos données. Elles sont hébergées par nos prestataires techniques (hébergement du
        site, base de données, envoi des codes de connexion) pour le seul fonctionnement du service.
      </p>

      <h2>Conservation</h2>
      <p>Durées de conservation : [à compléter].</p>

      <h2>Vos droits</h2>
      <p>
        Vous pouvez demander l&apos;accès à vos données, leur correction ou leur suppression, ainsi que la
        suppression de votre compte et de vos annonces. Écrivez-nous depuis la page{" "}
        <Link href={routes.contact}>Contact</Link>.
      </p>
      <p>Responsable du traitement : [à compléter].</p>
    </StaticPage>
  );
}
