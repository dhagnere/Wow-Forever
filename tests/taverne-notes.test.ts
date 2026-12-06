import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace : commande /trace (plus de /tt, pris par un addon de totems) et notes écrites en jeu.

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneTrace", f), "utf8");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

const JEU = `
local function objet() return setmetatable({}, { __index = function(_, k) if type(k) == "string" and k:match("^[A-Z]") then return function() end end end }) end
CreateFrame = function() return objet() end
SlashCmdList = {} ; C_Timer = { After = function() end } ; hooksecurefunc = function() end
unpack = table.unpack ; time = function() return 1765000000 end ; date = os.date
function UnitClass() return "Chaman", "SHAMAN" end
function UnitLevel() return 5 end
function UnitName() return "Asham" end
function GetRealZoneText() return "Dun Morogh" end
function GetSubZoneText() return "Kharanos" end
local Pos = { GetXY = function() return 0.3012, 0.7245 end }
C_Map = { GetBestMapForUnit = function() return 1426 end, GetPlayerMapPosition = function() return Pos end,
  GetMapInfo = function() return { name = "Dun Morogh" } end }
`;

const ADDON = `
TT = {} ; assert(load(${JSON.stringify(lire("Core.lua"))}, "Core.lua", "t", _ENV))("TaverneTrace", TT)
assert(load(${JSON.stringify(lire("Notes.lua"))}, "Notes.lua", "t", _ENV))("TaverneTrace", TT)
MESSAGES = {}
TT.Print = function(_, m) MESSAGES[#MESSAGES + 1] = m end
`;

describe("TaverneTrace : commande et notes", () => {
  it("répond à /trace et laisse /tt aux autres addons", () => {
    const r = executer(JEU, ADDON, `return tostring(SLASH_TAVERNETRACE1) .. "|" .. tostring(SLASH_TAVERNETRACE2) .. "|" .. tostring(SLASH_TAVERNETRACE3)`);
    expect(r).toBe("/trace|/tavernetrace|nil");
    for (const f of ["Core.lua", "Notes.lua", "UI.lua", "Adaptation.lua", "Butin.lua", "Journal.lua", "SuiviGuide.lua"]) {
      expect(lire(f)).not.toMatch(/\/tt\b/);
    }
  });

  it("rattache une note à la route en cours, garde le carnet, et la relit avec son contexte", () => {
    const r = executer(JEU, ADDON, `
TT.db = { routes = {}, journaux = {} }
local ouverte = false
TT.OuvrirNote = function() ouverte = true end
TT:Note("")                                   -- sans texte : la fenêtre
TT:Note("Hors enregistrement : vendeur de flèches ici")
TT.recording = true
TT.rec = { id = "trace-x", steps = { { accept = { 1 } }, { complete = { 1 } } } }
TT:Note("Le loup élite patrouille au nord")
TT:Note("Prendre la route du lac")
TT:Note("   ")                                -- vide : rien
local textes = {}
TT.ShowTextWindow = function(_, titre, texte) textes[#textes + 1] = titre .. "\\n" .. texte end
TT:ListeNotes("loup")
local g = TT:BuildGuide(TT.rec)
return table.concat({ tostring(ouverte), #TT.db.notes, #TT.rec.notes, TT.rec.steps[2].note, tostring(TT.rec.steps[1].note),
  TT.db.notes[1].route == nil and "carnet" or "route", textes[1], #g.notes }, "§")`);
    const [ouverte, carnet, route, noteEtape, etape1, premiere, liste, guide] = r.split("§");
    expect(ouverte).toBe("true");
    expect(carnet).toBe("3");
    expect(route).toBe("2");
    expect(noteEtape).toBe("Le loup élite patrouille au nord · Prendre la route du lac");
    expect(etape1).toBe("nil");
    expect(premiere).toBe("carnet");
    expect(liste).toMatch(/^Mes notes \(1\)\n/);
    expect(liste).toContain("Dun Morogh · Kharanos (30.1, 72.5) · niv. 5 · Asham · étape 2 : Le loup élite patrouille au nord");
    expect(guide).toBe("2");
  });
});
