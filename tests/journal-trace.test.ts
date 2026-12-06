import { describe, expect, it } from "vitest";
import { lireJournalTrace } from "@/modules/veille";

const TEXTE = [
  "TTJ1", "v|1.5.0", "r|trace-foret-d-elwynn-1796240000|Human|WARRIOR|Alliance|1796240000|1.60.1.70938",
  "prendre|12|1429|50.0|50.0|action=parler;nom=Vermine kobold;pnj=823;pnjnom=Garde Thomas;q=7",
  "victoire|80|1429|48.0|36.0|niv=2;nom=Vermine kobold;pnj=6;via=cible",
  "objectif|80|1429|48.0|36.0|action=tuer;genre=monster;n=1;o=1;pnj=6;q=7;sur=10",
  "butin|95|1429|60.0|70.0|id=750;n=1;q=1;src=299",
  "l|p|823|1429|50.0|50.0|6|Garde Thomas",
  "l|o|1617|1429|61.2|70.4|2|Feuillargent",
  "fin|4",
].join("\n");

describe("journal de TaverneTrace (format TTJ1)", () => {
  it("lit la route, les événements par genre et les lieux", () => {
    const j = lireJournalTrace(TEXTE);
    expect(j).toMatchObject({ route: "trace-foret-d-elwynn-1796240000", race: "Human", classe: "WARRIOR", faction: "Alliance", evenements: 4 });
    expect(j.genres).toEqual({ prendre: 1, victoire: 1, objectif: 1, butin: 1 });
    expect(j.lieux).toEqual([
      { genre: "p", id: 823, carte: 1429, x: 50, y: 50, releves: 6, nom: "Garde Thomas" },
      { genre: "o", id: 1617, carte: 1429, x: 61.2, y: 70.4, releves: 2, nom: "Feuillargent" },
    ]);
  });

  it("accepte les fins de ligne Windows", () => {
    expect(lireJournalTrace(TEXTE.replace(/\n/g, "\r\n")).evenements).toBe(4);
  });

  it("refuse un texte coupé, un autre code ou un lieu hors de la carte", () => {
    expect(() => lireJournalTrace(TEXTE.replace("fin|4", ""))).toThrow(/incomplet/);
    expect(() => lireJournalTrace(TEXTE.replace("fin|4", "fin|5"))).toThrow(/4 événements lus sur 5/);
    expect(() => lireJournalTrace("TTB1\nfin|0")).toThrow(/TTJ1/);
    expect(() => lireJournalTrace(TEXTE.replace("l|o|1617|1429|61.2", "l|o|1617|1429|161.2"))).toThrow(/hors de la carte/);
    expect(() => lireJournalTrace(TEXTE.replace("l|p|823", "l|x|823"))).toThrow(/genre inconnu/);
    expect(() => lireJournalTrace(TEXTE.replace(/r\|trace[^\n]*/, "r|"))).toThrow(/Route/);
    expect(() => lireJournalTrace(TEXTE.replace("butin|95|1429|60.0|70.0|id=750;n=1;q=1;src=299", "BUTIN!"))).toThrow(/ligne inconnue/);
  });
});
