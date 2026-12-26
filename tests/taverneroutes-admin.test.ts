import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.9.7 : l'onglet Admin reste protégé par défaut ; « garder ouvert » ne se pose qu'une fois
// déverrouillé, et vit dans la sauvegarde du joueur.

const ADMIN = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/Admin.lua"), "utf8");

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const JEU = `
local charge = load(${JSON.stringify(ADMIN)}, "Admin", "t")
-- une connexion : l'addon relu, la sauvegarde gardée
local function connexion(db)
  local PK = { L = function(t) return t end, LF = string.format, S = { C = {} }, db = db, init = {} }
  function PK:Print() end
  function PK:ToggleHub() end
  function PK:OnInit(f) self.init[#self.init + 1] = f end
  charge("TaverneRoutes", PK)
  for _, f in ipairs(PK.init) do f() end
  return PK
end
local function etat(PK) return PK.adminOpen and "ouvert" or "ferme" end
local out = {}
`;

describe("TaverneRoutes : accès à l'onglet Admin", () => {
  it("reste fermé par défaut, et « ouvert » ne remplace pas le mot de passe", () => {
    const r = executer(`${JEU}
local db = {}
local PK = connexion(db)
out[1] = etat(PK)
PK:AdminLogin("ouvert") out[2] = etat(PK) .. tostring(db.adminLibre)
PK:AdminLogin("faux") out[3] = etat(PK)
out[4] = etat(connexion(db))
return table.concat(out, " ")`);
    expect(r).toBe("ferme fermenil ferme ferme");
  });

  it("garde l'accès d'une connexion à l'autre après le mot de passe, jusqu'au verrouillage", () => {
    const r = executer(`${JEU}
local db = {}
local PK = connexion(db)
PK:AdminLogin("taverne") out[1] = etat(PK)
out[2] = etat(connexion(db)) -- sans le réglage, refermé à la connexion suivante
PK:AdminLogin("ouvert") out[3] = tostring(db.adminLibre)
PK = connexion(db) out[4] = etat(PK)
PK:AdminVerrouiller() out[5] = etat(PK)
out[6] = etat(connexion(db))
return table.concat(out, " ")`);
    expect(r).toBe("ouvert ferme true ouvert ferme ferme");
  });
});
