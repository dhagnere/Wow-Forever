import { CARTES_JEU } from "@/content/cartes-jeu";
import { QUETES_FOREVER } from "@/content/ajouts-forever";
import { PARCOURS_RELEVES, type ParcoursReleve } from "@/content/parcours-releves";
import { CLASSE_JEU, RACE_JEU } from "./jeu";
import { combinaisons, guidePour, nomRace, ordreDuGuide, raceGuide, RACES_GUIDE, type RaceGuide } from "./guide";
import { nomLieu } from "./quetes";

/**
 * Routes à valider (/admin/probe) : le texte que donne TaverneTrace (bouton « Site » de la fenêtre « Mes routes », ou
 * /trace site en jeu, format TTG1), lu, converti en parcours relevés (même format que content/parcours-releves.ts) et
 * vérifié avant publication. Ce sont ces routes qui alimentent les pages du guide de 1 à 60 ; l'ancien code d'EternalProbe
 * (« EP1: ») n'est plus importé depuis le 04/12/2026. Fonctions pures : la base est dans modules/veille/probe.
 */

// ——— Lecture de la route ———

export interface EtapeTrace { n: number; action: "prendre" | "faire" | "rendre" | "niveau"; id: number; carte: number | null; x: number | null; y: number | null }
export interface RouteTrace {
  route: string;
  raceFichier: string;
  classeFichier: string;
  faction: string;
  niveaux: [number, number] | null;
  debut: number | null;
  nom: string;
  quetes: Map<number, string>;
  etapes: EtapeTrace[];
  /** Routes assemblées quand une chaîne a été collée d'un coup (départ, puis suites), dans l'ordre joué. */
  morceaux?: { route: string; nom: string; niveaux: [number, number] | null }[];
}

export const TAILLE_MAX_ROUTE = 2_000_000;

const nombre = (s: string | undefined) => (s !== undefined && s !== "nil" && s !== "" && Number.isFinite(Number(s)) ? Number(s) : null);
const ACTIONS = new Set(["prendre", "faire", "rendre", "niveau"]);

/** Lit le texte de /trace site. Lève une erreur au message lisible (texte coupé, autre texte collé…). */
export function lireRouteTrace(texte: string): RouteTrace {
  const lignes = texte.replace(/\r/g, "").split("\n").map((l) => l.trim()).filter(Boolean);
  if (!lignes.length) throw new Error("Aucune route collée.");
  if (texte.length > TAILLE_MAX_ROUTE) throw new Error("Route trop longue : exportez-la en plusieurs morceaux.");
  if (lignes[0] !== "TTG1") throw new Error("Ce n'est pas une route de TaverneTrace : le texte doit commencer par « TTG1 » (bouton « Site » de la fenêtre « Mes routes », ou /trace site en jeu).");
  const fin = lignes[lignes.length - 1].match(/^fin\|(\d+)$/);
  if (!fin || Number(fin[1]) !== lignes.length) throw new Error("Route incomplète : elle a été coupée au collage. Recopiez-la en entier (Ctrl+A puis Ctrl+C dans la fenêtre du jeu).");
  const r: RouteTrace = { route: "", raceFichier: "", classeFichier: "", faction: "", niveaux: null, debut: null, nom: "", quetes: new Map(), etapes: [] };
  for (const l of lignes.slice(1, -1)) {
    const p = l.split("|");
    if (p[0] === "r") {
      r.route = p[1] ?? ""; r.raceFichier = p[2] ?? ""; r.classeFichier = p[3] ?? ""; r.faction = p[4] ?? "";
      const a = nombre(p[5]), b = nombre(p[6]);
      if (a !== null || b !== null) r.niveaux = [a ?? b ?? 1, b ?? a ?? 1];
      r.debut = nombre(p[7]); r.nom = p.slice(8).join("|");
    } else if (p[0] === "q") {
      const id = nombre(p[1]);
      if (id !== null && p[2]) r.quetes.set(id, p.slice(2).join("|"));
    } else if (p[0] === "e") {
      const n = nombre(p[1]), id = nombre(p[3]);
      if (n === null || id === null || !ACTIONS.has(p[2])) throw new Error(`Étape illisible : « ${l.slice(0, 60)} ».`);
      r.etapes.push({ n, action: p[2] as EtapeTrace["action"], id, carte: nombre(p[4]), x: nombre(p[5]), y: nombre(p[6]) });
    }
  }
  if (!r.route) throw new Error("Route sans identifiant : mettez TaverneTrace à jour (1.6.0 ou plus).");
  return r;
}

