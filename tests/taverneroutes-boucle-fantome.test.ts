import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.8.0 (20/12/2026) : secteurs vidés (la flèche fait la boucle des secteurs d'un objectif) et course
// contre son fantôme (temps du chapitre comparé à celui de la route enregistrée).

const lire = (f: string) => readFileSync(path.join(process.cwd(), f), "utf8");
const secteurs = lire("addon/TaverneRoutes/Secteurs.lua");
const blocVides = secteurs.slice(secteurs.indexOf("S.VIDE_DELAI"), secteurs.indexOf("local presence"));
const guide = lire("addon/TaverneRoutes/Guide.lua");
const blocChrono = guide.slice(guide.indexOf("PK.CHRONO_MAX_ETAPE"), guide.indexOf("function PK:Chrono"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const AVANT = `PK = {}
S = {}
L = function(s) return s end
LF = function(f, ...) return string.format(f, ...) end
`;

describe("TaverneRoutes : secteurs vidés", () => {
  it("écarte un secteur vidé jusqu'à son retour, et garde tout quand tous le sont", () => {
    const r = executer(`${AVANT}${blocVides}
local a, b = { map = 1429, x = 40.2, y = 60 }, { map = 1429, x = 55, y = 61.6 }
local v = { [S.CleSecteur(a)] = 400 }
local function noms(l) local o = {} for _, s in ipairs(l) do o[#o + 1] = s.x end return table.concat(o, ",") end
return S.CleSecteur(a) .. " " .. noms(S.SansVides({ a, b }, v, 100)) .. " " .. noms(S.SansVides({ a, b }, v, 500))
  .. " " .. noms(S.SansVides({ a }, v, 100))`);
    expect(r).toBe("1429:40:60 55 40.2,55 40.2");
  });

  it("marque le secteur vidé après une minute sans progrès, pas avant", () => {
    const r = executer(`${AVANT}${blocVides}
local e, v
e, v = S.SuivrePresence(nil, "k", true, "3/8", 0)
e, v = S.SuivrePresence(e, "k", true, "4/8", 40)   -- progrès : le compteur repart
local a = tostring(v)
e, v = S.SuivrePresence(e, "k", true, "4/8", 90)
local b = tostring(v)
e, v = S.SuivrePresence(e, "k", true, "4/8", 101)
local c = tostring(v)
local e2, v2 = S.SuivrePresence({ cle = "k", depuis = 0, signature = "x" }, "k", false, "x", 500)
return a .. " " .. b .. " " .. c .. " " .. tostring(e2) .. " " .. tostring(v2)`);
    expect(r).toBe("nil nil k nil nil");
  });
});

describe("TaverneRoutes : course contre son fantôme", () => {
  it("compte le temps de la route, écarts plafonnés à 10 minutes", () => {
    const r = executer(`${AVANT}${blocChrono}
local s = { { t = 1000 }, { t = 1100 }, {}, { t = 1400 }, { t = 9000 }, { t = 9120 } }
return PK.TempsRoute(s, 1, 6) .. " " .. PK.TempsRoute(s, 2, 4) .. " " .. PK.TempsRoute(s, 5, 6) .. " " .. PK.TempsRoute(s, 1, 1)`);
    // 100 + 300 + 600 (plafond) + 120 ; étapes 2 à 4 : 100 + 300 ; 5 à 6 : 600 + 120
    expect(r).toBe("1120 400 720 0");
  });

  it("dit l'avance ou le retard sur le fantôme", () => {
    const r = executer(`${AVANT}${blocChrono}
return table.concat({ PK.TexteFantome(500, 630), PK.TexteFantome(700, 630), PK.TexteFantome(640, 630),
  tostring(PK.TexteFantome(30, 40)), PK.DureeTexte(3725), PK.DureeTexte(45), PK.DureeTexte(120) }, " | ")`);
    expect(r).toBe(
      "Contre ton fantôme : 2 min 10 d'avance | Contre ton fantôme : 1 min 10 de retard | Contre ton fantôme : à égalité (10 min 40) | nil | 1 h 02 | 45 s | 2 min",
    );
  });
});
