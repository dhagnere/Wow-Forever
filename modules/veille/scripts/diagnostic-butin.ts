import { readFileSync, writeFileSync } from "node:fs";
import { lireCsv } from "./_bases-libres";
import { derniereVersion, tableCsv } from "../objets/wago";

/**
 * Diagnostic ponctuel (non versionné) : le butin des boss lu dans les bases libres existe-t-il dans les fichiers de
 * Forever, et le jeu contient-il un journal des rencontres (JournalInstance, JournalEncounter, JournalEncounterItem) ?
 *   npx tsx modules/veille/scripts/diagnostic-butin.ts   → diagnostic-butin.txt
 */
const sortie: string[] = [];
const log = (s: string) => { sortie.push(s); console.log(s); };

async function table(nom: string, version: string) {
  try {
    const l = lireCsv(await tableCsv(nom, version));
    log(`${nom} : ${l.length} lignes ; colonnes : ${Object.keys(l[0] ?? {}).join(", ")}`);
    return l;
  } catch (e) {
    log(`${nom} : illisible (${e instanceof Error ? e.message : e})`);
    return [];
  }
}

async function main() {
  const version = await derniereVersion();
  log(`Version : ${version}`);
  const donnees = JSON.parse(readFileSync("content/donjons-jeu.json", "utf8"));
  const donjons: any[] = Array.isArray(donnees.donjons) ? donnees.donjons : Object.values(donnees.donjons);

  const sparse = await table("ItemSparse", version);
  const items = await table("Item", version);
  const parId = new Map(sparse.map((s) => [Number(s.ID), s]));
  const classe = new Map(items.map((i) => [Number(i.ID), Number(i.ClassID)]));

  log("\n== Butin des boss (bases libres) présent dans ItemSparse de Forever ==");
  for (const d of donjons) {
    const ids = [...new Set(d.boss.flatMap((b: any) => b.butin.map((x: any) => x.i)))] as number[];
    const presents = ids.filter((i) => parId.has(i));
    const equipe = ids.filter((i) => [2, 4].includes(classe.get(i) ?? -1) || !classe.has(i));
    log(`${d.slug} : ${presents.length}/${ids.length} présents ; absents : ${ids.filter((i) => !parId.has(i)).slice(0, 8).join(", ")}`);
    void equipe;
  }

  log("\n== Objets propres à Forever (identifiant ≥ 200000), armes et armures vertes et mieux ==");
  const neufs = sparse.filter((s) => Number(s.ID) >= 200000 && Number(s.OverallQualityID) >= 2 && [2, 4].includes(classe.get(Number(s.ID)) ?? -1));
  log(`${neufs.length} objets`);
  for (const s of neufs.slice(0, 40)) log(`  ${s.ID} · ${s.Display_lang} · qualité ${s.OverallQualityID} · niv. ${s.ItemLevel} · requis ${s.RequiredLevel} · ${s.Description_lang ?? ""}`);

  log("\n== Journal des rencontres ==");
  const inst = await table("JournalInstance", version);
  const renc = await table("JournalEncounter", version);
  const jitems = await table("JournalEncounterItem", version);
  for (const i of inst) {
    const r = renc.filter((e) => e.JournalInstanceID === i.ID).sort((a, b) => Number(a.OrderIndex) - Number(b.OrderIndex));
    const its = jitems.filter((x) => r.some((e) => e.ID === x.JournalEncounterID));
    log(`Instance ${i.ID} « ${i.Name_lang} » carte ${i.MapID} : ${r.length} rencontres, ${its.length} objets (${its.filter((x) => parId.has(Number(x.ItemID))).length} dans ItemSparse)`);
    for (const e of r.slice(0, 3)) {
      const de = jitems.filter((x) => x.JournalEncounterID === e.ID).map((x) => `${x.ItemID} ${parId.get(Number(x.ItemID))?.Display_lang ?? "?"}`);
      log(`   · ${e.Name_lang} : ${de.slice(0, 6).join(" ; ")}`);
    }
  }
  writeFileSync("diagnostic-butin.txt", sortie.join("\n") + "\n");
  console.log("\ndiagnostic-butin.txt écrit.");
}

main().catch((e) => { console.error("ÉCHEC :", e instanceof Error ? e.message : e); process.exitCode = 1; });