/**
 * Une route ou une chaîne de routes (bouton « Site » de TaverneTrace : un bloc TTG1 par route, départ puis suites).
 * Les routes d'une chaîne sont rangées dans l'ordre joué et assemblées en une seule : la vérification porte sur le
 * parcours entier (une quête prise dans une route et rendue dans la suivante n'est plus une erreur).
 */
export function lireChaineTrace(texte: string): RouteTrace {
  if (texte.length > TAILLE_MAX_ROUTE) throw new Error("Route trop longue : exportez-la en plusieurs morceaux.");
  const lignes = texte.replace(/\r/g, "").split("\n");
  const blocs: string[][] = [];
  for (const l of lignes) {
    if (l.trim() === "TTG1") blocs.push([]);
    if (blocs.length) blocs[blocs.length - 1].push(l);
    else if (l.trim()) blocs.push([l]); // texte avant le premier TTG1 : lireRouteTrace dira ce qui ne va pas
  }
  if (blocs.length <= 1) return lireRouteTrace(texte);
  const routes = blocs.map((b, i) => {
    try { return lireRouteTrace(b.join("\n")); }
    catch (e) { throw new Error(`Route ${i + 1} sur ${blocs.length} : ${e instanceof Error ? e.message : "illisible"}`); }
  });
  const uniques = [...new Map(routes.map((r) => [r.route, r])).values()]
    .sort((a, b) => (a.debut ?? 0) - (b.debut ?? 0) || (a.niveaux?.[0] ?? 0) - (b.niveaux?.[0] ?? 0));
  const [p] = uniques;
  const autre = uniques.find((r) => r.raceFichier !== p.raceFichier || r.classeFichier !== p.classeFichier);
  if (autre) throw new Error(`Ces routes ne sont pas du même personnage : « ${p.nom} » et « ${autre.nom} ». Collez une chaîne à la fois.`);
  const quetes = new Map<number, string>();
  const etapes: EtapeTrace[] = [];
  for (const r of uniques) {
    for (const [id, t] of r.quetes) if (!quetes.has(id)) quetes.set(id, t);
    for (const e of r.etapes) etapes.push({ ...e, n: etapes.length + 1 });
  }
  const bas = Math.min(...uniques.map((r) => r.niveaux?.[0] ?? Infinity));
  const haut = Math.max(...uniques.map((r) => r.niveaux?.[1] ?? -Infinity));
  const niveaux: [number, number] | null = Number.isFinite(bas) && Number.isFinite(haut) ? [bas, haut] : null;
  // « Nain Paladin · Dun Morogh · 1-6 · départ » → « Nain Paladin · chaîne de 3 routes · 1-12 »
  const qui = p.nom.split(" · ")[0] || p.nom;
  return {
    route: uniques.map((r) => r.route).join("+"),
    raceFichier: p.raceFichier, classeFichier: p.classeFichier, faction: p.faction,
    niveaux, debut: p.debut,
    nom: `${qui} · chaîne de ${uniques.length} routes${niveaux ? ` · ${niveaux[0]}-${niveaux[1]}` : ""}`,
    quetes, etapes,
    morceaux: uniques.map((r) => ({ route: r.route, nom: r.nom, niveaux: r.niveaux })),
  };
}

// ——— Conversion en parcours ———

const LIEU_PAR_CARTE = new Map(Object.entries(CARTES_JEU).filter(([, c]) => c.type === "zone").map(([lieu, c]) => [c.id, lieu]));
const RACE_PAR_FICHIER = new Map(Object.entries(RACE_JEU).filter(([, f]) => f).map(([slug, f]) => [f as string, slug]));
const CLASSE_PAR_FICHIER = new Map(Object.entries(CLASSE_JEU).map(([slug, f]) => [f, slug]));
const FOREVER_PAR_TITRE = new Map(QUETES_FOREVER.map((q) => [q.titre.toLowerCase(), q.id]));

