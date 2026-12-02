import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
import { meilleuresSources, regrouperSecteurs } from "@/lib/secteurs";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

describe("Secteurs des objectifs (npm run base:quetes)", () => {
  it("sépare deux camps éloignés et pèse chacun par ses points", () => {
    const pts = [
      { carte: 1412, x: 40, y: 40, w: 1 }, { carte: 1412, x: 42, y: 41, w: 1 }, { carte: 1412, x: 41, y: 43, w: 1 },
      { carte: 1412, x: 80, y: 80, w: 1 }, { carte: 1412, x: 81, y: 79, w: 1 },
    ];
    const s = regrouperSecteurs(pts);
    expect(s.length).toBe(2);
    expect(s[0][0]).toBe(1412);
    expect(s[0][1]).toBeCloseTo(41, 0);
    expect(s[0][2]).toBeCloseTo(41.3, 0);
    expect(s[0][4]).toBe(3);
    expect(s[1][1]).toBeCloseTo(80.5, 0);
    expect(s[1][4]).toBe(2);
  });

  it("écarte un secteur négligeable à côté du principal et ne mélange pas deux cartes", () => {
    const pts = [
      ...Array.from({ length: 20 }, (_, i) => ({ carte: 1411, x: 30 + (i % 4), y: 30 + Math.floor(i / 4), w: 1 })),
      { carte: 1411, x: 90, y: 90, w: 1 },
      { carte: 1413, x: 31, y: 31, w: 5 },
    ];
    const s = regrouperSecteurs(pts);
    expect(s.map((x) => x[0])).toEqual([1411, 1413]);
  });

  it("garde les sources les plus sûres d'un objet (chance de butin)", () => {
    const chances = new Map([[1, -45], [2, -40], [3, 2], [4, 0]]);
    expect(meilleuresSources(chances)).toEqual([[4, 1], [1, 0.45], [2, 0.4]]);
  });
});

// ---- En jeu (WoW simulé) : Questie, base intégrée, secteur le plus proche, relais à Shortest Path Forever ----

const ADDON = path.join(process.cwd(), "addon");
const lire = (f: string) => readFileSync(path.join(ADDON, f), "utf8");
const SIMULE = readFileSync(path.join(process.cwd(), "tests/banc/wow-simule.lua"), "utf8");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

// un monde simple : chaque carte fait 1 000 mètres de côté, sur le même continent
const MONDE = `
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
C_Map.GetWorldPosFromMapPos = function(map, v) return 1, CreateVector2D(map * 10000 + v.x * 1000, v.y * 1000) end
UnitPosition = function() return BANC.carte * 10000 + BANC.x * 1000, BANC.y * 1000, 0, 1 end
C_QuestLog.IsOnQuest = function(q) return BANC.journal[q] ~= nil end
GetLocale = function() return "frFR" end
EternalRoutes = { ADDON_NAME = "EternalRoutes", guides = {}, db = { arrowEnabled = true }, questDB = {}, Print = function() end }
`;
const CHARGER = [lire("EternalRoutes/Locale.lua"), lire("EternalRoutes/Importer.lua"), lire("EternalRoutes/GuideEngine.lua"),
  lire("EternalRoutes/Secteurs.lua"), lire("EternalRoutes/ShortestPath.lua"), lire("EternalRoutes/TomTomIntegration.lua")];

const SCENARIO = `
local ns = EternalRoutes
ns.db.arrowEnabled = true
ns.questDB[100] = { t = "Viandes", zo = {
  { "o", "Viande de trotteur", "Plainstrider Meat", { { 1412, 40, 40, 3, 10 }, { 1412, 80, 80, 3, 8 } } },
  { "t", "Loup des prairies", "Prairie Wolf", { { 1412, 20, 80, 3, 5 } } } } }
BANC.journal[100] = { titre = "Viandes", niveau = 3, objectifs = {
  { text = "Viande de trotteur : 2/7", numFulfilled = 2, numRequired = 7, finished = false },
  { text = "Loup des prairies tué : 5/5", numFulfilled = 5, numRequired = 5, finished = true } } }
BANC.carte, BANC.x, BANC.y = 1412, 0.75, 0.75
BANC.etape = { map = 1412, x = 50, y = 50, quests = { { kind = "faire", id = 100, name = "Viandes" } } }
ns.TomTomBridge.TargetStep = function() return BANC.etape end
local out = {}
local function Cible()
  ns.Secteurs.OublierCibles()
  local s, c = ns.Secteurs.Cible(BANC.etape)
  return s and ("%s %.0f,%.0f (%d) %s"):format(s.nom, s.x, s.y, #c, s.source) or "aucune"
end
`;

