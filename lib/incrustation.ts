/**
 * Jobwow incrusté dans les vidéos du Journal (script `npm run carnet:incrustation`, sur le PC de Jobwow) :
 * médaillon de Jobwow en bas à gauche, bulle de réplique humoristique, sous-titres de ce qui se passe à l'écran,
 * miniature YouTube en image de départ, clips verticaux de 30 secondes. Pas de voix.
 *
 * Les moments viennent des repères de la sonde (EternalProbe ou RouteProbe), datés par l'heure du PC ; la narration
 * est gardée dans un fichier `.narration.json` à côté de la vidéo, modifiable dans l'atelier vidéo (artefact), puis
 * relue au rendu. Fonctions pures : sharp et ffmpeg restent dans scripts/incrustation-video.ts.
 */
import { COULEUR_GENRE, GENRES_MOMENT, listeRepliques, ordreMelange, remplir, type GenreMoment } from "@/content/repliques-jobwow";
import { PERSONNAGES, personnageDuJeu, personnageVideo } from "@/content/personnages";
import { texteVideoCourte } from "@/modules/veille";
import { CARTES_JEU } from "@/content/cartes-jeu";
import { heureLocale, niveauAtteint, type ValeurLua } from "@/lib/videoCarnet";
import { lieuParNom } from "@/lib/cartes";

// ——— Événements de la sonde utiles à la narration ———

export interface Evenement {
  heure: number;            // heure du PC (ms, heure locale sans fuseau, comme heureLocale)
  genre: Exclude<GenreMoment, "intro"> | "reprise";   // « reprise » : début d'un enregistrement (état remis à zéro)
  valeurs: { zone?: string; niveau?: string; nom?: string; titre?: string; demons?: boolean; montant?: string; nombre?: string; duree?: string };
  personnage: string;
}

/** Titres des séries (en tête du sous-titre d'intro, à ne pas prendre pour un lieu). */
const SERIES = new Set(Object.values(PERSONNAGES).map((p) => p.serie.toLowerCase()));

const NOMS_CARTES = new Map(Object.values(CARTES_JEU).map((c) => [c.id, c.nom]));

const listeDe = (v: ValeurLua | undefined): ValeurLua[] =>
  Array.isArray(v) ? v : v && typeof v === "object" ? Object.keys(v).filter((k) => /^\d+$/.test(k)).sort((a, b) => +a - +b).map((k) => (v as Record<string, ValeurLua>)[k]) : [];

/** Ce qui compte comme une action du joueur (le reste — positions, cibles — n'empêche pas d'être égaré). */
const ACTIVITE = new Set(["accept", "obj", "turnin", "loot", "recu", "level", "mort", "zone", "trainer", "livre", "exploit"]);
const EGARE_MS = 6 * 60000;

/** « 1 po 20 pa 5 pc » à partir d'un montant en pièces de cuivre. */
export function monnaie(cuivre: number): string {
  const po = Math.floor(cuivre / 10000), pa = Math.floor((cuivre % 10000) / 100), pc = cuivre % 100;
  return [po ? `${po} po` : "", pa ? `${pa} pa` : "", pc ? `${pc} pc` : ""].filter(Boolean).join(" ") || "0 pc";
}

/** « 2 min 10 s », « 45 s », « 7 min ». */
export function dureeEnClair(secondes: number): string {
  const s = Math.round(secondes), m = Math.floor(s / 60), r = s % 60;
  return m ? (r ? `${m} min ${String(r).padStart(2, "0")} s` : `${m} min`) : `${r} s`;
}

/** Événements d'un enregistrement, datés par les repères d'horloge (« clock ») comme les chapitres. */
export function evenementsEnregistrement(enr: Record<string, ValeurLua>, personnage: string): Evenement[] {
  const out: Evenement[] = [];
  let ref: { t: number; heure: number } | null = null;
  let zone: string | undefined;
  let aPlacer = false;
  // moments drôles (19/11/2026) : combinaisons d'événements, repérées au fil de l'enregistrement
  let niveauJoueur = 0, heureNiveau = -Infinity, heureZone = -Infinity, activite: number | null = null;
  let morts: number[] = [], rendues: number[] = [];
  const titres = new Map<string, string>(), temeraires = new Set<string>();
  for (const brut of listeDe(enr.events)) {
    const p = String(brut).split("|");
    const t = Number(p[0]);
    if (!Number.isFinite(t)) continue;
    if (p[1] === "clock") {
      const h = heureLocale(p[3] ?? "");
      if (h !== null) ref = { t, heure: h };
      // un nouvel enregistrement peut être un autre personnage ou un autre lieu : on repart de zéro
      if (p[2] === "debut" && h !== null) {
        zone = undefined; aPlacer = true; out.push({ heure: h, genre: "reprise", valeurs: {}, personnage });
        morts = []; rendues = []; activite = null; heureNiveau = -Infinity; heureZone = -Infinity;
      }
      continue;
    }
    const zoneAvant = zone;
    if (p[1] === "zone" && p[2] && p[2] !== "nil") zone = p[2];
    // première position d'un enregistrement : la zone d'après la carte du jeu
    if (p[1] === "pos" && aPlacer) { aPlacer = false; zone = zone ?? NOMS_CARTES.get(Number(p[2])); }
    if (!ref) continue;
    const heure = ref.heure + Math.round((t - ref.t) * 1000);
    const e = (genre: Evenement["genre"], valeurs: Evenement["valeurs"] = {}) =>
      out.push({ heure, genre, valeurs: { zone, ...valeurs }, personnage });
    // égaré : six minutes sans quête, combat ni découverte, puis l'aventure reprend
    if (ACTIVITE.has(p[1])) {
      if (activite !== null && heure - activite >= EGARE_MS && !(p[1] === "zone" && zone === zoneAvant)) {
        out.push({ heure: activite + 150000, genre: "egare", valeurs: { zone: zoneAvant ?? zone, duree: dureeEnClair((heure - activite) / 1000) }, personnage });
      }
      if (!(p[1] === "zone" && zone === zoneAvant)) activite = heure;
    }
    switch (p[1]) {
      case "accept": if (p[2]) titres.set(p[2], (p[3] ?? "").trim()); break;
      case "qniveau": {
        const qn = Number(p[3]), pn = Number(p[4]) || niveauJoueur;
        if (pn) niveauJoueur = pn;
        const titre = titres.get(p[2] ?? "");
        if (qn && pn && qn >= pn + 3 && titre && titre !== "nil" && !temeraires.has(p[2])) { temeraires.add(p[2]); e("temeraire", { titre, niveau: String(qn) }); }
        break;
      }
      case "gain": {
        const argent = Number(p[4]) || 0;
        if (argent >= 100 * Math.max(5, niveauJoueur)) e("jackpot", { montant: monnaie(argent) });
        break;
      }
      case "foyer": if (p[2] === "utilise" && heure - heureZone < 180000) e("demitour"); break;
    }
    switch (p[1]) {
      case "zone": if (zone && zone !== zoneAvant) { heureZone = heure; e("zone"); } break;
      case "level": if (p[2]) { niveauJoueur = niveauAtteint(p); heureNiveau = heure; e("niveau", { niveau: String(niveauJoueur) }); } break;
      case "mark": if (p[2]) e("marqueur", { titre: p.slice(2).join("|").trim() }); break;
      case "mort": {
        const z = p[2] && p[2] !== "?" ? p[2] : zone;
        e("mort", { zone: z });
        // hécatombe : trois morts ou plus en un quart d'heure ; pas de chance : mort juste après un niveau
        morts = [...morts.filter((t0) => heure - t0 < 15 * 60000), heure];
        if (morts.length >= 3) e("hecatombe", { zone: z, nombre: String(morts.length) });
        else if (heure - heureNiveau < 180000) e("malchance", { zone: z, niveau: String(niveauJoueur || "?") });
        break;
      }
      case "exploit": if (p[2]) e("exploit", { nom: p[2] }); break;
      case "trainer": if (p[2]) e("entraineur", { nom: p[2], demons: /d[ée]mon/i.test(p[8] ?? "") }); break;
      case "livre": if (p[3]) e("grimoire", { titre: p[3] }); break;
      case "turnin":
        if (p[3] && p[3] !== "nil") e("quete", { titre: p[3] });
        // rafale : quatre quêtes rendues en trois minutes (une fois par rafale)
        rendues = [...rendues.filter((t0) => heure - t0 < 180000), heure];
        if (rendues.length === 4) e("rafale", { nombre: "4" });
        break;
      case "trajet":
        if (p[2] === "debut") e("trajet", { titre: p[3] });
        // long trajet : une minute et demie ou plus à bord
        if (p[2] === "arrivee" && Number(p[8]) >= 90) e("attente", { titre: p[3], duree: dureeEnClair(Number(p[8])) });
        break;
      case "vol": if (p[2] === "depart") e("vol"); break;
    }
  }
  return out;
}