export type Portee = "classe" | "race" | "faction";

export interface PointTrajet { zone: string; lieu: string | null; carte: number | null; x: number; y: number }
export interface TrajetProbe { nom: string; depart: PointTrajet; arrivee: PointTrajet | null; duree: number | null }

export interface GuideProbe {
  /** Nom de la route (TaverneTrace) ou du personnage (anciens codes d'EternalProbe). */
  personnage: string;
  race: string | null;
  raceFichier: string;
  classe: string | null;
  faction: "alliance" | "horde" | null;
  niveaux: [number, number];
  partie: "depart" | "commune" | "complet" | null;
  /** Zones dans l'ordre joué, chacune avec ses étapes « prendre:<id> », « faire:<id> », « rendre:<id> » (ids du guide). */
  zones: { lieu: string; etapes: string[] }[];
  /** Quêtes jouées que le guide ne connaît pas encore (souvent des quêtes propres à Forever) : à saisir dans ajouts-forever. */
  inconnues: { id: number; titre: string; lieu: string | null }[];
  trajets: TrajetProbe[];
  exploits: { nom: string; classement: string; lieu: string | null; x: number; y: number }[];
  evenements: number;
  /** Route de TaverneTrace d'où vient le guide (identifiants joints par « + » pour une chaîne). */
  route?: string;
  /** Routes d'une chaîne collée d'un coup, dans l'ordre joué. */
  morceaux?: { route: string; nom: string; niveaux: [number, number] | null }[];
  /** Correctifs appliqués depuis /admin/probe (« Appliquer les correctifs »), dans l'ordre. */
  correctifs?: Correctif[];
  /** Zones telles que jouées, gardées au premier correctif pour pouvoir l'annuler. */
  zonesOrigine?: { lieu: string; etapes: string[] }[];
}

/** Une quête retirée du parcours relevé d'une zone : le guide la replace lui-même, dans un ordre jouable. */
export interface Correctif { lieu: string; id: number; titre: string; raisons: string[]; etapes: string[] }

/** Convertit une route de TaverneTrace en guide : étapes par zone dans l'ordre joué, quêtes inconnues. */
export function guideDepuisRoute(rt: RouteTrace): GuideProbe {
  let lieu: string | null = null;
  // étapes jouées avant toute carte connue (capitale, carte absente des zones) : rangées dans la première zone relevée
  const enAttente: ["prendre" | "faire" | "rendre", number][] = [];
  let niveauMin = rt.niveaux?.[0] ?? 0, niveauMax = rt.niveaux?.[1] ?? 0;
  const zones: { lieu: string; etapes: string[] }[] = [];
  const parLieu = new Map<string, { lieu: string; etapes: string[] }>();
  const vues = new Set<string>();
  const inconnues = new Map<number, { id: number; titre: string; lieu: string | null }>();

  const idGuide = (idJeu: number, titre: string | undefined) => (titre ? FOREVER_PAR_TITRE.get(titre.toLowerCase()) : undefined) ?? idJeu;
  function etape(action: "prendre" | "faire" | "rendre", idJeu: number) {
    if (!lieu) { enAttente.push([action, idJeu]); return; }
    const titre = rt.quetes.get(idJeu);
    const id = idGuide(idJeu, titre);
    const cle = `${action}:${id}`;
    if (vues.has(cle)) return;
    vues.add(cle);
    let z = parLieu.get(lieu);
    if (!z) { z = { lieu, etapes: [] }; parLieu.set(lieu, z); zones.push(z); }
    z.etapes.push(cle);
    if (titre && !inconnues.has(id)) inconnues.set(id, { id, titre, lieu });
  }

  for (const e of rt.etapes) {
    if (e.carte !== null) {
      lieu = LIEU_PAR_CARTE.get(e.carte) ?? lieu;
      if (lieu && enAttente.length) for (const [a, id] of enAttente.splice(0)) etape(a, id);
    }
    if (e.action === "niveau") {
      niveauMax = Math.max(niveauMax, e.id);
      if (!niveauMin) niveauMin = e.id - 1;
    } else etape(e.action, e.id);
  }

  const race = RACE_PAR_FICHIER.get(rt.raceFichier)
    ?? (rt.raceFichier && rt.faction === "Alliance" ? "skyborne-alliance" : rt.raceFichier && rt.faction === "Horde" ? "skyborne-horde" : null);
  const faction = rt.faction === "Alliance" ? "alliance" : rt.faction === "Horde" ? "horde" : null;
  const classe = CLASSE_PAR_FICHIER.get(rt.classeFichier) ?? null;

  // les quêtes que le guide connaît, pour cette race, ne sont pas « inconnues »
  const r = race ? raceGuide(race) : undefined;
  if (r) {
    const connues = new Set<number>();
    for (const c of combinaisons().filter((x) => x.race.slug === r.slug)) {
      for (const z of guidePour(r, c.classe.slug)) for (const et of z.etapes) connues.add(et.id);
    }
    for (const id of [...inconnues.keys()]) if (connues.has(id)) inconnues.delete(id);
  }

  // partie : zone de départ de la race (seule, ou suivie d'autres zones), sinon partie commune de la faction
  const partie = !r || !zones.length ? null
    : zones[0].lieu !== r.depart ? "commune"
    : zones.every((z) => z.lieu === r.depart) ? "depart" : "complet";

  return {
    personnage: rt.nom || rt.route, race, raceFichier: rt.raceFichier, classe, faction,
    niveaux: [Math.max(1, niveauMin || 1), Math.max(niveauMin || 1, niveauMax || 1)],
    partie, zones, inconnues: [...inconnues.values()], trajets: [], exploits: [], evenements: rt.etapes.length,
    route: rt.route,
    ...(rt.morceaux ? { morceaux: rt.morceaux } : {}),
  };
}

