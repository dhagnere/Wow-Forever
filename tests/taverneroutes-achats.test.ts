import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.6.5 : les étapes d'achat propres à la classe (TaverneTrace 1.10.3 et plus) sont passées d'office
// quand les sacs en ont assez, disent combien il en reste sinon, et les étapes d'avant annoncent le marchand.

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneRoutes", f), "utf8");
const trainer = lire("Trainer.lua");
const bloc = trainer.slice(trainer.indexOf("PK.SEUILS_ACHAT"), trainer.indexOf("---------------------------------------------------------------------------\n-- Étapes « Maître de classe »"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const monde = `
PK = { char = { skipped = {} }, On = function() end }
local L = function(s) return s end
SACS = { [17020] = 1, [17031] = 8 }
GetItemCount = function(id) return SACS[id] or 0 end
GetItemInfo = function(id) if id == 17020 then return "Poudre des arcanes" end end
MUNITIONS = nil
GetInventoryItemID = function() if MUNITIONS then return 2512 end end
GetInventoryItemCount = function() return MUNITIONS or 0 end
function PK:IsOwnStep(s) return s.class == nil or s.class == CLASSE end
CLASSE = "MAGE"
${bloc}
PK.currentGuide = { steps = {
  { accept = { 1 } },
  { accept = { 2 } },
  { achat = "composants", class = "MAGE", objets = { 17020, 17031 }, npc = "Larimaine Purdue", text = "Mage : achète Poudre des arcanes, Rune de téléportation chez Larimaine Purdue" },
  { achat = "munitions", class = "HUNTER", text = "Chasseur : achète des balles chez Thurman" },
} }
`;

describe("TaverneRoutes : achats propres à la classe", () => {
  it("donne la réserve la plus basse, passe l'étape quand il y en a assez et annonce le marchand", () => {
    const r = executer(`${monde}
local g = PK.currentGuide.steps
local n, seuil, nom = PK:ReserveAchat(g[3])
local out = { n, seuil, nom, tostring(PK:AchatInutile(g[3])) }
local i, s, reste = PK:ProchainAchat(1, 25)
out[#out + 1] = i .. ":" .. reste
SACS[17020] = 20
out[#out + 1] = tostring(PK:AchatInutile(g[3]))
out[#out + 1] = tostring((PK:ProchainAchat(1, 25)))
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual(["1", "3", "Poudre des arcanes", "false", "3:1", "true", "nil"]);
  });

  it("compte les munitions équipées du chasseur et ignore l'étape pour une autre classe", () => {
    const r = executer(`${monde}
local g = PK.currentGuide.steps
local out = { tostring((PK:ProchainAchat(1, 25))) }
CLASSE = "HUNTER"; SACS[17020] = 20; SACS[17031] = 20
MUNITIONS = 150
local i, s, reste, nom = PK:ProchainAchat(1, 25)
out[#out + 1] = i .. ":" .. reste .. ":" .. nom
MUNITIONS = 800
out[#out + 1] = tostring(PK:AchatInutile(g[4]))
return table.concat(out, "|")`);
    expect(r.split("|")).toEqual(["3", "4:150:balles", "true"]);
  });
});