/** Tous les événements de la sauvegarde : l'enregistrement en cours et ceux des autres personnages mis de côté. */
export function evenementsSonde(db: ValeurLua): Evenement[] {
  if (!db || typeof db !== "object" || Array.isArray(db)) return [];
  const racine = db as Record<string, ValeurLua>;
  const out = evenementsEnregistrement(racine, String(racine.personnage ?? "?"));
  for (const cle of ["archives", "departGarde"]) {
    const v = racine[cle];
    if (!v || typeof v !== "object" || Array.isArray(v)) continue;
    if (cle === "departGarde") out.push(...evenementsEnregistrement(v as Record<string, ValeurLua>, String((v as Record<string, ValeurLua>).personnage ?? racine.personnage ?? "?")));
    else for (const [nom, enr] of Object.entries(v)) {
      if (enr && typeof enr === "object" && !Array.isArray(enr)) out.push(...evenementsEnregistrement(enr as Record<string, ValeurLua>, nom));
    }
  }
  return out.sort((a, b) => a.heure - b.heure);
}

// ——— Narration : le contenu du fichier .narration.json ———

export interface Moment {
  seconde: number;          // dans la vidéo de jeu (avant l'image de départ)
  duree: number;            // durée d'affichage de la bulle et du sous-titre
  genre: GenreMoment;
  bulle: string;            // réplique de Jobwow ("" : pas de bulle)
  sousTitre: string;        // ce qui se passe à l'écran ("" : pas de sous-titre)
  /** Voix de la bulle (npm run carnet:voix) : fichier relatif à la narration, texte dit, durée en secondes. */
  voix?: string;
  voixTexte?: string;
  dureeVoix?: number;
}
export interface ClipVertical { debut: number; duree: number; titre: string }
export interface Narration {
  format: 1;
  video: string;            // chemin de la vidéo de jeu (absolu, ou relatif au fichier .narration.json)
  titre: string;
  miniature: string | null; // miniature YouTube, montrée en image de départ
  introSecondes: number;
  dureeVideo: number;
  personnage: string | null;
  moments: Moment[];
  clips: ClipVertical[];
  /** Fichiers assemblés (« nom|durée ») : une vidéo ajoutée ou retirée refait l'assemblage et la narration. */
  sources?: string[];
  /** Relue et validée dans l'Atelier : `npm run carnet` peut faire le rendu. */
  valide?: boolean;
  valideLe?: string;
  /** Miniature faite dans l'Atelier (JPEG en data URL), écrite à côté de la narration par `npm run carnet`. */
  miniatureImage?: string | null;
  /**
   * Partie d'une longue soirée (lib/parties.ts) : morceau de la vidéo de la journée rendu par cette narration ;
   * les secondes des moments et des clips comptent depuis son début, `dureeVideo` est sa durée.
   */
  extrait?: { debut: number; duree: number };
  partie?: { numero: number; total: number; journee: string };
  /** Réglages choisis dans l'Atelier (fiche du personnage) : taille de l'avatar (1 = normale, de 0,7 à 1,4). */
  reglages?: { tailleAvatar?: number };
  /** Numéro continu de la vidéo dans la série du personnage (lib/episodes.ts) : « partie 7 », d'une soirée à l'autre. */
  episode?: number;
  /** Personnage des vidéos (content/personnages.ts : « thesham »…) ; absent : Jobwow le tavernier. */
  profil?: string;
  /** Moments repris d'une narration déjà relue (soirée découpée après coup) : l'Atelier marque la relecture faite. */
  relue?: string;
}

/** Priorité d'un genre quand deux moments se chevauchent (le plus petit l'emporte). */
const PRIORITE: Record<GenreMoment, number> = {
  intro: 0, niveau: 1, exploit: 2, hecatombe: 2.4, malchance: 2.6, mort: 3, jackpot: 3.5, zone: 4, grimoire: 5, temeraire: 5.5,
  entraineur: 6, demitour: 6.5, trajet: 7, attente: 7.5, marqueur: 8, vol: 9, rafale: 9.5, quete: 10, egare: 11,
};
const DUREE_MOMENT = 5;
const ECART_MOMENTS = 1;          // secondes libres entre deux bulles
const ECART_QUETES = 120;         // une quête rendue commentée toutes les deux minutes au plus
const DUREE_CLIP = 30;

