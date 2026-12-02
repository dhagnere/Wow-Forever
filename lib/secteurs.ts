/**
 * Secteurs des objectifs de quête : où vaincre la créature, où trouver l'objet à rapporter, où activer l'objet du décor.
 *
 * Chaque objectif garde ses propres secteurs (un camp de gnolls, une rive de lac), au lieu d'un centre unique pour toute
 * la quête : un centre commun tombe souvent entre deux camps, là où il n'y a rien à faire. Pour un objet à rapporter,
 * les points sont ceux des créatures qui le lâchent et des coffres ou plantes qui le contiennent, pesés par la chance
 * de butin : un loup qui lâche la patte une fois sur deux compte plus que le chef de meute qui la lâche une fois sur vingt.
 *
 * Utilisé par npm run base:quetes (content/objectifs-jeu.json), puis par npm run addon:base (champ zo de QuestDB.lua).
 */

/** Un point d'apparition, en % de la carte du jeu (UiMap), et son poids (chance de butin, 1 pour une cible directe). */
export interface PointPese { carte: number; x: number; y: number; w: number }

/** Secteur : carte du jeu, centre x, y (en %), rayon (en % de la carte), poids (somme des points). */
export type Secteur = [number, number, number, number, number];

/** Objectif : genre (o objet à rapporter, t créature à vaincre, d objet du décor à activer), nom, secteurs. */
export type ObjectifSecteurs = [genre: "o" | "t" | "d", nom: string, secteurs: Secteur[]];

const arrondi = (v: number) => Math.round(v * 10) / 10;

/**
 * Regroupe les points proches (à moins de `ecart` % de carte l'un de l'autre, de proche en proche) en secteurs.
 * Les secteurs trop faibles à côté du principal (moins de `seuil` de son poids) sont écartés, `max` au plus sont gardés,
 * du plus fourni au moins fourni.
 */
export function regrouperSecteurs(points: PointPese[], { ecart = 5, max = 5, seuil = 0.15, rayonMin = 1.5, rayonMax = 12 } = {}): Secteur[] {
  const pts = points.filter((p) => p.carte > 0 && Number.isFinite(p.x) && Number.isFinite(p.y) && p.w > 0);
  if (!pts.length) return [];
  // Union-find : deux points voisins sur la même carte vont dans le même secteur.
  const parent = pts.map((_, i) => i);
  const racine = (i: number): number => (parent[i] === i ? i : (parent[i] = racine(parent[i])));
  for (let i = 0; i < pts.length; i++) {
    for (let j = i + 1; j < pts.length; j++) {
      if (pts[i].carte !== pts[j].carte) continue;
      if (Math.hypot(pts[i].x - pts[j].x, pts[i].y - pts[j].y) <= ecart) parent[racine(i)] = racine(j);
    }
  }
  const groupes = new Map<number, PointPese[]>();
  pts.forEach((p, i) => {
    const r = racine(i);
    groupes.set(r, [...(groupes.get(r) ?? []), p]);
  });
  const secteurs: Secteur[] = [...groupes.values()].map((g) => {
    const poids = g.reduce((s, p) => s + p.w, 0);
    const cx = g.reduce((s, p) => s + p.x * p.w, 0) / poids;
    const cy = g.reduce((s, p) => s + p.y * p.w, 0) / poids;
    // Le centre pesé peut tomber hors du secteur (un camp en croissant) : on le ramène sur le point le plus proche
    // quand il est à plus d'un écart de tout point, pour que la flèche mène là où il y a quelque chose.
    let x = cx, y = cy;
    const proche = [...g].sort((a, b) => Math.hypot(a.x - cx, a.y - cy) - Math.hypot(b.x - cx, b.y - cy))[0];
    if (Math.hypot(proche.x - cx, proche.y - cy) > ecart) { x = proche.x; y = proche.y; }
    const rayon = Math.min(rayonMax, Math.max(rayonMin, ...g.map((p) => Math.hypot(p.x - x, p.y - y))));
    return [g[0].carte, arrondi(x), arrondi(y), arrondi(rayon), Math.round(poids * 100) / 100];
  });
  secteurs.sort((a, b) => b[4] - a[4] || a[0] - b[0] || a[1] - b[1] || a[2] - b[2]);
  const fort = secteurs[0][4];
  return secteurs.filter((s, i) => i === 0 || s[4] >= fort * seuil).slice(0, max);
}

/**
 * Créatures (ou objets du décor) qui lâchent un objet, des plus sûres aux moins sûres : celles dont la chance est
 * inférieure au cinquième de la meilleure sont écartées (butin de hasard d'un autre monstre), `max` au plus.
 * Chance en % (négative dans CMaNGOS pour un butin de quête : seule sa valeur compte ; 0 dans un groupe : chance égale).
 */
export function meilleuresSources(chances: Map<number, number>, max = 25): [id: number, poids: number][] {
  const liste = [...chances.entries()].map(([id, c]) => [id, c === 0 ? 100 : Math.abs(c)] as [number, number]);
  if (!liste.length) return [];
  const meilleure = Math.max(...liste.map(([, c]) => c));
  return liste
    .filter(([, c]) => c >= meilleure / 5)
    .sort((a, b) => b[1] - a[1] || a[0] - b[0])
    .slice(0, max)
    .map(([id, c]) => [id, Math.round((c / 100) * 1000) / 1000]);
}
