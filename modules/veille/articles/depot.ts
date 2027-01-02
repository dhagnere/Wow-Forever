import type { PoolClient } from "pg";
import { estPilier, type SlugRubrique } from "@/config/taxonomie";
import { pool } from "../db/pool";
import type { Article, SourceCitee, Statut } from "../types";
import { slugifier } from "./slug";
import { verifierPublication } from "./publication";
import { supprimerSiOrpheline } from "../medias/images";
import { oublierVideo } from "../reels/stockage";

interface Ligne {
  id: number; slug: string; titre: string; chapo: string; corps: string; avis_silfax: string; avis_propose: string;
  rubrique: string; etiquettes: string[]; pilier: string | null; description: string;
  accroche_facebook: string; texte_facebook: string; sources: SourceCitee[]; statut: Statut;
  score: number | null; origine: "veille" | "manuel"; cree_le: Date; modifie_le: Date;
  publie_le: Date | null; facebook_post_id: string | null; facebook_publie_le: Date | null;
  facebook_tentatives: number; facebook_erreur: string | null;
  image_id: number | null; image_alt: string; image_credit: string; image_legende: string; image_facebook_id: number | null;
  facebook_reel_id: string | null; facebook_reel_erreur: string | null;
  instagram_media_id: string | null; instagram_erreur: string | null;
  tiktok_publish_id: string | null; tiktok_erreur: string | null;
  jeu: string;
}

function versArticle(l: Ligne): Article {
  return {
    id: l.id, slug: l.slug, titre: l.titre, chapo: l.chapo, corps: l.corps, avisSilfax: l.avis_silfax, avisPropose: l.avis_propose,
    rubrique: l.rubrique as SlugRubrique, etiquettes: l.etiquettes, pilier: estPilier(l.pilier) ? l.pilier : null,
    description: l.description, accrocheFacebook: l.accroche_facebook, texteFacebook: l.texte_facebook,
    sources: l.sources,
    image: l.image_id ? { id: l.image_id, alt: l.image_alt, credit: l.image_credit, legende: l.image_legende ?? "" } : null,
    imageFacebookId: l.image_facebook_id,
    facebookReelId: l.facebook_reel_id,
    facebookReelErreur: l.facebook_reel_erreur,
    instagramMediaId: l.instagram_media_id,
    instagramErreur: l.instagram_erreur,
    tiktokPublishId: l.tiktok_publish_id,
    tiktokErreur: l.tiktok_erreur,
    jeu: l.jeu,
    statut: l.statut, score: l.score, origine: l.origine, creeLe: l.cree_le,
    modifieLe: l.modifie_le, publieLe: l.publie_le, facebookPostId: l.facebook_post_id,
    facebookPublieLe: l.facebook_publie_le, facebookTentatives: l.facebook_tentatives, facebookErreur: l.facebook_erreur,
  };
}

/** Slug unique : ajoute -2, -3… si nécessaire. */
async function slugLibre(client: PoolClient, titre: string, sauf?: number): Promise<string> {
  const base = slugifier(titre);
  const { rows } = await client.query<{ slug: string }>(
    "SELECT slug FROM articles WHERE (slug = $1 OR slug LIKE $1 || '-%') AND ($2::int IS NULL OR id <> $2)",
    [base, sauf ?? null],
  );
  const pris = new Set(rows.map((r) => r.slug));
  if (!pris.has(base)) return base;
  for (let i = 2; ; i++) if (!pris.has(`${base}-${i}`)) return `${base}-${i}`;
}

export type NouveauBrouillon = Pick<Article, "titre" | "chapo" | "corps" | "rubrique" | "etiquettes" | "pilier" | "description" | "accrocheFacebook" | "texteFacebook" | "sources" | "origine"> & {
  score?: number | null;
  avisPropose?: string;
};

