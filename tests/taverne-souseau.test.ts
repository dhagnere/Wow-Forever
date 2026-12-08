import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.7 (08/12/2026, nouveau druide elfe de la nuit) : note automatique « Sous l'eau » sur l'étape d'un
// objectif avancé sous l'eau, et fenêtres du guide suivi placées comme sur l'interface de référence pour un personnage
// qui ne les a jamais déplacées.

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneTrace", f), "utf8");
const core = lire("Core.lua");
const sousEau = core.slice(core.indexOf("-- Objectifs avancés sous l'eau"), core.indexOf("local function addStep"));
const suivi = lire("SuiviGuide.lua");
const placer = suivi.slice(suivi.indexOf("RXPX.POSITIONS = {"), suivi.indexOf("    return n\nend", suivi.indexOf("function RXPX.Placer")) + 16);

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

describe("TaverneTrace : note automatique sous l'eau", () => {
  it("met la note sur l'étape de l'objectif avancé sous l'eau, une seule fois", () => {
    const r = executer(`TT = {}
${sousEau}
local out = {}
SOUS = false
IsSubmerged = function() return SOUS end
out[#out + 1] = tostring(TT.SousEau())
TT.SouffleChange(true); out[#out + 1] = tostring(TT.SousEau()); TT.SouffleChange(false)
SOUS = true; out[#out + 1] = tostring(TT.SousEau())
TT.SousEauVu[272] = { [1] = { 1439, 21.4, 12.8, "Amulette de Tajarri" } }
local etape = { complete = { 272 }, obj = 1 }
TT.NoteSousEau(etape)
out[#out + 1] = tostring(etape.note) .. " | " .. tostring(etape.noteAuto)
local autre = { complete = { 272 }, obj = 1 }
TT.NoteSousEau(autre)
out[#out + 1] = tostring(autre.note) .. " | " .. tostring(TT.SousEauVu[272])
local seche = { complete = { 26 } }
TT.NoteSousEau(seche)
out[#out + 1] = tostring(seche.note)
TT.SousEauVu[29] = { [2] = { 1450, 36.5, 40.1, nil } }
local lac = { complete = { 29 }, note = "Plonge au milieu du lac" }
TT.NoteSousEau(lac)
out[#out + 1] = lac.note
return table.concat(out, "\\n")`).split("\n");
    expect(r).toEqual([
      "false",
      "true",
      "true",
      "Sous l'eau : Amulette de Tajarri (21.4, 12.8). Surveille ta barre de souffle. | true",
      "nil | nil",
      "nil",
      "Plonge au milieu du lac · Sous l'eau : l'objectif se fait ici (36.5, 40.1). Surveille ta barre de souffle.",
    ]);
  });
});

describe("TaverneTrace : fenêtres du guide suivi à leur place", () => {
  const SCENE = `
UIParent = {}
local function cadre()
  local c = { points = {} }
  function c:ClearAllPoints() self.points = {} end
  function c:SetPoint(...) self.points[#self.points + 1] = { ... } end
  function c:SetSize(w, h) self.w, self.h = w, h end
  return c
end
CADRES = { RXPFrame = cadre(), activeItemFrame = cadre(), activeTargetFrame = cadre(), arrowFrame = cadre() }
RXPG = { enabledFrames = CADRES, settings = { profile = { framePositions = {
  RXPFrame = { { "LEFT", nil, "LEFT", 0, 35 } },
  activeItemFrame = { { "CENTER", "UIParent", "CENTER", 0, 0 } },
  activeTargetFrame = { { "BOTTOM", nil, "BOTTOM", 379, 142.5 } },
} } } }
local function RXP() return RXPG end
InCombatLockdown = function() return false end
local RXPX = {}
${placer}
`;
  it("place les fenêtres restées par défaut, laisse celles déplacées à la main", () => {
    const r = executer(`${SCENE}
local n = RXPX.Placer()
local p = RXPG.settings.profile
local f = p.framePositions
local out = { tostring(n),
  table.concat({ f.RXPFrame[1][1], tostring(f.RXPFrame[1][4]), tostring(f.RXPFrame[1][5]) }, " "),
  table.concat({ tostring(p.frameSizes.RXPFrame[1]), tostring(p.frameSizes.RXPFrame[2]), tostring(p.frameHeight) }, " "),
  table.concat({ f.activeItemFrame[1][1], tostring(f.activeItemFrame[1][4]) }, " "),
  table.concat({ f.activeTargetFrame[1][1], tostring(f.activeTargetFrame[1][4]) }, " "),
  table.concat({ f.arrowFrame[1][1], tostring(f.arrowFrame[1][5]) }, " "),
  CADRES.RXPFrame.points[1][1] .. " " .. tostring(CADRES.RXPFrame.w),
  tostring(#CADRES.activeTargetFrame.points),
  tostring(RXPX.Placer()) }
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "3",
      "BOTTOMRIGHT -80 155.5",
      "486 134 134",
      "BOTTOM 211",
      "BOTTOM 379", // déplacée à la main : gardée
      "TOP -69",
      "BOTTOMRIGHT 486",
      "0",
      "0", // une seconde fois : plus rien à placer
    ]);
  });

  it("ne fait rien en combat ni sans le guide", () => {
    const r = executer(`${SCENE}
InCombatLockdown = function() return true end
local a = RXPX.Placer()
RXPG = nil
InCombatLockdown = function() return false end
return tostring(a) .. " " .. tostring(RXPX.Placer())`);
    expect(r).toBe("0 0");
  });
});
