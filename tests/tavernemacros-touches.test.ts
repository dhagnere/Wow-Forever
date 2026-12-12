import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneMacros 2.4.0 (12/12/2026) : Taper (E), Ouvrir (A), Groupe (R) et Sauver (F) sur les touches de jeu du druide.

const src = readFileSync(path.join(process.cwd(), "addon/TaverneMacros/TaverneMacros.lua"), "utf8");
const macros = readFileSync(path.join(process.cwd(), "addon/TaverneMacros/Macros.lua"), "utf8");
const bloc = src.slice(src.indexOf("ns.TOUCHES = {"), src.indexOf("local function DBT()"));
const sorts = macros.slice(macros.indexOf("ns.SORTS = {"), macros.indexOf("ns.MACROS = {"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const BASE = `ns = {}
${sorts}
${bloc}
local function T(nom) for _, t in ipairs(ns.TOUCHES.DRUID) do if t.nom == nom then return t end end end
`;

describe("TaverneMacros : touches du druide", () => {
  it("prend le palier du niveau dont tous les sorts sont appris", () => {
    const r = executer(`${BASE}
local appris = { [768] = true, [1082] = true, [1079] = true, [5215] = true, [5221] = true }
local function connu(id) return appris[id] == true end
local function premier(p) return p[2]:match("castsequence[^\\n]*") or p[2]:match("%[stealth%][^\\n]*") end
return table.concat({
  premier(ns.PalierTouche(T("Taper").paliers, 20, connu)),
  -- niveau 24 mais Griffure pas encore apprise chez le maître : on garde le palier 20
  premier(ns.PalierTouche(T("Taper").paliers, 24, connu)),
  premier(ns.PalierTouche(T("Ouvrir").paliers, 21, connu)),
}, "|")`);
    expect(r).toBe(
      "castsequence reset=target/combat {Claw}, {Claw}, {Claw}, {Rip}|castsequence reset=target/combat {Claw}, {Claw}, {Claw}, {Rip}|[stealth] {Shred}",
    );
  });

  it("passe à Griffure et Morsure féroce une fois apprises au niveau 24", () => {
    const r = executer(`${BASE}
local appris = { [768] = true, [1082] = true, [1079] = true, [1822] = true, [1328618] = true }
return ns.PalierTouche(T("Taper").paliers, 24, function(id) return appris[id] == true end)[2]:match("castsequence[^\\n]*")`);
    expect(r).toBe("castsequence reset=target/combat {Rake}, {Claw}, {Claw}, {Ferocious Bite}");
  });

  it("trouve les cases d'une touche, barres des formes comprises", () => {
    const r = executer(`${BASE}
local function f(a, c) local t = ns.CasesDeTouche(a, c) return t and table.concat(t, ",") or "nil" end
return table.concat({ f("ACTIONBUTTON3", "DRUID"), f("ACTIONBUTTON3", "HUNTER"), f("MULTIACTIONBAR1BUTTON5", "DRUID"), f("STRAFELEFT", "DRUID") }, "|")`);
    expect(r).toBe("3,75,87,99,111|3|65|nil");
  });

  it("chaque macro tient dans les 255 caractères du jeu", () => {
    const r = executer(`${BASE}
local max = 0
for _, t in ipairs(ns.TOUCHES.DRUID) do
  for _, p in ipairs(t.paliers) do
    local corps = p[2]:gsub("{([^}]+)}", function(k) return ns.SORTS[k] and ns.SORTS[k][2] or k end)
    if #corps > max then max = #corps end
  end
end
return tostring(max)`);
    expect(Number(r)).toBeLessThanOrEqual(255);
  });
});