export async function creerBrouillon(b: NouveauBrouillon, cleSujet?: string): Promise<Article> {
  const client = await pool().connect();
  try {
    await client.query("BEGIN");
    const slug = await slugLibre(client, b.titre);
    const { rows } = await client.query<Ligne>(
      `INSERT INTO articles (slug, titre, chapo, corps, rubrique, etiquettes, pilier, description,
         accroche_facebook, texte_facebook, sources, score, origine, avis_propose)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14) RETURNING *`,
      [slug, b.titre, b.chapo, b.corps, b.rubrique, b.etiquettes, b.pilier, b.description,
       b.accrocheFacebook, b.texteFacebook, JSON.stringify(b.sources), b.score ?? null, b.origine, b.avisPropose ?? ""],
    );
    if (cleSujet) {
      await client.query(
        "INSERT INTO veille_sujets (cle, titre, article_id) VALUES ($1,$2,$3) ON CONFLICT (cle) DO NOTHING",
        [cleSujet, b.titre, rows[0].id],
      );
    }
    await client.query("COMMIT");
    return versArticle(rows[0]);
  } catch (e) {
    await client.query("ROLLBACK");
    throw e;
  } finally {
    client.release();
  }
}

export type Modifications = Pick<Article, "titre" | "chapo" | "corps" | "avisSilfax" | "rubrique" | "etiquettes" | "pilier" | "description" | "accrocheFacebook" | "texteFacebook"> & {
  imageAlt: string;
  imageCredit: string;
  /** Légende affichée sous l'image d'en-tête (facultative). */
  imageLegende?: string;
  /** Jeu dont parle l'article (config/jeux.ts) ; absent : inchangé. */
  jeu?: string;
  /** Rangs (à partir de 0) des sources à afficher sur le site ; absent : choix inchangé. */
  sourcesAffichees?: number[];
};

export async function modifier(id: number, m: Modifications): Promise<Article> {
  const client = await pool().connect();
  try {
    const actuel = await client.query<Ligne>("SELECT * FROM articles WHERE id = $1", [id]);
    if (!actuel.rows[0]) throw new Error("Article introuvable.");
    const art = actuel.rows[0];
    const sources = m.sourcesAffichees
      ? art.sources.map((s, i) => ({ ...s, publiee: m.sourcesAffichees!.includes(i) }))
      : art.sources;
    if (art.statut === "publie") {
      const erreurs = verifierPublication({
        ...m,
        sources,
        origine: art.origine,
        image: art.image_id ? { id: art.image_id, alt: m.imageAlt, credit: m.imageCredit, legende: m.imageLegende ?? "" } : null,
      });
      if (erreurs.length) throw new ErreurPublication(erreurs);
    }
    // Le slug d'un article publié ne change plus : les liens partagés doivent rester valides.
    const slug = art.statut === "publie" ? art.slug : await slugLibre(client, m.titre, id);
    const { rows } = await client.query<Ligne>(
      `UPDATE articles SET slug=$2, titre=$3, chapo=$4, corps=$5, avis_silfax=$6, rubrique=$7, etiquettes=$8,
         pilier=$9, description=$10, accroche_facebook=$11, texte_facebook=$12, image_alt=$13, image_credit=$14,
         sources=$15, image_legende=COALESCE($16, image_legende), jeu=COALESCE($17, jeu), modifie_le=now()
       WHERE id=$1 RETURNING *`,
      [id, slug, m.titre, m.chapo, m.corps, m.avisSilfax, m.rubrique, m.etiquettes, m.pilier,
       m.description, m.accrocheFacebook, m.texteFacebook, m.imageAlt.trim(), m.imageCredit.trim(), JSON.stringify(sources),
       m.imageLegende === undefined ? null : m.imageLegende.trim().slice(0, 200), m.jeu ?? null],
    );
    // Titre, accroche ou rubrique ont pu changer : la vidéo du Reel sera refabriquée au prochain besoin.
    await oublierVideo(id);
    return versArticle(rows[0]);
  } finally {
    client.release();
  }
}

export class ErreurPublication extends Error {
  constructor(public erreurs: string[]) {
    super(erreurs.join(" "));
  }
}

