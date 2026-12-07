import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.2 : le tram des profondeurs n'est plus pris pour un bateau, et une arrivée égale au départ
// (« Embarquer pour Hurlevent, au quai de Hurlevent ») est corrigée dans les routes déjà enregistrées.

const core = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
const bloc = core.slice(core.indexOf("local AUTRE_VILLE"), core.indexOf("local function SortLance"));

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

  it("note l'achat de munitions du chasseur, une fois par marchand, et rien pour les autres classes", () => {
    const debut = core.indexOf("local MUNITIONS");
    const blocM = core.slice(debut, core.indexOf("TT.NoterMunitions = NoterMunitions"));
    const r = executer(`TT = { recording = true, rec = {} }
local ETAPES = {}
local function addStep(s) ETAPES[#ETAPES + 1] = s end
local function Position() return 1453, 59, 69 end
local function NpcName() return "Frederick Stover" end
local suivi = { quai = { map = 1453 } }
CLASSE = "HUNTER"
UnitClass = function() return "Chasseur", CLASSE end
GetTime = function() return 100 end
GetMerchantItemLink = function(i) return "lien" .. i end
GetItemInfoInstant = function(l) if l == "lien1" then return 2512, "", "", "", 0, 6, 2 end return 117, "", "", "", 0, 0, 0 end
${blocM}
NoterMunitions(1); NoterMunitions(1); NoterMunitions(2)
local quai = tostring(suivi.quai)
CLASSE = "WARLOCK"; suivi.munitions = nil
NoterMunitions(1)
return #ETAPES .. "|" .. ETAPES[1].text .. "|" .. ETAPES[1].class .. "|" .. quai`);
    expect(r.split("|")).toEqual(["1", "Chasseur : achète des flèches chez Frederick Stover", "HUNTER", "nil"]);
  });
});
