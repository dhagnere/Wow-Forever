import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.2 : le tram des profondeurs n'est plus pris pour un bateau, et une arrivée égale au départ
// (« Embarquer pour Hurlevent, au quai de Hurlevent ») est corrigée dans les routes déjà enregistrées.

const core = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
const bloc = core.slice(core.indexOf("local TELEPORTS_CLASSE"), core.indexOf("local function SortLance"));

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

  it("note les achats propres à une classe : munitions du chasseur, composants, fioles du voleur", () => {
    const debut = core.indexOf("local MUNITIONS");
    const blocM = core.slice(debut, core.indexOf("TT.NoterAchatClasse = NoterAchatClasse"));
    const r = executer(`TT = { recording = true, rec = {}, db = {} }
local ETAPES = {}
local function addStep(s) ETAPES[#ETAPES + 1] = s end
local function Position() return 1453, 59, 69 end
local PNJ = "Frederick Stover"
local function NpcName() return PNJ end
local suivi = { quai = { map = 1453 } }
CLASSE, NOMCLASSE = "HUNTER", "Chasseur"
UnitClass = function() return NOMCLASSE, CLASSE end
GetTime = function() return 100 end
local OBJETS = {
  [1] = { 2512, "Flèche brute", 6, 2 }, [2] = { 117, "Viande", 0, 0 }, [3] = { 17020, "Poudre des arcanes", 15, 1 },
  [4] = { 17031, "Rune de téléportation", 15, 1 }, [5] = { 3371, "Fiole vide", 7, 11 }, [6] = { 17032, "Rune des portails", 5, 0 },
}
GetMerchantItemLink = function(i) return "lien" .. i end
GetMerchantItemInfo = function(i) return OBJETS[i][2] end
GetItemInfoInstant = function(l) local o = OBJETS[tonumber(l:sub(5))] return o[1], "", "", "", 0, o[3], o[4] end
${blocM}
NoterAchatClasse(1); NoterAchatClasse(1); NoterAchatClasse(2)
local quai = tostring(suivi.quai)
CLASSE, NOMCLASSE, PNJ = "MAGE", "Mage", "Larimaine Purdue"
NoterAchatClasse(1); NoterAchatClasse(3); NoterAchatClasse(4); NoterAchatClasse(3); NoterAchatClasse(6); NoterAchatClasse(5)
CLASSE, NOMCLASSE, PNJ = "ROGUE", "Voleur", "Rhonda"
NoterAchatClasse(5)
local out = { #ETAPES, quai }
for _, e in ipairs(ETAPES) do out[#out + 1] = e.class .. ":" .. e.text end
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "3", "nil",
      "HUNTER:Chasseur : achète des flèches chez Frederick Stover",
      "MAGE:Mage : achète Poudre des arcanes, Rune de téléportation, Rune des portails chez Larimaine Purdue",
      "ROGUE:Voleur : achète Fiole vide chez Rhonda",
    ]);
  });
});