export async function publier(id: number): Promise<Article> {
  const a = await lireParId(id);
  if (!a) throw new Error("Article introuvable.");
  const erreurs = verifierPublication(a, { exigerImage: true });
  if (erreurs.length) throw new ErreurPublication(erreurs);
  const { rows } = await pool().query<Ligne>(
    "UPDATE articles SET statut='publie', publie_le=COALESCE(publie_le, now()), modifie_le=now() WHERE id=$1 RETURNING *",
    [id],
  );
  return versArticle(rows[0]);
}

/**
 * Associe une image (déjà enregistrée) à un article, ou la retire (null).
 * L'image remplacée est supprimée si plus aucun article ne l'utilise.
 */
export async function definirImage(id: number, emplacement: "une" | "facebook", mediaId: number | null): Promise<void> {
  const colonne = emplacement === "une" ? "image_id" : "image_facebook_id";
  const { rows } = await pool().query<{ ancien: number | null }>(
    `UPDATE articles a SET ${colonne} = $2, modifie_le = now()
     FROM (SELECT ${colonne} AS ancien FROM articles WHERE id = $1) avant
     WHERE a.id = $1 RETURNING avant.ancien`,
    [id, mediaId],
  );
  const ancien = rows[0]?.ancien ?? null;
  if (ancien && ancien !== mediaId) await supprimerSiOrpheline(ancien);
  if (emplacement === "une") await oublierVideo(id);
}

/** Description et crédit de l'image d'en-tête (image proposée par le site, ajoutée à l'enregistrement). */
export async function renseignerImage(id: number, alt: string, credit: string): Promise<void> {
  await pool().query("UPDATE articles SET image_alt = $2, image_credit = $3 WHERE id = $1", [id, alt.trim().slice(0, 200), credit.trim().slice(0, 160)]);
}

/** Conserve la dernière proposition d'avis de l'IA (n'écrit jamais dans l'avis de Jobwow). */
export async function enregistrerAvisPropose(id: number, avis: string): Promise<void> {
  await pool().query("UPDATE articles SET avis_propose = $2 WHERE id = $1", [id, avis]);
}

export async function changerStatut(id: number, statut: Exclude<Statut, "publie">): Promise<void> {
  await pool().query("UPDATE articles SET statut=$2, modifie_le=now() WHERE id=$1", [id, statut]);
}

export async function lireParId(id: number): Promise<Article | null> {
  const { rows } = await pool().query<Ligne>("SELECT * FROM articles WHERE id=$1", [id]);
  return rows[0] ? versArticle(rows[0]) : null;
}

/** Article par son adresse, quel que soit son statut (aperçus de l'administration). */
export async function lireParSlug(slug: string): Promise<Article | null> {
  const { rows } = await pool().query<Ligne>("SELECT * FROM articles WHERE slug=$1", [slug]);
  return rows[0] ? versArticle(rows[0]) : null;
}

export async function lirePublie(slug: string): Promise<Article | null> {
  const { rows } = await pool().query<Ligne>("SELECT * FROM articles WHERE slug=$1 AND statut='publie'", [slug]);
  return rows[0] ? versArticle(rows[0]) : null;
}

export interface FiltrePublies {
  jeu?: string;
  rubrique?: string;
  pilier?: string;
  limite?: number;
  decalage?: number;
  sauf?: number;
}

export async function listerPublies(f: FiltrePublies = {}): Promise<Article[]> {
  const { rows } = await pool().query<Ligne>(
    `SELECT * FROM articles WHERE statut='publie'
       AND ($1::text IS NULL OR rubrique=$1) AND ($2::text IS NULL OR pilier=$2) AND ($3::int IS NULL OR id<>$3) AND ($6::text IS NULL OR jeu=$6)
     ORDER BY publie_le DESC LIMIT $4 OFFSET $5`,
    [f.rubrique ?? null, f.pilier ?? null, f.sauf ?? null, f.limite ?? 20, f.decalage ?? 0, f.jeu ?? null],
  );
  return rows.map(versArticle);
}

