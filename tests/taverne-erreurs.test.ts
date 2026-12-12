import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.14 (13/12/2026) : relevé des erreurs Lua de tous les addons (« Vos add-ons subissent un grand
// nombre d'erreurs » sans savoir lequel), regroupées par message et par addon.

const CORE = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
const bloc = CORE.slice(CORE.indexOf("TT.ERREURS_MAX = 40"), CORE.indexOf("TT.erreursTampon = {}"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

describe("TaverneTrace : relevé des erreurs Lua", () => {
  it("regroupe par message, nomme l'addon d'après le chemin, garde la plus récente en tête et plafonne la liste", () => {
    const r = executer(`TT = { version = "1.10.14" }
${bloc}
local l = {}
TT.RangerErreur(l, "Interface\\\\AddOns\\\\TaverneMacros\\\\TaverneMacros.lua:640: attempt to compare nil with number", nil, 100)
TT.RangerErreur(l, "Interface/AddOns/Questie/Modules/Map.lua:12: bad argument", nil, 110)
TT.RangerErreur(l, "Interface\\\\AddOns\\\\TaverneMacros\\\\TaverneMacros.lua:640: attempt to compare nil with number", nil, 120)
TT.RangerErreur(l, "attempt to index a nil value", "[string \\"@Interface/AddOns/Plater/Plater.lua\\"]:5: in function", 130)
local total, bilan = TT.BilanErreurs(l)
local t2 = TT.BilanErreurs(l, 115)
for i = 1, 50 do TT.RangerErreur(l, "x" .. i, nil, 200 + i) end
return table.concat({ l[51 - 50] and #l, total, bilan, t2 }, "|")`);
    expect(r).toBe("40|4|TaverneMacros ×2, Plater ×1, Questie ×1|3");
  });

  it("place l'entrée revue en tête avec son compteur", () => {
    const r = executer(`TT = { version = "1.10.14" }
${bloc}
local l = {}
TT.RangerErreur(l, "a", nil, 1) TT.RangerErreur(l, "b", nil, 2) TT.RangerErreur(l, "a", nil, 3)
return l[1].msg .. l[1].n .. l[1].der .. l[2].msg .. l[1].addon`);
    expect(r).toBe("a23b?");
  });
});