/** Ce qui se passe à l'écran, en clair (sous-titre). */
export function sousTitre(genre: GenreMoment, v: Evenement["valeurs"], serie = "Journal de Jobwow"): string {
  switch (genre) {
    case "intro": return [serie, v.zone, v.niveau ? `niveau ${v.niveau}` : null].filter(Boolean).join(" · ");
    case "zone": return `Arrivée : ${v.zone}`;
    case "niveau": return `Niveau ${v.niveau} atteint${Number(v.niveau) % 2 === 0 ? " : nouveaux sorts chez l'entraîneur" : ""}.`;
    case "mort": return `Mort${v.zone ? ` (${v.zone})` : ""} : retour au corps.`;
    case "exploit": return `${v.nom} vaincu (élite).`;
    case "entraineur": return v.demons ? `Entraîneur de démons : choix d'une capacité.` : `Entraîneur : ${v.nom}, nouveaux sorts appris.`;
    case "grimoire": return `Grimoire acheté : clic droit dessus dans les sacs pour l'apprendre.`;
    case "quete": return `Quête rendue : ${v.titre}.`;
    case "trajet": return `Embarquement${v.titre ? ` : ${v.titre}` : ""}.`;
    case "vol": return `Départ en vol.`;
    case "marqueur": return v.titre ?? "";
    case "hecatombe": return `${v.nombre ?? "3"}e mort en un quart d'heure${v.zone ? ` (${v.zone})` : ""}.`;
    case "malchance": return `Mort juste après le niveau ${v.niveau ?? "?"}.`;
    case "temeraire": return `Quête de niveau ${v.niveau ?? "?"} acceptée : ${v.titre ?? ""}.`;
    case "jackpot": return `Récompense : ${v.montant ?? ""}.`;
    case "rafale": return `${v.nombre ?? "4"} quêtes rendues en trois minutes.`;
    case "demitour": return `Pierre de foyer, à peine arrivé${v.zone ? ` (${v.zone})` : ""}.`;
    case "attente": return `Trajet${v.titre ? ` « ${v.titre} »` : ""} : ${v.duree ?? ""}.`;
    case "egare": return `${v.duree ?? "Six minutes"} sans quête ni combat${v.zone ? ` (${v.zone})` : ""}.`;
  }
}

/** Petit hachage stable : la même vidéo donne toujours les mêmes répliques, deux vidéos en donnent d'autres. */
function graine(texte: string): number {
  let h = 2166136261;
  for (let i = 0; i < texte.length; i++) h = Math.imul(h ^ texte.charCodeAt(i), 16777619);
  return Math.abs(h);
}

/** Le personnage joué pendant la vidéo : celui qui a le plus d'événements dans son intervalle. */
export function personnageJoue(evts: Evenement[], debut: number, fin: number): string | null {
  const n = new Map<string, number>();
  for (const e of evts) if (e.heure >= debut && e.heure <= fin) n.set(e.personnage, (n.get(e.personnage) ?? 0) + 1);
  return [...n.entries()].sort((a, b) => b[1] - a[1])[0]?.[0] ?? null;
}

/**
 * Narration de départ d'une vidéo : une intro, puis un moment par repère fort (niveau, élite, mort, zone, grimoire,
 * entraîneur, trajet, repère posé, vol, quête rendue), sans chevauchement, et trois clips verticaux au plus.
 */
export function preparerNarration(o: {
  video: string; debut: number; dureeVideo: number; evenements: Evenement[]; miniature: string | null; titre: string; introSecondes?: number;
  /** Séance de plusieurs fichiers assemblés : position d'une heure du PC dans la vidéo (null entre deux fichiers). */
  fin?: number; position?: (heure: number) => number | null;
  /** Graine des répliques (la vidéo par défaut) : deux parties d'une même vidéo n'ont pas les mêmes répliques. */
  graine?: string;
  /** Personnage des vidéos (content/personnages.ts) ; sinon d'après le nom joué, sinon Jobwow. */
  profil?: string | null;
}): Narration {
  const fin = o.fin ?? o.debut + o.dureeVideo * 1000;
  const position = o.position ?? ((h: number) => (h - o.debut) / 1000);
  const personnage = personnageJoue(o.evenements, o.debut, fin);
  const evts = personnage ? o.evenements.filter((e) => e.personnage === personnage) : [];
  const perso = o.profil ? personnageVideo(o.profil) : personnageDuJeu(personnage) ?? personnageVideo();
  // état au départ : dernière zone et dernier niveau connus avant la vidéo
  let zone: string | undefined, niveau: string | undefined;
  for (const e of evts) {
    if (e.heure > o.debut) break;
    if (e.genre === "reprise") { zone = undefined; niveau = undefined; continue; }
    zone = e.valeurs.zone ?? zone;
    if (e.genre === "niveau") niveau = e.valeurs.niveau;
  }
  // niveau de départ inconnu : celui d'avant la première montée de niveau de la vidéo
  if (!niveau) {
    const premier = evts.find((e) => e.heure > o.debut && e.genre === "niveau");
    if (premier) niveau = String(Number(premier.valeurs.niveau) - 1);
  }
  if (!zone) zone = evts.find((e) => e.heure > o.debut && e.valeurs.zone)?.valeurs.zone;
  const g = graine(o.graine ?? o.video);
  // chaque liste est servie dans un ordre propre à la vidéo, sans redite avant d'avoir tout servi
  const rangs = new Map<string, number>();
  const piocher = (cle: string, liste: string[]) => {
    const r = rangs.get(cle) ?? 0;
    rangs.set(cle, r + 1);
    return liste[ordreMelange(liste.length, g ^ graine(cle))[r % liste.length]];
  };
  let morts = 0;

  const candidats: Moment[] = [];
  for (const e of evts) {
    if (e.genre === "reprise" || e.heure <= o.debut || e.heure >= fin - 3000) continue;
    const pos = position(e.heure);
    if (pos === null || pos >= o.dureeVideo - 3) continue;
    candidats.push({
      seconde: Math.round(pos * 10) / 10,
      duree: DUREE_MOMENT,
      genre: e.genre,
      bulle: "",
      sousTitre: sousTitre(e.genre, e.valeurs),
      ...{ _valeurs: e.valeurs },
    } as Moment);
  }
  // les plus importants d'abord, sans chevauchement
  const gardes: Moment[] = [{ seconde: 0, duree: 6, genre: "intro", bulle: "", sousTitre: sousTitre("intro", { zone, niveau }, perso.serie) }];
  const libre = (m: Moment) => gardes.every((x) => m.seconde >= x.seconde + x.duree + ECART_MOMENTS || m.seconde + m.duree + ECART_MOMENTS <= x.seconde);
  for (const m of [...candidats].sort((a, b) => PRIORITE[a.genre] - PRIORITE[b.genre] || a.seconde - b.seconde)) {
    if (!libre(m)) continue;
    if (m.genre === "quete" && gardes.some((x) => x.genre === "quete" && Math.abs(x.seconde - m.seconde) < ECART_QUETES)) continue;
    gardes.push(m);
  }
  gardes.sort((a, b) => a.seconde - b.seconde);
  const moments = gardes.map((m) => {
    const v = (m as Moment & { _valeurs?: Evenement["valeurs"] })._valeurs ?? { zone, niveau };
    if (m.genre === "mort" || m.genre === "hecatombe" || m.genre === "malchance") morts++;
    // palier de niveau, choix d'une capacité, mort répétée : leurs propres répliques
    const { cle, liste } = listeRepliques(m.genre, { niveau: v.niveau, demons: Boolean(v.demons), morts }, perso.repliques);
    return { seconde: m.seconde, duree: m.duree, genre: m.genre, bulle: remplir(piocher(cle, liste), v), sousTitre: m.sousTitre };
  });

  return {
    format: 1,
    video: o.video,
    titre: o.titre,
    miniature: o.miniature,
    introSecondes: o.miniature ? (o.introSecondes ?? 4) : 0,
    dureeVideo: Math.round(o.dureeVideo * 10) / 10,
    personnage,
    ...(perso.id !== "jobwow" ? { profil: perso.id } : {}),
    moments,
    clips: choisirClips(moments, o.dureeVideo),
  };
}

