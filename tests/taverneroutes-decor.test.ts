import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.14 et TaverneTrace 1.10.5 (08/12/2026) : « Rendre : Bigobox 411 » visait le Prophète Grisebrume
// (Sombrivage 41.8, 30.9), le PNJ que l'on avait en cible en cliquant sur la boîte posée sur la plage (41.9, 28.7).

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon", f), "utf8");
const secteurs = lire("TaverneRoutes/Secteurs.lua").replace("local _, PK = ...", "local _, PK = 'TaverneRoutes', PK");
const arrow = lire("TaverneRoutes/Arrow.lua");
const decor = arrow.slice(arrow.indexOf("PK.DECOR_PORTEE"), arrow.indexOf("-- Position d'une étape"));
const journal = lire("TaverneTrace/Journal.lua");
const pnj = journal.slice(journal.indexOf("-- Nom affiché en haut de la fenêtre de quête"), journal.indexOf("local function NoterPnj"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const QUESTIE = `
LibQuestieDB = {
  RequireContract = function(v) return v == 2 end,
  Support = { Get = function(n) if n == "ZoneDB" then return { private = { areaIdToUiMapId = "return { [148] = 1439 }" } } end end },
  Quest = { Get = function(id, k)
    if k == "finishedBy" and id == 1001 then return { nil, { 19849 } } end
    if k == "startedBy" and id == 1002 then return { nil, { 19849 }, nil } end
    if k == "startedBy" and id == 4723 then return { {}, { 175226 } } end
    if k == "finishedBy" and id == 950 then return { { 2203 }, {} } end
    if k == "startedBy" and id == 1003 then return { nil, { 19850 } } end
    if k == "startedBy" and id == 4722 then return { nil, { 175225 } } end
  end },
  Object = { Get = function(id, k)
    if id == 19849 then return k == "name" and "Bigobox 411" or { [148] = { { 41.94, 28.70 } } } end
    if id == 175226 then return k == "name" and "Créature marine échouée" or { [148] = { { 44.2, 20.6 } } } end
    if id == 19850 then return k == "name" and "Bigobox 323" or { [148] = { { 51.3, 24.6 }, { 60.1, 30.2 } } } end
    if id == 175225 then return k == "name" and "Tortue de mer échouée" or { [148] = { { 37.1, 62.2 } } } end
  end },
  Npc = { Get = function() end }, Item = { Get = function() end },
}
`;

describe("Quêtes prises ou rendues sur un objet du décor", () => {
  it("TaverneRoutes vise l'objet et le nomme, pas le PNJ ciblé à côté", () => {
    const r = executer(`${QUESTIE}
PK = { L = function(s) return s end, LF = string.format }
${secteurs}
${decor}
PK.currentGuide = { map = 1439, steps = {
  { turnin = { 1001 }, npc = "Prophète Grisebrume", npcid = 2203, action = "parler", map = 1439, at = { 41.8, 30.9 } },
  { accept = { 1002 }, npc = "Prophète Grisebrume", map = 1439, at = { 41.8, 30.9 } },
  { turnin = { 950 }, npc = "Prophète Grisebrume", map = 1439, at = { 41.8, 30.9 } },
  { turnin = { 1001 }, accept = { 950 }, npc = "Prophète Grisebrume", map = 1439, at = { 41.8, 30.9 } },
  { accept = { 1003 }, npc = "Quelqu'un", map = 1439, at = { 10, 90 } },
  { accept = { 4723 }, npc = "Prophète Grisebrume", action = "cliquer", map = 1439, at = { 43, 21 } },
  { accept = { 4722 }, npc = "Cours-la-côte Grisebrume", action = "parler", map = 1439, at = { 36.7, 50.4 } },
} }
local n = PK:CorrigerDecorGuide()
local out = { tostring(n) }
for _, s in ipairs(PK.currentGuide.steps) do
  out[#out + 1] = ("%s %.1f,%.1f %s"):format(s.npc, s.at[1], s.at[2], tostring(s.action))
end
local s1 = PK.currentGuide.steps[1]
out[#out + 1] = ("%s %.1f,%.1f %s"):format(s1.npcOriginal, s1.atOriginal[1], s1.atOriginal[2], tostring(s1.npcid))
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "3",
      "Bigobox 411 41.9,28.7 cliquer",
      "Bigobox 411 41.9,28.7 cliquer",
      "Prophète Grisebrume 41.8,30.9 nil",   // rendue à un PNJ : rien ne change
      "Prophète Grisebrume 41.8,30.9 nil",   // étape mixte objet + PNJ : le PNJ noté reste
      "Quelqu'un 10.0,90.0 nil",             // objet à plusieurs endroits, tous trop loin : pas celui de l'étape
      "Prophète Grisebrume 43.0,21.0 cliquer", // déjà notée « cliquer »
      "Tortue de mer échouée 37.1,62.2 cliquer", // seul endroit sur la carte : pris même à 12 % du point noté
      "Prophète Grisebrume 41.8,30.9 nil",
    ]);
  });

  it("sans Questie, rien n'est touché et la correction sera tentée plus tard", () => {
    const r = executer(`
PK = { L = function(s) return s end, LF = string.format }
${secteurs}
${decor}
PK.currentGuide = { map = 1439, steps = { { turnin = { 1001 }, npc = "Prophète Grisebrume", map = 1439, at = { 41.8, 30.9 } } } }
return tostring(PK:CorrigerDecorGuide()) .. " " .. tostring(PK.currentGuide._decorFait) .. " " .. tostring(PK.currentGuide.steps[1]._decor)`);
    expect(r).toBe("0 nil nil");
  });

  it("TaverneTrace ne prend plus la cible pour l'interlocuteur", () => {
    const r = executer(`
TT = { NoterLieu = function() end }
local recent = {}
local function now() return 0 end
local function Guid(g) local genre, id = g:match("^(%a+)%-(%d+)$") return genre, tonumber(id) end
UNITES = { target = { nom = "Prophète Grisebrume", guid = "Creature-2203" } }
UnitExists = function(u) return UNITES[u] ~= nil end
UnitGUID = function(u) return UNITES[u] and UNITES[u].guid end
UnitName = function(u) return UNITES[u] and UNITES[u].nom end
PORTEE = false
CheckInteractDistance = function() return PORTEE end
CADRE = { shown = true }
QuestFrameNpcNameText = { GetText = function() return CADRE.texte end,
  GetParent = function() return { IsShown = function() return CADRE.shown end } end }
${pnj}
local function a() local x, y, z = TT.ActionPnj() return table.concat({ tostring(x), tostring(y), tostring(z) }, " ") end
local out = {}
CADRE.texte = "Bigobox 411"; out[#out + 1] = a()                 -- boîte cliquée, Prophète en cible
CADRE.texte = "Prophète Grisebrume"; out[#out + 1] = a()         -- on parle bien au Prophète ciblé
CADRE.shown = false; out[#out + 1] = a()                          -- fenêtre fermée, cible hors de portée
PORTEE = true; out[#out + 1] = a()                                -- fenêtre fermée, cible à portée
UNITES.npc = { nom = "Wizbang Cranktoggle", guid = "Creature-3666" }; out[#out + 1] = a()
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual([
      "cliquer nil Bigobox 411",
      "parler 2203 Prophète Grisebrume",
      "nil nil nil",
      "parler 2203 Prophète Grisebrume",
      "parler 3666 Wizbang Cranktoggle",
    ]);
  });
});