/** Recherche plein texte simple dans les articles en ligne (titre, chapô, corps, étiquettes). */
export async function rechercherPublies(requete: string, limite = 30): Promise<Article[]> {
  const mots = requete.trim().split(/\s+/).filter((m) => m.length >= 2).slice(0, 6);
  if (!mots.length) return [];
  // Chaque mot doit apparaître ; les caractères spéciaux de LIKE sont neutralisés.
  const motifs = mots.map((m) => `%${m.replace(/[\\%_]/g, (c) => `\\${c}`)}%`);
  const conditions = motifs.map((_, i) => `(titre ILIKE $${i + 1} OR chapo ILIKE $${i + 1} OR corps ILIKE $${i + 1} OR array_to_string(etiquettes, ' ') ILIKE $${i + 1})`);
  const { rows } = await pool().query<Ligne>(
    `SELECT * FROM articles WHERE statut='publie' AND ${conditions.join(" AND ")}
     ORDER BY (titre ILIKE $1) DESC, publie_le DESC LIMIT ${Math.min(Math.max(limite, 1), 100)}`,
    motifs,
  );
  return rows.map(versArticle);
}

export async function compterPublies(rubrique?: string): Promise<number> {
  const { rows } = await pool().query<{ n: string }>(
    "SELECT count(*) AS n FROM articles WHERE statut='publie' AND ($1::text IS NULL OR rubrique=$1)",
    [rubrique ?? null],
  );
  return Number(rows[0].n);
}

/** Liste de la relecture : la plus récente d'abord (par défaut), ou la mieux notée par la veille (`tri` « score »). */
export async function listerPourAdmin(statut: Statut, rubrique?: string, tri: "date" | "score" = "date"): Promise<Article[]> {
  const date = statut === "brouillon" ? "cree_le" : "COALESCE(publie_le, modifie_le)";
  const ordre = tri === "score" ? `score DESC NULLS LAST, ${date} DESC` : `${date} DESC, score DESC NULLS LAST`;
  const { rows } = await pool().query<Ligne>(
    `SELECT * FROM articles WHERE statut=$1 AND ($2::text IS NULL OR rubrique=$2) ORDER BY ${ordre} LIMIT 200`,
    [statut, rubrique ?? null],
  );
  return rows.map(versArticle);
}

/** Nombre d'articles par rubrique et par statut : montre les pages de thème à alimenter. */
export async function compterParRubrique(): Promise<Record<string, Partial<Record<Statut, number>>>> {
  const { rows } = await pool().query<{ rubrique: string; statut: Statut; n: string }>(
    "SELECT rubrique, statut, count(*) AS n FROM articles GROUP BY rubrique, statut",
  );
  const r: Record<string, Partial<Record<Statut, number>>> = {};
  for (const l of rows) (r[l.rubrique] ??= {})[l.statut] = Number(l.n);
  return r;
}

/** Pour le plan du site : slugs et dates de tous les articles publiés. */
export async function listerPourPlan(): Promise<{ slug: string; modifieLe: Date }[]> {
  const { rows } = await pool().query<{ slug: string; modifie_le: Date }>(
    "SELECT slug, modifie_le FROM articles WHERE statut='publie' ORDER BY publie_le DESC",
  );
  return rows.map((r) => ({ slug: r.slug, modifieLe: r.modifie_le }));
}

export async function sujetsDejaTraites(cles: string[]): Promise<Set<string>> {
  if (!cles.length) return new Set();
  const { rows } = await pool().query<{ cle: string }>("SELECT cle FROM veille_sujets WHERE cle = ANY($1)", [cles]);
  return new Set(rows.map((r) => r.cle));
}

/**
 * Fenêtre du relais : 7 jours après la mise en ligne, ou après la dernière relance manuelle
 * (bouton de l'éditeur, `relancerRelais`).
 */
const FENETRE_RELAIS = "(publie_le > now() - interval '7 days' OR relais_relance_le > now() - interval '7 days')";

/**
 * Relance à la main les publications en échec d'un article en ligne (post et Reel Facebook, Instagram, TikTok) :
 * compteurs d'essais remis à zéro, nouvelle fenêtre de 7 jours. Rien ne part tout de suite : le relais horaire
 * s'en charge, avec ses règles habituelles (8h-22h, trois publications par heure et par réseau).
 * Un réseau déjà publié n'est pas touché. Renvoie false si l'article n'est pas en ligne.
 */
