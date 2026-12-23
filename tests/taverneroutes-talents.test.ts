import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.9.1 (23/12/2026) : modèle Shockadin du paladin. Chaque modèle de talents de Forever doit être
// jouable dans l'ordre : nœud connu, rang maximal respecté, 5 points par palier dans l'arbre, prérequis au bon rang,
// 51 points au plus.

const donnees = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/TalentData_Forever.lua"), "utf8");

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const VERIFIER = `
local PK = {}
local chunk = load(${JSON.stringify(donnees)}, "TalentData_Forever", "t")
chunk("TaverneRoutes", PK)
local out = {}
for cls, builds in pairs(PK.talentBuilds) do
  local noeuds = {}
  for ti, tab in ipairs(PK.talentTrees[cls]) do
    for _, t in ipairs(tab.talents) do noeuds[t.id] = { tab = ti, t = t } end
  end
  for _, b in ipairs(builds) do
    local rang, parArbre, erreurs = {}, {}, {}
    for i, id in ipairs(b.order or {}) do
      local n = noeuds[id]
      if not n then erreurs[#erreurs + 1] = i .. ":inconnu " .. id
      else
        local t = n.t
        rang[id] = (rang[id] or 0) + 1
        if rang[id] > t.max then erreurs[#erreurs + 1] = i .. ":rang " .. t.name end
        if (parArbre[n.tab] or 0) < 5 * (t.t - 1) then erreurs[#erreurs + 1] = i .. ":palier " .. t.name end
        if t.pre and (rang[t.pre] or 0) < (t.preRank or 1) then erreurs[#erreurs + 1] = i .. ":prerequis " .. t.name end
        parArbre[n.tab] = (parArbre[n.tab] or 0) + 1
      end
    end
    local split = (parArbre[1] or 0) .. "/" .. (parArbre[2] or 0) .. "/" .. (parArbre[3] or 0)
    if #(b.order or {}) > 51 then erreurs[#erreurs + 1] = "plus de 51 points" end
    if b.split and #(b.order or {}) == 51 and b.split ~= split then erreurs[#erreurs + 1] = "split " .. b.split .. " ~= " .. split end
    out[#out + 1] = b.id .. "=" .. (#erreurs == 0 and "ok" or table.concat(erreurs, ","))
  end
end
table.sort(out)
return table.concat(out, "\\n")`;

describe("TaverneRoutes : modèles de talents de Forever", () => {
  const resultat = executer(VERIFIER).split("\n");

  it("le modèle Shockadin est jouable dans l'ordre et fait 31/0/20", () => {
    expect(resultat).toContain("paladin_shockadin_leveling=ok");
  });

  it("tous les modèles de toutes les classes restent jouables", () => {
    expect(resultat.length).toBeGreaterThanOrEqual(28);
    expect(resultat.filter((l) => !l.endsWith("=ok"))).toEqual([]);
  });
});
