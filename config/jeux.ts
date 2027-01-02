/**
 * Les jeux de la Taverne. Ceux d'ici ont une salle écrite dans le code ; les autres s'ajoutent depuis /admin/jeux
 * (table « jeux ») et reçoivent la salle générique /jeux/<slug>/. Une ligne de la table portant le même slug remplace
 * les textes, l'image, l'état et l'ordre d'un jeu d'ici.
 */

/** caché : invisible ; annonce : porte fermée, ouverte au vote ; ouvert : la salle est accessible. */
export type EtatJeu = "cache" | "annonce" | "ouvert";

export interface RubriqueJeu {
  titre: string;
  texte: string;
  /** Chemin du site (« /rubriques/… ») ou adresse https. */
  lien: string;
}

export interface Jeu {
  slug: string;
  nom: string;
  accroche: string;
  accrocheEn: string;
  etat: EtatJeu;
  ordre: number;
  /** Couleur claire du jeu (étiquettes, barres), lisible sur fond nuit et sous un texte sombre. */
  couleur: string;
  image: string;
  imageAlt: string;
  /** Cadrage de l'image dans la porte (object-position). */
  cadrage: string;
  /** Mention des droits, affichée dans la salle et au pied du portail. */
  credit: string;
  /** Mots cherchés dans le titre des vidéos de la chaîne pour les ranger sous ce jeu. */
  motsVideo: string[];
  rubriques: RubriqueJeu[];
}

export const JEU_PAR_DEFAUT = "wow-forever";
/** Au-delà, les portes passent sur une seconde rangée. */
export const PORTES_PAR_RANGEE = 5;

export const JEUX: readonly Jeu[] = [
  {
    slug: "wow-forever",
    nom: "WoW Forever",
    accroche: "Le guide de 1 à 60, quête par quête, pour votre race et votre classe.",
    accrocheEn: "The 1-60 guide, quest by quest, for your race and class.",
    etat: "ouvert",
    ordre: 10,
    couleur: "#f0b04e",
    image: "/images/kit/creature-du-vide-dans-une-foret-d-automne-1600.jpg",
    imageAlt: "",
    cadrage: "88% 50%",
    credit: "© Blizzard Entertainment",
    motsVideo: ["WoW", "Warcraft"],
    rubriques: [
      { titre: "Base d'objets", texte: "", lien: "/base-de-donnees/" },
      { titre: "Talents", texte: "", lien: "/classes/" },
    ],
  },
  {
    slug: "path-of-exile-2",
    nom: "Path of Exile 2",
    accroche: "La campagne de Jobwow, morts comprises, et les boss décortiqués.",
    accrocheEn: "Jobwow's campaign, deaths included, and every boss taken apart.",
    etat: "ouvert",
    ordre: 20,
    couleur: "#8fb4ff",
    image: "/images/jeux/path-of-exile-2-guerrier.jpg",
    imageAlt: "",
    cadrage: "38% 20%",
    credit: "© Grinding Gear Games",
    motsVideo: ["Path of Exile", "PoE"],
    rubriques: [
      { titre: "Boss", texte: "", lien: "/jeux/path-of-exile-2/#boss" },
      { titre: "Journal vidéo", texte: "", lien: "/jeux/path-of-exile-2/#videos" },
    ],
  },
];

/** Jeux dont la salle est écrite dans le code : ils ne se suppriment pas depuis l'administration. */
export const SLUGS_JEUX_DU_CODE: readonly string[] = JEUX.map((j) => j.slug);