export async function relancerRelais(id: number): Promise<boolean> {
  const { rowCount } = await pool().query(
    `UPDATE articles SET relais_relance_le = now(),
       facebook_tentatives = CASE WHEN facebook_post_id IS NULL THEN 0 ELSE facebook_tentatives END,
       facebook_erreur = CASE WHEN facebook_post_id IS NULL THEN NULL ELSE facebook_erreur END,
       facebook_reel_tentatives = CASE WHEN facebook_reel_id IS NULL THEN 0 ELSE facebook_reel_tentatives END,
       facebook_reel_erreur = CASE WHEN facebook_reel_id IS NULL THEN NULL ELSE facebook_reel_erreur END,
       instagram_tentatives = CASE WHEN instagram_media_id IS NULL THEN 0 ELSE instagram_tentatives END,
       instagram_erreur = CASE WHEN instagram_media_id IS NULL THEN NULL ELSE instagram_erreur END,
       tiktok_tentatives = CASE WHEN tiktok_publish_id IS NULL THEN 0 ELSE tiktok_tentatives END,
       tiktok_erreur = CASE WHEN tiktok_publish_id IS NULL THEN NULL ELSE tiktok_erreur END
     WHERE id = $1 AND statut = 'publie'`,
    [id],
  );
  return (rowCount ?? 0) > 0;
}

/** Articles publiés en attente de relais Facebook (7 jours, 3 tentatives au plus). */
export async function enAttenteFacebook(limite: number): Promise<Article[]> {
  const { rows } = await pool().query<Ligne>(
    `SELECT * FROM articles WHERE statut='publie' AND facebook_post_id IS NULL AND facebook_tentatives < 3
       AND ${FENETRE_RELAIS} ORDER BY publie_le ASC LIMIT $1`,
    [limite],
  );
  return rows.map(versArticle);
}

export async function relaisFacebookReussi(id: number, postId: string): Promise<void> {
  await pool().query(
    "UPDATE articles SET facebook_post_id=$2, facebook_publie_le=now(), facebook_erreur=NULL WHERE id=$1",
    [id, postId],
  );
}

export async function relaisFacebookEchoue(id: number, erreur: string): Promise<void> {
  await pool().query(
    "UPDATE articles SET facebook_tentatives=facebook_tentatives+1, facebook_erreur=$2 WHERE id=$1",
    [id, erreur.slice(0, 1000)],
  );
}

/** Articles dont le post est parti et dont le Reel reste à publier (7 derniers jours, 3 tentatives au plus). */
export async function reelsEnAttente(limite: number): Promise<Article[]> {
  const { rows } = await pool().query<Ligne>(
    `SELECT * FROM articles WHERE statut='publie' AND facebook_post_id IS NOT NULL AND facebook_reel_id IS NULL
       AND facebook_reel_tentatives < 3 AND ${FENETRE_RELAIS} ORDER BY publie_le ASC LIMIT $1`,
    [limite],
  );
  return rows.map(versArticle);
}

export async function reelReussi(id: number, reelId: string): Promise<void> {
  await pool().query("UPDATE articles SET facebook_reel_id=$2, facebook_reel_le=now(), facebook_reel_erreur=NULL WHERE id=$1", [id, reelId]);
}

export async function reelEchoue(id: number, erreur: string): Promise<void> {
  await pool().query(
    "UPDATE articles SET facebook_reel_tentatives=facebook_reel_tentatives+1, facebook_reel_erreur=$2 WHERE id=$1",
    [id, erreur.slice(0, 1000)],
  );
}

export async function reelsCetteHeure(): Promise<number> {
  const { rows } = await pool().query<{ n: string }>("SELECT count(*) AS n FROM articles WHERE facebook_reel_le > now() - interval '1 hour'");
  return Number(rows[0].n);
}

/** Colonnes de suivi par réseau (liste fermée : jamais de nom de colonne venu de l'extérieur). */
const COLONNES_RESEAU = {
  instagram: { id: "instagram_media_id", le: "instagram_le", tentatives: "instagram_tentatives", erreur: "instagram_erreur" },
  tiktok: { id: "tiktok_publish_id", le: "tiktok_le", tentatives: "tiktok_tentatives", erreur: "tiktok_erreur" },
} as const;
export type ReseauSuivi = keyof typeof COLONNES_RESEAU;

