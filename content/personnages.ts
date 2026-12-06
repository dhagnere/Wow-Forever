/**
 * Personnages des vidéos du Journal (depuis le 17/11/2026, demandé par Jobwow) : chaque narration porte le sien
 * (`profil`), choisi par `npm run carnet -- --personnage <id>` ou d'après le nom du personnage joué noté par la sonde
 * (`nomsEnJeu`). Le personnage décide des répliques, du nom affiché, du titre de la série et de la façon d'apparaître :
 * - « medaillon » : portrait rond en bas à gauche pendant toute la vidéo (Jobwow le tavernier) ;
 * - « evenements » : buste détouré qui surgit du bas de l'image à chaque moment fort, avec une bulle façon bande
 *   dessinée, puis repart (Jobwow TheSham, chaman orc) ;
 * - « carnets » : habillage des Carnets de Jobwow (gnomette mage, depuis le 28/11/2026, d'après l'épisode 1 fait à la
 *   main) : bandeau doré en haut (série, épisode, niveau, lieu, « Guidée par TaverneRoutes »), jeu au milieu, bande
 *   de sous-titres en bas (la réplique dite, puis ce qui se passe), personnage en pied animé en bas à gauche (boucle
 *   de repos, animation de parole à chaque réplique), générique d'ouverture et carton de fin TaverneRoutes.
 */
import {
  REPLIQUES, REPLIQUES_CAPACITE, REPLIQUES_MORT_REPETEE, REPLIQUES_PALIERS, type GenreMoment,
} from "@/content/repliques-jobwow";
import {
  REPLIQUES_CAPACITE_GNOMETTE, REPLIQUES_GNOMETTE, REPLIQUES_MORT_REPETEE_GNOMETTE, REPLIQUES_PALIERS_GNOMETTE,
} from "@/content/repliques-gnomette";
import type { Zone } from "@/config/analyse-video";
import {
  REPLIQUES_CAPACITE_THESHAM, REPLIQUES_MORT_REPETEE_THESHAM, REPLIQUES_PALIERS_THESHAM, REPLIQUES_THESHAM,
} from "@/content/repliques-thesham";

export interface JeuRepliques {
  parGenre: Record<GenreMoment, string[]>;
  paliers: Record<number, string[]>;
  capacite: string[];
  mortRepetee: string[];
}

export interface PersonnageVideo {
  id: string;
  nom: string;                         // nom affiché (cartouche, appel à s'abonner)
  serie: string;                       // titre de la série : titres YouTube, sous-titre d'ouverture
  presentation: string;                // début de la description YouTube
  motDiese: string;                    // mot-dièse de la série
  avatar: string;                      // image, relative à la racine du dépôt
  apparition: "medaillon" | "evenements" | "carnets";
  /** Article de la série dans les descriptions (« Le Journal… », « Les Carnets… ») ; absent : « Le » et « du ». */
  article?: { le: string; du: string };
  /**
   * Mot du numéro de chaque vidéo dans sa série : « partie » (défaut, Journal de Jobwow et de TheSham, déjà publiés
   * ainsi) ou « épisode » (Carnets de Jobwow, demandé le 28/11/2026 : titres, descriptions, carton de fin, bandeau).
   */
  motNumero?: "partie" | "épisode";
  /** Rangement (demandé le 18/11/2026) : sous-dossier de D:\WOW et début de tous ses noms de fichiers ; rendu `<base>.<id>.mp4`. */
  dossier: string;
  prefixe: string;
  /** Noms du personnage en jeu (sonde, sans le royaume) qui le choisissent d'office ; casse, espaces et accents ignorés. */
  nomsEnJeu: string[];
  repliques: JeuRepliques;
  /**
   * Voix des bulles (npm run carnet:voix) : enregistrement de référence (sinon celui de Jobwow), voix abaissée de
   * quelques demi-tons (même durée), intensité de Chatterbox. Ce qui est donné sur la ligne de commande l'emporte.
   */
  voix?: {
    reference?: string; grave?: number; exaggeration?: number;
    /**
     * Moteur de la voix : « chatterbox » (défaut, scripts/voix_chatterbox.py) ou « kokoro » (scripts/voix_kokoro.py :
     * voix française Kokoro passée au vocodeur WORLD, plus aiguë et plus « petite », émotion par morceau de phrase ;
     * celle de l'épisode 1 des Carnets). `hauteur` : hauteur moyenne visée (Hz), `timbre` : >1 voix plus petite.
     */
    moteur?: "chatterbox" | "kokoro"; hauteur?: number; timbre?: number;
  };
  /** Durée des parties d'une longue soirée (minutes) ; absent : 15 à 20. */
  parties?: { min: number; max: number };
  /**
   * Personnage en pied animé (apparition « carnets ») : deux images WebP animées à 30 images par seconde, la boucle de
   * repos et l'animation jouée en entier à chaque réplique ; `x`, `y` : coin haut gauche dans une image 1920 × 1080.
   */
  animation?: { repos: string; parle: string; x: number; y: number };
  /**
   * Disposition de l'interface en jeu de ce personnage, si elle diffère de celle de Jobwow (config/analyse-video.ts) :
   * l'analyse de l'image essaie chaque disposition et garde celle où elle lit un nom connu.
   */
  interfaceJeu?: Partial<Record<"lieu" | "niveau" | "nom" | "cible", Zone>>;
  /** Bulle façon bande dessinée : cri écrit sur un cartouche au-dessus de la bulle, selon le moment. */
  onomatopees?: Record<GenreMoment, string>;
}

