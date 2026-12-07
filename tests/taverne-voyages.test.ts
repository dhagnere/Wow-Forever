import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.2 : le tram des profondeurs n'est plus pris pour un bateau, et une arrivée égale au départ
// (« Embarquer pour Hurlevent, au quai de Hurlevent ») est corrigée dans les routes déjà enregistrées.

const core = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
const bloc = core.slice(core.indexOf("local AUTRE_VILLE"), core.indexOf("local function SortLance"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

describe("TaverneTrace : étapes de voyage", () => {
  it("corrige le tram et les arrivées égales au départ", () => {
    const r = executer(`TT = { NomCarte = function(m) return ({ [1453] = "Hurlevent", [1439] = "Sombrivage" })[m] end }
${bloc}
local g = { steps = {
  { map = 1453, text = "Embarquer pour Hurlevent (bateau ou zeppelin), au quai de Hurlevent" },
  { map = 1455, text = "Embarquer pour Tram des profondeurs (bateau ou zeppelin), au quai de Forgefer" },
  { map = 1437, text = "Embarquer pour Les Paluns (bateau ou zeppelin), au quai de Les Paluns" },
  { map = 1437 }, { map = 1439, accept = { 1 } },
  { map = 1453, text = "Embarquer pour Sombrivage (bateau ou zeppelin), au quai de Hurlevent" },
} }
local n = TT.CorrigerVoyages(g)
return n .. "|" .. g.steps[1].text .. "|" .. g.steps[2].text .. "|" .. g.steps[3].text .. "|" .. g.steps[6].text .. "|" .. tostring(g.steps[1].voyage) .. "|" .. tostring(g.steps[1].retire) .. "|" .. tostring(g.steps[6].retire)`);
    expect(r.split("|")).toEqual([
      "3",
      "Prendre le tram des profondeurs pour Forgefer, à Hurlevent",
      "Prendre le tram des profondeurs pour Hurlevent, à Forgefer",
      "Embarquer pour Sombrivage (bateau ou zeppelin), au quai de Les Paluns",
      "Embarquer pour Sombrivage (bateau ou zeppelin), au quai de Hurlevent",
      "tram",
      "true", // noté chez un marchand en attendant : hors des chapitres
      "nil",
    ]);
  });
});