describe("Secteurs en jeu (EternalRoutes 0.17)", () => {
  it("base intégrée : objectif terminé écarté, secteur le plus proche, on change quand l'autre est nettement plus près", () => {
    const r = executer(SIMULE, MONDE, ...CHARGER, SCENARIO + `
out[#out + 1] = Cible()
BANC.x, BANC.y = 0.59, 0.59            -- un peu plus près de l'autre secteur : on garde celui déjà choisi
out[#out + 1] = Cible()
BANC.x, BANC.y = 0.42, 0.42
out[#out + 1] = Cible()
local m, x, y = ns.TomTomBridge.Point(BANC.etape)
out[#out + 1] = ("%d %.0f %.0f"):format(m, x, y)
BANC.journal[100].objectifs[1].finished = true
out[#out + 1] = Cible()
return table.concat(out, "\\n")`).split("\n");
    expect(r).toEqual([
      "Viande de trotteur 80,80 (2) base",
      "Viande de trotteur 80,80 (2) base",
      "Viande de trotteur 40,40 (2) base",
      "1412 40 40",
      "aucune",
    ]);
  });

  it("Questie en jeu passe avant la base : apparitions des créatures qui lâchent l'objet, sur la carte de Forever", () => {
    const r = executer(SIMULE, MONDE, `
LibQuestieDB = {
  RequireContract = function(v) return v >= 1 and v <= 5 end,
  Support = { Get = function(n) if n == "ZoneDB" then return { private = { areaIdToUiMapId = "return { [215] = 1412 }" } } end end },
  Quest = { Get = function(id, k) if id == 100 and k == "objectives" then return { nil, nil, { { 5000 } } } end end },
  Item = { Get = function(id, k) if id == 5000 and k == "npcDrops" then return { 7 } end if k == "name" then return "Viande de trotteur" end end },
  Npc = { Get = function(id, k) if id == 7 and k == "spawns" then return { [215] = { { 10, 10 }, { 11, 11 }, { 12, 10 }, { 60, 60 } }, [-1] = { { -1, -1 } } } end end },
  Object = { Get = function() return nil end },
}
`, ...CHARGER, SCENARIO + `
BANC.x, BANC.y = 0.5, 0.5
out[#out + 1] = Cible()
out[#out + 1] = ns.Secteurs.Decrire(BANC.etape):match("^[^\\n]*")
return table.concat(out, "\\n")`).split("\n");
    expect(r[0]).toBe("Viande de trotteur 60,60 (2) questie");
    expect(r[1]).toMatch(/Questie en jeu/);
  });

  it("Shortest Path Forever : un arrêt tenu par étape, la quête et ses secteurs, pas de renvoi inutile, trajet effacé respecté", () => {
    const r = executer(SIMULE, MONDE, `
BANC.envois, BANC.spfFin = {}, nil
ShortestPathForever = { API = { version = 2, minor = 9,
  NavigateRoute = function(owner, stops, opts) BANC.envois[#BANC.envois + 1] = { owner = owner, stop = stops[1], opts = opts } return true end,
  CurrentStop = function() return 1 end,
  Ended = function() return BANC.spfFin end,
  Cancel = function() BANC.annule = true return true end } }
`, ...CHARGER, SCENARIO + `
ns.TomTomBridge.Refresh()
ns.TomTomBridge.Refresh()
local e = BANC.envois[1]
out[#out + 1] = ("%d envoi · %s · %s · tenu %s · quête %s · %d secteurs · rayon %s · marqueurs %s"):format(#BANC.envois, e.owner, e.stop.kind,
  tostring(e.stop.hold), tostring(e.stop.questIDs[1]), #e.stop.shapes, tostring(e.stop.radius > 0), tostring(e.opts.stopMarkers))
out[#out + 1] = ("%.2f %.2f"):format(e.stop.x, e.stop.y)
-- le joueur efface le trajet, puis change de secteur : EternalRoutes ne le remet pas pour cette étape
BANC.spfFin = "cleared"
BANC.x, BANC.y = 0.42, 0.42
ns.Secteurs.OublierCibles()
ns.TomTomBridge.Refresh()
out[#out + 1] = tostring(#BANC.envois)
-- étape suivante : un PNJ à voir
BANC.etape = { map = 1412, x = 46.5, y = 64.9, location = "Ruul Serre-d'aigle", turnins = { "Viandes" },
  quests = { { kind = "rendre", id = 100, name = "Viandes" } } }
ns.TomTomBridge.Refresh()
local f = BANC.envois[#BANC.envois]
out[#out + 1] = ("%d · %s · %s · %s"):format(#BANC.envois, f.stop.kind, tostring(f.stop.npc), tostring(f.stop.handins[1]))
out[#out + 1] = ns.TomTomBridge.Status():match("^Shortest Path Forever guide") and "état spf" or ns.TomTomBridge.Status()
SlashCmdList.ETERNALROUTES = SlashCmdList.ETERNALROUTES or function() end
ns.SPF.Commande("non")
out[#out + 1] = tostring(BANC.annule) .. " " .. tostring(ns.SPF.Actif())
return table.concat(out, "\\n")`).split("\n");
    expect(r).toEqual([
      "1 envoi · EternalRoutes · objective · tenu true · quête 100 · 2 secteurs · rayon true · marqueurs true",
      "0.80 0.80",
      "1",
      "2 · turnin · Ruul Serre-d'aigle · 100",
      "état spf",
      "true false",
    ]);
  });
});
