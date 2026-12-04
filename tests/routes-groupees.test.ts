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
       LOCALIZED_CLASS_NAMES_MALE = { SHAMAN = "Chaman", WARRIOR = "Guerrier" }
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
      "Dun Morogh · 1-7 · Chaman · 3 parties", "101", "trace-a,trace-b,trace-c", "nil", "partie",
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
    expect(apres).toBe("Dun Morogh · 1-7 · départ|101|3001|3|2|nil"); // ni race ni classe : TaverneRoutes ajoute la classe jouée
    expect(defait).toBe("4|nil|2");
  });

  it("nomme les routes par zone et niveaux, garde le personnage pour le site, propose d'abord la route de sa classe", () => {
    const r = executer(
      `local function objet() return setmetatable({}, { __index = function(_, k) if type(k) == "string" and k:match("^[A-Z]") then return function() end end end }) end
       CreateFrame = function() return objet() end
       SlashCmdList = {} ; C_Timer = { After = function() end } ; hooksecurefunc = function() end
       unpack = table.unpack ; time = os.time ; date = os.date
       function UnitClass() return "Guerrier", "WARRIOR" end
       function UnitRace() return "Gnome", "Gnome" end
       LOCALIZED_CLASS_NAMES_MALE = { SHAMAN = "Chaman", WARRIOR = "Guerrier" }
       C_Map = { GetMapInfo = function(id) return { name = ({ [1426] = "Dun Morogh" })[id] } end }
       TaverneRoutes = { guides = {}, guideOrder = { "autre-guide" }, char = {} }
       function TaverneRoutes:RegisterGuide(g) if not self.guides[g.id] then table.insert(self.guideOrder, g.id) end self.guides[g.id] = g end`,
      `TT = {} ; assert(load(${JSON.stringify(lire("Core.lua"))}, "Core.lua", "t", _ENV))("TaverneTrace", TT)
       assert(load(${JSON.stringify(lire("Adaptation.lua"))}, "Adaptation.lua", "t", _ENV))("TaverneTrace", TT)
       TT.Print = function() end
       local function R(id, debut, classe, nomClasse, nom)
         return { id = id, race = "Dwarf", raceNom = "Nain", classe = classe, classeNom = nomClasse, faction = "Alliance", minLevel = 1, maxLevel = 3,
           debut = debut, steps = { { map = 1426, accept = { 3106 } } }, quests = {}, name = nom, nomPerso = nom and true or nil } end
       TT.db = { routes = {
         ["trace-sham"] = R("trace-sham", 200, "SHAMAN", "Chaman", "Nain Chaman · Dun Morogh · 1-3 · départ"), -- nom de l'ancien modèle
         ["trace-guer"] = R("trace-guer", 100, "WARRIOR", "Guerrier"),
         ["trace-perso"] = R("trace-perso", 50, "SHAMAN", "Chaman", "Ma Vallée des Frigères") }, journaux = {} }
       TT:RechainerEtNommer()
       local PK = TaverneRoutes
       local site = TT:TexteSite(TT.db.routes["trace-sham"]):match("\\nr|[^\\n]+")
       local ordre = {} for _, id in ipairs(PK.guideOrder) do ordre[#ordre + 1] = id end
       return table.concat({ TT.db.routes["trace-sham"].name, tostring(TT.db.routes["trace-sham"].nomPerso), TT.db.routes["trace-perso"].name,
         PK.guides["trace-guer"].name, PK.guides["trace-sham"].name, PK.guides["trace-perso"].name, site, table.concat(ordre, ","),
         TT:InfoRoute(TT.db.routes["trace-guer"]):match("^[^·]+· ") }, "§")`,
    );
    const [nomSham, perso, nomPerso, tGuer, tSham, tPerso, site, ordre, info] = r.split("§");
    expect(nomSham).toBe("Dun Morogh · 1-3 · départ"); // l'ancien « Nain Chaman · … » repasse au modèle
    expect(perso).toBe("nil");
    expect(nomPerso).toBe("Ma Vallée des Frigères"); // un nom choisi à la main est gardé
    // un gnome guerrier se connecte : chaque route porte sa classe à lui
    expect(tGuer).toBe("Dun Morogh · 1-3 · départ · Guerrier");
    expect(tSham).toBe("Dun Morogh · 1-3 · départ · Guerrier");
    expect(tPerso).toBe("Ma Vallée des Frigères · Guerrier");
    expect(site).toContain("|Nain Chaman · Dun Morogh · 1-3 · départ"); // le site garde le personnage qui a joué
    expect(ordre).toBe("autre-guide,trace-guer,trace-sham,trace-perso"); // sa classe d'abord, puis la plus récente
    expect(info).toBe("Nain Guerrier · "); // le personnage enregistré reste affiché dans « Mes routes »
  });
});
