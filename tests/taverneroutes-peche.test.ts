import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.12 : une quête de pêche n'est pas proposée tant que la Pêche n'est pas apprise
// (08/12/2026 : « La famille à la canne à pêche » proposée à un démoniste sans le métier, à Sombrivage).

const guide = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/Guide.lua"), "utf8");
const bloc = guide.slice(guide.indexOf("PK.SKILL_PECHE, PK.SKILL_CUISINE"), guide.indexOf("-- fin des quêtes de pêche"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

describe("TaverneRoutes : quêtes de pêche", () => {
  it("écarte les étapes de pêche sans le métier, les garde avec", () => {
    const r = executer(`
PK = { db = {} }
function PK:On() end
METIERS = { "Professions secondaires", "Secourisme" }
GetNumSkillLines = function() return #METIERS end
GetSkillLineInfo = function(i) return METIERS[i] end
local OBJETS = { [2000] = { 7777 }, [3000] = { 12238 }, [4000] = {} }
local COMP = { [4000] = { 356, 1 } }
PK.Secteurs = { ObjetsQuete = function(q) return OBJETS[q] or {}, COMP[q] end }
${bloc}
local function e(s) return tostring(PK:EtapePecheSansMetier(s)) end
local out = {
  e({ turnin = { 1141 } }), e({ accept = { 3000 } }), e({ accept = { 4000 } }), e({ accept = { 2000 } }),
  e({ turnin = { 1141, 2000 } }), e({ level = 12 }),
}
PK.db.poissons = { [7777] = true }; PK:OublierPeche()
out[#out + 1] = e({ accept = { 2000 } })
METIERS[#METIERS + 1] = "Pêche"; PK:OublierPeche()
out[#out + 1] = e({ turnin = { 1141 } })
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual(["true", "true", "true", "false", "false", "false", "true", "false"]);
  });

  it("écarte aussi les quêtes de cuisine sans la Cuisine (Brouet de trotteur)", () => {
    const r = executer(`
PK = { db = {} }
function PK:On() end
METIERS = { "Enchantement", "Couture" }
GetNumSkillLines = function() return #METIERS end
GetSkillLineInfo = function(i) return METIERS[i] end
local COMP = { [5000] = { 185, 50 }, [6000] = { 129, 1 } }
PK.Secteurs = { ObjetsQuete = function(q) return {}, COMP[q] end }
${bloc}
local function e(s) return tostring(PK:EtapeMetierManquant(s)) end
local out = { e({ accept = { 2178 } }), e({ complete = { 5000 } }), e({ accept = { 6000 } }), tostring(PK:QueteSansMetier(2178)) }
METIERS[#METIERS + 1] = "Cuisine"; PK:OublierMetiers()
out[#out + 1] = e({ accept = { 2178 } }); out[#out + 1] = e({ accept = { 6000 } })
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual(["true", "true", "true", "true", "false", "true"]);
  });
});