/** Clips verticaux : autour des trois moments les plus forts (niveau, élite, mort, grimoire), 30 secondes chacun. */
export function choisirClips(moments: Moment[], dureeVideo: number, nombre = 3): ClipVertical[] {
  // les moments drôles d'abord : ils font les meilleurs Shorts
  const ORDRE_CLIPS: GenreMoment[] = ["hecatombe", "malchance", "jackpot", "exploit", "niveau", "demitour", "temeraire", "rafale", "mort", "grimoire", "egare", "attente"];
  const forts = moments.filter((m) => ORDRE_CLIPS.includes(m.genre))
    .sort((a, b) => ORDRE_CLIPS.indexOf(a.genre) - ORDRE_CLIPS.indexOf(b.genre) || a.seconde - b.seconde);
  const out: ClipVertical[] = [];
  for (const m of forts) {
    if (out.length >= nombre) break;
    const debut = Math.max(0, Math.min(m.seconde - 12, dureeVideo - DUREE_CLIP));
    if (out.some((c) => Math.abs(c.debut - debut) < DUREE_CLIP)) continue;
    out.push({ debut: Math.round(debut * 10) / 10, duree: Math.min(DUREE_CLIP, dureeVideo), titre: m.sousTitre.replace(/[.:].*$/, "").trim() });
  }
  return out.sort((a, b) => a.debut - b.debut);
}

/** Textes des Shorts YouTube et des Reels Facebook d'une vidéo : un par clip vertical (`<base>.clip-<n>.mp4`). */
export interface TextesCourts {
  personnage: string;
  episode: string;
  clips: { fichier: string; titre: string; debut: number; short: { titre: string; description: string }; reel: string }[];
}

/**
 * Shorts et Reels de chaque clip, pour le personnage de la narration (tout personnage de content/personnages.ts, à venir
 * compris) : l'accroche est la réplique du moment fort du clip, l'épisode complet est cité, la phrase d'appel est celle
 * de tous les posts (texteVideoCourte).
 */
export function textesCourts(n: Narration, base: string, episode: string): TextesCourts {
  const perso = personnageVideo(n.profil);
  return {
    personnage: perso.nom,
    episode,
    clips: n.clips.map((c, i) => {
      const dedans = n.moments.filter((m) => m.bulle.trim() && m.genre !== "intro" && m.seconde >= c.debut && m.seconde < c.debut + c.duree)
        .sort((a, b) => (PRIORITE[a.genre] ?? 9) - (PRIORITE[b.genre] ?? 9) || a.seconde - b.seconde);
      const v = { titre: c.titre || "Moment fort", accroche: dedans[0]?.bulle ?? "", episode, nom: perso.nom, motDiese: perso.motDiese };
      const s = texteVideoCourte("short", v);
      return { fichier: `${base}.clip-${i + 1}.mp4`, titre: v.titre, debut: c.debut, short: { titre: s.titre ?? v.titre, description: s.texte }, reel: texteVideoCourte("reel", v).texte };
    }),
  };
}

/** Erreurs d'une narration relue (fichier modifié à la main ou dans l'atelier), en français ; [] si elle est bonne. */
export function verifierNarration(n: unknown): string[] {
  const e: string[] = [];
  const x = n as Partial<Narration>;
  if (!x || typeof x !== "object") return ["Le fichier n'est pas une narration."];
  if (x.format !== 1) e.push("Format inconnu (attendu : 1).");
  if (!x.video || typeof x.video !== "string") e.push("Chemin de la vidéo manquant.");
  if (x.profil !== undefined && !(typeof x.profil === "string" && x.profil in PERSONNAGES)) e.push(`Personnage inconnu : « ${String(x.profil)} » (au choix : ${Object.keys(PERSONNAGES).join(", ")}).`);
  if (!Array.isArray(x.moments)) e.push("Liste des moments manquante.");
  for (const [i, m] of (x.moments ?? []).entries()) {
    if (!(GENRES_MOMENT as readonly string[]).includes(m.genre)) e.push(`Moment ${i + 1} : genre inconnu « ${m.genre} ».`);
    if (!(m.seconde >= 0) || !(m.duree > 0)) e.push(`Moment ${i + 1} : début ou durée invalide.`);
    if (typeof x.dureeVideo === "number" && m.seconde > x.dureeVideo) e.push(`Moment ${i + 1} : après la fin de la vidéo.`);
    if ((m.bulle ?? "").length > 140) e.push(`Moment ${i + 1} : bulle trop longue (140 caractères au plus).`);
  }
  for (const [i, c] of (x.clips ?? []).entries()) {
    if (!(c.debut >= 0) || !(c.duree > 0) || c.duree > 60) e.push(`Clip ${i + 1} : début ou durée invalide (60 s au plus).`);
  }
  if (x.extrait !== undefined && !(x.extrait && x.extrait.debut >= 0 && x.extrait.duree > 0)) e.push("Morceau de la vidéo (partie) invalide.");
  return e;
}

