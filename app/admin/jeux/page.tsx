import type { Metadata } from "next";
import { tousLesJeux, voixDesJeux } from "@/modules/veille";
import { SLUGS_JEUX_DU_CODE } from "@/config/jeux";
import { exigerAdmin } from "@/lib/admin";
import { supprimer } from "./actions";
import { FormulaireJeu } from "./FormulaireJeu";

export const dynamic = "force-dynamic";
export const metadata: Metadata = { title: "Jeux" };

const ETATS = { cache: "cachée", annonce: "fermée, au vote", ouvert: "ouverte" } as const;

export default async function AdminJeux() {
  await exigerAdmin();
  const [jeux, voix] = await Promise.all([tousLesJeux(), voixDesJeux(null)]);
  return (
    <div style={{ maxWidth: 980 }}>
      <h1 style={{ marginTop: 0 }}>Les jeux de la Taverne</h1>
      <p className="doux">
        Chaque jeu a sa porte sur l&apos;accueil et sa salle. Un jeu ajouté ici reçoit une salle toute prête : image, rubriques, vidéos de la chaîne et
        articles rangés sous ce jeu. Gardez-le « fermé » tant que son premier guide n&apos;est pas prêt : les joueurs peuvent voter pour lui.
      </p>
      <div className="lettres-compte">
        {jeux.map((j) => (
          <details key={j.slug} className="encadre">
            <summary><strong>{j.nom}</strong> <span className="doux">porte {ETATS[j.etat]}{j.etat === "annonce" ? `, ${voix.parJeu[j.slug] ?? 0} voix` : ""}</span></summary>
            <div style={{ marginTop: 18 }}><FormulaireJeu jeu={j} /></div>
            <form action={supprimer} style={{ marginTop: 18 }}>
              <input type="hidden" name="slug" value={j.slug} />
              <button type="submit" className="btn btn-danger">{SLUGS_JEUX_DU_CODE.includes(j.slug) ? "Revenir aux réglages d'origine" : "Supprimer ce jeu et ses voix"}</button>
            </form>
          </details>
        ))}
      </div>
      <h2 style={{ marginTop: 40 }}>Ajouter un jeu</h2>
      <FormulaireJeu />
    </div>
  );
}
