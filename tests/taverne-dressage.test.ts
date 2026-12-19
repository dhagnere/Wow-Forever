import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.15 (19/12/2026, demande de Jobwow) : les apprentissages du familier du chasseur (fenêtre
// « Dressage des bêtes », maître des familiers) ne sont jamais notés, et ceux déjà enregistrés sont retirés.

const CORE = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
const bloc = CORE.slice(CORE.indexOf("function TT.EstDressage"), CORE.indexOf("-- Maître de classe : une visite par niveau"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const PREAMBULE = `TT = {}
PNJ, TITRE, TYPE, CLASSE = nil, "", nil, "HUNTER"
function UnitClass() return "Chasseur", CLASSE end
function UnitExists(u) return u == "npc" and PNJ ~= nil end
function UnitCreatureType() return TYPE end
function CreateFrame() return { SetOwner = function() end, SetUnit = function() end, Hide = function() end } end
TaverneTraceBulleTitreTextLeft2 = { GetText = function() return TITRE end }
_G = _G
${bloc}`;

describe("TaverneTrace : apprentissages du familier", () => {
  it("reconnaît la fenêtre de dressage, le maître des familiers et une bête, pas le maître de classe", () => {
    const r = executer(`${PREAMBULE}
local l = {}
PNJ = nil; l[#l+1] = tostring(TT.DressageEnCours())                                   -- Dressage des bêtes
PNJ = "Karrina Mekenda"; TITRE = "<Maître des familiers>"; l[#l+1] = tostring(TT.DressageEnCours())
PNJ = "Ours des chardons"; TITRE = "Niveau 14 Bête"; TYPE = "Bête"; l[#l+1] = tostring(TT.DressageEnCours())
PNJ = "Joséphine Carson"; TITRE = "<Entraîneuse des chasseurs>"; TYPE = "Humanoïde"; l[#l+1] = tostring(TT.DressageEnCours())
CLASSE = "DRUID"; PNJ = nil; l[#l+1] = tostring(TT.DressageEnCours())                 -- autre classe : jamais
return table.concat(l, " ")`);
    expect(r).toBe("true true true false false");
  });

  it("retire les étapes relevées et les étapes de la fenêtre sur le familier, garde maîtres, cuisine et quêtes", () => {
    const r = executer(`${PREAMBULE}
local rec = { classe = "HUNTER", steps = {
  { manual = true, class = "HUNTER", npc = "Joséphine Carson", t = 1, text = "Maître de classe (niveau 10) : apprends tes nouveaux sorts." },
  { manual = true, class = "HUNTER", npc = "Ours des chardons", t = 1797682327, text = "Maître de classe (niveau 14) : apprends tes nouveaux sorts." },
  { manual = true, class = "HUNTER", t = 5, text = "Maître de classe : Envoyez votre familier attaquer un Ours des chardons." },
  { manual = true, class = "HUNTER", t = 6, text = "Maître de classe : Parlez à Cook Ghilm — Apprenez [Cuisine]" },
  { npc = "Isaac Chan", turnin = { 6082 }, t = 7, text = "Maître de classe : Parlez à Isaac Chan — Apprenez les compétences de votre familier" },
  { level = 15, t = 8, text = "Atteindre le niveau 15" },
} }
local n = TT.RetirerDressage(rec, TT.DRESSAGES_RELEVES)
local reste = {}
for _, st in ipairs(rec.steps) do reste[#reste+1] = st.t end
local mage = { classe = "MAGE", steps = { { manual = true, class = "MAGE", t = 1797682327, text = "Maître de classe (niveau 14) : apprends tes nouveaux sorts." } } }
return n .. "|" .. table.concat(reste, ",") .. "|" .. #rec.dressagesRetires .. "|" .. TT.RetirerDressage(mage, TT.DRESSAGES_RELEVES)`);
    expect(r).toBe("2|1,6,7,8|2|0");
  });
});