/** Articles en ligne à publier sur un réseau (7 derniers jours, 3 tentatives au plus). */
export async function aRelayer(reseau: ReseauSuivi, limite: number): Promise<Article[]> {
  const c = COLONNES_RESEAU[reseau];
  const { rows } = await pool().query<Ligne>(
    `SELECT * FROM articles WHERE statut='publie' AND ${c.id} IS NULL AND ${c.tentatives} < 3
       AND ${FENETRE_RELAIS} ORDER BY publie_le ASC LIMIT $1`,
    [limite],
  );
  return rows.map(versArticle);
}

export async function relaiReussi(reseau: ReseauSuivi, id: number, identifiant: string): Promise<void> {
  const c = COLONNES_RESEAU[reseau];
  await pool().query(`UPDATE articles SET ${c.id}=$2, ${c.le}=now(), ${c.erreur}=NULL WHERE id=$1`, [id, identifiant]);
}

export async function relaiEchoue(reseau: ReseauSuivi, id: number, erreur: string): Promise<void> {
  const c = COLONNES_RESEAU[reseau];
  await pool().query(`UPDATE articles SET ${c.tentatives}=${c.tentatives}+1, ${c.erreur}=$2 WHERE id=$1`, [id, erreur.slice(0, 1000)]);
}

export async function relaisCetteHeure(reseau: ReseauSuivi): Promise<number> {
  const c = COLONNES_RESEAU[reseau];
  const { rows } = await pool().query<{ n: string }>(`SELECT count(*) AS n FROM articles WHERE ${c.le} > now() - interval '1 hour'`);
  return Number(rows[0].n);
}

export async function relaisFacebookCetteHeure(): Promise<number> {
  const { rows } = await pool().query<{ n: string }>(
    "SELECT count(*) AS n FROM articles WHERE facebook_publie_le > now() - interval '1 hour'",
  );
  return Number(rows[0].n);
}

/** Articles dont une source au moins pointe encore vers Google News (correction des liens). */
export async function articlesAvecLiensGoogleNews(): Promise<{ id: number; titre: string; sources: SourceCitee[] }[]> {
  const { rows } = await pool().query<{ id: number; titre: string; sources: SourceCitee[] }>(
    "SELECT id, titre, sources FROM articles WHERE sources::text LIKE '%news.google.com%' ORDER BY id",
  );
  return rows;
}

/** Remplace les sources d'un article par leur version corrigée (même nombre, même ordre) ; le reste ne change pas. */
export async function remplacerSourcesCorrigees(id: number, corrigees: SourceCitee[]): Promise<void> {
  const { rows } = await pool().query<{ sources: SourceCitee[] }>("SELECT sources FROM articles WHERE id = $1", [id]);
  const actuelles = rows[0]?.sources;
  if (!actuelles || actuelles.length !== corrigees.length) return;
  const sources = actuelles.map((s, i) => {
    const c = corrigees[i];
    return /^https?:\/\//.test(c.url) ? { ...s, nom: c.nom || s.nom, titre: c.titre || s.titre, titreFr: c.titreFr ?? s.titreFr, url: c.url } : s;
  });
  await pool().query("UPDATE articles SET sources = $2 WHERE id = $1", [id, JSON.stringify(sources)]);
}

// ---------------------------------------------------------------- Version anglaise (table articles_en)

/** Articles en ligne qui ont leur traduction anglaise, champs de texte remplacés par l'anglais. */
const SELECT_EN = `SELECT a.*, e.titre AS en_titre, e.chapo AS en_chapo, e.corps AS en_corps, e.avis AS en_avis,
    e.description AS en_description, e.etiquettes AS en_etiquettes, e.legende AS en_legende
  FROM articles a JOIN articles_en e ON e.article_id = a.id WHERE a.statut = 'publie'`;

