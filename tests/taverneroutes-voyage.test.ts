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
PK = { char = {}, db = {} }
function PK:On() end
local L = function(s) return s end
local LF = function(f, ...) return string.format(f, ...) end
ICI, FOYER, CD, FACTION = 1426, "Hurlevent", 0, "Alliance"
POS = { x = 0.5, y = 0.5 }
C_Map = { GetBestMapForUnit = function() return ICI end, GetPlayerMapPosition = function() return POS end }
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

  it("dirige la flèche vers l'entrée du tram et apprend sa position en jeu", () => {
    const r = executer(`${monde}
function PK:IsStepApplicable() return true end
PK.guides = { suite = SUITE }
PK.currentGuide = { chapitre = { nom = "12 Dun Morogh" }, next = "suite", steps = { { level = 12 } } }
local function porte(m) local p = PK:PorteDeVoyage(m) return p and (p.map .. ":" .. p.x .. "," .. p.y) or "nil" end
local out = { tostring(PK:CarteDeDestination(PK.currentGuide.steps[1], 1)) }
out[#out + 1] = porte(PK:CarteDeDestination(PK.currentGuide.steps[1], 1))
ICI = 1455; POS = { x = 0.676, y = 0.431 }; PK:NoterPorteTram()
ICI = 369; PK:NoterPorteTram()
ICI = 1455
out[#out + 1] = porte(1436)
ICI = 1453; out[#out + 1] = porte(1436)
out[#out + 1] = porte(1426)
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual(["1436", "1455:67.9,42.8", "1455:67.6,43.1", "nil", "1453:69.0,31.0"]);
  });

  it("adapte l'étape de pierre de foyer au lieu de lien du joueur", () => {
    const r = executer(`${monde}
function PK:IsStepApplicable() return true end
ICI = 1436
local foyer = { hearth = true, map = 1436, at = { 56, 53 }, text = "Pierre de foyer vers Auberge de la Fortebière" }
PK.currentGuide = { steps = { foyer, { map = 1426, accept = { 1 } } } }
local function c() local x = PK:ConseilFoyer(foyer, 1) return x.texte .. " / " .. tostring(x.conseil) .. " / " .. tostring(x.inutile) end
local out = {}
FOYER = "Auberge de la Fortebière"; out[#out + 1] = c()
FOYER = "Hurlevent"; out[#out + 1] = c()
FOYER = "Fossoyeuse"; out[#out + 1] = c()
ICI = 1453; out[#out + 1] = tostring(PK:TrajetVers(1426))
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "Pierre de foyer vers Auberge de la Fortebière / nil / nil",
      "Pierre de foyer vers Hurlevent / Ta pierre te ramène à Hurlevent, pas à Auberge de la Fortebière : utilise-la, puis prends le tram des profondeurs à Hurlevent (quartier des Nains) pour Forgefer. / nil",
      "Pierre de foyer vers Fossoyeuse / Ta pierre te ramène à Fossoyeuse, loin de l'étape suivante : rejoins-la sans elle. / true",
      "prends le tram des profondeurs à Hurlevent (quartier des Nains) pour Forgefer",
    ]);
  });

  it("prend le vol quand le personnage connaît les points de vol, plutôt que le tram", () => {
    const r = executer(`${monde}
function PK:IsStepApplicable() return true end
local out = {}
ICI = 1453
out[#out + 1] = tostring(PK:TrajetVers(1432))
PK.char.volsConnus = { Hurlevent = true, Forgefer = true }
out[#out + 1] = tostring(PK:TrajetVers(1432))
PK.char.volsConnus.Thelsamar = true
out[#out + 1] = tostring(PK:TrajetVers(1432))
local p = PK:PorteDeVoyage(1432)
out[#out + 1] = p.map .. ":" .. p.x .. "," .. p.y .. ":" .. p.nom
ICI = 1436; PK.char.volsConnus["Colline des sentinelles"] = true
p = PK:PorteDeVoyage(1432)
out[#out + 1] = p.map .. ":" .. p.nom
local foyer = { hearth = true, map = 1436, text = "Pierre de foyer vers Auberge de la Fortebière" }
PK.currentGuide = { steps = { foyer, { map = 1432, accept = { 1 } } } }
out[#out + 1] = tostring(PK:ConseilFoyer(foyer, 1).conseil)
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "prends le tram des profondeurs à Hurlevent (quartier des Nains) pour Forgefer",
      "prends le vol pour Forgefer chez le maître de vol de Hurlevent",
      "prends le vol pour Thelsamar chez le maître de vol de Hurlevent",
      "1453:66.3,62.1:Maître de vol de Hurlevent (vol pour Thelsamar)",
      "1436:Maître de vol de Colline des sentinelles (vol pour Thelsamar)",
      "Ta pierre te ramène à Hurlevent, pas à Auberge de la Fortebière : utilise-la, puis prends le vol pour Thelsamar chez le maître de vol de Hurlevent.",
    ]);
  });
});
