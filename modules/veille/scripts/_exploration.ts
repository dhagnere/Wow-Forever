/**
 * Zones d'exploration des cartes (tuiles WorldMapOverlayTile), gardées dans le dépôt depuis le 06/12/2026 : wago.tools
 * lâchait au bout de quelques dizaines de tuiles, et sans elles les zones voisines se départageaient mal (la Croisée en
 * Durotar). Seul le masque utile est gardé : un bit par pixel, allumé quand l'alpha dépasse 40 (même seuil que le jeu
 * dévoilé dans `preparerPositions`). Les tuiles sont rangées par identifiant de fichier (FileDataID), stable d'une version
 * du jeu à l'autre ; `npm run base:exploration` ajoute celles que `.cache/wago/` a reçues.
 */
import { readFileSync } from "node:fs";
import path from "node:path";
import { gunzipSync, gzipSync } from "node:zlib";
import type { ImageRgba } from "../objets/blp";

export const FICHIER_EXPLORATION = path.join("modules", "veille", "objets", "donnees", "exploration.json.gz");
export const SEUIL_ALPHA = 40;

export interface Masque { largeur: number; hauteur: number; opaque: (x: number, y: number) => boolean }
type Brut = [largeur: number, hauteur: number, bits: string];
export interface Reserve { versions: string[]; tuiles: Record<string, Brut> }

export function masqueDepuisImage(img: ImageRgba): Brut {
  const bits = Buffer.alloc(Math.ceil((img.largeur * img.hauteur) / 8));
  for (let i = 0; i < img.largeur * img.hauteur; i++) if (img.pixels[i * 4 + 3] > SEUIL_ALPHA) bits[i >> 3] |= 1 << (i & 7);
  return [img.largeur, img.hauteur, bits.toString("base64")];
}

export function masqueDepuisBrut([largeur, hauteur, b64]: Brut): Masque {
  const bits = Buffer.from(b64, "base64");
  return { largeur, hauteur, opaque: (x, y) => { const i = y * largeur + x; return (bits[i >> 3] & (1 << (i & 7))) !== 0; } };
}

export function masqueDepuisImageDirecte(img: ImageRgba): Masque {
  return { largeur: img.largeur, hauteur: img.hauteur, opaque: (x, y) => img.pixels[(y * img.largeur + x) * 4 + 3] > SEUIL_ALPHA };
}

export function lireReserve(fichier = path.join(process.cwd(), FICHIER_EXPLORATION)): Reserve {
  try { return JSON.parse(gunzipSync(readFileSync(fichier)).toString("utf8")) as Reserve; }
  catch { return { versions: [], tuiles: {} }; }
}

export function ecrireReserve(r: Reserve): Buffer {
  const tri: Reserve = { versions: [...new Set(r.versions)].sort(), tuiles: Object.fromEntries(Object.entries(r.tuiles).sort((a, b) => Number(a[0]) - Number(b[0]))) };
  return gzipSync(JSON.stringify(tri), { level: 9 });
}
