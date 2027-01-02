import { ACTE_1_POE2 } from "@/content/poe2";
import { lienGuideEn, nomClasseEn, nomRaceEn } from "@/lib/anglais";
import { libelleGuide } from "@/lib/guide";

export interface Reprise { jeu: string; nom: string; lien: string; bilan: string; /** Part faite, de 0 à 100 ; null quand le total dépend du personnage. */ part: number | null }

/** Une progression enregistrée, prête à afficher : nom, lien et bilan, dans la langue de la page. */
export function decrireProgression(cle: string, faites: number, langue: "fr" | "en" = "fr"): Reprise {
  const [famille, a, b] = cle.split(":");
  const en = langue === "en";
  const s = faites > 1 ? "s" : "";
  if (famille === "poe2") {
    const total = ACTE_1_POE2.length;
    return {
      jeu: "path-of-exile-2", nom: en ? `Path of Exile 2 · ${a.replace("acte-", "act ")}` : libelleGuide(cle).nom, lien: en ? "/en/games/path-of-exile-2/#campagne" : libelleGuide(cle).lien,
      bilan: en ? `${faites} of ${total} steps done` : `${faites} étape${s} sur ${total}`, part: Math.min(100, Math.round((faites / total) * 100)),
    };
  }
  return {
    jeu: "wow-forever", nom: en ? `Leveling guide 1-60 · ${nomRaceEn(a)} ${nomClasseEn(b)}` : libelleGuide(cle).nom, lien: en ? lienGuideEn(a, b) : libelleGuide(cle).lien,
    bilan: en ? `${faites} quest${faites === 1 ? "" : "s"} done` : `${faites} quête${s} faite${s}`, part: null,
  };
}
