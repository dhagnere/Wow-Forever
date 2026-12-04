import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace : une route enregistrée en plusieurs parties (départ, suites) est lue d'un seul tenant dans TaverneRoutes.

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneTrace", f), "utf8");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

describe("TaverneTrace : routes groupées pour TaverneRoutes", () => {
  it("propose la chaîne entière, garde les parties chargeables, charge une partie au bon endroit de la route groupée", () => {
    const r = executer(
      `local function objet() return setmetatable({}, { __index = function(_, k) if type(k) == "string" and k:match("^[A-Z]") then return function() end end end }) end
       CreateFrame = function() return objet() end
       SlashCmdList = {} ; C_Timer = { After = function() end } ; hooksecurefunc = function() end
       unpack = table.unpack ; time = os.time ; date = os.date
       function UnitClass() return "Chaman", "SHAMAN" end
       C_Map = { GetMapInfo = function(id) return { name = ({ [1426] = "Dun Morogh" })[id] } end }
       TaverneRoutes = { guides = {}, guideOrder = {}, char = {} }
       function TaverneRoutes:RegisterGuide(g) if not self.guides[g.id] then table.insert(self.guideOrder, g.id) end self.guides[g.id] = g end
       function TaverneRoutes:LoadGuide(id, n) self.charge = { id, n } end`,
      `TT = {} ; assert(load(${JSON.stringify(lire("Core.lua"))}, "Core.lua", "t", _ENV))("TaverneTrace", TT)
       assert(load(${JSON.stringify(lire("Adaptation.lua"))}, "Adaptation.lua", "t", _ENV))("TaverneTrace", TT)
       TT.Print = function() end
       local function R(id, debut, a, b, n)
         local st = {} for i = 1, n do st[i] = { map = 1426, accept = { 1000 * a + i } } end
         return { id = id, race = "Dwarf", raceNom = "Nain", classe = "SHAMAN", classeNom = "Chaman", faction = "Alliance",
           minLevel = a, maxLevel = b, debut = debut, steps = st, quests = {} } end
       TT.db = { routes = { ["trace-a"] = R("trace-a", 100, 1, 3, 15), ["trace-b"] = R("trace-b", 200, 3, 4, 13), ["trace-c"] = R("trace-c", 300, 4, 7, 73) }, journaux = {} }
       TT:RechainerEtNommer()
       local PK = TaverneRoutes
       local c = PK.guides["trace-chaine-trace-a"]
       TT:LoadRoute("trace-c")
       local charge = PK.charge
       TT:LoadRoute("trace-a")
       local premier = PK.charge[2]
       return table.concat({ c.name, #c.steps, table.concat(c.groupe, ","), tostring(c.kind), tostring(PK.guides["trace-b"].kind),
         charge[1], charge[2], premier, tostring(TT.db.routes["trace-b"].kind),
         c.steps[1].partie .. "/" .. c.steps[1].parties, c.steps[16].partie .. "/" .. c.steps[16].parties, c.steps[101].partie .. "/" .. c.steps[101].parties }, "|")`,
    );
    expect(r.split("|")).toEqual([
      "Nain Chaman · Dun Morogh · 1-7 · 3 parties", "101", "trace-a,trace-b,trace-c", "nil", "partie",
      "trace-chaine-trace-a", "29", "1", "nil", "1/3", "2/3", "3/3",
    ]);
  });

  it("rassemble des routes cochées en une seule (Dun Morogh 1-7), refuse deux personnages, et se défait", () => {
    const r = executer(
      `local function objet() return setmetatable({}, { __index = function(_, k) if type(k) == "string" and k:match("^[A-Z]") then return function() end end end }) end
       CreateFrame = function() return objet() end
       SlashCmdList = {} ; C_Timer = { After = function() end } ; hooksecurefunc = function() end
       unpack = table.unpack ; time = os.time ; date = os.date
       function UnitClass() return "Chaman", "SHAMAN" end
       C_Map = { GetMapInfo = function(id) return { name = ({ [1426] = "Dun Morogh" })[id] } end }
       TaverneRoutes = { guides = {}, guideOrder = {}, char = {} }
       function TaverneRoutes:RegisterGuide(g) self.guides[g.id] = g end`,
      `TT = {} ; assert(load(${JSON.stringify(lire("Core.lua"))}, "Core.lua", "t", _ENV))("TaverneTrace", TT)
       local msgs = {} ; TT.Print = function(_, m) msgs[#msgs + 1] = m end
       local function R(id, debut, a, b, n, classe)
         local st = {} for i = 1, n do st[i] = { map = 1426, accept = { 1000 * a + i } } end
         return { id = id, race = "Dwarf", raceNom = "Nain", classe = classe or "SHAMAN", classeNom = classe and "Guerrier" or "Chaman", faction = "Alliance",
           minLevel = a, maxLevel = b, debut = debut, steps = st, quests = { [1000 * a + 1] = "Q" .. a } } end
       TT.db = { routes = { ["trace-a"] = R("trace-a", 100, 1, 3, 15), ["trace-b"] = R("trace-b", 200, 3, 4, 13), ["trace-c"] = R("trace-c", 300, 4, 7, 73),
         ["trace-w"] = R("trace-w", 400, 1, 2, 5, "WARRIOR") },
         journaux = { ["trace-a"] = { entrees = { { t = 1 } } }, ["trace-c"] = { entrees = { { t = 3 }, { t = 4 } } } } }
       TT:Rassembler({ "trace-a", "trace-w" })
       local refus = msgs[#msgs]
       local g = TT:Rassembler({ "trace-c", "trace-a", "trace-b" })
       local n = 0 for _ in pairs(TT.db.routes) do n = n + 1 end
       local apres = g.name .. "|" .. #g.steps .. "|" .. g.steps[16].accept[1] .. "|" .. #TT.db.journaux[g.id].entrees .. "|" .. n .. "|" .. tostring(TT.db.routes["trace-b"])
       TT:Separer(g.id)
       local m = 0 for _ in pairs(TT.db.routes) do m = m + 1 end
       return refus .. "§" .. apres .. "§" .. m .. "|" .. tostring(TT.db.routes[g.id]) .. "|" .. #TT.db.journaux["trace-c"].entrees`,
    );
    const [refus, apres, defait] = r.split("§");
    expect(refus).toContain("ne sont pas du même personnage");
    expect(apres).toBe("Nain Chaman · Dun Morogh · 1-7 · départ|101|3001|3|2|nil");
    expect(defait).toBe("4|nil|2");
  });
});
