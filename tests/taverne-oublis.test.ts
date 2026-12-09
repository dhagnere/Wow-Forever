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
});
