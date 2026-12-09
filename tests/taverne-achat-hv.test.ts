import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.10.10 et TaverneRoutes 1.6.18 (09/12/2026, druide elfe de la nuit à Darnassus) : l'achat à l'hôtel des
// ventes affiché par la fenêtre du guide suivi devient une étape d'achat facultative de la route.

const lire = (f: string) => readFileSync(path.join(process.cwd(), f), "utf8");
const suivi = lire("addon/TaverneTrace/SuiviGuide.lua");
const outils = suivi.slice(suivi.indexOf("local function Arrondi"), suivi.indexOf("-- Une étape lue"));
const achats = suivi.slice(suivi.indexOf("function RXPX.Achats"), suivi.indexOf("local function NomObjet"));
const trainer = lire("addon/TaverneRoutes/Trainer.lua");
const lignes = trainer.slice(trainer.indexOf("function PK:LignesAchatHV"), trainer.indexOf('PK:On("AUCTION_HOUSE_CLOSED"'));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

// éléments de l'étape telle que la fenêtre du guide suivi la garde en jeu
const ETAPE = `
ELEMENTS = {
  { tag = "goto", x = 70.04, y = 45.51, zone = 1457 },
  { tag = "collect", id = 5469, qty = 5, questId = 2178, itemName = "Viande de trotteur" },
  { tag = "collect", id = 12238, qty = 6, questId = 1141, itemName = "Mérou de Sombrivage" },
  { tag = "collect", id = 20744, qty = 1, itemName = "Huile de sorcier mineure" },
  { tag = "collect", id = 21072, qty = 20, itemName = "Sagerelle fumée" },
  { tag = "target", unitlist = { "Auctioneer Tolon" } },
  { tag = "target", unitlist = { "Auctioneer Golothas" } },
}`;

describe("Achat à l'hôtel des ventes", () => {
  it("lit les objets, leurs quantités, leurs quêtes, le lieu et le commissaire-priseur", () => {
    const r = executer(`TT = {}; RXPX = {}
${outils}
${achats}
${ETAPE}
local a, map, x, y, pnjs = RXPX.Achats(ELEMENTS)
local out = {}
for _, v in ipairs(a) do out[#out + 1] = v.id .. "x" .. v.n .. ":" .. tostring(v.q) end
return table.concat(out, ",") .. "|" .. map .. " " .. ("%g %g"):format(x, y) .. "|" .. pnjs[1] .. "|" .. #pnjs`);
    expect(r).toBe("5469x5:2178,12238x6:1141,20744x1:false,21072x20:false|1457 70 45.5|Auctioneer Tolon|2");
  });

  it("écrit l'étape avec les mots de TaverneTrace", () => {
    const r = executer(`TT = {}; RXPX = {}
${outils}
${achats}
${ETAPE}
local a = RXPX.Achats(ELEMENTS)
local Q = { [2178] = "Brouet de trotteur", [1141] = "La famille à la canne à pêche" }
return TT.TexteAchatHV(a, nil, function(q) return Q[q] end)`);
    expect(r).toBe(
      "Hôtel des ventes (facultatif) : achète 5 × Viande de trotteur (pour « Brouet de trotteur »), 6 × Mérou de Sombrivage (pour « La famille à la canne à pêche »), 1 × Huile de sorcier mineure, 20 × Sagerelle fumée.",
    );
  });

  it("TaverneRoutes suit les sacs et les quêtes rendues", () => {
    const r = executer(`PK = {}
L = function(s) return s end
LF = function(f, ...) return f:format(...) end
SACS = { [5469] = 5, [12238] = 2, [20744] = 0, [21072] = 20 }
GetItemCount = function(id) return SACS[id] or 0 end
GetItemInfo = function(id) return "objet" .. id end
RENDUES = {}
function PK:IsTurnedIn(q) return RENDUES[q] or false end
${lignes}
STEP = { achat = "hv", objets = { 5469, 12238, 20744, 21072 }, quantites = { 5, 6, 1, 20 }, pourQuete = { 2178, 1141, false, false } }
local out = {}
for _, l in ipairs(PK:LignesAchatHV(STEP)) do out[#out + 1] = l.a .. "/" .. l.n .. (l.fait and "+" or "-") end
local avant = tostring(PK:AchatHVFait(STEP))
SACS[20744] = 1; RENDUES[1141] = true
return table.concat(out, ",") .. "|" .. avant .. "|" .. tostring(PK:AchatHVFait(STEP))`);
    expect(r).toBe("5/5+,2/6-,0/1-,20/20+|false|true");
  });
});
