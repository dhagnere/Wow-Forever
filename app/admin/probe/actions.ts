"use server";

import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";
import { declinerGuideProbe, deposerGuideProbe, lireGuideProbe, majGuideProbe, parcoursProbePublies, publierGuideProbe, type LigneProbe, type PorteeProbe } from "@/modules/veille";
import { exigerAdmin } from "@/lib/admin";
import { corrigerGuide, guideDepuisRoute, lireChaineTrace, porteeConseillee, sourceRoute, verifierGuide, versParcoursReleves, type GuideProbe, type Verification } from "@/lib/probe";
import { cheminAnglais } from "@/lib/anglais";

const PAGE = "/admin/probe/";
const PORTEES: PorteeProbe[] = ["classe", "race", "faction"];
const portee = (v: FormDataEntryValue | null): PorteeProbe | null => (PORTEES.includes(String(v) as PorteeProbe) ? (String(v) as PorteeProbe) : null);

/** Route collée depuis TaverneTrace (/trace site, format TTG1) : lue, analysée, vérifiée, rangée « à valider ». Rien n'est publié à ce stade. */
export async function importerRoute(f: FormData): Promise<void> {
  await exigerAdmin();
  let id: number;
  try {
    const g = guideDepuisRoute(lireChaineTrace(String(f.get("route") ?? "")));
    const p = porteeConseillee(g);
    id = await deposerGuideProbe({
      personnage: g.personnage, race: g.race, classe: g.classe, faction: g.faction, partie: g.partie,
      portee: p, guide: g, verification: verifierGuide(g, p, await parcoursProbePublies()),
    });
  } catch (e) {
    redirect(`${PAGE}?erreur=${encodeURIComponent(e instanceof Error ? e.message : "Route illisible.")}`);
  }
  revalidatePath(PAGE);
  redirect(`${PAGE}?ok=${id}#guide-${id}`);
}

/** Parcours des autres guides publiés (sans ceux de ce guide, s'il a déjà été publié puis retiré). */
async function autresPublies(ligne: LigneProbe) {
  return (await parcoursProbePublies()).filter((r) => !ligne.releves.some((x) => x.race === r.race && x.lieu === r.lieu && x.source === r.source));
}

/** Pages du guide à rafraîchir après une publication ou un retrait, en français et en anglais. */
function rafraichir(v: Verification) {
  for (const page of v.pages) {
    const fr = `/guides/parcours/${page.race}/${page.classe}/`;
    revalidatePath(fr);
    const en = cheminAnglais(fr);
    if (en) revalidatePath(en);
  }
}

/**
 * Publication : nouvelle vérification avec la portée choisie et les autres guides déjà publiés. Un guide qui rendrait un
 * parcours injouable n'est pas publié.
 */
export async function publier(f: FormData): Promise<void> {
  await exigerAdmin();
  const id = Number(f.get("id"));
  const p = portee(f.get("portee"));
  const ligne = Number.isInteger(id) ? await lireGuideProbe(id) : null;
  if (!ligne || !p) redirect(`${PAGE}?erreur=${encodeURIComponent("Guide introuvable.")}`);
  const g = ligne.guide as GuideProbe;
  const v = verifierGuide(g, p, await autresPublies(ligne));
  if (!v.ok) {
    // la portée choisie est gardée : les correctifs proposés sont recalculés pour elle
    await majGuideProbe(id, { portee: p, verification: v });
    revalidatePath(PAGE);
    redirect(`${PAGE}?erreur=${encodeURIComponent(`Publication refusée : ${v.problemes[0]} Des correctifs sont proposés sous le guide.`)}#guide-${id}`);
  }
  const source = g.route ? sourceRoute(g, id) : `EternalProbe, ${g.personnage || "personnage inconnu"}, guide n° ${id}`;
  await publierGuideProbe(id, p, v, versParcoursReleves(g, p, source));
  rafraichir(v);
  revalidatePath(PAGE);
  redirect(`${PAGE}?publie=${id}#guide-${id}`);
}

/**
 * « Appliquer les correctifs » : les quêtes qui cassent l'ordre sont retirées du parcours relevé (le guide les replace
 * lui-même), le guide et sa vérification sont enregistrés. Rien n'est publié : le bouton « Publier » reste à cliquer.
 */
export async function corriger(f: FormData): Promise<void> {
  await exigerAdmin();
  const id = Number(f.get("id"));
  const ligne = Number.isInteger(id) ? await lireGuideProbe(id) : null;
  if (!ligne || (ligne.etat !== "a_valider" && ligne.etat !== "retire")) redirect(`${PAGE}?erreur=${encodeURIComponent("Guide introuvable ou déjà publié.")}`);
  const g = ligne.guide as GuideProbe;
  const c = corrigerGuide(g, ligne.portee, await autresPublies(ligne));
  if (!c.correctifs.length) {
    redirect(`${PAGE}?erreur=${encodeURIComponent(`Aucun correctif automatique possible : ${c.verification.problemes[0] ?? "rien à corriger."}`)}#guide-${id}`);
  }
  const guide: GuideProbe = { ...c.guide, zonesOrigine: g.zonesOrigine ?? g.zones, correctifs: [...(g.correctifs ?? []), ...c.correctifs] };
  await majGuideProbe(id, { guide, verification: c.verification });
  revalidatePath(PAGE);
  redirect(`${PAGE}?corrige=${id}#guide-${id}`);
}

/** Annule tous les correctifs : l'ordre joué revient tel que reçu, revérifié. */
export async function annulerCorrectifs(f: FormData): Promise<void> {
  await exigerAdmin();
  const id = Number(f.get("id"));
  const ligne = Number.isInteger(id) ? await lireGuideProbe(id) : null;
  const g = ligne?.guide as GuideProbe | undefined;
  if (!ligne || !g?.zonesOrigine) redirect(`${PAGE}#guide-${id}`);
  const guide: GuideProbe = { ...g, zones: g.zonesOrigine, zonesOrigine: undefined, correctifs: undefined };
  await majGuideProbe(id, { guide, verification: verifierGuide(guide, ligne.portee, await autresPublies(ligne)) });
  revalidatePath(PAGE);
  redirect(`${PAGE}#guide-${id}`);
}

export async function ecarter(f: FormData): Promise<void> {
  await exigerAdmin();
  const id = Number(f.get("id"));
  if (Number.isInteger(id)) await declinerGuideProbe(id, "ecarte");
  revalidatePath(PAGE);
  redirect(PAGE);
}

/** Retire un guide publié : les pages reviennent à l'ordre d'avant. Il reste dans l'historique, republiable. */
export async function retirer(f: FormData): Promise<void> {
  await exigerAdmin();
  const id = Number(f.get("id"));
  const ligne = Number.isInteger(id) ? await lireGuideProbe(id) : null;
  if (ligne && (await declinerGuideProbe(id, "retire"))) rafraichir(ligne.verification as Verification);
  revalidatePath(PAGE);
  redirect(`${PAGE}#guide-${id}`);
}
