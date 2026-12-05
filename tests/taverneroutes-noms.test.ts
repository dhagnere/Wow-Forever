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
});
