/**
 * Range dans le dépôt les tuiles d'exploration reçues de wago.tools (`.cache/wago/<version>/<id>`, ou le dossier donné) :
 * modules/veille/objets/donnees/exploration.json.gz, lu en premier par `preparerPositions`.
 *   npm run base:exploration [-- <dossier .cache/wago>]
 */
import { readdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import path from "node:path";
import { decoderBlp } from "@/modules/veille/objets/blp";
import { FICHIER_EXPLORATION, ecrireReserve, lireReserve, masqueDepuisImage } from "@/modules/veille/scripts/_exploration";

const racine = process.argv[2] ?? path.join(process.cwd(), ".cache", "wago");
const reserve = lireReserve();
const avant = Object.keys(reserve.tuiles).length;
let lues = 0, ignorees = 0;
for (const version of readdirSync(racine)) {
  const d = path.join(racine, version);
  if (!statSync(d).isDirectory()) continue;
  let vues = 0;
  for (const f of readdirSync(d)) {
    if (!/^\d+$/.test(f)) continue;
    const b = readFileSync(path.join(d, f));
    if (b.subarray(0, 4).toString("ascii") !== "BLP2") { ignorees++; continue; }
    try { reserve.tuiles[f] = masqueDepuisImage(decoderBlp(b)); lues++; vues++; } catch { ignorees++; }
  }
  if (vues) reserve.versions.push(version);
}
const sortie = path.join(process.cwd(), FICHIER_EXPLORATION);
const gz = ecrireReserve(reserve);
writeFileSync(sortie, gz);
console.log(`${lues} tuiles lues (${ignorees} ignorées) ; ${Object.keys(reserve.tuiles).length} tuiles gardées (${avant} avant), ${Math.round(gz.length / 1024)} Ko → ${FICHIER_EXPLORATION}`);
