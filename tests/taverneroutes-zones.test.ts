import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.17 (09/12/2026) : un objet qui se récolte sur plusieurs monstres, dans plusieurs zones, garde
// toutes ses zones (Questie) en plus des endroits relevés en jeu ; les quêtes faites plus loin dont une zone est là
// se signalent « au passage ».

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneRoutes", f), "utf8");
const secteurs = lire("Secteurs.lua").replace("local _, PK = ...", "local _, PK = 'TaverneRoutes', PK");

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const BASE = `
PK = { L = function(s) return s end, LF = string.format, db = {} }
${secteurs}
local S = PK.Secteurs
-- zones de Questie : Viande de condor sur trois groupes de condors, dans deux zones de la carte
ZONES = {
  [92] = { { map = 1436, x = 30, y = 40, r = 3, w = 8, nom = "Viande de condor" }, { map = 1436, x = 62, y = 70, r = 4, w = 12, nom = "Viande de condor" } },
  [36] = { { map = 1436, x = 50, y = 50, r = 2, w = 5, nom = "Défias" } },
}
S.Candidats = function(quetes) local q = quetes[1]; return ZONES[q] end
`;

describe("TaverneRoutes : toutes les zones d'un objectif", () => {
  it("garde les zones de Questie en plus des endroits relevés, plus lourds", () => {
    const r = executer(`${BASE}
local etape = { complete = { 92 }, obj = 1, text = "Ramasser : Viande de condor", spots = { { 1436, 61.0, 69.0 }, { 1436, 61.5, 69.5 } } }
local l = S.Reunir(etape, { 92 }, 1436)
local out = {}
for _, z in ipairs(l) do out[#out + 1] = ("%s %.0f,%.0f w%d"):format(z.source or "questie", z.x, z.y, z.w or 1) end
local seul = S.Reunir({ complete = { 92 } }, { 92 }, 1436)
local releve = S.Reunir({ complete = { 7 }, spots = { { 1436, 10, 10 } } }, { 7 }, 1436)
return table.concat(out, "|") .. "§" .. #seul .. "§" .. #releve .. " " .. releve[1].source`);
    const [zones, seul, releve] = r.split("§");
    expect(zones.split("|")).toEqual(["questie 30,40 w8", "questie 62,70 w12", "route 61,69 w6"]);
    expect(seul).toBe("2");
    expect(releve).toBe("1 route");
  });

  it("signale la zone d'une quête faite plus loin quand on la traverse", () => {
    const r = executer(`${BASE}
GetTime = function() return T end
T = 100
DIST = { [30] = 20, [62] = 400, [50] = 900 }
S.DistanceBord = function(s) return DIST[s.x] end
function PK:IsOwnStep() return true end
PK.currentGuide = { steps = {
  { accept = { 92 } },
  { complete = { 36 } },
  { turnin = { 36 } },
  { complete = { 92 } },
  { turnin = { 92 } },
} }
local function texte(l) local t = {} for _, a in ipairs(l) do t[#t + 1] = a.q .. "@" .. a.k .. ":" .. a.secteur.x end return table.concat(t, ",") end
local l, z = PK:ObjectifsAuPassage(1)
local out = { texte(l), tostring(#z) }
T = 102; DIST[30] = 300
out[#out + 1] = texte((PK:ObjectifsAuPassage(1)))
T = 104
out[#out + 1] = texte((PK:ObjectifsAuPassage(1, { 92 })))
PK.db.secteurs = false; T = 106
out[#out + 1] = texte((PK:ObjectifsAuPassage(1)))
return table.concat(out, "|")`);
    // 92 au passage (zone à 20 m), étape 4 ; 36 trop loin ; 3 zones pour la carte ; puis hors zone ; quête exclue ; secteurs coupés
    expect(r.split("|")).toEqual(["92@4:30", "3", "", "", ""]);
  });
});
