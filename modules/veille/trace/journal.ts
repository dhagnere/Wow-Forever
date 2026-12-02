import { pool } from "../db/pool";

/**
 * Journal complet de l'addon TaverneTrace (1.3 et plus) : texte de « /tt journal » (format TTJ1) collé dans
 * /admin/journal.
 *
 *   TTJ1
 *   v|<version de l'addon>
 *   r|<route>|<race>|<classe>|<faction>|<début, horodatage>|<version du jeu>
 *   <genre>|<secondes depuis le début>|<carte>|<x>|<y>|<clé=valeur;clé=valeur…>   (une ligne par événement)
 *   l|<p ou o>|<numéro du PNJ ou de l'objet du décor>|<carte>|<x>|<y>|<relevés>|<nom>
 *   fin|<nombre d'événements>
 *
 * Les lieux (l) sont la position des PNJ (p) et des objets du décor (o), relevée là où le joueur était à portée :
 * en leur parlant, en fouillant un corps, en ouvrant un coffre. L'addon les garde d'une route à l'autre : chaque
 * export les redonne tous, un nouvel import met à jour leur nombre de relevés au lieu de l'additionner.
 */

export interface LieuTrace { genre: "p" | "o"; id: number; carte: number; x: number; y: number; releves: number; nom: string }
export interface JournalTrace {
  version: string;
  route: string;
  race: string;
  classe: string;
  faction: string;
  debut: number;
  build: string;
  evenements: number;
  /** Nombre d'événements par genre (prendre, rendre, objectif, butin, victoire, vol…). */
  genres: Record<string, number>;
  lieux: LieuTrace[];
}

const MAX_EVENEMENTS = 60000;
const MAX_LIEUX = 50000;

const texte = (v: string | undefined, max = 120) => (v ?? "").replace(/[\u0000-\u001f]/g, "").trim().slice(0, max);
const nombre = (v: string | undefined, nom: string, ligne: number): number => {
  const n = Number(v);
  if (v === undefined || v === "" || !Number.isFinite(n)) throw new Error(`Ligne ${ligne} : ${nom} illisible (« ${v ?? ""} »).`);
  return n;
};
const entier = (v: string | undefined, nom: string, ligne: number): number => {
  if (!v || !/^\d{1,9}$/.test(v)) throw new Error(`Ligne ${ligne} : ${nom} illisible (« ${v ?? ""} »).`);
  return Number(v);
};

/** Lit le texte collé ; lève une erreur claire au premier défaut (texte tronqué, ligne illisible, total faux). */
export function lireJournalTrace(brut: string): JournalTrace {
  const lignes = brut.replace(/\r/g, "").split("\n").map((l) => l.trim()).filter(Boolean);
  if (lignes[0] !== "TTJ1") throw new Error("Ce n'est pas un journal : le texte doit commencer par TTJ1 (commande /tt journal de TaverneTrace).");
  const j: JournalTrace = { version: "", route: "", race: "", classe: "", faction: "", debut: 0, build: "", evenements: 0, genres: {}, lieux: [] };
  let fin: number | null = null;
  lignes.slice(1).forEach((l, i) => {
    const n = i + 2;
    const champs = l.split("|");
    const genre = champs[0];
    if (genre === "v") { j.version = texte(champs[1], 20); return; }
    if (genre === "r") {
      j.route = texte(champs[1], 80); j.race = texte(champs[2], 30); j.classe = texte(champs[3], 20);
      j.faction = texte(champs[4], 20); j.debut = Number(champs[5]) || 0; j.build = texte(champs[6], 30);
      return;
    }
    if (genre === "fin") { fin = entier(champs[1], "total", n); return; }
    if (genre === "l") {
      const g = champs[1];
      if (g !== "p" && g !== "o") throw new Error(`Ligne ${n} : lieu d'un genre inconnu (« ${g ?? ""} »).`);
      if (j.lieux.length >= MAX_LIEUX) throw new Error(`Plus de ${MAX_LIEUX} lieux : journal refusé.`);
      const x = nombre(champs[4], "x", n), y = nombre(champs[5], "y", n);
      if (x < 0 || x > 100 || y < 0 || y > 100) throw new Error(`Ligne ${n} : position hors de la carte.`);
      j.lieux.push({ genre: g, id: entier(champs[2], "numéro", n), carte: entier(champs[3], "carte", n), x, y,
        releves: Math.max(1, Math.round(nombre(champs[6], "relevés", n))), nom: texte(champs[7]) });
      return;
    }
    if (!/^[a-z][a-z-]{1,24}$/.test(genre ?? "")) throw new Error(`Ligne ${n} : ligne inconnue (« ${l.slice(0, 30)} »).`);
    if (champs.length < 6) throw new Error(`Ligne ${n} : événement incomplet.`);
    if (++j.evenements > MAX_EVENEMENTS) throw new Error(`Plus de ${MAX_EVENEMENTS} événements : journal refusé.`);
    j.genres[genre] = (j.genres[genre] ?? 0) + 1;
  });
  if (fin === null) throw new Error("Journal incomplet : la ligne « fin » manque (texte coupé à la copie ?).");
  if (fin !== j.evenements) throw new Error(`Journal incomplet : ${j.evenements} événements lus sur ${fin} annoncés.`);
  if (!/^[\w.-]{3,80}$/.test(j.route)) throw new Error("Route du journal absente ou illisible (TaverneTrace 1.3 ou plus récent).");
  return j;
}

