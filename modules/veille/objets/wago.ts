/**
 * Accès en lecture à wago.tools : versions du jeu, tables de données (CSV en français) et fichiers bruts (icônes).
 * Le produit suivi est WoW Forever (« wowf ») ; OBJETS_PRODUIT permet d'en viser un autre.
 */

const BASE = "https://wago.tools";
const AGENT = "TaverneEternelle/1.0 (+site de fans)";

export function produit(): string {
  return process.env.OBJETS_PRODUIT?.trim() || "wowf";
}

/** Produit des fichiers de l'Azeroth d'origine (icônes des objets que Forever ne décrit plus) ; OBJETS_PRODUIT_ORIGINE le remplace. */
export function produitOrigine(): string {
  return process.env.OBJETS_PRODUIT_ORIGINE?.trim() || "wow_classic_era";
}

const attendre = (ms: number) => new Promise((ok) => setTimeout(ok, ms));

/**
 * Requête à wago.tools, reprise jusqu'à quatre fois quand le site est saturé (429, 5xx) ou que la connexion tombe :
 * attente de 2, 5, 15 puis 30 s, ou celle demandée par Retry-After (06/12/2026 : les tuiles d'exploration lâchaient au
 * bout de quelques dizaines de requêtes).
 */
async function lire(chemin: string, delaiMs = 120_000): Promise<Response> {
  const pauses = [2_000, 5_000, 15_000, 30_000];
  for (let essai = 0; ; essai++) {
    let r: Response | null = null;
    try {
      r = await fetch(`${BASE}${chemin}`, { headers: { "User-Agent": AGENT }, signal: AbortSignal.timeout(delaiMs) });
    } catch (e) {
      if (essai >= pauses.length) throw new Error(`wago.tools ${chemin.split("?")[0]} : ${e instanceof Error ? e.message : String(e)}`);
      await attendre(pauses[essai]);
      continue;
    }
    if (r.ok) return r;
    const reprendre = r.status === 429 || r.status >= 500;
    if (!reprendre || essai >= pauses.length) throw new Error(`wago.tools ${chemin.split("?")[0]} : HTTP ${r.status}`);
    const demande = Number(r.headers.get("retry-after"));
    await attendre(Number.isFinite(demande) && demande > 0 ? Math.min(demande * 1000, 60_000) : pauses[essai]);
  }
}

/** Dernière version publiée du produit suivi, par exemple « 1.60.1.70707 ». */
export async function derniereVersion(nomProduit: string = produit()): Promise<string> {
  const json = (await (await lire("/api/builds", 30_000)).json()) as Record<string, { version?: string; created_at?: string }[]>;
  const builds = json?.[nomProduit];
  if (!Array.isArray(builds) || !builds.length) throw new Error(`Produit « ${nomProduit} » introuvable sur wago.tools.`);
  const tries = [...builds].sort((a, b) => String(b.created_at ?? "").localeCompare(String(a.created_at ?? "")));
  const v = tries[0]?.version;
  if (!v || !/^[\d.]+$/.test(v)) throw new Error("Version illisible sur wago.tools.");
  return v;
}

/** Table de données du jeu, au format CSV, textes en français. */
export async function tableCsv(nom: string, version: string, locale: "frFR" | "enUS" = "frFR"): Promise<string> {
  const p = new URLSearchParams({ build: version, locale });
  return (await lire(`/db2/${encodeURIComponent(nom)}/csv?${p}`)).text();
}

/** Fichier brut du jeu (icône au format BLP). */
export async function fichierBrut(id: number, version: string): Promise<Buffer> {
  const r = await lire(`/api/casc/${id}?${new URLSearchParams({ build: version })}`, 30_000);
  return Buffer.from(await r.arrayBuffer());
}

/**
 * Même chose, gardé sur le disque (`.cache/wago/<version>/<id>`, hors du dépôt) : un script relancé ne redemande pas les
 * fichiers déjà reçus. Réservé aux scripts lancés sur un PC, jamais au site.
 */
export async function fichierBrutGarde(id: number, version: string): Promise<Buffer> {
  const { mkdir, readFile, writeFile } = await import("node:fs/promises");
  const path = await import("node:path");
  const f = path.join(process.cwd(), ".cache", "wago", version, String(id));
  try { return await readFile(f); } catch { /* pas encore reçu */ }
  const b = await fichierBrut(id, version);
  await mkdir(path.dirname(f), { recursive: true });
  await writeFile(f, b);
  return b;
}