export const PERSONNAGES: Record<string, PersonnageVideo> = {
  jobwow: {
    id: "jobwow",
    nom: "Jobwow",
    serie: "Journal de Jobwow",
    presentation: "Le Journal de Jobwow, tavernier mort-vivant, sur WoW Forever",
    motDiese: "#JournalDeJobwow",
    avatar: "public/images/jobwow-512.png",
    apparition: "medaillon",
    dossier: "Journal de Jobwow",
    prefixe: "journal-jobwow",
    nomsEnJeu: ["Jobwow"],
    repliques: { parGenre: REPLIQUES, paliers: REPLIQUES_PALIERS, capacite: REPLIQUES_CAPACITE, mortRepetee: REPLIQUES_MORT_REPETEE },
  },
  thesham: {
    id: "thesham",
    nom: "Jobwow TheSham",
    serie: "Journal de Jobwow TheSham",
    presentation: "Le Journal de Jobwow TheSham, chaman orc, sur WoW Forever",
    motDiese: "#JobwowTheSham",
    avatar: "visuels/avatars/thesham.png",
    apparition: "evenements",
    dossier: "Journal de Jobwow TheSham",
    prefixe: "journal-thesham",
    nomsEnJeu: ["Jobwow TheSham"],     // nom donné par Jobwow le 17/11/2026 (en jeu sans espace : « Jobwowthesham »)
    repliques: {
      parGenre: REPLIQUES_THESHAM, paliers: REPLIQUES_PALIERS_THESHAM,
      capacite: REPLIQUES_CAPACITE_THESHAM, mortRepetee: REPLIQUES_MORT_REPETEE_THESHAM,
    },
    // voix d'orc : celle de Jobwow abaissée de trois demi-tons, plus appuyée (à valider par Jobwow à l'écoute)
    voix: { grave: 3, exaggeration: 0.85 },
    onomatopees: {
      intro: "Jobwow TheSham !", zone: "En route !", niveau: "Niveau !", mort: "Argh !", exploit: "Boum !",
      entraineur: "Les esprits parlent !", grimoire: "Grimoire !", quete: "Quête !", trajet: "Larguez les amarres !",
      vol: "Envol !", marqueur: "Noté !",
      hecatombe: "Encore ?!", malchance: "Aïe !", temeraire: "Lok'tar !", jackpot: "Kaching !", rafale: "Et hop !",
      demitour: "Pouf !", attente: "Zzz…", egare: "Hein ?",
    },
  },
  gnomette: {
    id: "gnomette",
    nom: "Jobwow",
    serie: "Carnets de Jobwow",
    article: { le: "Les", du: "des" },
  motNumero: "épisode",
    presentation: "Les Carnets de Jobwow, gnomette mage, de 1 à 60 sur WoW Forever avec le guide TaverneRoutes",
    motDiese: "#CarnetsDeJobwow",
    avatar: "visuels/avatars/gnomette.png",
    apparition: "carnets",
    dossier: "Carnets de Jobwow",
    prefixe: "carnets-jobwow",
    // nom en jeu relevé sur l'épisode 1 (27/11/2026) : « Jobwow Amage » (« Jobwowamage » sans espace)
    nomsEnJeu: ["Jobwow Amage"],
    repliques: {
      parGenre: REPLIQUES_GNOMETTE, paliers: REPLIQUES_PALIERS_GNOMETTE,
      capacite: REPLIQUES_CAPACITE_GNOMETTE, mortRepetee: REPLIQUES_MORT_REPETEE_GNOMETTE,
    },
    // voix de l'épisode 1 (version 6, validée par Jobwow le 28/11/2026)
    voix: { moteur: "kokoro", hauteur: 285, timbre: 1.1 },
    parties: { min: 20, max: 30 },
    animation: { repos: "visuels/avatars/gnomette/repos.webp", parle: "visuels/avatars/gnomette/parle.webp", x: 95, y: 590 },
    // interface de la gnomette relevée sur l'épisode 1 (enregistrement 2560 × 1080) : cadre du personnage au-dessus des
    // barres d'action, lieu dans la barre au-dessus de la minicarte, cible à droite
    interfaceJeu: {
      lieu: { x: 2360, y: 6, w: 150, h: 18 },
      niveau: { x: 762, y: 788, w: 36, h: 36 },
      nom: { x: 834, y: 756, w: 126, h: 20 },
      cible: { x: 1612, y: 780, w: 104, h: 10 },
    },
    onomatopees: {
      intro: "Ta-daa !", zone: "Oh !", niveau: "Ding !", mort: "Oups !", exploit: "Bravo moi !",
      entraineur: "Leçon !", grimoire: "Grimoire !", quete: "Et hop !", trajet: "On embarque !",
      vol: "Wouah !", marqueur: "Noté !",
      hecatombe: "Encore ?!", malchance: "Aïe !", temeraire: "On y va !", jackpot: "Ça brille !", rafale: "Et hop !",
      demitour: "Pouf !", attente: "Zzz…", egare: "Hum ?",
    },
  },
};

