import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneMacros 2.4.2 (19/12/2026) : en combat, Forever rend la vie du joueur secrète aux addons ; le voile de vie
// basse faisait 4 678 erreurs « attempt to perform arithmetic on a secret number value ».

const SRC = readFileSync(path.join(process.cwd(), "addon/TaverneMacros/TaverneMacros.lua"), "utf8");
const bloc = SRC.slice(SRC.indexOf("function ns.EtatVoile"), SRC.indexOf("local voile\nlocal function Alerte"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

// une valeur « secrète » : tout calcul ou comparaison lève une erreur, comme dans le jeu
const SECRET = `local function erreur() error("attempt to perform arithmetic on a secret number value") end
SECRET = setmetatable({}, { __div = erreur, __mul = erreur, __lt = erreur, __le = erreur, __add = erreur, __sub = erreur })`;

describe("TaverneMacros : voile de vie basse", () => {
  it("lit la vie quand elle est lisible et renvoie nil, sans erreur, quand elle est secrète", () => {
    const r = executer(`ns = {}
${SECRET}
${bloc}
return table.concat({
  tostring(ns.EtatVoile(20, 100, 35, false)), tostring(ns.EtatVoile(80, 100, 35, false)),
  tostring(ns.EtatVoile(SECRET, 100, 35, false)), tostring(ns.EtatVoile(20, SECRET, 35, false)),
  tostring(ns.EtatVoile(20, 100, false, false)), tostring(ns.EtatVoile(SECRET, 100, 35, true)),
  tostring(ns.EtatVoile(20, 0, 35, false)) }, " ")`);
    expect(r).toBe("true false nil nil false false false");
  });

  it("reconnaît une valeur secrète par issecretvalue quand le client le fournit", () => {
    const r = executer(`ns = {}
${SECRET}
function issecretvalue(v) return v == SECRET end
${bloc}
return tostring(ns.EtatVoile(SECRET, 100, 35, false)) .. " " .. tostring(ns.EtatVoile(10, 100, 35, false))`);
    expect(r).toBe("nil true");
  });

  it("construit la courbe du jeu quand elle existe, rien sinon", () => {
    const r = executer(`ns = {}
${bloc}
local sans = ns.CourbeVoile(35)
local points = {}
C_CurveUtil = { CreateCurve = function() return { AddPoint = function(_, x, y) points[#points + 1] = x .. ":" .. y end } end }
function UnitHealthPercent() return 0 end
local avec = ns.CourbeVoile(35)
return tostring(sans) .. " " .. tostring(avec ~= nil) .. " " .. table.concat(points, ",")`);
    expect(r).toBe("nil true 0:1,0.35:1,0.351:0,1:0");
  });
});