/** Source d'un parcours publié : la route jouée en jeu. */
export const sourceRoute = (g: GuideProbe, id: number) => `TaverneTrace, ${g.personnage || "route sans nom"}, route n° ${id}`;

/** Portée proposée d'office : la zone de départ (ou départ et suite réunis, « complet ») vaut pour toutes les classes de la race, la partie commune pour toute la faction. */
export const porteeConseillee = (g: GuideProbe): Portee => (g.partie === "commune" ? "faction" : "race");

/** Races concernées par une portée. */
export function racesConcernees(g: GuideProbe, portee: Portee): RaceGuide[] {
  const r = g.race ? raceGuide(g.race) : undefined;
  if (!r) return [];
  if (portee !== "faction") return [r];
  return RACES_GUIDE.filter((x) => x.faction === r.faction);
}

/** Parcours relevés (format de content/parcours-releves.ts) tirés d'un guide, pour la portée choisie. */
export function versParcoursReleves(g: GuideProbe, portee: Portee, source: string): ParcoursReleve[] {
  const classe = portee === "classe" ? g.classe : null;
  return racesConcernees(g, portee).flatMap((race) =>
    g.zones.map((z) => ({ race: race.slug, classe, lieu: z.lieu, etapes: z.etapes, source })));
}

// ——— Vérification ———

/** Problème rattaché à une quête d'une zone : c'est ce qu'un correctif sait réparer. */
export interface Defaut { lieu: string; id: number; titre: string; raison: string }

export interface Verification {
  ok: boolean;
  problemes: string[];
  /** Problèmes réparables, quête par quête (absent des vérifications enregistrées avant les correctifs). */
  defauts?: Defaut[];
  /** Étapes reprises par au moins un guide, sur le total des étapes jouées. */
  reconnues: number;
  total: number;
  pages: { race: string; classe: string; titre: string }[];
}

/**
 * Le guide reste-t-il jouable avec ce parcours en tête de zone ? Mêmes règles que tests/parcours-releves.test.ts :
 * prendre, puis faire, puis rendre, et la quête préalable rendue avant. Vérifié pour chaque race et classe concernée.
 */
