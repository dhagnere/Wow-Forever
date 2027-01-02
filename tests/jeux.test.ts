import { existsSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { JEUX, type Jeu } from "@/config/jeux";
import { ACTE_1_POE2, BOSS_POE2, EPISODES_POE2, bossPoe2, lienPassage } from "@/content/poe2";
import { jeuDeVideo, lienJeuValide, lireRubriques, reunirJeux, verifierJeu } from "@/modules/veille/jeux/regles";
import { decrireProgression } from "@/lib/progression";

const enPublic = (p: string) => existsSync(path.join(process.cwd(), "public", p));

describe("jeux de la Taverne", () => {
  it("donne à chaque jeu du code une porte complète", () => {
    for (const j of JEUX) {
      expect(verifierJeu(j, enPublic(j.image)), j.nom).toEqual([]);
      expect(j.accrocheEn, j.nom).toBeTruthy();
      for (const r of j.rubriques) expect(lienJeuValide(r.lien), r.lien).toBe(true);
    }
  });

  it("refuse les liens dangereux et les lignes illisibles", () => {
    for (const l of ["javascript:alert(1)", "//exemple.fr", "http://exemple.fr", "/\\exemple.fr", ""]) expect(lienJeuValide(l), l).toBe(false);
    expect(lireRubriques("Débuter | Le premier soir | /articles/a/\n\nBuilds || https://exemple.fr/b").rubriques).toHaveLength(2);
    expect(lireRubriques("Sans lien").erreurs).toHaveLength(1);
  });

  it("n'ouvre pas une porte sans image, accroche ni mention des droits, mais laisse préparer un jeu caché", () => {
    const j = { ...JEUX[0], accroche: "", credit: "" };
    expect(verifierJeu(j, false)).toHaveLength(3);
    expect(verifierJeu({ ...j, etat: "cache" }, false)).toEqual([]);
  });

  it("réunit le code et la base sans perdre l'image d'origine", () => {
    const base: Jeu = { ...JEUX[0], nom: "WoW", image: "", ordre: 99 };
    const r = reunirJeux([base, { ...JEUX[0], slug: "autre", nom: "Autre", image: "/medias/1/", ordre: 1 }]);
    expect(r.map((j) => j.slug)).toEqual(["autre", "path-of-exile-2", "wow-forever"]);
    expect(r[2]).toMatchObject({ nom: "WoW", image: JEUX[0].image });
  });

  it("range une vidéo sous son jeu d'après son titre", () => {
    expect(jeuDeVideo("Path of Exile 2 1.0: My Shadow Campaign", JEUX)?.slug).toBe("path-of-exile-2");
    expect(jeuDeVideo("Journal de Jobwow | WoW Forever", JEUX)?.slug).toBe("wow-forever");
    expect(jeuDeVideo("Un poème du soir", JEUX)).toBeNull();
  });
});

describe("salle Path of Exile 2", () => {
  it("relie les étapes aux fiches, avec des numéros uniques", () => {
    expect(new Set(ACTE_1_POE2.map((e) => e.id)).size).toBe(ACTE_1_POE2.length);
    for (const e of ACTE_1_POE2.filter((x) => x.boss)) expect(bossPoe2(e.boss!)?.zone, e.nom).toBe(e.zone);
    for (const b of BOSS_POE2) expect(ACTE_1_POE2.find((e) => e.boss === b.slug)?.facultatif ?? false, b.nom).toBe(!b.obligatoire);
  });

  it("mène au bon passage de la bonne vidéo", () => {
    expect(lienPassage(bossPoe2("draven")!)).toBe("https://www.youtube.com/watch?v=_iixqIvpIrM&t=368s");
    EPISODES_POE2.forEach((e, i) => { expect(e.numero).toBe(i + 1); expect(enPublic(e.image), e.image).toBe(true); });
  });

  it("résume la progression des deux jeux dans les deux langues", () => {
    expect(decrireProgression("poe2:acte-1", 7)).toMatchObject({ lien: "/jeux/path-of-exile-2/#campagne", bilan: "7 étapes sur 14", part: 50 });
    expect(decrireProgression("poe2:acte-1", 7, "en").lien).toBe("/en/games/path-of-exile-2/#campagne");
    expect(decrireProgression("alliance:humain:mage", 1, "en")).toMatchObject({ lien: "/en/leveling-guide/human/mage/", bilan: "1 quest done", part: null });
  });
});
