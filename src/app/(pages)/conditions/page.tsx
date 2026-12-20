import Link from "next/link";
import { StaticPage, staticPageMetadata } from "@/components/static-page";
import { SITE } from "@/lib/config/site";
import { routes } from "@/lib/routes";

export const metadata = staticPageMetadata({
  title: "Conditions d'utilisation",
  description: `Les règles d'utilisation de ${SITE.domain} pour les personnes qui cherchent un logement et pour celles qui publient des annonces.`,
  path: routes.terms,
});

// PLACEHOLDER TEXT. To be reviewed by the owner (and ideally a lawyer) before launch.
// Facts marked [à compléter] must be filled in: they are not known yet.
export default function TermsPage() {
  return (
    <StaticPage
      title="Conditions d'utilisation"
      intro={`En utilisant ${SITE.domain}, vous acceptez les règles ci-dessous.`}
    >
      <h2>1. Le service</h2>
      <p>
        {SITE.domain} est un site d&apos;annonces de location à {SITE.defaultCity.name}. Il met en relation des
        personnes qui cherchent un logement avec des propriétaires et des agences. Le site n&apos;est pas partie
        aux contrats de location et n&apos;encaisse aucun loyer, avance, caution ou commission.
      </p>
      <p>Éditeur du site : [à compléter].</p>

      <h2>2. Consulter les annonces</h2>
      <p>
        La consultation des annonces et la prise de contact sur WhatsApp sont libres et gratuites, sans création
        de compte.
      </p>

      <h2>3. Publier une annonce</h2>
      <ul>
        <li>Vous devez être le propriétaire du bien ou être autorisé à le proposer à la location.</li>
        <li>
          Les informations doivent être exactes et à jour : loyer, avance, caution, frais d&apos;agence, photos
          du logement réel.
        </li>
        <li>Chaque annonce est vérifiée avant publication et peut être refusée, modifiée ou retirée.</li>
        <li>Lorsque le bien est loué, vous devez l&apos;indiquer sur votre annonce.</li>
      </ul>

      <h2>4. Contenus interdits</h2>
      <p>
        Sont interdites les annonces fausses ou trompeuses, les demandes de paiement avant visite, les contenus
        illégaux, discriminatoires ou portant atteinte aux droits d&apos;autrui. Les comptes concernés peuvent
        être suspendus.
      </p>

      <h2>5. Responsabilité</h2>
      <p>
        Les annonces sont publiées sous la responsabilité de leurs auteurs. Malgré la vérification effectuée,
        {" "}
        {SITE.domain} ne peut garantir l&apos;exactitude de chaque annonce. Visitez toujours le logement avant
        tout paiement.
      </p>

      <h2>6. Signalement</h2>
      <p>
        Toute annonce peut être signalée avec le lien « Signaler ». Les signalements sont examinés par notre
        équipe.
      </p>

      <h2>7. Données personnelles</h2>
      <p>
        Le traitement de vos données est décrit dans la page{" "}
        <Link href={routes.privacy}>Confidentialité</Link>.
      </p>

      <h2>8. Modification des conditions</h2>
      <p>Ces conditions peuvent évoluer. La version en vigueur est celle publiée sur cette page.</p>

      <h2>9. Contact</h2>
      <p>
        Pour toute question, consultez la page <Link href={routes.contact}>Contact</Link>.
      </p>
    </StaticPage>
  );
}
