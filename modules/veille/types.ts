import type { SlugRubrique, Pilier } from "@/config/taxonomie";

export type Statut = "brouillon" | "publie" | "supprime";

export interface SourceCitee {
  nom: string;
  url: string;
  titre: string; // titre d'origine
  titreFr?: string; // titre traduit en français (absent sur les articles antérieurs)
  langue?: string; // code ISO de la page d'origine
  /** Affichée en bas de l'article publié (absente sur les articles antérieurs : affichée). */
  publiee?: boolean;
}

export interface Article {
  id: number;
  slug: string;
  titre: string;
  chapo: string;
  corps: string; // Markdown
  avisSilfax: string;
  /** Avis proposé par l'IA, à relire et reprendre par Jobwow. Jamais publié tel quel. */
  avisPropose: string;
  rubrique: SlugRubrique;
  /** Jeu dont parle l'article (slug de config/jeux.ts ou de /admin/jeux). */
  jeu: string;
  etiquettes: string[];
  pilier: Pilier | null;
  description: string;
  accrocheFacebook: string;
  texteFacebook: string;
  sources: SourceCitee[];
  /** Image d'en-tête envoyée par Jobwow (absente : visuel généré par le site). */
  image: { id: number; alt: string; credit: string; /** Légende affichée sous l'image, avant le crédit. */ legende?: string } | null;
  /** Image propre au post Facebook (absente : l'image d'en-tête sert d'aperçu du lien). */
  imageFacebookId: number | null;
  statut: Statut;
  score: number | null;
  origine: "veille" | "manuel";
  creeLe: Date;
  modifieLe: Date;
  publieLe: Date | null;
  facebookPostId: string | null;
  facebookPublieLe: Date | null;
  facebookTentatives: number;
  facebookErreur: string | null;
  /** Reel Facebook publié après le post. */
  facebookReelId: string | null;
  facebookReelErreur: string | null;
  instagramMediaId: string | null;
  instagramErreur: string | null;
  tiktokPublishId: string | null;
  tiktokErreur: string | null;
}

/** Un élément brut lu dans un flux. */
export interface Element {
  sourceId: string;
  sourceNom: string;
  langue: string;
  poids: number;
  video: boolean;
  titre: string;
  url: string;
  /** Site de l'éditeur, pour un lien Google News (sert à retrouver l'adresse directe de l'article). */
  site?: string;
  resume: string;
  publieLe: Date;
  /** Thème suggéré par la source (recherche ciblée). */
  theme?: SlugRubrique;
}

/** Un sujet du jour : un ou plusieurs éléments qui parlent de la même chose. */
export interface Sujet {
  cle: string; // empreinte stable du sujet (URL de l'élément principal)
  titre: string;
  /** Thème détecté par mots-clés : sert au filtrage de la revue et oriente la rédaction. */
  theme: SlugRubrique;
  /** Page pilier probable, si le sujet en désigne une nettement. */
  pilier: Pilier | null;
  elements: Element[];
  score: number;
  detailScore: { sources: number; fraicheur: number; video: number; etranger: number };
}
