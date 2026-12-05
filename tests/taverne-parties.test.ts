import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace : plan du guide en six parties par faction (départ, liaison, quatre parties communes), nommage,
// enchaînement d'une partie à la suivante dans TaverneRoutes et couverture partie par partie.

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneTrace", f), "utf8");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

const JEU = `
local function objet() return setmetatable({}, { __index = function(_, k) if type(k) == "string" and k:match("^[A-Z]") then return function() end end end }) end
CreateFrame = function() return objet() end
SlashCmdList = {} ; C_Timer = { After = function() end } ; hooksecurefunc = function() end
unpack = table.unpack ; time = os.time ; date = os.date
RACE, CLASSE = "Gnome", "MAGE"
function UnitClass() return CLASSE, CLASSE end
function UnitRace() return RACE, RACE end
function UnitFactionGroup() return "Alliance" end
LOCALIZED_CLASS_NAMES_MALE = { MAGE = "Mage", SHAMAN = "Chaman", WARRIOR = "Guerrier" }
local NOMS = { [1426] = "Dun Morogh", [1432] = "Loch Modan", [1436] = "Marche de l'Ouest", [1433] = "Les Carmines", [1424] = "Contreforts de Hautebrande", [2521] = "Île de Zéphras" }
C_Map = { GetMapInfo = function(id) return { name = NOMS[id] } end }
TaverneRoutes = { guides = {}, guideOrder = {}, char = {} }
function TaverneRoutes:RegisterGuide(g) if not self.guides[g.id] then table.insert(self.guideOrder, g.id) end self.guides[g.id] = g end
`;

const ADDON = `
TT = {} ; assert(load(${JSON.stringify(lire("Core.lua"))}, "Core.lua", "t", _ENV))("TaverneTrace", TT)
assert(load(${JSON.stringify(lire("Adaptation.lua"))}, "Adaptation.lua", "t", _ENV))("TaverneTrace", TT)
assert(load(${JSON.stringify(lire("Parties.lua"))}, "Parties.lua", "t", _ENV))("TaverneTrace", TT)
TT.Print = function() end
function R(id, race, classe, carte, a, b, debut)
  return { id = id, race = race, classe = classe, faction = (race == "Orc" or race == "Troll") and "Horde" or "Alliance", minLevel = a, maxLevel = b,
    debut = debut or a, steps = { { map = carte, accept = { 9000000 + a } }, { level = b } }, quests = {} }
end
`;

describe("TaverneTrace : parties du guide", () => {
  it("range chaque route dans sa partie et la nomme", () => {
    const r = executer(JEU, ADDON, `
local P = TT.Parties
local function rang(g) local a, b = P.PartieDe(g) return a .. "-" .. b end
return table.concat({
  rang(R("t1", "Dwarf", "SHAMAN", 1426, 1, 11)),
  rang(R("t2", "Dwarf", "SHAMAN", 1432, 12, 18)),
  rang(R("t3", "Dwarf", "SHAMAN", 1433, 20, 27)),
  rang(R("t4", "Orc", "WARRIOR", 1424, 25, 30)),       -- Hautebrande : partie 3 pour la Horde
  rang(R("t5", "Human", "WARRIOR", 1424, 32, 38)),     -- et partie 4 pour l'Alliance
  rang(R("t6", "Dwarf", "SHAMAN", 1426, 1, 20)),       -- rassemblée : départ et liaison
  rang(R("t7", "Skyborne", "MAGE", 2521, 1, 10)),
  TT.NomAuto(R("t8", "Dwarf", "SHAMAN", 1426, 1, 11)),
  TT.NomAuto(R("t9", "Dwarf", "SHAMAN", 1426, 1, 20)),
  select(2, P.PartiePour("Alliance", 1432, 14)).nom, (P.PartiePour("Alliance", 1426, 30)),
}, "|")`);
    expect(r.split("|")).toEqual([
      "1-1", "2-2", "3-3", "3-3", "4-4", "1-2", "1-1",
      "Partie 1 · Dun Morogh · 1-11", "Parties 1-2 · Dun Morogh · 1-20",
      "Liaison", "3",
    ]);
  });

  it("mène chaque route à la partie suivante qui convient au personnage, la liaison de sa race d'abord", () => {
    const r = executer(JEU, ADDON, `
-- quatre personnages différents : aucune chaîne de séances, seul le plan des parties les relie
TT.db = { routes = {
  dun = R("trace-dun", "Dwarf", "SHAMAN", 1426, 1, 11, 10),
  marche = R("trace-marche", "Human", "WARRIOR", 1436, 11, 20, 20),
  loch = R("trace-loch", "Gnome", "MAGE", 1432, 11, 20, 30),
  carm = R("trace-carm", "Dwarf", "WARRIOR", 1433, 20, 29, 40),
}, journaux = {} }
TT:RechainerEtNommer()
local G = TaverneRoutes.guides
local gnome = table.concat({ tostring(G["trace-dun"].next), tostring(G["trace-loch"].next), tostring(G["trace-marche"].next), tostring(G["trace-carm"].next) }, ",")
RACE = "Human"
TT:ReproposerTout()
local humain = tostring(G["trace-dun"].next)
local cp = TT.Parties.Couverture(TT.db.routes, "Alliance")
return gnome .. "|" .. humain .. "|" .. cp.n .. "/" .. cp.total`);
    const [gnome, humain, couverture] = r.split("|");
    expect(gnome).toBe("trace-loch,trace-carm,trace-carm,nil");
    expect(humain).toBe("trace-marche");
    expect(couverture).toBe("3/6");
  });

  it("donne la feuille de route du personnage : la meilleure route par partie, sinon le conseil", () => {
    const r = executer(JEU, ADDON, `
local routes = {
  dun = R("trace-dun", "Dwarf", "SHAMAN", 1426, 1, 11, 10),
  marche = R("trace-marche", "Human", "HUNTER", 1436, 11, 20, 20),
  loch = R("trace-loch", "Dwarf", "SHAMAN", 1432, 11, 20, 30),
  loch2 = R("trace-loch2", "Gnome", "MAGE", 1432, 12, 19, 5),
  carm = R("trace-carm", "Human", "HUNTER", 1433, 20, 29, 40),
}
local function feuille(race, classe)
  local l = {}
  for _, x in ipairs(TT.Parties.FeuilleDeRoute(routes, "Alliance", race, classe)) do
    l[#l + 1] = x.route and (x.route.id .. ":" .. x.etat) or ("-" .. x.conseil)
  end
  return table.concat(l, ";")
end
return feuille("Gnome", "MAGE") .. "|" .. feuille("NightElf", "DRUID")`);
    const [gnome, elfe] = r.split("|");
    expect(gnome.split(";")).toEqual([
      "trace-dun:adaptee", "trace-loch2:toi", "trace-carm:adaptee",
      "-à enregistrer, de préférence avec un chasseur (route la plus simple à adapter)",
      "-à enregistrer, de préférence avec un chasseur (route la plus simple à adapter)",
      "-à enregistrer, de préférence avec un chasseur (route la plus simple à adapter)",
    ]);
    // l'elfe n'a ni départ (Teldrassil) ni sa liaison (Sombrivage) : la liaison la plus récente lui sert en attendant
    expect(elfe.split(";").slice(0, 3)).toEqual(["-à enregistrer : départ de Teldrassil", "trace-loch:adaptee", "trace-carm:adaptee"]);
  });
});
