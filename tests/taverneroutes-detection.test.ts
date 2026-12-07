import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.1 : la détection automatique ne propose que les routes jouées (TaverneTrace), à la race stricte et au
// niveau du personnage (07/12/2026 : un démoniste humain de niveau 3 recevait « 12-13 Forêt d'Elwynn (Nain/Gnome) »).

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneRoutes", f), "utf8");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

const monde = (race: string, faction: string, niveau: number) => `
C_Timer = { After = function() end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
PK = { L = function(s) return s end, LF = function(f, ...) return string.format(f, ...) end, On = function() end, db = {}, char = {} }
UnitRace = function() return "${race}", "${race}" end
UnitClass = function() return "Démoniste", "WARLOCK" end
UnitFactionGroup = function() return "${faction}" end
UnitLevel = function() return ${niveau} end
MESSAGES = {}
`;

const suite = `
local un = { { accept = { 1 } } }
PK.guides = {
  ["elwynn-integre"] = { id = "elwynn-integre", races = { "Human" }, faction = "Alliance", minLevel = 1, maxLevel = 12, steps = un },
  ["classe-demoniste"] = { id = "classe-demoniste", faction = "Alliance", minLevel = 1, maxLevel = 10, steps = un },
  ["trace-nain-ch4"] = { id = "trace-nain-ch4", races = { "Dwarf", "Gnome" }, faction = "Alliance", minLevel = 12, maxLevel = 13, steps = un },
  ["trace-humain-ch1"] = { id = "trace-humain-ch1", races = { "Human" }, faction = "Alliance", minLevel = 1, maxLevel = 6, steps = un, next = "trace-humain-ch2" },
  ["trace-humain-ch2"] = { id = "trace-humain-ch2", races = { "Human" }, faction = "Alliance", minLevel = 6, maxLevel = 12, steps = un },
  ["trace-nain-ch5"] = { id = "trace-nain-ch5", faction = "Alliance", minLevel = 14, maxLevel = 15, steps = un },
}
PK.guideOrder = { "elwynn-integre", "classe-demoniste", "trace-nain-ch4", "trace-humain-ch1", "trace-humain-ch2", "trace-nain-ch5" }
function PK:FindResumeIndex() return 1, 0, 1 end
function PK:LoadGuide(id) self.char.guideId = id; self.currentGuide = self.guides[id] end
function PK:Print(t) MESSAGES[#MESSAGES + 1] = t end
function PK:UpdateUI() end
function PK:ScanQuestLog() end
`;

const charger = `assert(load(${JSON.stringify(lire("Guide.lua"))}, "Guide.lua", "t", _ENV))("TaverneRoutes", PK)`;

describe("TaverneRoutes : détection des routes jouées", () => {
  it("donne au démoniste humain de niveau 3 le chapitre humain 1-6, jamais le chapitre réservé aux nains", () => {
    const r = executer(monde("Human", "Alliance", 3), charger, suite, `
PK:AutoSelectGuide(true)
local a = PK.char.guideId
PK.char.guideId = "trace-nain-ch4"; PK.currentGuide = PK.guides["trace-nain-ch4"]
PK:VerifierGuideSuivi()
return a .. "|" .. PK.char.guideId .. "|" .. table.concat(PK:GetRaceChain(), ",")`);
    expect(r.split("|")).toEqual(["trace-humain-ch1", "trace-humain-ch1", "trace-humain-ch1,trace-humain-ch2"]);
  });

  it("suit le niveau : 9 → chapitre 6-12, 14 → chapitre commun 14-15", () => {
    const a = executer(monde("Human", "Alliance", 9), charger, suite, `PK:AutoSelectGuide(true) return PK.char.guideId`);
    const b = executer(monde("Human", "Alliance", 14), charger, suite, `PK:AutoSelectGuide(true) return PK.char.guideId`);
    expect([a, b]).toEqual(["trace-humain-ch2", "trace-nain-ch5"]);
  });

  it("respecte un choix fait à la main, et ne propose rien sans route jouée", () => {
    const manuel = executer(monde("Human", "Alliance", 3), charger, suite, `
PK.char.guideId = "elwynn-integre"; PK.currentGuide = PK.guides["elwynn-integre"]; PK.char.manualGuide = true
PK:VerifierGuideSuivi() return PK.char.guideId`);
    const orc = executer(monde("Orc", "Horde", 1), charger, suite, `
local ok = PK:AutoSelectGuide(true) return tostring(ok) .. "|" .. tostring(PK.char.guideId) .. "|" .. tostring(MESSAGES[1]:find("Aucune route jouée") ~= nil)`);
    expect([manuel, orc]).toEqual(["elwynn-integre", "false|nil|true"]);
  });

  it("/tr routes toutes rend l'ancienne détection, guides intégrés compris", () => {
    const r = executer(monde("Human", "Alliance", 3), charger, suite, `
PK.db.routesJouees = false
PK:AutoSelectGuide(true) return PK.char.guideId`);
    expect(r).not.toMatch(/^trace-nain/);
  });

  it("place une étape « faire » sans point sur le secteur de son objectif (Surena Caledon du démoniste)", () => {
    const r = executer(`
C_Timer = { After = function() end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
PK = { L = function(s) return s end, LF = function(f, ...) return string.format(f, ...) end, On = function() end, OnInit = function() end, db = {}, char = {} }
PK.Secteurs = { Candidats = function(qs) if qs[1] == 1688 then return { { map = 1429, x = 71, y = 80.8 } } end end }
`, `assert(load(${JSON.stringify(lire("Arrow.lua"))}, "Arrow.lua", "t", _ENV))("TaverneRoutes", PK)`, `
local a = { PK:PositionEtape({ complete = { 1688 } }) }
local b = { PK:PositionEtape({ at = { 40, 60 }, map = 1453 }) }
local c = PK:PositionEtape({ complete = { 9999 } })
return table.concat({ a[1], a[2], a[3], tostring(a[4]), b[1], b[2], tostring(b[4]), tostring(c) }, "|")`);
    expect(r).toBe("1429|71|80.8|true|1453|40|false|nil");
  });
});
