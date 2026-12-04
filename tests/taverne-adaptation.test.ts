import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// Une route de guerrier humain suivie par un paladin humain : quêtes de classe retirées et ajoutées, maître de classe
// remplacé, d'après les vraies données de TaverneRoutes (World_Forever.lua, Data_Forever.lua).

const addon = (f: string) => readFileSync(path.join(process.cwd(), "addon", f), "utf8");
const avecPK = (code: string) => code.replace(/^local _, PK = \.\.\./m, "local _, PK = 'TaverneRoutes', PK");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

const JEU = `
PK = {} ; JOUEUR = "PALADIN"
function UnitClass() return "Paladin", JOUEUR end
LOCALIZED_CLASS_NAMES_MALE = { PALADIN = "Paladin", WARRIOR = "Guerrier", PRIEST = "Prêtre", ROGUE = "Voleur", MAGE = "Mage", WARLOCK = "Démoniste" }
TT = {}
`;
const ADAPTATION = addon("TaverneTrace/Adaptation.lua").replace(/^local ADDON, TT = \.\.\./m, "local ADDON, TT = 'TaverneTrace', TT");

// Vallée de Northshire (Forêt d'Elwynn, carte 1429) jouée par un guerrier : 783 → 7, puis la lettre du guerrier (3100)
const ROUTE = `
ROUTE = { id = "trace-elwynn-1", name = "Humain Guerrier · Forêt d'Elwynn · 1-4 · départ", race = "Human", classe = "WARRIOR",
  faction = "Alliance", minLevel = 1, maxLevel = 4, steps = {
    { accept = { 783 }, map = 1429, at = { 48.2, 42.9 } },
    { turnin = { 783 }, accept = { 7 }, map = 1429, at = { 48.9, 41.6 } },
    { complete = { 7 }, obj = 1, map = 1429, at = { 52.0, 34.0 } },
    { level = 2 },
    { turnin = { 7 }, accept = { 3100 }, map = 1429, at = { 48.9, 41.6 } },
    { turnin = { 3100 }, map = 1429, at = { 50.2, 42.3 } },
    { manual = true, class = "WARRIOR", npc = "Llane Beshere", map = 1429, at = { 50.2, 42.3 }, text = "Maître de classe (niveau 2) : apprends tes nouveaux sorts." },
    { level = 4 },
  } }
`;

describe("TaverneTrace : une route de guerrier humain suivie par un paladin humain", () => {
  const donnees = [avecPK(addon("TaverneRoutes/World_Forever.lua")), avecPK(addon("TaverneRoutes/Data_Forever.lua"))];

  it("retire la quête du guerrier, ajoute celle du paladin après la quête qui la débloque, change de maître", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, ROUTE, `
local g, b = TT.Adaptation.Adapter(ROUTE, "PALADIN", PK)
local out = {}
for _, s in ipairs(g.steps) do
  local t = {}
  for _, k in ipairs({ "accept", "complete", "turnin" }) do if s[k] then t[#t + 1] = k .. ":" .. table.concat(s[k], ",") end end
  if s.manual then t[#t + 1] = "maitre:" .. tostring(s.npc) .. ":" .. tostring(s.class) end
  if s.level and #t == 0 then t[#t + 1] = "niveau:" .. s.level end
  out[#out + 1] = table.concat(t, " ")
end
return table.concat(out, "|") .. "§" .. table.concat(b.retirees, ",") .. "§" .. table.concat(b.ajoutees, ",") .. "§" .. b.maitres .. "§" .. #ROUTE.steps`);
    const [etapes, retirees, ajoutees, maitres, origine] = r.split("§");
    const l = etapes.split("|");
    expect(retirees).toBe("3100");
    expect(ajoutees.split(",")).toContain("3101");
    expect(maitres).toBe("1");
    expect(origine).toBe("8"); // la route enregistrée n'a pas bougé
    expect(etapes).not.toContain("3100");
    // la lettre du paladin vient après le rendu de « Nettoyer le camp des kobolds » (7), qui la débloque
    const rendu7 = l.findIndex((x) => x.includes("turnin:7"));
    const prise3101 = l.findIndex((x) => x === "accept:3101");
    expect(rendu7).toBeGreaterThanOrEqual(0);
    expect(prise3101).toBeGreaterThan(rendu7);
    expect(l[prise3101 + 1]).toBe("complete:3101");
    expect(l[prise3101 + 2]).toBe("turnin:3101");
    expect(etapes).toContain("maitre:Frère Sammuel:PALADIN");
    // aucune autre quête de classe étrangère au paladin
    expect(etapes).not.toMatch(/\b(1638|1667)\b/);
  });

  it("propose au personnage la route de sa race, adaptée à sa classe, et fait le bilan des autres classes", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, ROUTE, `
local pal = TT.Adaptation.PourPersonnage(ROUTE, PK)
JOUEUR = "WARRIOR"
local guer = TT.Adaptation.PourPersonnage(ROUTE, PK)
local bilan = {}
for _, x in ipairs(TT.Adaptation.Bilan(ROUTE, PK)) do bilan[#bilan + 1] = x.classe .. "+" .. x.ajoutees .. "-" .. x.retirees end
return pal.name .. "§" .. table.concat(pal.races, ",") .. "§" .. tostring(pal.adaptee) .. "§" .. guer.name .. "§" .. tostring(guer.adaptee) .. "§" .. #guer.steps .. "§" .. table.concat(bilan, " ")`);
    const [nomPal, races, adaptee, nomGuer, adapteeGuer, nGuer, bilan] = r.split("§");
    expect(nomPal).toBe("Humain Guerrier · Forêt d'Elwynn · 1-4 · départ · pour Paladin");
    expect(races).toBe("Human");
    expect(adaptee).toBe("PALADIN");
    expect(nomGuer).toBe("Humain Guerrier · Forêt d'Elwynn · 1-4 · départ");
    expect(adapteeGuer).toBe("nil");
    expect(nGuer).toBe("8");
    expect(bilan).toMatch(/PALADIN\+\d+-1/);
    expect(bilan).not.toContain("WARRIOR");
    expect(bilan).toContain("PRIEST");
  });
});
