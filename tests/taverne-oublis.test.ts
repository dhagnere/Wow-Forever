import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.8 (09/12/2026, druide elfe de la nuit) : « Haine folle » (932) et « Ferocitas le Mangeur de
// rêves » (2459) rendus à Tallonkai Swiftroot pendant la pause de l'enregistrement ; /trace oublis les rattrape.

const core = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
const oublis = core.slice(core.indexOf("function TT.Oublis"), core.indexOf("local function RendueEnJeu"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const SCENE = `
TT = {}
${oublis}
-- base de TaverneRoutes (World_Forever.lua) : niveau, requis, races, classes, préalables, suite de, donneur, receveur, titre
W = {
  [932] = { 8, 4, 77, 0, {}, {}, 1438, 55.6, 57.0, "Tallonkai Swiftroot", 1438, 55.6, 57.0, "Tallonkai Swiftroot", "Haine folle" },
  [2438] = { 6, 1, 77, 0, {}, {}, 1438, 55.6, 57.0, "Tallonkai Swiftroot", 1438, 55.6, 57.0, "Tallonkai Swiftroot", "Le Capturêve d'émeraude" },
  [2459] = { 8, 1, 77, 0, {}, { 2438 }, 1438, 55.6, 57.0, "Tallonkai Swiftroot", 1438, 55.6, 57.0, "Tallonkai Swiftroot", "Ferocitas le Mangeur de rêves" },
  [98403] = { 12, 4, 77, 0, {}, { 932 }, 1438, 55.6, 57.0, "Tallonkai Swiftroot", 1438, 55.6, 57.0, "Tallonkai Swiftroot", "Twisted Hatred" },
  [929] = { 7, 4, 77, 0, {}, {}, 1438, 56.2, 61.7, "Corithras Moonrage", 1438, 56.2, 61.7, "Corithras Moonrage", "La fontaine de la Lune" },
  [7383] = { 9, 5, 77, 0, {}, {}, 1438, 56.2, 61.7, "Corithras Moonrage", 1438, 55.7, 50.4, "Ilyara", "Les crocs" },
}
-- séance en cours (extrait des étapes 19 à 64 de trace-teldrassil-1796838071)
REC = { steps = {
  { accept = { 2438 }, npc = "Tallonkai Swiftroot", map = 1438, at = { 55.5, 56.9 }, sz = "Dolanaar" },
  { accept = { 932 }, npc = "Tallonkai Swiftroot", map = 1438, at = { 55.5, 56.9 }, sz = "Dolanaar" },
  { accept = { 929 }, npc = "Corithras Moonrage", map = 1438, at = { 56.2, 61.7 } },
  { turnin = { 2438 }, npc = "Tallonkai Swiftroot", map = 1438, at = { 55.5, 56.9 }, sz = "Dolanaar" },
  { accept = { 2459 }, npc = "Tallonkai Swiftroot", map = 1438, at = { 55.5, 56.9 }, sz = "Dolanaar" },
  { complete = { 932 }, obj = 1, map = 1438, at = { 52.7, 50 } },
  { complete = { 2459 }, obj = 2, map = 1438, at = { 67.5, 54.1 } },
  { complete = { 2459 }, obj = 1, map = 1438, at = { 68.3, 53.1 } },
  { turnin = { 929 }, npc = "Corithras Moonrage", map = 1438, at = { 56.2, 61.7 } },
  { accept = { 7383 }, npc = "Corithras Moonrage", map = 1438, at = { 56.2, 61.7 } },
} }
`;

const texte = `local out = {}
for _, o in ipairs(L) do out[#out + 1] = ("%s %d %s %.1f,%.1f %s"):format(o.kind, o.q, tostring(o.npc), o.x or 0, o.y or 0, tostring(o.sz)) end
return table.concat(out, "|")`;

describe("TaverneTrace : quêtes oubliées pendant une pause de l'enregistrement", () => {
  it("rattrape les rendus chez Tallonkai et la suite prise dans la foulée", () => {
    const r = executer(`${SCENE}
RENDUES = { [932] = true, [2459] = true, [2438] = true, [929] = true }
L = TT.Oublis(REC, W, function(q) return RENDUES[q] end, { 98403, 7383, 5000 })
${texte}`);
    expect(r.split("|")).toEqual([
      "turnin 932 Tallonkai Swiftroot 55.5,56.9 Dolanaar",
      "turnin 2459 Tallonkai Swiftroot 55.5,56.9 Dolanaar",
      "accept 98403 Tallonkai Swiftroot 55.5,56.9 Dolanaar",
    ]);
  });

  it("ne rajoute rien quand les quêtes ne sont pas encore rendues en jeu", () => {
    const r = executer(`${SCENE}
L = TT.Oublis(REC, W, function() return false end, { 98403 })
return tostring(#L)`);
    expect(r).toBe("0");
  });

  it("prend la position de la base quand la séance n'a jamais vu le PNJ", () => {
    const r = executer(`${SCENE}
REC = { steps = { { accept = { 7383 }, npc = "Corithras Moonrage", map = 1438, at = { 56.2, 61.7 } } } }
L = TT.Oublis(REC, W, function(q) return q == 7383 end, {})
${texte}`);
    expect(r).toBe("turnin 7383 Ilyara 55.7,50.4 nil");
  });

  // 1.10.9 : la séance avait été arrêtée (route « Teldrassil · 5-8 · suite »), puis une nouvelle séance relancée au
  // niveau 9 ; les deux rendus et la prise de « La route de Darnassus » ont eu lieu entre les deux.
  const SUITE = `
W[487] = { 8, 5, 77, 0, {}, {}, 1438, 54.6, 58.5, "Prêtresse de la lune Amara", 1438, 54.6, 58.5, "Prêtresse de la lune Amara", "La route de Darnassus" }
PREC = REC
REC = { steps = {
  { complete = { 487 }, obj = 1, map = 1438, at = { 47.9, 54.1 }, t = 1000 },
  { complete = { 87288 }, obj = 1, map = 1438, at = { 51.2, 60.5 }, t = 1100 },
} }
RENDUES = { [932] = true, [2459] = true, [2438] = true, [929] = true }
local function rendue(q) return RENDUES[q] end
`;
  const plan = `local out = {}
for _, o in ipairs(L) do out[#out + 1] = ("%s %d %s %s"):format(o.kind, o.q, tostring(o.npc), tostring(o.avant)) end
return table.concat(out, "|")`;

  it("rattrape au début de la nouvelle séance ce qui a été fait entre deux séances", () => {
    const r = executer(`${SCENE}${SUITE}
L = TT.PlanOublis(REC, PREC, W, rendue, { 487, 7383 }, {}, { [2438] = true, [932] = true, [929] = true, [2459] = true, [7383] = true })
${plan}`);
    expect(r.split("|")).toEqual([
      "turnin 932 Tallonkai Swiftroot 1",
      "turnin 2459 Tallonkai Swiftroot 1",
      "accept 487 Prêtresse de la lune Amara 1",
    ]);
  });

  it("place une quête notée pendant la pause à son heure, chez le PNJ relevé", () => {
    const r = executer(`${SCENE}${SUITE}
HORS = { { kind = "turnin", q = 932, npc = "Tallonkai Swiftroot", map = 1438, x = 55.4, y = 57.1, t = 1050 },
         { kind = "accept", q = 487, npc = "Prêtresse de la lune Amara", map = 1438, x = 54.7, y = 58.4, t = 990 } }
L = TT.PlanOublis(REC, PREC, W, rendue, { 487 }, HORS, { [932] = true, [2459] = true })
local out = {}
for _, o in ipairs(L) do out[#out + 1] = ("%s %d %.1f %s"):format(o.kind, o.q, o.x, tostring(o.avant)) end
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual(["turnin 932 55.4 2", "turnin 2459 55.5 1", "accept 487 54.7 1"]);
  });

  it("ne reprend pas une prise déjà faite dans une route plus ancienne du personnage", () => {
    const r = executer(`${SCENE}${SUITE}
L = TT.PlanOublis(REC, nil, W, function() return false end, {}, {}, { [487] = true })
return tostring(#L)`);
    expect(r).toBe("0");
  });

  // 1.10.11 (10/12/2026) : « /trace oublis » juste après « /trace start », séance encore vide : la commande répondait
  // « Aucune séance en cours ». Toute la commande tourne ici avec un jeu simulé.
  it("rattrape dans une séance qui vient de démarrer, sans étape", () => {
    const bloc = core.slice(core.indexOf("function TT.Oublis"), core.indexOf("TT.Position = Position"));
    const r = executer(`
TT = {}
local MSG = {}
function TT:Print(m) MSG[#MSG + 1] = m end
local function QuestName(q) return ({ [2118] = "La propagation de la peste" })[q] end
local function Position() return 1439, 38.4, 43.1 end
local function NpcName() return nil end
local function rebuildSeen(rec) rec.seen = {} end
function UnitName() return "Jobwow" end
function UnitRace() return "Elfe de la nuit", "NightElf" end
function UnitClass() return "Druide", "DRUID" end
function time() return 1796925800 end
function GetNumQuestLogEntries() return 1 end
function GetQuestLogTitle(i) return "La propagation de la peste", 10, nil, false, nil, nil, nil, 2118 end
C_QuestLog = { IsQuestFlaggedCompleted = function() return false end }
${bloc}
TT.db = {
  current = { id = "trace-sombrivage-1796925748", race = "NightElf", classe = "DRUID", steps = {} },
  lastId = "trace-darnassus-1796857333",
  routes = { ["trace-darnassus-1796857333"] = { id = "trace-darnassus-1796857333", race = "NightElf", classe = "DRUID",
    steps = { { accept = { 983 }, npc = "Wizbang Cranktoggle" } } } },
  horsEnreg = { { kind = "accept", q = 2118, npc = "Tharnariun Treetender", map = 1439, x = 38.8, y = 43.4, t = 1796925738,
    perso = "Jobwow", race = "NightElf", classe = "DRUID" } },
}
TT.rec = TT.db.current
local n = TT:RattraperOublis()
local s = TT.rec.steps[1]
return n .. "|" .. s.accept[1] .. " " .. s.npc .. " " .. s.at[1] .. "|" .. #TT.db.horsEnreg .. "|" .. MSG[#MSG]`);
    expect(r).toBe("1|2118 Tharnariun Treetender 38.8|0|1 étape(s) rattrapée(s) ; la séance compte maintenant 1 étapes.");
  });
});