export function verifierGuide(g: GuideProbe, portee: Portee, autres: ParcoursReleve[] = []): Verification {
  const problemes: string[] = [];
  const defauts: Defaut[] = [];
  if (!g.race) problemes.push("Race du personnage inconnue : la route ne dit pas à quel guide elle s'applique.");
  if (portee === "classe" && !g.classe) problemes.push("Classe du personnage inconnue : choisissez la portée « toute la race ».");
  if (!g.zones.length) problemes.push("Aucune quête prise ni rendue dans cette route.");
  const parcours = [...versParcoursReleves(g, portee, "vérification"), ...autres, ...PARCOURS_RELEVES];
  const races = new Set(racesConcernees(g, portee).map((r) => r.slug));
  const reprises = new Set<string>();
  const pages: Verification["pages"] = [];
  for (const { race, classe } of combinaisons()) {
    if (!races.has(race.slug) || (portee === "classe" && classe.slug !== g.classe)) continue;
    let touche = false;
    for (const z of guidePour(race, classe.slug)) {
      const jouee = g.zones.find((x) => x.lieu === z.lieu);
      if (!jouee) continue;
      touche = true;
      const ordre = ordreDuGuide(z, race, classe.slug, parcours).flatMap((a) => a.actions.map((x) => `${x.a}:${z.etapes[x.q].id}`));
      for (const cle of jouee.etapes) if (ordre.includes(cle)) reprises.add(cle);
      const rang = new Map(ordre.map((c, i) => [c, i]));
      for (const e of z.etapes) {
        const p = rang.get(`prendre:${e.id}`), f = rang.get(`faire:${e.id}`), r = rang.get(`rendre:${e.id}`);
        const avant = e.av ? rang.get(`rendre:${e.av}`) : undefined;
        const ou = `${nomRace(race)} ${classe.nom.toLowerCase()}, ${nomLieu(z.lieu)} : « ${e.t} »`;
        const signaler = (raison: string) => {
          problemes.push(`${ou} ${raison}.`);
          defauts.push({ lieu: z.lieu, id: e.id, titre: e.t, raison });
        };
        if (p !== undefined && f !== undefined && f < p) signaler("se ferait avant d'être prise");
        if (p !== undefined && r !== undefined && r < p) signaler("se rendrait avant d'être prise");
        if (f !== undefined && r !== undefined && r < f) signaler("se rendrait avant d'être faite");
        if (avant !== undefined && p !== undefined && p < avant) signaler("se prendrait avant sa quête préalable");
      }
    }
    if (touche) pages.push({ race: race.slug, classe: classe.slug, titre: `${nomRace(race)} ${classe.nom.toLowerCase()}` });
  }
  const total = g.zones.reduce((s, z) => s + z.etapes.length, 0);
  if (g.race && g.zones.length && !pages.length) problemes.push("Aucun guide ne passe par les zones jouées.");
  const uniques = [...new Map(defauts.map((d) => [`${d.lieu}|${d.id}|${d.raison}`, d])).values()];
  return { ok: problemes.length === 0, problemes: [...new Set(problemes)].slice(0, 30), defauts: uniques, reconnues: reprises.size, total, pages };
}

// ——— Correctifs ———

/**
 * Correctifs proposés avant publication : chaque quête dont l'ordre joué casse un guide (prise après avoir été faite,
 * quête préalable pas encore rendue…) est retirée du parcours relevé de sa zone, toutes étapes comprises ; le guide la
 * replace alors lui-même (planifier), dans un ordre jouable. Le reste de l'ordre joué est gardé. Répété tant qu'un retrait
 * en entraîne un autre (quête suivante d'une quête retirée). Les problèmes sans quête (race inconnue, aucune zone) restent.
 */
