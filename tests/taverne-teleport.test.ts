import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.12 (11/12/2026, druide elfe de la nuit) : « Téléportation : Reflet-de-Lune » lancée à Forgefer
// avait été notée « Embarquer pour Reflet-de-Lune (bateau ou zeppelin), au quai de Forgefer ». Les sorts de saut se
// reconnaissent aussi par leur nom, et les routes déjà enregistrées sont corrigées.

const core = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
const sortes = core.slice(core.indexOf("local SORTS_FOYER"), core.indexOf("-- État du suivi"));
const corriger = core.slice(core.indexOf("local TELEPORTS_CLASSE"), core.indexOf("local function SortLance"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

describe("TaverneTrace : pierre de foyer et téléportations de classe", () => {
  it("reconnaît la pierre de foyer et les téléportations, par l'identifiant ou par le nom", () => {
    const r = executer(`TT = {}
${sortes}
return table.concat({
  tostring(TT.SorteSaut(8690)), tostring(TT.SorteSaut(18960)),
  tostring(TT.SorteSaut(99999, "Téléportation : Reflet-de-Lune")), tostring(TT.SorteSaut(99998, "Pierre de foyer")),
  tostring(TT.SorteSaut(99997, "Portail : Darnassus")), tostring(TT.SorteSaut(5185, "Toucher guérisseur")),
}, ",")`);
    expect(r).toBe("foyer,teleport,teleport,foyer,teleport,nil");
  });

  it("corrige la téléportation du druide notée comme un bateau", () => {
    const r = executer(`TT = {}
${corriger}
local g = { steps = {
  { map = 1455, at = { 56.6, 48.2 }, text = "Embarquer pour Reflet-de-Lune (bateau ou zeppelin), au quai de Forgefer" },
  { hearth = true, map = 1450, at = { 51.9, 39.9 }, text = "Pierre de foyer vers Auberdine" },
} }
local n = TT.CorrigerVoyages(g)
local s = g.steps[1]
return n .. "|" .. s.text .. "|" .. s.class .. "|" .. s.teleport .. "|" .. tostring(s.at) .. "|" .. s.depart .. "|" .. g.steps[2].text`);
    expect(r).toBe(
      "1|Druide : lance « Téléportation : Reflet-de-Lune » (sort de classe, ni vol, ni bateau, ni zeppelin)|DRUID|Téléportation : Reflet-de-Lune|nil|1455|Pierre de foyer vers Auberdine",
    );
  });
});
