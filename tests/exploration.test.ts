import { afterEach, describe, expect, it } from "vitest";
import { versionPrecedente } from "@/modules/veille/scripts/_bases-libres";

// Zones d'exploration : une version du jeu qui ne les donne pas reprend celles des dernières données écrites.

describe("versionPrecedente", () => {
  afterEach(() => { delete process.env.WAGO_VERSION_EXPLORATION; });
  it("donne la version des données déjà écrites quand elle diffère de la version demandée", () => {
    const v = versionPrecedente("9.9.9.99999");
    expect(v).toMatch(/^\d+\.\d+\.\d+\.\d+$/);
    expect(v).not.toBe("9.9.9.99999");
  });
  it("cède la place à WAGO_VERSION_EXPLORATION", () => {
    process.env.WAGO_VERSION_EXPLORATION = "1.60.1.70938";
    expect(versionPrecedente("1.60.1.71309")).toBe("1.60.1.70938");
  });
});
