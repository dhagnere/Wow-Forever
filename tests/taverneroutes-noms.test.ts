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
});