export function corrigerGuide(g: GuideProbe, portee: Portee, autres: ParcoursReleve[] = []): { guide: GuideProbe; correctifs: Correctif[]; verification: Verification } {
  let zones = g.zones.map((z) => ({ lieu: z.lieu, etapes: [...z.etapes] }));
  const correctifs: Correctif[] = [];
  let v = verifierGuide(g, portee, autres);
  for (let tour = 0; tour < 20 && !v.ok && v.defauts?.length; tour++) {
    let change = false;
    for (const d of v.defauts) {
      const z = zones.find((x) => x.lieu === d.lieu);
      const retirees = z?.etapes.filter((cle) => Number(cle.split(":")[1]) === d.id) ?? [];
      const deja = correctifs.find((c) => c.lieu === d.lieu && c.id === d.id);
      if (deja) { if (!deja.raisons.includes(d.raison)) deja.raisons.push(d.raison); }
      if (!z || !retirees.length) continue;
      z.etapes = z.etapes.filter((cle) => !retirees.includes(cle));
      if (deja) deja.etapes.push(...retirees);
      else correctifs.push({ lieu: d.lieu, id: d.id, titre: d.titre, raisons: [d.raison], etapes: retirees });
      change = true;
    }
    if (!change) break;
    zones = zones.filter((z) => z.etapes.length);
    v = verifierGuide({ ...g, zones }, portee, autres);
  }
  return { guide: { ...g, zones }, correctifs, verification: v };
}

/** Phrase d'un correctif, pour la page d'administration. */
export const texteCorrectif = (c: Correctif) =>
  `${nomLieu(c.lieu)} : « ${c.titre} » (${c.raisons.join(", ")}) retirée du parcours relevé (${c.etapes.length} étape${c.etapes.length > 1 ? "s" : ""}) ; le guide la replace lui-même dans un ordre jouable.`;

// ——— Comparaison avec l'ordre publié ———

export interface EtapeComparee { cle: string; action: "prendre" | "faire" | "rendre"; titre: string; avant: number | null; apres: number | null }
export interface ComparaisonZone {
  lieu: string;
  /** Guide montré (le premier concerné) : la même zone peut différer d'une classe à l'autre par ses quêtes de classe. */
  page: { race: string; classe: string; titre: string };
  avant: EtapeComparee[];
  apres: EtapeComparee[];
  deplacees: number;
  total: number;
}

/**
 * Zone par zone, l'ordre actuellement publié dans la page du guide et l'ordre qu'elle aurait avec cette route : rang de
 * chaque étape avant et après, et nombre d'étapes qui changent de place. Montré avant publication dans /admin/probe.
 */
export function comparerAvecPublie(g: GuideProbe, portee: Portee, autres: ParcoursReleve[] = []): ComparaisonZone[] {
  const races = new Set(racesConcernees(g, portee).map((r) => r.slug));
  const avecRoute = [...versParcoursReleves(g, portee, "comparaison"), ...autres, ...PARCOURS_RELEVES];
  const sansRoute = [...autres, ...PARCOURS_RELEVES];
  const res: ComparaisonZone[] = [];
  for (const zj of g.zones) {
    const combo = combinaisons().find(({ race, classe }) =>
      races.has(race.slug) && (portee !== "classe" || classe.slug === g.classe) && guidePour(race, classe.slug).some((z) => z.lieu === zj.lieu));
    if (!combo) continue;
    const z = guidePour(combo.race, combo.classe.slug).find((x) => x.lieu === zj.lieu)!;
    const cles = (parcours: ParcoursReleve[]) => ordreDuGuide(z, combo.race, combo.classe.slug, parcours)
      .flatMap((ar) => ar.actions.map((x) => ({ cle: `${x.a}:${z.etapes[x.q].id}`, action: x.a as EtapeComparee["action"], titre: z.etapes[x.q].t })));
    const a = cles(sansRoute), b = cles(avecRoute);
    const rangA = new Map(a.map((e, i) => [e.cle, i + 1])), rangB = new Map(b.map((e, i) => [e.cle, i + 1]));
    const avant = a.map((e) => ({ ...e, avant: rangA.get(e.cle) ?? null, apres: rangB.get(e.cle) ?? null }));
    const apres = b.map((e) => ({ ...e, avant: rangA.get(e.cle) ?? null, apres: rangB.get(e.cle) ?? null }));
    res.push({
      lieu: zj.lieu, page: { race: combo.race.slug, classe: combo.classe.slug, titre: `${nomRace(combo.race)} ${combo.classe.nom.toLowerCase()}` },
      avant, apres, deplacees: apres.filter((e) => e.avant !== e.apres).length, total: apres.length,
    });
  }
  return res;
}
