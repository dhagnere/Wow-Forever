import { readFileSync } from "node:fs";
import { afterEach, describe, expect, it } from "vitest";
import { versionPrecedente } from "@/modules/veille/scripts/_bases-libres";
import { lireReserve, masqueDepuisBrut, masqueDepuisImage, masqueDepuisImageDirecte } from "@/modules/veille/scripts/_exploration";

// Zones d'exploration : gardées dans le dépôt, reprises de la version précédente si besoin, et contrôlées sur des PNJ
// témoins (06/12/2026 : sans elles, la Croisée tombait en Durotar et Brill dans les Maleterres de l'Ouest).

describe("versionPrecedente", () => {
  afterEach(() => { delete process.env.WAGO_VERSION_EXPLORATION; });
  it("donne la version des données déjà écrites quand elle diffère de la version demandée", () => {
    const v = versionPrecedente("9.9.9.99999");
    expect(v).toMatch(/^\d+\.\d+\.\d+\.\d+$/);
  });
  it("cède la place à WAGO_VERSION_EXPLORATION", () => {
    process.env.WAGO_VERSION_EXPLORATION = "1.60.1.70938";
    expect(versionPrecedente("1.60.1.71309")).toBe("1.60.1.70938");
  });
});

describe("tuiles d'exploration du dépôt", () => {
  it("gardent le masque de l'image (alpha au-dessus de 40)", () => {
    const largeur = 5, hauteur = 3, pixels = Buffer.alloc(largeur * hauteur * 4);
    [0, 4, 7, 14].forEach((i) => { pixels[i * 4 + 3] = 200; });
    pixels[2 * 4 + 3] = 40;
    const img = { largeur, hauteur, pixels };
    const a = masqueDepuisBrut(masqueDepuisImage(img)), b = masqueDepuisImageDirecte(img);
    for (let y = 0; y < hauteur; y++) for (let x = 0; x < largeur; x++) expect(a.opaque(x, y)).toBe(b.opaque(x, y));
    expect([a.opaque(0, 0), a.opaque(2, 0), a.opaque(4, 0), a.opaque(4, 2)]).toEqual([true, false, true, true]);
  });
  it("couvrent les cartes du jeu (plus de 600 tuiles)", () => {
    const r = lireReserve();
    expect(Object.keys(r.tuiles).length).toBeGreaterThan(600);
    expect(r.versions.length).toBeGreaterThan(0);
  });
});

describe("PNJ témoins des quêtes de classe", () => {
  const q = JSON.parse(readFileSync("content/quetes-jeu.json", "utf8")).quetes;
  const lieu = (id: number, cle: "donneurs" | "receveurs" = "donneurs") => q[id][cle][0].l?.lieu;
  it("restent dans leur village", () => {
    expect(lieu(1502, "receveurs")).toBe("les-tarides"); // Thun'grim Mirefeu, la Croisée
    expect(lieu(1478)).toBe("clairieres-de-tirisfal"); // Ageron Kargal, Brill
    expect(lieu(220)).toBe("les-tarides"); // Brine
    expect(lieu(63)).toBe("les-tarides"); // Islen Oeil-des-rivières
  });
});
