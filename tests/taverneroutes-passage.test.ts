import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.16 (08/12/2026, démoniste à Sombrivage) : quête prévue plus loin dont le donneur est à côté du
// joueur (« La créature marine échouée », 36, 71), et sorts en attente sans maître de la classe sur le continent.

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneRoutes", f), "utf8");
const guidance = lire("Guidance.lua");
const passage = guidance.slice(guidance.indexOf("PK.DISTANCE_PASSAGE"), guidance.indexOf("function PK:BuildStepView"));
const trainer = lire("Trainer.lua");
const maitre = trainer.slice(trainer.indexOf("-- Prochaine visite au maître de ta classe"), trainer.indexOf('PK:On("PLAYER_LEVEL_UP"'));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const BASE = `
L = function(s) return s end
LF = string.format
PK = { char = { stepIndex = 1 } }
NIVEAU = 18
UnitLevel = function() return NIVEAU end
`;

describe("TaverneRoutes : quêtes à prendre au passage", () => {
  it("signale la quête prévue plus loin dont le donneur est là, pas celles trop loin, prises ou pas encore ouvertes", () => {
    const r = executer(`${BASE}
POS = { 0.3637, 0.7063 }
C_Map = { GetBestMapForUnit = function() return 1439 end,
  GetPlayerMapPosition = function() return { GetXY = function() return POS[1], POS[2] end } end }
PRISES, RENDUES = {}, { [4681] = true }
function PK:IsAccepted(q) return PRISES[q] or false end
function PK:IsTurnedIn(q) return RENDUES[q] or false end
function PK:IsOwnStep() return true end
PK.worldQuests = { [4728] = { 14, 12, 77, 0, {}, { 4681 } }, [4740] = { 18, 16, 77, 0, {}, {} }, [4733] = { 19, 13, 77, 0, {}, { 9999 } },
  [5000] = { 20, 20, 77, 0, {}, {} } }
${passage}
PK.currentGuide = { map = 1439, steps = {
  { accept = { 4731 }, map = 1439, at = { 31.7, 83.7 } },
  { complete = { 4740 }, map = 1439, at = { 36.8, 76.7 } },
  { accept = { 4728 }, npc = "Créature marine échouée", map = 1439, at = { 36.1, 70.8 } },
  { accept = { 4733 }, map = 1439, at = { 36.2, 70.9 } },
  { accept = { 5000 }, map = 1439, at = { 36.3, 70.7 } },
  { accept = { 4730 }, map = 1439, at = { 32.9, 81.1 } },
} }
local function texte(l) local t = {} for _, a in ipairs(l) do t[#t + 1] = a.q .. "@" .. a.k .. ":" .. tostring(a.npc) end return table.concat(t, ",") end
local out = { texte(PK:PrisesAuPassage(1)) }
PRISES[4728] = true
out[#out + 1] = texte(PK:PrisesAuPassage(1))
PRISES[4728] = nil; POS = { 0.50, 0.50 }
out[#out + 1] = texte(PK:PrisesAuPassage(1))
return table.concat(out, "|")`);
    // 4733 attend une quête préalable pas rendue, 5000 demande le niveau 20 : écartées
    expect(r.split("|")).toEqual(["4728@3:Créature marine échouée", "", ""]);
  });
});

describe("TaverneRoutes : sorts en attente sans maître sur le continent", () => {
  const SCENE = `${BASE}
RESTE = { { name = "Corruption", rank = 2, level = 14 }, { name = "Plaie d'agonie", rank = 2, level = 18 } }
function PK:TrainerSpellsToLearn() return RESTE end
SUR_PLACE = false
function PK:NearestTrainer() return SUR_PLACE and { name = "X" } or nil end
function PK:IsTrainerStep(s) return s and s.manual and (s.text or ""):find("^Maître de classe") ~= nil end
function PK:IsOwnStep() return true end
${maitre}
local maitreForgefer = { manual = true, class = "WARLOCK", npc = "Alexander Calder", map = 1455, at = { 50.1, 7.5 }, text = "Maître de classe (niveau 19) : va voir Alexander Calder pour tes nouveaux sorts." }
PK.guides = { ch10 = { id = "ch10", name = "19-20 Les Carmines · Démoniste", steps = { { accept = { 1 } }, { accept = { 2 } }, maitreForgefer } } }
PK.currentGuide = { id = "ch9", name = "15-19 Sombrivage · Démoniste", next = "ch10", steps = { { accept = { 4731 } }, { accept = { 4728 } } } }
`;
  it("dit où le guide emmène, dans le chapitre suivant", () => {
    const r = executer(`${SCENE}
return tostring(PK:ConseilMaitre())`);
    expect(r).toBe("2 sort(s) à apprendre, mais aucun maître de ta classe sur ce continent : le guide t'emmène chez Alexander Calder dans « 19-20 Les Carmines · Démoniste » (étape 3).");
  });

  it("se tait avec un maître sur le continent ou sans sort à apprendre, et sans visite prévue dit d'attendre la ville", () => {
    const r = executer(`${SCENE}
local out = {}
SUR_PLACE = true; out[#out + 1] = tostring(PK:ConseilMaitre())
SUR_PLACE = false; RESTE = {}; out[#out + 1] = tostring(PK:ConseilMaitre())
RESTE = { { name = "Corruption", rank = 2, level = 14 } }; PK.currentGuide.next = nil
out[#out + 1] = tostring(PK:ConseilMaitre())
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "nil",
      "nil",
      "1 sort(s) à apprendre, mais aucun maître de ta classe sur ce continent : ils t'attendent à ton retour en ville.",
    ]);
  });
});
