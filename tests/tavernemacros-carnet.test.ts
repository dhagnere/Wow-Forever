import { existsSync, readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// Carnet de TaverneMacros (3.0.0) hors du jeu : page de chaque classe, points de talent dans l'ordre du modèle,
// macros posées dans les cases vides seulement.

const DOSSIER = path.join(process.cwd(), "addon/TaverneMacros");
const TOC = readFileSync(path.join(DOSSIER, "TaverneMacros.toc"), "utf8");
const FICHIERS = TOC.split(/\r?\n/).filter((l) => l.endsWith(".lua"));
const lire = (f: string) => readFileSync(path.join(DOSSIER, f), "utf8").replace(/^local (\w+), ns = \.\.\./m, 'local $1, ns = "TaverneMacros", NS');

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

// Le jeu simulé : cadres permissifs, macros, barres d'action, arbre de talents avec ses règles.
const JEU = (classe: string, niveau: number, sorts: string) => `
NS, NIVEAU, COMBAT, MESSAGES = {}, ${niveau}, false, {}
math.atan2 = math.atan2 or math.atan
local function objet()
  local o = { vu = false }
  return setmetatable(o, { __index = function(t, k)
    if k == "Show" then return function() t.vu = true if t.OnShow then t.OnShow(t) end end end
    if k == "Hide" then return function() t.vu = false end end
    if k == "SetShown" then return function(_, b) t.vu = b end end
    if k == "IsShown" then return function() return t.vu end end
    if k == "SetScript" then return function(_, nom, f) rawset(t, nom, f) end end
    if k == "CreateTexture" or k == "CreateFontString" or k == "CreateMaskTexture" then return function() return objet() end end
    if k == "GetText" then return function() return t.texte end end
    if k == "SetText" then return function(_, s) rawset(t, "texte", s) end end
    if k == "GetMinMaxValues" then return function() return 0, 0 end end
    if k == "GetChildren" then return function() end end
    if type(k) == "string" and k:match("^Get") then return function() return 100 end end
    if type(k) == "string" and k:match("^%u%l") then return function() end end
  end })
end
CADRES = {}
function CreateFrame(_, nom) local f = objet() if nom then _G[nom] = f end CADRES[#CADRES + 1] = f return f end
UIParent, Minimap, GameTooltip = objet(), objet(), objet()
UISpecialFrames, tinsert, SlashCmdList = {}, table.insert, {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) MESSAGES[#MESSAGES + 1] = m end }
C_Timer = { After = function(_, f) f() end }
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function InCombatLockdown() return COMBAT end
function UnitClass() return "x", "${classe}" end
function UnitRace() return "Orc", "Orc", 2 end
function UnitName() return "Essai" end
function UnitSex() return 2 end
function UnitLevel() return NIVEAU end
function UnitFactionGroup() return "Horde" end
SORTS = ${sorts}
function IsPlayerSpell(id) return SORTS == true or SORTS[id] == true end
-- macros : général jusqu'à 120, personnage ensuite
MACROS, MAX_CHARACTER_MACROS, MAX_ACCOUNT_MACROS = {}, 18, 120
local function rang(perso) local n = 0 for _, m in ipairs(MACROS) do if m.perso == perso then n = n + 1 end end return n end
function GetNumMacros() return rang(false), rang(true) end
local function place(i) local g, p = 0, 120 for k, m in ipairs(MACROS) do if m.perso then p = p + 1 else g = g + 1 end if (m.perso and p or g) == i then return m, k end end end
function GetMacroIndexByName(nom) local g, p = 0, 120 for _, m in ipairs(MACROS) do if m.perso then p = p + 1 else g = g + 1 end if m.nom == nom then return m.perso and p or g end end return 0 end
function GetMacroInfo(i) local m = place(i) if m then return m.nom, 1, m.corps end end
function CreateMacro(nom, _, corps, perso) assert(not COMBAT and #nom <= 20) MACROS[#MACROS + 1] = { nom = nom, corps = corps, perso = perso and true or false } return GetMacroIndexByName(nom) end
function EditMacro(i, _, _, corps) place(i).corps = corps end
function DeleteMacro(i) local _, k = place(i) table.remove(MACROS, k) end
-- barres
BARRE, MAIN = {}, nil
function ClearCursor() MAIN = nil end
function PickupMacro(i) MAIN = { "macro", (GetMacroInfo(i)) } end
function PickupAction(c) MAIN, BARRE[c] = BARRE[c], nil end
function PlaceAction(c) MAIN, BARRE[c] = BARRE[c], MAIN end
function GetActionInfo(c) local a = BARRE[c] if a then return a[1], 1 end end
function GetActionText(c) local a = BARRE[c] return a and a[1] == "macro" and a[2] or nil end
-- talents
RANGS = {}
local function noeud(id) for i, a in ipairs(NS.CARNET["${classe}"].arbres) do for _, t in ipairs(a.t) do if t[1] == id then return t, a end end end end
local function poses() local n = 0 for _, r in pairs(RANGS) do n = n + r end return n end
C_ClassTalents = { GetActiveConfigID = function() return 1 end }
C_Traits = {
  GetNodeInfo = function(_, id) return { ID = id, currentRank = RANGS[id] or 0 } end,
  GetTreeCurrencyInfo = function() return { { quantity = math.max(0, NIVEAU - 9) - poses() } } end,
  CommitConfig = function() return true end,
  ConfigHasStagedChanges = function() return false end,
  PurchaseRank = function(_, id)
    local t, a = noeud(id)
    local dessous = 0
    for _, x in ipairs(a.t) do if x[2] < t[2] then dessous = dessous + (RANGS[x[1]] or 0) end end
    if poses() >= NIVEAU - 9 or (RANGS[id] or 0) >= t[4] or dessous < 5 * (t[2] - 1) or (t[7] and not RANGS[t[7]]) then return false end
    RANGS[id] = (RANGS[id] or 0) + 1
    return true
  end,
}
`;
const ADDON = FICHIERS.map(lire);
const CLASSES = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"];

describe("TaverneMacros : le carnet", () => {
  it("a tous ses fichiers et toutes ses images", () => {
    for (const f of FICHIERS) expect(existsSync(path.join(DOSSIER, f)), f).toBe(true);
    const donnees = readFileSync(path.join(DOSSIER, "CarnetData.lua"), "utf8");
    for (const [, fond] of donnees.matchAll(/fond="([^"]+)"/g)) expect(existsSync(path.join(DOSSIER, "Media", `${fond}.tga`)), fond).toBe(true);
    for (const f of ["logo.tga", "degrade.tga", "Cinzel-Bold.ttf", "OFL-Cinzel.txt"]) expect(existsSync(path.join(DOSSIER, "Media", f)), f).toBe(true);
  });

  it.each(CLASSES)("%s : ouvre toutes ses pages et place les 51 points de chaque modèle", (classe) => {
    const r = executer(JEU(classe, 60, "true"), ...ADDON, `
SlashCmdList.TAVERNEMACROS("")
assert(TaverneMacrosCarnet:IsShown(), "fenêtre fermée")
local out = {}
for _, mode in ipairs(NS.CARNET["${classe}"].modes) do
  TaverneMacrosDB.carnet.mode = mode.cle
  for page in pairs(NS.Carnet.PAGES) do SlashCmdList.TAVERNEMACROS(page) end
  RANGS = {}
  for niveau = 10, 60 do NIVEAU = niveau NS.Carnet.Placer(1) end
  local n = 0 for _, x in pairs(RANGS) do n = n + x end
  out[#out + 1] = n
end
return table.concat(out, " ")`);
    expect(r).toBe("51 51 51");
  });

  it("crée et pose les macros du chasseur dans les cases vides, et sait revenir en arrière", () => {
    const r = executer(JEU("HUNTER", 4, "{ [75] = true, [2973] = true, [1978] = true }"), ...ADDON, `
BARRE[1], BARRE[2] = { "spell" }, { "item" }
CreateMacro("+M Mêlée", 1, "/danse", true) -- une macro du joueur
NS.Carnet.CreerEtPoser()
local out = { BARRE[1][1], BARRE[2][1], tostring(BARRE[3] and BARRE[3][2]), select(3, GetMacroInfo(GetMacroIndexByName("+M Mêlée"))) }
local posees = 0 for c, a in pairs(BARRE) do if a[1] == "macro" then posees = posees + 1 assert(a[2] ~= "+M Mêlée") end end
out[#out + 1] = tostring(posees > 1)
COMBAT = true NS.Carnet.RetirerDesBarres() out[#out + 1] = tostring(BARRE[3] ~= nil) COMBAT = false
NS.Carnet.RetirerDesBarres()
out[#out + 1] = tostring(BARRE[1] ~= nil and BARRE[2] ~= nil and BARRE[3] == nil)
return table.concat(out, "|")`);
    expect(r).toBe("spell|item|+M Ouverture|/danse|true|true|true");
  });

  // 3.1.0 (01/01/2027) : rotation conseillée par spécialisation, selon le niveau.
  const ROT = (classe: string, niveau: number, sorts: string, suite: string) => executer(JEU(classe, niveau, sorts), ...ADDON, `
SlashCmdList.TAVERNEMACROS("rotation")
local R = NS.Carnet.Rotation
${suite}`);

  it("paladin : le mode de montée prend la rotation Shockadin, et le palier suit le niveau", () => {
    const r = ROT("PALADIN", 35, "{}", `
TaverneMacrosDB.carnet.mode = "montee"
local spec = R.Spec()
local out = { spec.cle }
for _, n in ipairs({ 5, 20, 35, 45 }) do out[#out + 1] = spec.paliers[R.PalierAu(spec, n)][2] end
return table.concat(out, "|")`);
    expect(r).toBe("shockadin|Sceau et Jugement|Exorcisme et Consécration|Horion sacré|Sceau d'autorité");
  });

  it("mage : le mode de zone prend le givre de zone, le mode PvE (12/36/3) le feu", () => {
    const r = ROT("MAGE", 30, "{}", `
local out = {}
for _, m in ipairs(NS.CARNET.MAGE.modes) do out[#out + 1] = m.cle .. "=" .. R.SpecDuMode(m).cle end
table.sort(out)
return table.concat(out, " ")`);
    expect(r).toBe("aoe=givre_zone pve=feu pvp=givre");
  });

  it("guerrier Armes : Frappe mortelle arrive au niveau où le modèle la place, apprise ou à venir", () => {
    const r = ROT("WARRIOR", 40, "{}", `
TaverneMacrosDB.carnet.mode = "warrior_armes_leveling"
local spec = R.Spec()
local pal = spec.paliers[R.PalierAu(spec, 40)]
local e = R.Etape(spec, pal[3][2])
local out = { spec.cle, pal[2], e.nom, e.niveau, e.etat }
NIVEAU = 30
out[#out + 1] = R.Etape(spec, pal[3][2]).etat
RANGS[105941] = 1 NIVEAU = 40
out[#out + 1] = R.Etape(spec, pal[3][2]).etat
return table.concat(out, "|")`);
    expect(r).toBe("armes|Frappe mortelle|Frappe mortelle|40|talent|plus tard|su");
  });

  it("un choix à la main passe avant le mode, et « Selon le mode » le rend", () => {
    const r = ROT("WARRIOR", 20, "true", `
TaverneMacrosDB.carnet.mode = "warrior_armes_leveling"
TaverneMacrosDB.carnet.rotation = "protection"
local a = R.Spec().cle
TaverneMacrosDB.carnet.rotation = nil
local spec, pal, noms = R.DuMoment()
return a .. "|" .. R.Spec().cle .. "|" .. pal[2] .. "|" .. table.concat(noms, ", ")`);
    expect(r).toBe("protection|armes|Fulgurance|Cri de guerre, Charge, Pourfendre, Fulgurance");
  });
});
