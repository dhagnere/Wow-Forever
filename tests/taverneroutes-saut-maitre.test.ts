import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.21 et TaverneTrace 1.10.13 (12/12/2026, druide) : pas de téléportation vers Reflet-de-Lune quand
// il n'y a rien à apprendre chez le maître, ni de retour ; et « /trace retirer 102-104 » dans la séance en cours.

const guide = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/Guide.lua"), "utf8");
const bloc = guide.slice(guide.indexOf("function PK:VisiteApresSaut"), guide.indexOf("function PK:ConseilFoyer"));
const core = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
const plage = core.slice(core.indexOf("function TT.PlageEtapes"), core.indexOf("function TT:RetirerEtapes"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const MONDE = (carte: number, rien: boolean) => `
PK = {}
CARTE = ${carte}
C_Map = { GetBestMapForUnit = function() return CARTE end }
GetZoneText = function() return CARTE == 1450 and "Reflet-de-Lune" or "Sombrivage" end
L = function(s) return s end
function PK:IsTrainerStep(s) return s.manual and s.text:find("^Maître de classe") ~= nil end
function PK:TrainerStepDone(s) return ${rien} end
${bloc}
PK.currentGuide = { steps = {
  { accept = { 4730 }, map = 1439 },
  { teleport = "Téléportation : Reflet-de-Lune", class = "DRUID", destMap = 1450, destNom = "Reflet-de-Lune" },
  { manual = true, class = "DRUID", npc = "Loganaar", map = 1450, text = "Maître de classe (niveau 18) : apprends tes nouveaux sorts." },
  { hearth = true, map = 1450, text = "Pierre de foyer vers Auberdine" },
  { turnin = { 963 }, map = 1439 },
} }
return tostring(PK:SautInutile(2)) .. " " .. tostring(PK:RetourInutile(PK.currentGuide.steps[4], 4))`;

describe("TaverneRoutes : aller chez le maître par téléportation", () => {
  it("saute la téléportation et le retour quand il n'y a rien à apprendre", () => {
    expect(executer(MONDE(1439, true))).toBe("true true");
  });
  it("garde la téléportation quand des sorts attendent", () => {
    expect(executer(MONDE(1439, false))).toBe("false false");
  });
  it("garde le retour quand on est déjà chez le maître", () => {
    expect(executer(MONDE(1450, true))).toBe("false false");
  });
});

describe("TaverneTrace : /trace retirer", () => {
  it("lit les plages de numéros", () => {
    const r = executer(`TT = {}
${plage}
local function f(arg, n) local a, b = TT.PlageEtapes(arg, n) return tostring(a) .. ":" .. tostring(b) end
return table.concat({ f("102-104", 110), f("104 102", 110), f("103", 110), f("102-104", 100), f("", 10) }, ",")`);
    expect(r).toBe("102:104,102:104,103:103,nil:la séance va de 1 à 100,nil:numéro manquant");
  });
});
