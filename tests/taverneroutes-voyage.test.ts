import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.6 : à la fin d'un chapitre, quand le suivant commence dans une autre région, la dernière étape dit
// comment y aller (07/12/2026 : « 12 Dun Morogh » → « 13 Marche de l'Ouest I », par Forgefer si la pierre n'est pas prête).

const guide = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/Guide.lua"), "utf8");
const bloc = guide.slice(guide.indexOf("local function regions(liste)"), guide.indexOf("-- Renvoie true si toutes les conditions de l'étape sont remplies"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const monde = `
PK = { char = {} }
local L = function(s) return s end
local LF = function(f, ...) return string.format(f, ...) end
ICI, FOYER, CD, FACTION = 1426, "Hurlevent", 0, "Alliance"
C_Map = { GetBestMapForUnit = function() return ICI end }
GetBindLocation = function() return FOYER end
UnitFactionGroup = function() return FACTION end
function PK:GetHearthCooldown() return CD end
${bloc}
SUITE = { id = "trace-x-ch5", chapitre = { nom = "13 Marche de l'Ouest I" }, steps = { { accept = { 1 } }, { map = 1436, accept = { 2 } } } }
local function c() return tostring(PK:ConseilVoyage(SUITE, {})) end
`;

describe("TaverneRoutes : voyage vers le chapitre suivant", () => {
  it("propose la pierre de foyer prête, sinon le tram par Forgefer", () => {
    const r = executer(`${monde}
local out = { c() }
CD = 720; out[#out + 1] = c()
FOYER = "Kharanos"; out[#out + 1] = c()
ICI = 1429; out[#out + 1] = c()
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "Pour « 13 Marche de l'Ouest I » : pierre de foyer prête (Hurlevent), utilise-la. Sinon : va à Forgefer et prends le tram des profondeurs pour Hurlevent.",
      "Pour « 13 Marche de l'Ouest I » : ta pierre de foyer (Hurlevent) n'est pas prête (12 min). Sans attendre : va à Forgefer et prends le tram des profondeurs pour Hurlevent.",
      "Pour « 13 Marche de l'Ouest I » : va à Forgefer et prends le tram des profondeurs pour Hurlevent.",
      "nil",
    ]);
  });

  it("retient la carte du lien et donne le zeppelin à la Horde", () => {
    const r = executer(`${monde}
FACTION, FOYER, ICI = "Horde", "Auberge de la Tour", 1411
PK.char.foyerCarte, PK.char.foyerNom = 1458, "Auberge de la Tour"
SUITE.steps[2].map = 1420
local out = { c() }
PK.char.foyerNom = "Ailleurs"
out[#out + 1] = c()
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "Pour « 13 Marche de l'Ouest I » : pierre de foyer prête (Auberge de la Tour), utilise-la. Sinon : prends le zeppelin pour Fossoyeuse à la tour des zeppelins devant Orgrimmar.",
      "Pour « 13 Marche de l'Ouest I » : prends le zeppelin pour Fossoyeuse à la tour des zeppelins devant Orgrimmar.",
    ]);
  });
});
