import { SLUGS_JEUX_DU_CODE, type EtatJeu, type Jeu, type RubriqueJeu } from "@/config/jeux";
import { pool } from "../db/pool";
import { supprimerSiOrpheline } from "../medias/images";
import { reunirJeux, type SaisieJeu } from "./regles";

interface Ligne {
  slug: string; nom: string; accroche: string; accroche_en: string; etat: EtatJeu; ordre: number; couleur: string;
  image_id: number | null; image_alt: string; credit: string; mots_video: string[]; rubriques: RubriqueJeu[];
}

const versJeu = (l: Ligne): Jeu => ({
  slug: l.slug, nom: l.nom, accroche: l.accroche, accrocheEn: l.accroche_en, etat: l.etat, ordre: l.ordre, couleur: l.couleur,
  image: l.image_id ? `/medias/${l.image_id}/` : "", imageAlt: l.image_alt, cadrage: "50% 30%", credit: l.credit,
  motsVideo: l.mots_video, rubriques: l.rubriques,
});

/** Tous les jeux, cachés compris (administration). Base injoignable : les jeux du code. */
export async function tousLesJeux(): Promise<Jeu[]> {
  try {
    const { rows } = await pool().query<Ligne>("SELECT * FROM jeux");
    return reunirJeux(rows.map(versJeu));
  } catch {
    return reunirJeux([]);
  }
}

/** Jeux visibles du public : ouverts d'abord, puis annoncés, chacun dans son ordre. */
export async function jeuxVisibles(): Promise<Jeu[]> {
  const j = await tousLesJeux();
  return [...j.filter((x) => x.etat === "ouvert"), ...j.filter((x) => x.etat === "annonce")];
}

export async function enregistrerJeu(j: SaisieJeu, imageId: number | null): Promise<void> {
  const avant = (await pool().query<{ image_id: number | null }>("SELECT image_id FROM jeux WHERE slug = $1", [j.slug])).rows[0]?.image_id ?? null;
  await pool().query(
    `INSERT INTO jeux (slug, nom, accroche, accroche_en, etat, ordre, couleur, image_id, image_alt, credit, mots_video, rubriques)
     VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12)
     ON CONFLICT (slug) DO UPDATE SET nom=EXCLUDED.nom, accroche=EXCLUDED.accroche, accroche_en=EXCLUDED.accroche_en, etat=EXCLUDED.etat,
       ordre=EXCLUDED.ordre, couleur=EXCLUDED.couleur, image_id=COALESCE(EXCLUDED.image_id, jeux.image_id), image_alt=EXCLUDED.image_alt,
       credit=EXCLUDED.credit, mots_video=EXCLUDED.mots_video, rubriques=EXCLUDED.rubriques, maj_le=now()`,
    [j.slug, j.nom, j.accroche, j.accrocheEn, j.etat, j.ordre, j.couleur, imageId, j.imageAlt, j.credit, j.motsVideo, JSON.stringify(j.rubriques)],
  );
  if (imageId) await supprimerSiOrpheline(avant);
}

/** Supprime un jeu ajouté (avec ses voix) ; pour un jeu du code, rend ses réglages d'origine et garde les voix. */
export async function supprimerJeu(slug: string): Promise<void> {
  const { rows } = await pool().query<{ image_id: number | null }>("DELETE FROM jeux WHERE slug = $1 RETURNING image_id", [slug]);
  await supprimerSiOrpheline(rows[0]?.image_id ?? null);
  if (!SLUGS_JEUX_DU_CODE.includes(slug)) await pool().query("DELETE FROM jeux_votes WHERE jeu = $1", [slug]);
}

/** Une voix par compte ; revoter remplace la voix. Seul un jeu annoncé peut recevoir une voix. */
export async function voterPourJeu(joueurId: number, slug: string): Promise<boolean> {
  if (!(await tousLesJeux()).some((j) => j.slug === slug && j.etat === "annonce")) return false;
  await pool().query(
    "INSERT INTO jeux_votes (joueur_id, jeu) VALUES ($1, $2) ON CONFLICT (joueur_id) DO UPDATE SET jeu = EXCLUDED.jeu, vote_le = now()",
    [joueurId, slug],
  );
  return true;
}

export async function voixDesJeux(joueurId: number | null): Promise<{ parJeu: Record<string, number>; maVoix: string | null }> {
  try {
    const [t, m] = await Promise.all([
      pool().query<{ jeu: string; n: number }>("SELECT jeu, count(*)::int AS n FROM jeux_votes GROUP BY jeu"),
      joueurId ? pool().query<{ jeu: string }>("SELECT jeu FROM jeux_votes WHERE joueur_id = $1", [joueurId]) : null,
    ]);
    return { parJeu: Object.fromEntries(t.rows.map((r) => [r.jeu, r.n])), maVoix: m?.rows[0]?.jeu ?? null };
  } catch {
    return { parJeu: {}, maVoix: null };
  }
}
