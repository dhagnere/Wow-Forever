import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.9.3 (24/12/2026) : poids de l'équipement du modèle Shockadin. Avant, l'identifiant
// « paladin_shockadin_leveling » ne menait à aucun profil et l'addon retombait sur l'arbre le plus rempli
// (Sacré : profil de soigneur), qui proposait des pièces de tissu d'Intelligence à un paladin à deux mains.

const gear = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/Gear.lua"), "utf8");

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const PREAMBULE = `
local PK = { flavor = "Forever", events = {} }
PK.L = function(s) return s end
PK.LF = function(f, ...) return string.format(f, ...) end
function PK:On(ev, fn) self.events[ev] = fn end
function PK:OnInit() end
UnitClass = function() return "Paladin", "PALADIN" end
UnitLevel = function() return 40 end
local BUILD = { id = "paladin_shockadin_leveling", name = "Shockadin (leveling hybride)" }
function PK:GetTalentBuild() return BUILD end
local chunk = load(${JSON.stringify(gear)}, "Gear", "t")
chunk("TaverneRoutes", PK)
`;

describe("TaverneRoutes : poids d'équipement du Shockadin", () => {
  it("le modèle Shockadin a son propre profil, et la Force passe devant l'Intelligence", () => {
    const r = executer(PREAMBULE + `
      local prof = PK:GearProfile()
      return prof .. "|" .. PK:GearProfileName() .. "|" .. PK:StatPriorityText(BUILD)`);
    expect(r).toBe("shockadin|Shockadin (leveling hybride)|Force > Intelligence > Puissance des sorts > Puissance d'attaque");
  });

  it("une pièce de plaque de Force l'emporte sur une pièce de tissu de lanceur de sorts de même niveau", () => {
    const r = executer(PREAMBULE + `
      local plaque = PK:ScoreStats({ STR = 10, STA = 8, ARMOR = 400 }, "shockadin")
      local tissu = PK:ScoreStats({ INT = 10, SP = 8, HEAL = 8, STA = 8, ARMOR = 60 }, "shockadin")
      return (plaque > tissu) and "plaque" or "tissu"`);
    expect(r).toBe("plaque");
  });

  it("à Force égale, la pièce qui ajoute Intelligence et puissance des sorts passe devant celle de pure Vindicte", () => {
    const r = executer(PREAMBULE + `
      local hybride = PK:ScoreStats({ STR = 8, INT = 6, SP = 5, HEAL = 5, STA = 6 }, "shockadin")
      local vindicte = PK:ScoreStats({ STR = 8, AGI = 6, STA = 6 }, "shockadin")
      local vindicteRet = PK:ScoreStats({ STR = 8, AGI = 6, STA = 6 }, "ret")
      local hybrideRet = PK:ScoreStats({ STR = 8, INT = 6, SP = 5, HEAL = 5, STA = 6 }, "ret")
      return tostring(hybride > vindicte) .. "|" .. tostring(vindicteRet > hybrideRet)`);
    expect(r).toBe("true|true");
  });

  it("le critique compte pour les coups et pour les sorts (Conviction, Illumination)", () => {
    const r = executer(PREAMBULE + `
      local w = PK.GearWeightsFor("shockadin")
      return string.format("%g|%g|%g", w.CRIT, w.SPELLCRIT, w.DPS)`);
    expect(r).toBe("8|6|5");
  });
});
