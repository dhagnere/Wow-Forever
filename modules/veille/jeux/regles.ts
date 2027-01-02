import { JEUX, type EtatJeu, type Jeu, type RubriqueJeu } from "@/config/jeux";

/** Ce que l'administration enregistre pour un jeu (l'image est envoyée à part). */
export type SaisieJeu = Omit<Jeu, "image" | "cadrage">;

const ETATS: readonly EtatJeu[] = ["cache", "annonce", "ouvert"];
const chemin = (l: string) => /^\/(?!\/)[^\s\\]*$/.test(l);
const adresse = (l: string) => { try { return new URL(l).protocol === "https:"; } catch { return false; } };
export const lienJeuValide = (l: string): boolean => l.length <= 300 && (chemin(l) || adresse(l));

/** Une rubrique par ligne : « Titre | phrase | lien ». */
export function lireRubriques(texte: string): { rubriques: RubriqueJeu[]; erreurs: string[] } {
  const rubriques: RubriqueJeu[] = [];
  const erreurs: string[] = [];
  for (const ligne of texte.split("\n").map((l) => l.trim()).filter(Boolean)) {
    const [titre = "", phrase = "", lien = "", ...trop] = ligne.split("|").map((m) => m.trim());
    if (!titre || trop.length || !lienJeuValide(lien)) erreurs.push(`Rubrique illisible : « ${ligne.slice(0, 80)} ». Attendu : Titre | phrase | lien.`);
    else rubriques.push({ titre: titre.slice(0, 60), texte: phrase.slice(0, 200), lien });
  }
  if (rubriques.length > 12) erreurs.push("Douze rubriques au plus.");
  return { rubriques, erreurs };
}

export function verifierJeu(j: SaisieJeu, aUneImage: boolean): string[] {
  const e: string[] = [];
  if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(j.slug) || j.slug.length > 60) e.push("Adresse : minuscules, chiffres et tirets seulement.");
  if (!j.nom || j.nom.length > 60) e.push("Nom du jeu : de 1 à 60 caractères.");
  if (j.accroche.length > 200 || j.accrocheEn.length > 200) e.push("Accroche : 200 caractères au plus.");
  if (!ETATS.includes(j.etat)) e.push("État inconnu.");
  if (!/^#[0-9a-f]{6}$/.test(j.couleur)) e.push("Couleur : six chiffres hexadécimaux, par exemple #8fb4ff.");
  if (!Number.isInteger(j.ordre) || j.ordre < 0 || j.ordre > 9999) e.push("Ordre : un nombre entier de 0 à 9999.");
  if (j.etat !== "cache") {
    if (!j.accroche) e.push("Une porte visible a besoin d'une accroche.");
    if (!aUneImage) e.push("Une porte visible a besoin d'une image.");
    if (!j.credit) e.push("Une porte visible a besoin de la mention des droits de l'image.");
  }
  return e;
}

/** Jeux du code et jeux de la base réunis : la base l'emporte à slug égal, sans pouvoir effacer une image par défaut. */
export function reunirJeux(base: Jeu[]): Jeu[] {
  const parSlug = new Map<string, Jeu>(JEUX.map((j) => [j.slug, j]));
  for (const b of base) {
    const d = parSlug.get(b.slug);
    parSlug.set(b.slug, d && !b.image ? { ...b, image: d.image, cadrage: d.cadrage } : b);
  }
  return [...parSlug.values()].sort((a, b) => a.ordre - b.ordre || a.nom.localeCompare(b.nom, "fr"));
}

/** Jeu d'une vidéo d'après son titre ; null quand aucun mot ne correspond. Un mot court doit être entier (« PoE »). */
export function jeuDeVideo(titre: string, jeux: readonly Jeu[]): Jeu | null {
  return jeux.find((j) => j.motsVideo.some((m) => {
    const mot = m.trim().replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
    return !!mot && new RegExp(`(^|[^\\p{L}\\p{N}])${mot}($|[^\\p{L}\\p{N}])`, "iu").test(titre);
  })) ?? null;
}