type LigneEn = Ligne & { en_titre: string; en_chapo: string; en_corps: string; en_avis: string; en_description: string; en_etiquettes: string[]; en_legende: string };
const versArticleEn = (l: LigneEn): Article => {
  const a = versArticle(l);
  return {
    ...a, titre: l.en_titre, chapo: l.en_chapo, corps: l.en_corps, avisSilfax: l.en_avis, description: l.en_description, etiquettes: l.en_etiquettes,
    image: a.image ? { ...a.image, legende: l.en_legende ?? "" } : null,
  };
};

/** Article en ligne, en anglais ; null s'il n'est pas (encore) traduit. */
export async function lirePublieEn(slug: string): Promise<Article | null> {
  const { rows } = await pool().query<LigneEn>(`${SELECT_EN} AND a.slug = $1`, [slug]);
  return rows[0] ? versArticleEn(rows[0]) : null;
}

export async function listerPubliesEn(f: FiltrePublies = {}): Promise<Article[]> {
  const { rows } = await pool().query<LigneEn>(
    `${SELECT_EN} AND ($1::text IS NULL OR a.rubrique=$1) AND ($2::text IS NULL OR a.pilier=$2) AND ($3::int IS NULL OR a.id<>$3) AND ($6::text IS NULL OR a.jeu=$6)
     ORDER BY a.publie_le DESC LIMIT $4 OFFSET $5`,
    [f.rubrique ?? null, f.pilier ?? null, f.sauf ?? null, f.limite ?? 20, f.decalage ?? 0, f.jeu ?? null],
  );
  return rows.map(versArticleEn);
}

export async function compterPubliesEn(rubrique?: string): Promise<number> {
  const { rows } = await pool().query<{ n: number }>(
    "SELECT count(*)::int AS n FROM articles a JOIN articles_en e ON e.article_id = a.id WHERE a.statut='publie' AND ($1::text IS NULL OR a.rubrique=$1)",
    [rubrique ?? null],
  );
  return rows[0]?.n ?? 0;
}

export async function compterParRubriqueEn(): Promise<Record<string, number>> {
  const { rows } = await pool().query<{ rubrique: string; n: number }>(
    "SELECT a.rubrique, count(*)::int AS n FROM articles a JOIN articles_en e ON e.article_id = a.id WHERE a.statut='publie' GROUP BY a.rubrique",
  );
  return Object.fromEntries(rows.map((r) => [r.rubrique, r.n]));
}

/** Pour le plan du site : les articles en ligne qui ont leur version anglaise. */
export async function listerTraduitsPourPlan(): Promise<{ slug: string; modifieLe: Date }[]> {
  const { rows } = await pool().query<{ slug: string; modifie_le: Date }>(
    "SELECT a.slug, GREATEST(a.modifie_le, e.traduit_le) AS modifie_le FROM articles a JOIN articles_en e ON e.article_id = a.id WHERE a.statut='publie'",
  );
  return rows.map((r) => ({ slug: r.slug, modifieLe: r.modifie_le }));
}

/** Recherche dans les articles traduits, sur le texte anglais (titre, chapô, corps, étiquettes). */
export async function rechercherPubliesEn(requete: string, limite = 30): Promise<Article[]> {
  const mots = requete.trim().split(/\s+/).filter((m) => m.length >= 2).slice(0, 6);
  if (!mots.length) return [];
  // Chaque mot doit apparaître ; les caractères spéciaux de LIKE sont neutralisés.
  const motifs = mots.map((m) => `%${m.replace(/[\\%_]/g, (c) => `\\${c}`)}%`);
  const conditions = motifs.map((_, i) => `(e.titre ILIKE $${i + 1} OR e.chapo ILIKE $${i + 1} OR e.corps ILIKE $${i + 1} OR array_to_string(e.etiquettes, ' ') ILIKE $${i + 1})`);
  const { rows } = await pool().query<LigneEn>(
    `${SELECT_EN} AND ${conditions.join(" AND ")} ORDER BY (e.titre ILIKE $1) DESC, a.publie_le DESC LIMIT ${Math.min(Math.max(limite, 1), 100)}`,
    motifs,
  );
  return rows.map(versArticleEn);
}