/** Apostrophes et espaces insécables à la française pour l'affichage. */
export function typographie(t: string): string {
  return t.replace(/'/g, "’").replace(/ ([!?:;])/g, " $1").replace(/« /g, "« ").replace(/ »/g, " »");
}

export const couleurBulle = (g: GenreMoment) => COULEUR_GENRE[g];

// ——— Graphe ffmpeg ———

export interface Calque { fichier: string; x: string; y: string; debut: number; fin: number }
export interface PlanRendu {
  largeur: number; hauteur: number;
  intro: { fichier: string; secondes: number } | null;
  /**
   * Carte de fin (16/11/2026, demandée par Jobwow) : le jeu s'éteint en fondu au noir (image et son) sur `fondu`
   * secondes, puis la carte (« la suite de l'aventure », miniature de la partie suivante, adresse du site) apparaît
   * en fondu et reste `secondes` secondes, le temps d'y poser les éléments de fin de YouTube.
   */
  outro?: { fichier: string; secondes: number; fondu: number } | null;
  audio: boolean;                     // la vidéo a une piste son
  /**
   * Son du jeu lu par une seconde entrée (n° 1) identique à la source vidéo (28/11/2026) : un enregistrement dont le son
   * ne commence qu'au bout de plusieurs minutes (Warcraft Recorder) obligeait ffmpeg à garder en mémoire toutes les
   * images décodées en attendant le son, jusqu'à l'épuiser (« get_buffer() failed »). Lu à part, le son est attendu
   * sans décoder l'image, puis complété de silence depuis 0 (`first_pts=0`) : il reste calé sur l'image.
   */
  audioSepare?: boolean;
  dureeJeu: number;                   // durée de la partie de jeu rendue
  /** Médaillon permanent (Jobwow) ; null pour un personnage qui n'apparaît qu'aux moments forts. */
  medaillons: { normal: string; mort: string; niveau: string; x: number; y: number; hauteur: number } | null;
  /**
   * Personnage qui surgit à chaque moment (Jobwow TheSham) : buste détouré, monté du bas de l'image en 0,3 s,
   * redescendu en 0,3 s à la fin du moment ; posé sous la bulle façon bande dessinée.
   */
  apparitions?: { x: number; y: number; hauteur: number; variantes: { fichier: string; intervalles: [number, number][] }[] } | null;
  etats: { mort: [number, number][]; niveau: [number, number][]; parle: [number, number][]; secoue?: [number, number][] };
  calques: Calque[];                  // bulles et sous-titres, aux heures de la partie de jeu
  /** Voix des bulles, aux heures de la partie de jeu ; le son du jeu baisse pendant qu'elles parlent. */
  voix?: { fichier: string; debut: number; fin: number }[];
  /**
   * Habillage des Carnets (personnage « carnets ») : le jeu est réduit dans sa fenêtre (`jeu`, sans le déformer, le
   * reste rempli de `couleur`), puis l'image `fond` (bandeau du haut, bande du bas, liserés ; transparente sur le jeu)
   * est posée par-dessus pendant toute la partie de jeu. En vertical, le jeu remplit la fenêtre (recadré au centre).
   */
  cadre?: { fond: string; jeu: { x: number; y: number; l: number; h: number }; couleur: string } | null;
  /**
   * Personnage en pied animé (Carnets) : liste concat ffmpeg de ses images (repos et parole, pisteAvatar), posée en
   * `x`, `y` pendant la partie de jeu, par-dessus tout le reste.
   */
  avatarAnime?: { liste: string; x: number; y: number; echelle?: number } | null;
}

// ——— Personnage animé des Carnets ———

export interface SegmentAvatar { anim: "repos" | "parle"; debut: number; images: number }

/**
 * Piste du personnage animé des Carnets, image par image comme dans l'épisode 1 : la boucle de repos tourne, et chaque
 * réplique lance l'animation de parole, jouée en entier ; une réplique qui arrive pendant l'animation la relance
 * seulement si elle est presque finie (dernier tiers). Rend des segments consécutifs (animation, première image, nombre
 * d'images) couvrant `dureeJeu` secondes à `fps` images par seconde.
 */
export function pisteAvatar(debutsRepliques: number[], dureeJeu: number, o: { repos: number; parle: number; fps?: number } ): SegmentAvatar[] {
  const fps = o.fps ?? 30, total = Math.max(1, Math.round(dureeJeu * fps));
  const departs = new Set(debutsRepliques.filter((s) => s >= 0 && s < dureeJeu).map((s) => Math.round(s * fps)));
  const relance = Math.round(o.parle * (2 / 3));
  const out: SegmentAvatar[] = [];
  let anim: SegmentAvatar["anim"] = "repos", image = 0;
  const pousser = (a: SegmentAvatar["anim"], i: number) => {
    const d = out[out.length - 1];
    if (d && d.anim === a && d.debut + d.images === i) d.images++;
    else out.push({ anim: a, debut: i, images: 1 });
  };
  for (let f = 0; f < total; f++) {
    if (departs.has(f) && (anim === "repos" || image >= relance)) { anim = "parle"; image = 0; }
    pousser(anim, image);
    image++;
    if (anim === "parle" && image >= o.parle) { anim = "repos"; image = 0; }
    else if (anim === "repos" && image >= o.repos) image = 0;
  }
  return out;
}

/** Liste concat ffmpeg d'une piste (fichiers des deux animations, mêmes réglages), avec points d'entrée et de sortie. */
export function listeAvatar(segments: SegmentAvatar[], fichiers: { repos: string; parle: string }, fps = 30): string {
  const chemin = (f: string) => `file '${f.replace(/\\/g, "/").replace(/'/g, "'\\''")}'`;
  const l = ["ffconcat version 1.0"];
  for (const s of segments) {
    l.push(chemin(fichiers[s.anim]));
    if (s.debut > 0) l.push(`inpoint ${(s.debut / fps).toFixed(4)}`);
    l.push(`outpoint ${((s.debut + s.images) / fps).toFixed(4)}`);
  }
  return l.join("\n") + "\n";
}

/**
 * Ce qu'affiche le bandeau du haut des Carnets au fil de la partie : niveau et lieu, d'après l'intro (« série · lieu ·
 * niveau 8 »), les arrivées dans une zone et les niveaux gagnés. Intervalles consécutifs couvrant toute la partie.
 */
export function etatsBandeau(moments: Pick<Moment, "seconde" | "genre" | "sousTitre">[], dureeJeu: number):
  { debut: number; fin: number; niveau: string | null; zone: string | null }[] {
  let niveau: string | null = null, zone: string | null = null;
  const tries = [...moments].sort((a, b) => a.seconde - b.seconde);
  const intro = tries.find((m) => m.genre === "intro");
  if (intro) {
    const morceaux = intro.sousTitre.split(" · ").map((x) => x.trim()).filter(Boolean);
    for (const m of morceaux.slice(1)) {
      const n = /^niveau\s+(\d+)/i.exec(m);
      if (n) niveau = n[1]; else zone = m;
    }
  }
  const out: { debut: number; fin: number; niveau: string | null; zone: string | null }[] = [{ debut: 0, fin: dureeJeu, niveau, zone }];
  for (const m of tries) {
    if (m.seconde <= 0 || m.seconde >= dureeJeu) continue;
    let z = zone, n = niveau;
    if (m.genre === "zone") z = m.sousTitre.replace(/^Arrivée\s*:\s*/i, "").replace(/\.$/, "").trim() || zone;
    else if (m.genre === "niveau") n = (/\d+/.exec(m.sousTitre) ?? [])[0] ?? niveau;
    else continue;
    if (z === zone && n === niveau) continue;
    zone = z; niveau = n;
    out[out.length - 1].fin = m.seconde;
    out.push({ debut: m.seconde, fin: dureeJeu, niveau, zone });
  }
  return out;
}

/** Volume du jeu pendant que Jobwow parle, et de sa voix. */
export const VOLUME_JEU_SOUS_VOIX = 0.35;
export const VOLUME_VOIX = 1.6;

/** La voix d'un moment, si elle a été faite pour le texte actuel de la bulle (sinon elle est périmée). */
export function voixAJour(m: Moment): boolean {
  return Boolean(m.voix && m.bulle.trim() && m.voixTexte === m.bulle);
}

/**
 * Réactions de l'avatar (19/11/2026) : gris pendant une mort, doré pendant un succès, secoué quand ça tourne mal ou
 * qu'il fait le fier ; valables pour le médaillon (Jobwow) comme pour le buste qui surgit (TheSham).
 */
export const REACTIONS: Record<"mort" | "niveau" | "secoue", GenreMoment[]> = {
  mort: ["mort", "hecatombe", "malchance"],
  niveau: ["niveau", "jackpot", "rafale"],
  secoue: ["hecatombe", "malchance", "demitour", "temeraire", "egare", "exploit"],
};

/** Durée de la montée (et de la descente) du personnage qui surgit aux moments forts. */
export const APPARITION = 0.3;

/**
 * Intervalles d'apparition d'un personnage « evenements » : les moments à bulle, deux moments à moins de 1,5 s
 * l'un de l'autre réunis (le buste reste à l'écran au lieu de redescendre aussitôt), chaque intervalle d'au moins
 * deux montées. Rangés par variante : « mort » pendant une mort, « niveau » pendant un niveau, sinon « normal ».
 */
export function intervallesApparition(moments: Pick<Moment, "seconde" | "duree" | "genre" | "bulle">[], dureeJeu: number):
  Record<"normal" | "mort" | "niveau", [number, number][]> {
  const out: Record<"normal" | "mort" | "niveau", [number, number][]> = { normal: [], mort: [], niveau: [] };
  let dernier: { v: "normal" | "mort" | "niveau"; i: [number, number] } | null = null;
  for (const m of [...moments].filter((x) => x.bulle.trim()).sort((a, b) => a.seconde - b.seconde)) {
    const v = REACTIONS.mort.includes(m.genre) ? "mort" : REACTIONS.niveau.includes(m.genre) ? "niveau" : "normal";
    const a = Math.max(0, m.seconde), b = Math.min(dureeJeu, Math.max(m.seconde + m.duree, m.seconde + 2 * APPARITION + 0.2));
    if (b <= a) continue;
    if (dernier && dernier.v === v && a - dernier.i[1] < 1.5) { dernier.i[1] = Math.max(dernier.i[1], b); continue; }
    const i: [number, number] = [a, b];
    out[v].push(i);
    dernier = { v, i };
  }
  return out;
}

const n2 = (v: number) => (Math.round(v * 100) / 100).toString();
const intervalles = (l: [number, number][], decal: number) =>
  l.length ? l.map(([a, b]) => `between(t,${n2(a + decal)},${n2(b + decal)})`).join("+") : "0";

/**
 * Entrées et graphe ffmpeg d'un rendu : image de départ (avec un silence), partie de jeu mise à la taille de sortie,
 * médaillon (normal, gris à la mort, doré au niveau, petit rebond quand Jobwow « parle »), bulles et sous-titres.
 * L'entrée 0 est la vidéo de jeu (déjà découpée par -ss/-t pour un clip).
 */
export function grapheRendu(p: PlanRendu): { entrees: string[][]; graphe: string } {
  const W = p.largeur, H = p.hauteur;
  const entrees: string[][] = [];
  const lignes: string[] = [];
  const decal = p.intro?.secondes ?? 0;
  const vertical = H > W;
  // coupe exacte à la durée du jeu : à la jonction de deux enregistrements assemblés, la première image du fichier
  // suivant porte un horodatage qui, sans cette coupe, étirait la vidéo jusqu'à la fin de la soirée (16/11/2026)
  const coupe = `trim=duration=${n2(p.dureeJeu)},setpts=PTS-STARTPTS,`;
  // mise à la taille : en paysage on garde toute l'image ; en vertical, on recadre le centre
  const c = p.cadre;
  lignes.push(c
    ? (vertical
      ? `[0:v]${coupe}scale=-2:${c.jeu.h},crop=${c.jeu.l}:${c.jeu.h},pad=${W}:${H}:${c.jeu.x}:${c.jeu.y}:color=${c.couleur},setsar=1,fps=30,format=yuv420p[jeu]`
      : `[0:v]${coupe}scale=${c.jeu.l}:${c.jeu.h}:force_original_aspect_ratio=decrease,pad=${W}:${H}:${c.jeu.x}+(${c.jeu.l}-iw)/2:${c.jeu.y}+(${c.jeu.h}-ih)/2:color=${c.couleur},setsar=1,fps=30,format=yuv420p[jeu]`)
    : vertical
      ? `[0:v]${coupe}scale=-2:${H},crop=${W}:${H},setsar=1,fps=30,format=yuv420p[jeu]`
      : `[0:v]${coupe}scale=${W}:${H}:force_original_aspect_ratio=decrease,pad=${W}:${H}:(ow-iw)/2:(oh-ih)/2,setsar=1,fps=30,format=yuv420p[jeu]`);
  const separe = p.audio && p.audioSepare;
  let k = separe ? 2 : 1;
  let audioJeu = separe ? "[1:a]" : "[0:a]";
  // son calé sur l'image : un son qui commence tard (ou qui s'interrompt entre deux fichiers) est complété de silence,
  // au lieu d'être ramené au début (il était décalé de l'image jusqu'au 28/11/2026)
  const coupeA = `aresample=48000:async=1:first_pts=0,atrim=duration=${n2(p.dureeJeu)},asetpts=PTS-STARTPTS,`;
  if (!p.audio) {
    entrees.push(["-f", "lavfi", "-t", n2(p.dureeJeu), "-i", "anullsrc=r=48000:cl=stereo"]);
    audioJeu = `[${k++}:a]`;
  }
  const voix = p.voix ?? [];
  if (!voix.length) {
    lignes.push(`${audioJeu}${p.audio ? coupeA : ""}aresample=48000,aformat=channel_layouts=stereo[aj]`);
  } else {
    // le jeu baisse pendant que Jobwow parle ; chaque voix est décalée à son heure et prolongée de silence,
    // pour que le mélange (ffmpeg 4.1 : amix divise par le nombre d'entrées) garde un volume constant
    const sous = voix.map((x) => `between(t,${n2(x.debut)},${n2(x.fin)})`).join("+");
    lignes.push(`${audioJeu}${p.audio ? coupeA : ""}aresample=48000,aformat=channel_layouts=stereo,volume=${VOLUME_JEU_SOUS_VOIX}:enable='${sous}'[ajeu]`);
    const noms: string[] = [];
    voix.forEach((x, i) => {
      entrees.push(["-i", x.fichier]);
      const ms = Math.max(0, Math.round(x.debut * 1000));
      lignes.push(`[${k++}:a]aresample=48000,aformat=channel_layouts=stereo,adelay=${ms}|${ms},apad,volume=${VOLUME_VOIX}[vx${i}]`);
      noms.push(`[vx${i}]`);
    });
    lignes.push(`[ajeu]${noms.join("")}amix=inputs=${voix.length + 1}:duration=first:dropout_transition=0,volume=${voix.length + 1}[aj]`);
  }
  let v = "[jeu]", a = "[aj]";
  if (p.intro) {
    entrees.push(["-loop", "1", "-framerate", "30", "-t", n2(p.intro.secondes), "-i", p.intro.fichier]);
    const iv = k++;
    entrees.push(["-f", "lavfi", "-t", n2(p.intro.secondes), "-i", "anullsrc=r=48000:cl=stereo"]);
    const ia = k++;
    lignes.push(`[${iv}:v]scale=${W}:${H}:force_original_aspect_ratio=increase,crop=${W}:${H},setsar=1,fps=30,format=yuv420p,fade=t=out:st=${n2(p.intro.secondes - 0.5)}:d=0.5[intro]`);
    lignes.push(`[intro][${ia}:a][jeu][aj]concat=n=2:v=1:a=1[v0][a0]`);
    v = "[v0]"; a = "[a0]";
  }
  // médaillons : normal hors image de départ, puis gris (mort) et doré (niveau) par-dessus
  const m = p.medaillons;
  const calques: { fichier: string; x: string; y: string; quand: string; avatar?: boolean; echelle?: number }[] = [];
  if (c) calques.push({ fichier: c.fond, x: "0", y: "0", quand: `between(t,${n2(decal)},${n2(decal + p.dureeJeu)})` });
  // secousse de l'avatar (moments où ça tourne mal) : quelques pixels de droite à gauche, vite
  const secoue = (x: number) => (p.etats.secoue?.length ? `${x}+if(gt(${intervalles(p.etats.secoue, decal)},0),9*sin(45*t),0)` : String(x));
  if (m) {
    const rebond = `${m.y}-if(gt(${intervalles(p.etats.parle, decal)},0),8*abs(sin(7*t)),0)`;
    calques.push({ fichier: m.normal, x: secoue(m.x), y: rebond, quand: `gte(t,${n2(decal)})` });
    if (p.etats.mort.length) calques.push({ fichier: m.mort, x: secoue(m.x), y: rebond, quand: intervalles(p.etats.mort, decal) });
    if (p.etats.niveau.length) calques.push({ fichier: m.niveau, x: secoue(m.x), y: rebond, quand: intervalles(p.etats.niveau, decal) });
  }
  const ap = p.apparitions;
  // une entrée par variante (normale, grise à la mort, dorée au niveau) : le buste monte du bas en 0,3 s au début de
  // chaque moment et redescend en 0,3 s à la fin
  for (const va of ap?.variantes ?? []) {
    if (!va.intervalles.length) continue;
    const glisse = va.intervalles.map(([a, b]) => {
      const d = n2(a + decal), f = n2(b + decal);
      return `between(t,${d},${f})*${ap!.hauteur}*(max(0,1-(t-${d})/${APPARITION})+max(0,1-(${f}-t)/${APPARITION}))`;
    }).join("+");
    calques.push({ fichier: va.fichier, x: secoue(ap!.x), y: `${ap!.y}+${glisse}`, quand: intervalles(va.intervalles, decal) });
  }
  for (const q of p.calques) calques.push({ fichier: q.fichier, x: q.x, y: q.y, quand: `between(t,${n2(q.debut + decal)},${n2(q.fin + decal)})` });
  if (p.avatarAnime) calques.push({ fichier: p.avatarAnime.liste, x: String(p.avatarAnime.x), y: String(p.avatarAnime.y), quand: `between(t,${n2(decal)},${n2(decal + p.dureeJeu)})`, avatar: true, echelle: p.avatarAnime.echelle });
  const finV = p.outro ? "[vc]" : "[vf]", finA = p.outro ? "[ac]" : "[af]";
  calques.forEach((q, i) => {
    const sortie = i === calques.length - 1 ? finV : `[v${i + 1}c]`;
    if (q.avatar) {
      // piste du personnage animé (liste concat d'images RGBA) : décalée de l'image de départ, puis plus rien après
      entrees.push(["-f", "concat", "-safe", "0", "-i", q.fichier]);
      const taille = q.echelle && Math.abs(q.echelle - 1) > 0.01 ? `,scale=trunc(iw*${n2(q.echelle)}/2)*2:-2` : "";
      lignes.push(`[${k++}:v]setpts=PTS-STARTPTS+${n2(decal)}/TB,format=rgba${taille}[av${i}]`);
      lignes.push(`${v}[av${i}]overlay=x=${q.x}:y=${q.y}:eof_action=pass:enable='${q.quand}'${sortie}`);
    } else {
      entrees.push(["-i", q.fichier]);
      lignes.push(`${v}[${k++}:v]overlay=x='${q.x}':y='${q.y}':eval=frame:enable='${q.quand}'${sortie}`);
    }
    v = sortie;
  });
  if (!calques.length) lignes.push(`${v}null${finV}`);
  lignes.push(`${a}anull${finA}`);
  if (p.outro) {
    // fondu au noir de la fin du jeu, puis la carte de fin, qui apparaît en fondu, sur un silence
    const fin = decal + p.dureeJeu, f = Math.min(p.outro.fondu, p.dureeJeu);
    lignes.push(`[vc]fade=t=out:st=${n2(fin - f)}:d=${n2(f)}[vn]`);
    lignes.push(`[ac]afade=t=out:st=${n2(fin - f)}:d=${n2(f)}[an]`);
    entrees.push(["-loop", "1", "-framerate", "30", "-t", n2(p.outro.secondes), "-i", p.outro.fichier]);
    const ov = k++;
    entrees.push(["-f", "lavfi", "-t", n2(p.outro.secondes), "-i", "anullsrc=r=48000:cl=stereo"]);
    const oa = k++;
    lignes.push(`[${ov}:v]scale=${W}:${H}:force_original_aspect_ratio=increase,crop=${W}:${H},setsar=1,fps=30,format=yuv420p,fade=t=in:st=0:d=1.2[carte]`);
    lignes.push(`[vn][an][carte][${oa}:a]concat=n=2:v=1:a=1[vf][af]`);
  }
  return { entrees, graphe: lignes.join(";\n") };
}

/**
 * Chapitres YouTube tirés des moments de la narration (zones, niveaux, élites, trajets, repères) :
 * le premier à 0:00, chacun d'au moins 10 secondes, décalés de l'image de départ (introSecondes).
 */
export function chapitresNarration(n: Pick<Narration, "moments" | "introSecondes" | "dureeVideo">): {
  liste: { seconde: number; titre: string }[]; valides: boolean; zones: string[]; niveaux: [number, number] | null;
} {
  const decalage = n.introSecondes > 0 ? n.introSecondes : 0;
  const moments = [...n.moments].sort((a, b) => a.seconde - b.seconde);
  const intro = moments.find((m) => m.genre === "intro");
  const parties = (intro?.sousTitre ?? "").split(" · ").map((x) => x.trim()).filter((x) => x && !/^journal de /i.test(x) && !SERIES.has(x.toLowerCase()));
  const zoneDepart = parties.find((x) => !/^niveau/i.test(x));
  const niveauDepart = Number((parties.find((x) => /^niveau/i.test(x)) ?? "").replace(/\D/g, "")) || null;
  const sansPoint = (t: string) => t.replace(/\s*[.:]\s*$/, "").trim();
  const PRIORITE: Partial<Record<GenreMoment, number>> = { zone: 5, niveau: 4, exploit: 3, trajet: 2, marqueur: 2, vol: 1 };
  const candidats: { seconde: number; titre: string; p: number }[] = [];
  const zones: string[] = zoneDepart ? [zoneDepart] : [];
  const niveaux: number[] = niveauDepart ? [niveauDepart] : [];
  for (const m of moments) {
    const st = m.sousTitre ?? "";
    let titre = "";
    if (m.genre === "zone") { const z = st.replace(/^Arrivée\s*:\s*/i, "").replace(/\.$/, "").trim(); if (z && !zones.includes(z)) zones.push(z); titre = `Arrivée : ${z}`; }
    else if (m.genre === "niveau") { const x = Number((st.match(/\d+/) ?? [])[0]); if (x) { niveaux.push(x); titre = `Niveau ${x}`; } }
    else if (m.genre === "exploit") titre = sansPoint(st);
    else if (m.genre === "trajet") titre = sansPoint(st);
    else if (m.genre === "vol") titre = "En vol";
    else if (m.genre === "marqueur") titre = sansPoint(st);
    if (titre && PRIORITE[m.genre]) candidats.push({ seconde: m.seconde + decalage, titre, p: PRIORITE[m.genre]! });
  }
  // au plus 60 chapitres : les moins importants partent d'abord
  for (let p = 1; candidats.length > 59 && p <= 4; p++) for (let i = candidats.length - 1; i >= 0 && candidats.length > 59; i--) if (candidats[i].p === p) candidats.splice(i, 1);
  const liste = [{ seconde: 0, titre: ["Début", zoneDepart, niveauDepart ? `niveau ${niveauDepart}` : null].filter(Boolean).join(" · ") }];
  for (const c of candidats) {
    const dernier = liste[liste.length - 1];
    if (c.seconde - dernier.seconde < 10) {
      // trop proche : réuni avec le précédent (deux titres au plus)
      if (dernier.titre.split(" · ").length < 3 && !dernier.titre.includes(c.titre)) dernier.titre += ` · ${c.titre}`;
      continue;
    }
    if (n.dureeVideo && c.seconde > n.dureeVideo + decalage - 10) continue;
    liste.push({ seconde: Math.floor(c.seconde), titre: c.titre });
  }
  // pour le titre et les liens : les zones qui ont une carte (pas les sous-zones, une auberge…)
  const grandes = zones.filter((z) => lieuParNom(z));
  return { liste, valides: liste.length >= 3, zones: grandes.length ? grandes : zones, niveaux: niveaux.length ? [Math.min(...niveaux), Math.max(...niveaux)] : null };
}
