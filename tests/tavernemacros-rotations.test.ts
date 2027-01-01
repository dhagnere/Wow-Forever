import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneMacros 3.1.0 (01/01/2027) : rotations conseillées (Rotations.lua). Chaque sort cité doit exister pour sa
// classe, dans les sorts du maître ou dans ses arbres de talents (CarnetData.lua) ; chaque classe couvre ses trois arbres.

const DOSSIER = path.join(process.cwd(), "addon/TaverneMacros");
const lire = (f: string) => readFileSync(path.join(DOSSIER, f), "utf8");

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const VERIFIER = `
local NS = {}
load(${JSON.stringify(lire("CarnetData.lua"))}, "CarnetData", "t")("TaverneMacros", NS)
load(${JSON.stringify(lire("Rotations.lua"))}, "Rotations", "t")("TaverneMacros", NS)
local function normal(n) return (tostring(n):gsub("\\194\\160", " ")) end
local erreurs, bilan = {}, {}
for cls, specs in pairs(NS.ROTATIONS) do
  local noms = {}
  for _, s in ipairs(NS.CARNET_SORTS[cls] or {}) do if s[6] then noms[normal(s[6])] = true end end
  for _, a in ipairs(NS.CARNET[cls].arbres) do for _, t in ipairs(a.t) do noms[normal(t[6])] = true end end
  local arbres = {}
  for _, sp in ipairs(specs) do
    arbres[sp.arbre] = true
    local avant = 0
    for _, p in ipairs(sp.paliers) do
      if p[1] <= avant then erreurs[#erreurs + 1] = cls .. "/" .. sp.cle .. " : paliers dans le désordre" end
      avant = p[1]
      if #p[3] < 2 then erreurs[#erreurs + 1] = cls .. "/" .. sp.cle .. " : palier " .. p[1] .. " trop court" end
      for _, e in ipairs(p[3]) do
        if not noms[normal(e[1])] then erreurs[#erreurs + 1] = cls .. "/" .. sp.cle .. " : " .. e[1] end
        if not e[2] or #e[2] < 5 then erreurs[#erreurs + 1] = cls .. "/" .. sp.cle .. " : texte manquant pour " .. e[1] end
      end
    end
    if sp.paliers[1][1] ~= 1 then erreurs[#erreurs + 1] = cls .. "/" .. sp.cle .. " : pas de palier au niveau 1" end
  end
  bilan[#bilan + 1] = cls .. "=" .. tostring(arbres[1] and arbres[2] and arbres[3] and true or false)
end
table.sort(bilan)
return table.concat(erreurs, "\\n") .. "#" .. table.concat(bilan, " ")`;

describe("TaverneMacros : rotations conseillées", () => {
  const [erreurs, bilan] = executer(VERIFIER).split("#");

  it("chaque sort cité existe pour sa classe, chaque palier a ses étapes et son texte", () => {
    expect(erreurs).toBe("");
  });

  it("les neuf classes couvrent leurs trois arbres", () => {
    expect(bilan).toBe(["DRUID", "HUNTER", "MAGE", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR"].map((c) => `${c}=true`).join(" "));
  });
});
