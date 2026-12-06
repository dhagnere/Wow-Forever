import { writeFileSync } from "node:fs";
import path from "node:path";
import { fichierQuetesClasseTrace } from "@/lib/addon";

/**
 * Écrit les quêtes de classe de Forever pour TaverneTrace (QuetesClasse_Forever.lua) :
 *   npm run addon:classes [-- <dossier TaverneTrace>]
 * Sans dossier : addon/TaverneTrace du dépôt. À relancer après chaque npm run base:quetes.
 */
const dossier = process.argv[2] || path.join(process.cwd(), "addon/TaverneTrace");
const lua = fichierQuetesClasseTrace();
writeFileSync(path.join(dossier, "QuetesClasse_Forever.lua"), lua, "utf8");
console.log(`QuetesClasse_Forever.lua : ${lua.split("\n").filter((l) => l.startsWith("  [")).length} quêtes de classe.`);
