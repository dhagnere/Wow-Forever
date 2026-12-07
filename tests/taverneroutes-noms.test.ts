import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes : une quête s'affiche par son nom (« Une cargaison pour Stormwind »), jamais « Quête #61 » quand une
// source le connaît.

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneRoutes", f), "utf8");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

describe("TaverneRoutes : noms des quêtes", () => {
  it("prend le nom dans la base, Questie, les autres guides ou TaverneTrace, et retient ce qu'il trouve", () => {
    const r = executer(`
DEMANDES = {}
C_QuestLog = { GetQuestInfo = function() return nil end, RequestLoadQuestByID = function(q) DEMANDES[#DEMANDES + 1] = q end }
C_Timer = { After = function() end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
PK = { L = function(s) return s end, LF = function(f, ...) return string.format(f, ...) end, On = function() end, db = {} }
PK.worldQuests = { [61] = { 7, 3, 77, 0, {}, { 60 }, 1429, 43.3, 65.7, "William Pestle", 1453, 63.2, 74.4, "Morgan Pestle", "Une cargaison pour Stormwind" } }
PK.currentGuide = { quests = { [61] = "", [62] = "Quête #62" } }
PK.guides = { autre = { quests = { [96391] = "La carte souterraine" }, steps = { { accept = { 96391, 777 } } } } }
LibQuestieDB = { Quest = { Get = function(q, champ) if q == 500 and champ == "name" then return "Nom lu dans Questie" end end } }
TaverneTraceDB = { quetesClasse = { [9100777] = { titre = "Quête de classe apprise" } } }
`, `assert(load(${JSON.stringify(lire("Guide.lua"))}, "Guide.lua", "t", _ENV))("TaverneRoutes", PK)`, `
local sans = PK:QuetesSansNom()
return table.concat({ PK:GetQuestName(61), PK:GetQuestName(96391), PK:GetQuestName(500), PK:GetQuestName(9100777),
  PK:GetQuestName(62), PK:GetQuestName(888), tostring(PK.db.nomsQuetes[61]), table.concat(DEMANDES, ","), table.concat(sans, ",") }, "|")`);
    expect(r.split("|")).toEqual([
      "Une cargaison pour Stormwind", // le guide ne donnait qu'un nom vide : la base de TaverneRoutes
      "La carte souterraine", // un autre guide chargé
      "Nom lu dans Questie",
      "Quête de classe apprise",
      "Quête #62", // personne ne le connaît : affiché tel quel, demandé au jeu
      "Quête #888",
      "Une cargaison pour Stormwind", // retenu pour le compte
      "777,62,888",
      "777",
    ]);
  });

  it("affiche sous l'étape la remarque écrite en jeu par celui qui a joué la route, sauf si on la masque", () => {
    const r = executer(`
C_Timer = { After = function() end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
local vide = function() return nil end
PK = setmetatable({ L = function(s) return s end, LF = function(f, ...) return string.format(f, ...) end, On = function() end, db = {} },
  { __index = function(t, k) if type(k) == "string" and k:match("^[A-Z]") then return vide end end })
UnitLevel = function() return 5 end
GetItemCooldown = function() return 0, 0 end
`, `assert(load(${JSON.stringify(lire("Guidance.lua"))}, "Guidance.lua", "t", _ENV))("TaverneRoutes", PK)`, `
local etape = { text = "Aller au lac", at = { 30, 40 }, map = 1426, note = "Le loup élite patrouille au nord" }
local v = PK:BuildStepView(etape, 1)
local avec = {}
for _, a in ipairs(v.alertItems) do avec[#avec + 1] = a.kind .. "=" .. a.text end
PK.db.notesRoute = false
local sans = #PK:BuildStepView(etape, 1).alertItems
return table.concat(avec, ";") .. "|" .. sans`);
    const [avec, sans] = r.split("|");
    expect(avec).toContain("note=Conseil de la route : Le loup élite patrouille au nord");
    expect(Number(sans)).toBe(avec.split(";").length - 1);
  });
  it("annonce le chapitre suivant sous la dernière étape d'un chapitre du guide de 1 à 60", () => {
    const r = executer(`
C_Timer = { After = function() end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
local vide = function() return nil end
PK = setmetatable({ L = function(s) return s end, LF = function(f, ...) return string.format(f, ...) end, On = function() end, db = {} },
  { __index = function(t, k) if type(k) == "string" and k:match("^[A-Z]") then return vide end end })
UnitLevel = function() return 12 end
GetItemCooldown = function() return 0, 0 end
`, `assert(load(${JSON.stringify(lire("Guidance.lua"))}, "Guidance.lua", "t", _ENV))("TaverneRoutes", PK)`, `
function PK:IsStepApplicable() return true end
local e = function(t) return { text = t, at = { 30, 40 }, map = 1432 } end
PK.guides = { ["trace-nain-ch4"] = { name = "14-15 Marche de l'Ouest · Chaman", chapitre = { nom = "14-15 Marche de l'Ouest", rang = 4, total = 7 } } }
PK.currentGuide = { id = "trace-nain-ch3", next = "trace-nain-ch4", chapitre = { nom = "12-14 Loch Modan (Nain/Gnome)", rang = 3, total = 7, tranche = 1 },
  steps = { e("a"), e("b"), e("c") } }
local function suite(i)
  for _, a in ipairs(PK:BuildStepView(PK.currentGuide.steps[i], i).alertItems) do
    if a.text:find("^Chapitre suivant") then return a.text end
  end
  return "-"
end
return suite(1) .. "|" .. suite(3)`);
    expect(r.split("|")).toEqual(["-", "Chapitre suivant : 14-15 Marche de l'Ouest"]);
  });

  it("montre l'icône de la classe jouée en tête de la fenêtre, avec un losange doré pour une route adaptée", () => {
    const ui = lire("UI.lua");
    const bloc = ui.slice(ui.indexOf("local function nomClasse"), ui.indexOf("function PK:UpdateUI()"));
    const r = executer(`
local L, LF = function(s) return s end, function(f, ...) return string.format(f, ...) end
local function bouton()
  local b = { vu = false }
  function b:Show() self.vu = true end
  function b:Hide() self.vu = false end
  function b:IsShown() return self.vu end
  function b:ClearAllPoints() end
  function b:SetPoint(_, rel) self.ancre = rel end
  b.icone = { SetTexture = function(t, x) t.tex = x end, SetTexCoord = function(t, a, b2, c, d) t.tc = { a, b2, c, d } end }
  b.adaptee = bouton and { vu = false, Show = function(t) t.vu = true end, Hide = function(t) t.vu = false end }
  return b
end
frame = { classe = bouton(), mark = bouton(), title = bouton() }
PK = { db = { ui = {} } }
UnitClass = function() return "Démoniste", "WARLOCK" end
UnitRace = function() return "Humain" end
CLASS_ICON_TCOORDS = { WARLOCK = { 0.75, 1, 0.25, 0.5 } }
LOCALIZED_CLASS_NAMES_MALE = { HUNTER = "Chasseur" }
lignes = {}
GameTooltip = { SetOwner = function() end, Show = function() end, AddLine = function(_, t) lignes[#lignes + 1] = t end }
`, `local frame, L, LF = frame, function(s) return s end, function(f, ...) return string.format(f, ...) end
${bloc}
local out = {}
PK:IconeClasse({ classe = "HUNTER", race = "Human", adaptee = "WARLOCK", classeOrigine = "HUNTER", raceOrigine = "Human" })
out[1] = tostring(frame.classe.vu) .. "," .. tostring(frame.mark.vu) .. "," .. tostring(frame.classe.adaptee.vu) .. "," .. table.concat(frame.classe.icone.tc, ";")
PK:InfoClasse(frame.classe)
out[2] = table.concat(lignes, "/")
PK:IconeClasse({ classe = "WARLOCK" })
out[3] = tostring(frame.classe.adaptee.vu)
PK.db.ui.iconeClasse = false
PK:IconeClasse({ classe = "WARLOCK" })
out[4] = tostring(frame.classe.vu) .. "," .. tostring(frame.mark.vu)
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "true,false,true,0.75;1;0.25;0.5",
      "Démoniste · Humain/Route adaptée à ton personnage/Enregistrée avec : Chasseur/Quêtes de classe ajoutées, quêtes réservées aux autres retirées.",
      "false",
      "false,true",
    ]);
  });

  it("sépare rendre et prendre, une ligne par quête nommée comme dans l'onglet Quêtes, le PNJ à part", () => {
    const r = executer(`
C_Timer = { After = function() end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
local vide = function() return nil end
PK = setmetatable({ L = function(s) return s end, LF = function(f, ...) return string.format(f, ...) end, On = function() end, db = {} },
  { __index = function(t, k) if type(k) == "string" and k:match("^[A-Z]") then return vide end end })
UnitLevel = function() return 3 end
GetItemCooldown = function() return 0, 0 end
`, `assert(load(${JSON.stringify(lire("Guidance.lua"))}, "Guidance.lua", "t", _ENV))("TaverneRoutes", PK)`, `
local noms = { [33] = "Menace intérieure", [7] = "Kobolds au travail", [783] = "Une menace" }
function PK:GetQuestName(q) return noms[q] or ("#" .. q) end
function PK:IsStepApplicable() return true end
PK.currentGuide = { steps = {} }
local a = PK:BuildStepView({ turnin = { 33 }, accept = { 7 }, npc = "Maréchal McBride", at = { 49, 42 }, map = 1429 }, 1)
local b = PK:BuildStepView({ turnin = { 33 }, npc = "Maréchal McBride" }, 1)
function PK:IsTurnedIn(q) return q == 33 end
local c = PK:BuildStepView({ turnin = { 33 }, accept = { 7 }, npc = "Maréchal McBride" }, 1)
FAITS = tostring(a.fait) .. "," .. tostring(c.lignes[1].fait) .. "," .. tostring(c.lignes[2].fait) .. "," .. tostring(c.fait)
local lignes = {}
for _, l in ipairs(a.lignes or {}) do lignes[#lignes + 1] = l.kind .. "=" .. l.text end
return table.concat(lignes, ";") .. "|" .. tostring(a.npc) .. "|" .. a.actionText .. "|" .. b.actionText .. "|" .. tostring(b.lignes) .. "|" .. FAITS`);
    expect(r.split("|")).toEqual([
      "turnin=Rendre : Menace intérieure;accept=Prendre : Kobolds au travail",
      "Maréchal McBride",
      "Rendre : Menace intérieure · Prendre : Kobolds au travail",
      "Rendre : Menace intérieure",
      "nil",
      "false,true,false,false", // rouge tant qu'à faire : rendue en vert, la quête à prendre encore en rouge
    ]);
  });

  it("rappelle les objectifs d'une quête à rendre pas finie, avec leur décompte", () => {
    const r = executer(`
C_Timer = { After = function() end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
local vide = function() return nil end
PK = setmetatable({ L = function(s) return s end, LF = function(f, ...) return string.format(f, ...) end, On = function() end, db = {} },
  { __index = function(t, k) if type(k) == "string" and k:match("^[A-Z]") then return vide end end })
UnitLevel = function() return 12 end
GetItemCooldown = function() return 0, 0 end
`, `assert(load(${JSON.stringify(lire("Guidance.lua"))}, "Guidance.lua", "t", _ENV))("TaverneRoutes", PK)`, `
function PK:GetQuestName() return "Le ragoût de la marche de l'Ouest" end
function PK:IsStepApplicable() return true end
function PK:IsInLog() return true end
function PK:IsObjectivesDone() return false end
function PK:IsTurnedIn() return false end
function PK:GetObjectives() return { { text = "Viande de condor : 3/8", done = false }, { text = "Œuf de busard : 5/5", done = true } } end
function PK:PendingObjective() return 38, { 1436, 42, 11 } end
PK.currentGuide = { steps = {} }
local v = PK:BuildStepView({ turnin = { 38 }, npc = "Salma Saldean", at = { 56, 31 }, map = 1436 }, 1)
local it = v.questItems[1]
local objs = {}
for _, o in ipairs(it.objs) do objs[#objs + 1] = o.text .. "=" .. o.have .. "/" .. o.need end
local alerte = ""
for _, a in ipairs(v.alertItems) do if a.text:find("pas finis") then alerte = a.text end end
return table.concat({ it.state, it.have .. "/" .. it.need, table.concat(objs, ";"), alerte:match("Reste : .*$") or "" }, "|")`);
    expect(r.split("|")).toEqual(["À finir", "8/13", "Viande de condor=3/8;Œuf de busard=5/5", "Reste : 5 Viande de condor."]);
  });

  it("propose de faire au passage une quête prise plus loin dont les cibles sont à côté", () => {
    const r = executer(`
C_Timer = { After = function() end }
CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
local vide = function() return nil end
PK = setmetatable({ L = function(s) return s end, LF = function(f, ...) return string.format(f, ...) end, On = function() end, db = {} },
  { __index = function(t, k) if type(k) == "string" and k:match("^[A-Z]") then return vide end end })
UnitLevel = function() return 12 end
GetItemCooldown = function() return 0, 0 end
`, `assert(load(${JSON.stringify(lire("Guidance.lua"))}, "Guidance.lua", "t", _ENV))("TaverneRoutes", PK)`, `
local noms = { [38] = "Le ragoût de la marche de l'Ouest", [12] = "La milice du peuple", [102] = "Les loups loin" }
function PK:GetQuestName(q) return noms[q] or ("#" .. q) end
function PK:IsStepApplicable() return true end
function PK:IsInLog() return true end
function PK:IsObjectivesDone() return false end
function PK:IsTurnedIn() return false end
function PK:GetObjectives() return { { text = "Viande de condor : 3/8", done = false } } end
function PK:PendingObjective() return 38, { 1436, 42, 11 } end
local SECTEURS = { [38] = { { map = 1436, x = 42, y = 11, nom = "Condor des collines" } },
  [12] = { { map = 1436, x = 47, y = 15, nom = "Bandit Défias" } }, [102] = { { map = 1436, x = 70, y = 70, nom = "Loup" } } }
PK.Secteurs = { Candidats = function(qs) local out = {} for _, q in ipairs(qs) do for _, s in ipairs(SECTEURS[q] or {}) do out[#out + 1] = s end end return #out > 0 and out or nil end }
PK.currentGuide = { steps = { { turnin = { 38 } }, { accept = { 7 } }, { complete = { 102 } }, { complete = { 12 } } } }
local v = PK:BuildStepView(PK.currentGuide.steps[1], 1)
local t = {}
for _, a in ipairs(v.alertItems) do if a.text:find("au passage") then t[#t + 1] = a.text end end
return table.concat(t, "|")`);
    expect(r).toBe("Fais aussi « La milice du peuple » au passage : ses cibles (Bandit Défias) sont à côté des tiennes.");
  });
});
