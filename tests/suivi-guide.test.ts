import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace : surveillance de la fenêtre d'étape du guide suivi pendant un enregistrement (étapes actives notées
// dès qu'elles s'affichent, une seule fois chacune, avec la position du joueur).

const SUIVI = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/SuiviGuide.lua"), "utf8")
  .replace(/^local ADDON, TT = \.\.\./m, "local ADDON, TT = 'TaverneTrace', TT");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

describe("TaverneTrace : surveillance de la fenêtre d'étape", () => {
  it("note les étapes affichées comme en cours, une fois chacune, dans l'ordre où elles apparaissent", () => {
    const r = executer(`
TICK = nil
C_Timer = { After = function() end, NewTicker = function(_, f) TICK = f return {} end }
hooksecurefunc = function() end
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
SlashCmdList = {}
function time() return 1000 end
TT = { db = {}, recording = true, rec = { startedAt = 990 } }
TT.Position = function() return 1426, 29.9, 72.0 end
TT.Print = function() end
local s = { { elements = {} }, { elements = {} }, { elements = {} } }
RXP = { guides = {}, currentGuide = { name = "1-5 Vallée des Frigères", group = "Test", steps = s }, RXPFrame = { activeSteps = {} } }
`, SUIVI, `
local X = TT.LecteurRXP
X.Surveiller()
local s = RXP.currentGuide.steps
RXP.RXPFrame.activeSteps = { s[1] } ; TICK()
RXP.RXPFrame.activeSteps = { s[1], s[2] } ; TICK() ; TICK()
RXP.RXPFrame.activeSteps = { s[3], { tip = true } } ; TICK()
local l = {}
for _, e in ipairs(TT.rec.rxpSuivi) do l[#l + 1] = e.n .. "@" .. e.m .. ":" .. e.t end
TT.recording = false
RXP.RXPFrame.activeSteps = { s[1] } ; TICK()
return table.concat(l, " ") .. "|" .. #TT.rec.rxpSuivi`);
    expect(r).toBe("1@1426:10 2@1426:10 3@1426:10|3");
  });
});