export const PERSONNAGE_PAR_DEFAUT = "jobwow";

/** « partie 7 » ou « épisode 7 » selon la série ; `majuscule` pour un début de phrase ou de carton. */
export function numeroDe(p: PersonnageVideo, n: number, majuscule = false): string {
  const mot = p.motNumero ?? "partie";
  return `${majuscule ? mot[0].toUpperCase() + mot.slice(1) : mot} ${n}`;
}

/** Bornes du découpage d'une longue soirée pour ce personnage, en secondes (15 à 20 minutes par défaut). */
export const bornesParties = (p: PersonnageVideo) => (p.parties ? { min: p.parties.min * 60, max: p.parties.max * 60 } : { min: 15 * 60, max: 20 * 60 });

/** Le personnage d'une narration (id inconnu ou absent : Jobwow). */
export const personnageVideo = (id?: string | null): PersonnageVideo => PERSONNAGES[id ?? ""] ?? PERSONNAGES[PERSONNAGE_PAR_DEFAUT];

/** Le personnage d'après le nom joué noté par la sonde (« Nom-Royaume ») ; null si aucun ne le revendique. */
// WoW n'accepte ni espace ni tiret dans un nom : « Jobwow TheSham » se lit « Jobwowthesham » en jeu
const simplifier = (t: string) => t.normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/[\s'’_]/g, "").toLowerCase();

export function personnageDuJeu(nomEnJeu?: string | null): PersonnageVideo | null {
  const nom = simplifier((nomEnJeu ?? "").split("-")[0]);
  if (!nom) return null;
  return Object.values(PERSONNAGES).find((p) => p.nomsEnJeu.some((x) => simplifier(x) === nom)) ?? null;
}

/** Le personnage d'un fichier d'après le début de son nom (« journal-thesham_2026-11-18_p2.narration.json ») ; null sinon. */
export function personnageDuNom(nom: string): PersonnageVideo | null {
  const b = nom.replace(/^.*[\\/]/, "").toLowerCase();
  return Object.values(PERSONNAGES).sort((a, z) => z.prefixe.length - a.prefixe.length)
    .find((p) => b.startsWith(`${p.prefixe.toLowerCase()}_`)) ?? null;
}
