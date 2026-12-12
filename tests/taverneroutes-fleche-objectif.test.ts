import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.20 (12/12/2026) : sous la flèche, l'objectif visé avec le décompte du journal, jamais un texte
// gardé (« Hache détériorée : 1/10 » affiché alors que le journal disait autre chose).

const arrow = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/Arrow.lua"), "utf8");
const bloc = arrow.slice(arrow.indexOf("function PK.ObjectifVise"), arrow.indexOf("local function ligneObjectif"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const OBJ = `OBJ = {
  { text = "Hache détériorée : 6/10", done = false },
  { text = "Éclaireur rochenoire tué : 8/8", done = true },
  { text = "Totem de guerre : 0/1", done = false },
}`;

describe("TaverneRoutes : objectif sous la flèche", () => {
  it("prend l'objectif de l'étape, puis celui que nomme le filtre (même avec un ancien décompte), puis le premier pas fini", () => {
    const r = executer(`PK = {}
${bloc}
${OBJ}
return table.concat({
  PK.ObjectifVise(OBJ, 3).text,
  PK.ObjectifVise(OBJ, nil, "Hache détériorée : 1/10").text,
  PK.ObjectifVise(OBJ, nil, "totem de guerre").text,
  PK.ObjectifVise(OBJ).text,
  tostring(PK.ObjectifVise({}, 1)),
}, "|")`);
    expect(r).toBe("Totem de guerre : 0/1|Hache détériorée : 6/10|Totem de guerre : 0/1|Hache détériorée : 6/10|nil");
  });
});