/**
 * Enregistre un journal : le texte complet et ses comptes (une même route remplace son journal), et les lieux
 * (un lieu déjà connu garde le plus grand nombre de relevés et son nom). Renvoie le nombre de lieux nouveaux.
 */
export async function enregistrerJournalTrace(j: JournalTrace, brut: string): Promise<{ lieux: number; nouveaux: number }> {
  const client = await pool().connect();
  let nouveaux = 0;
  try {
    await client.query("BEGIN");
    await client.query(
      `INSERT INTO trace_journaux (route, version, race, classe, faction, debut, build, evenements, genres, texte)
       VALUES ($1, $2, $3, $4, $5, to_timestamp($6), $7, $8, $9, $10)
       ON CONFLICT (route) DO UPDATE SET version = EXCLUDED.version, race = EXCLUDED.race, classe = EXCLUDED.classe,
         faction = EXCLUDED.faction, debut = EXCLUDED.debut, build = EXCLUDED.build, evenements = EXCLUDED.evenements,
         genres = EXCLUDED.genres, texte = EXCLUDED.texte, recu_le = now()`,
      [j.route, j.version, j.race, j.classe, j.faction, j.debut, j.build, j.evenements, JSON.stringify(j.genres), brut],
    );
    for (const l of j.lieux) {
      const { rows } = await client.query<{ nouveau: boolean }>(
        `INSERT INTO trace_lieux (genre, ident, carte, x, y, releves, nom, route)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
         ON CONFLICT (genre, ident, carte, x, y) DO UPDATE SET releves = GREATEST(trace_lieux.releves, EXCLUDED.releves),
           nom = COALESCE(NULLIF(EXCLUDED.nom, ''), trace_lieux.nom), maj_le = now()
         RETURNING (xmax = 0) AS nouveau`,
        [l.genre, l.id, l.carte, l.x, l.y, l.releves, l.nom, j.route],
      );
      if (rows[0]?.nouveau) nouveaux++;
    }
    await client.query("COMMIT");
  } catch (e) {
    await client.query("ROLLBACK");
    throw e;
  } finally {
    client.release();
  }
  return { lieux: j.lieux.length, nouveaux };
}

export interface JournalImporte { route: string; version: string; race: string; classe: string; faction: string; debut: Date | null; evenements: number; genres: Record<string, number>; recuLe: Date }

/** Journaux importés, le plus récent d'abord (page /admin/journal). */
export async function journauxTrace(): Promise<JournalImporte[]> {
  const { rows } = await pool().query<{ route: string; version: string; race: string; classe: string; faction: string; debut: Date | null; evenements: number; genres: Record<string, number>; recu_le: Date }>(
    "SELECT route, version, race, classe, faction, debut, evenements, genres, recu_le FROM trace_journaux ORDER BY recu_le DESC LIMIT 200",
  );
  return rows.map((r) => ({ route: r.route, version: r.version, race: r.race, classe: r.classe, faction: r.faction, debut: r.debut, evenements: r.evenements, genres: r.genres ?? {}, recuLe: r.recu_le }));
}

/** Lieux relevés en jeu : le plus relevé d'abord ; filtrés sur un genre ou un numéro si demandé. */
export async function lieuxTrace(filtre: { genre?: "p" | "o"; ident?: number; limite?: number } = {}): Promise<LieuTrace[]> {
  const conditions: string[] = [];
  const valeurs: unknown[] = [];
  if (filtre.genre) { valeurs.push(filtre.genre); conditions.push(`genre = $${valeurs.length}`); }
  if (filtre.ident) { valeurs.push(filtre.ident); conditions.push(`ident = $${valeurs.length}`); }
  valeurs.push(Math.min(Math.max(filtre.limite ?? 200, 1), 2000));
  const { rows } = await pool().query<{ genre: "p" | "o"; ident: number; carte: number; x: number; y: number; releves: number; nom: string }>(
    `SELECT genre, ident, carte, x, y, releves, nom FROM trace_lieux ${conditions.length ? `WHERE ${conditions.join(" AND ")}` : ""}
      ORDER BY releves DESC, maj_le DESC LIMIT $${valeurs.length}`,
    valeurs,
  );
  return rows.map((r) => ({ genre: r.genre, id: r.ident, carte: r.carte, x: r.x, y: r.y, releves: r.releves, nom: r.nom }));
}

/** Nombre de lieux relevés par genre (PNJ, objets du décor). */
export async function comptesLieuxTrace(): Promise<{ pnj: number; objets: number }> {
  const { rows } = await pool().query<{ genre: string; n: number }>("SELECT genre, count(DISTINCT ident)::int AS n FROM trace_lieux GROUP BY genre");
  return { pnj: rows.find((r) => r.genre === "p")?.n ?? 0, objets: rows.find((r) => r.genre === "o")?.n ?? 0 };
}

export async function supprimerJournalTrace(route: string): Promise<void> {
  await pool().query("DELETE FROM trace_journaux WHERE route = $1", [route]);
}
