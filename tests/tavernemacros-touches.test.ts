import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneMacros 2.4.0 (12/12/2026) : Taper (E), Ouvrir (A), Groupe (R) et Sauver (F) sur les touches de jeu du druide.

const src = readFileSync(path.join(process.cwd(), "addon/TaverneMacros/TaverneMacros.lua"), "utf8");
const macros = readFileSync(path.join(process.cwd(), "addon/TaverneMacros/Macros.lua"), "utf8");
const bloc = src.slice(src.indexOf("ns.TOUCHES = {"), src.indexOf("local function DBT()"));
const sorts = macros.slice(macros.indexOf("ns.SORTS = {"), macros.indexOf("ns.MACROS = {"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const BASE = `ns = {}
${sorts}
${bloc}
local function T(nom) for _, t in ipairs(ns.TOUCHES.DRUID) do if t.nom == nom then return t end end end
`;

describe("TaverneMacros : touches du druide", () => {
  it("prend le palier du niveau dont tous les sorts sont appris", () => {
    const r = executer(`${BASE}
local appris = { [768] = true, [1082] = true, [1079] = true, [5215] = true, [5221] = true }
local function connu(id) return appris[id] == true end
local function premier(p) return p[2]:match("castsequence[^\\n]*") or p[2]:match("%[stealth%][^\\n]*") end
return table.concat({
  premier(ns.PalierTouche(T("Taper").paliers, 20, connu)),
  -- niveau 24 mais Griffure pas encore apprise chez le maître : on garde le palier 20
  premier(ns.PalierTouche(T("Taper").paliers, 24, connu)),
  premier(ns.PalierTouche(T("Ouvrir").paliers, 21, connu)),
}, "|")`);
    expect(r).toBe(
      "castsequence reset=target/combat {Claw}, {Claw}, {Claw}, {Rip}|castsequence reset=target/combat {Claw}, {Claw}, {Claw}, {Rip}|[stealth] {Shred}",
    );
  });

  it("passe à Griffure et Morsure féroce une fois apprises au niveau 24", () => {
    const r = executer(`${BASE}
local appris = { [768] = true, [1082] = true, [1079] = true, [1822] = true, [1328618] = true }
return ns.PalierTouche(T("Taper").paliers, 24, function(id) return appris[id] == true end)[2]:match("castsequence[^\\n]*")`);
    expect(r).toBe("castsequence reset=target/combat {Rake}, {Claw}, {Claw}, {Ferocious Bite}");
  });

  it("trouve les cases d'une touche, barres des formes comprises", () => {
    const r = executer(`${BASE}
local function f(a, c) local t = ns.CasesDeTouche(a, c) return t and table.concat(t, ",") or "nil" end
return table.concat({ f("ACTIONBUTTON3", "DRUID"), f("ACTIONBUTTON3", "HUNTER"), f("MULTIACTIONBAR1BUTTON5", "DRUID"), f("STRAFELEFT", "DRUID") }, "|")`);
    expect(r).toBe("3,75,87,99,111|3|65|nil");
  });

  it("chaque macro tient dans les 255 caractères du jeu", () => {
    const r = executer(`${BASE}
local max = 0
for _, t in ipairs(ns.TOUCHES.DRUID) do
  for _, p in ipairs(t.paliers) do
    local corps = p[2]:gsub("{([^}]+)}", function(k) return ns.SORTS[k] and ns.SORTS[k][2] or k end)
    if #corps > max then max = #corps end
  end
end
return tostring(max)`);
    expect(Number(r)).toBeLessThanOrEqual(255);
  });

  // 2.4.1 (12/12/2026) : « il installe trop de macros » : 18 places pleines (macros de base de l'addon + macros du
  // joueur), les touches ne trouvaient plus de place. Elles prennent maintenant celles des macros qu'elles remplacent.
  it("libère les places des macros remplacées, pose les touches et ne recrée pas les remplacées", () => {
    const lireA = (f: string) =>
      readFileSync(path.join(process.cwd(), "addon/TaverneMacros", f), "utf8").replace(/^local (\w+), ns = \.\.\./m, 'local $1, ns = "TaverneMacros", NS');
    const JEU = `
NS = {}
MAX_CHARACTER_MACROS, MAX_ACCOUNT_MACROS = 18, 120
PERSO, MESSAGES, BARRES, LIENS = {}, {}, {}, { E = "ACTIONBUTTON3", A = "ACTIONBUTTON4", R = "ACTIONBUTTON5", F = "ACTIONBUTTON6" }
local APPRIS = { [768] = true, [1082] = true, [1079] = true, [5215] = true, [5221] = true, [5487] = true, [779] = true,
  [99] = true, [8936] = true, [774] = true, [5185] = true, [5176] = true, [8921] = true, [770] = true }
function UnitClass() return "Druide", "DRUID" end
function UnitRace() return "Elfe de la nuit", "NightElf" end
function UnitLevel() return 21 end
function UnitFactionGroup() return "Alliance" end
function IsPlayerSpell(id) return APPRIS[id] == true end
function GetSpellInfo() return nil end
function InCombatLockdown() return false end
local function index(nom) for i, m in ipairs(PERSO) do if m.nom == nom then return 120 + i end end return 0 end
function GetNumMacros() return 0, #PERSO end
function GetMacroIndexByName(nom) return index(nom) end
function GetMacroInfo(i) local m = PERSO[i - 120] if m then return m.nom, 0, m.corps end end
function CreateMacro(nom, icone, corps) if #PERSO >= 18 then error("plus de place") end PERSO[#PERSO + 1] = { nom = nom, corps = corps } return 120 + #PERSO end
function EditMacro(i, nom, icone, corps) PERSO[i - 120].corps = corps end
function DeleteMacro(i) table.remove(PERSO, i - 120) end
function GetBindingAction(t) return LIENS[t] end
function GetActionInfo(slot) local a = BARRES[slot] if a then return a[1], a[2] end end
local curseur
function ClearCursor() curseur = nil end
function PickupMacro(i) curseur = { "macro", i } end
function PlaceAction(slot) BARRES[slot] = curseur curseur = nil end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) MESSAGES[#MESSAGES + 1] = m end }
SlashCmdList = {}
`;
    const r = executer(`${JEU}
${lireA("Macros.lua")}
${lireA("TaverneMacros.lua")}
TaverneMacrosDB = {}
-- l'addon avait déjà installé les macros de base du druide, le joueur a 8 macros à lui : 18 places pleines
TaverneMacros.Installer(false)
for i = 1, 18 - #PERSO do PERSO[#PERSO + 1] = { nom = "Perso" .. i, corps = "/dance" } end
local avant = #PERSO
TaverneMacros.InstallerTouches()
local noms = {}
for _, m in ipairs(PERSO) do noms[m.nom] = true end
TaverneMacros.Installer(false)
local refus = 0
for _, m in ipairs(MESSAGES) do if m:find("plus de place", 1, true) then refus = refus + 1 end end
local poses = BARRES[3] and BARRES[3][2] == index("Taper") and BARRES[75] and BARRES[75][2] == index("Taper")
return table.concat({ avant, tostring(noms.Taper and noms.Ouvrir and noms.Groupe and noms.Sauver), tostring(noms["Félin"] == nil),
  tostring(index("Félin") == 0), tostring(poses), refus, tostring(index("Perso1") > 0) }, " ")`);
    expect(r).toBe("18 true true true true 0 true");
  });
});

