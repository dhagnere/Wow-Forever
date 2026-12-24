import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.9.3 (24/12/2026) : poids de l'équipement du modèle Shockadin. Avant, l'identifiant
// « paladin_shockadin_leveling » ne menait à aucun profil et l'addon retombait sur l'arbre le plus rempli
// (Sacré : profil de soigneur), qui proposait des pièces de tissu d'Intelligence à un paladin à deux mains.

const gear = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/Gear.lua"), "utf8");
const talents = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/TalentData_Forever.lua"), "utf8");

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
NIVEAU = 40
UnitLevel = function() return NIVEAU end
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

  // 24/12/2026 : avant Horion sacré (niveau 30 dans l'ordre du modèle), le Shockadin joue en Vindicte ; les trois
  // niveaux d'avant mêlent les deux jeux de poids, pour qu'une récompense prise à 28 ou 29 serve encore après 30.
  const AVEC_MODELE = PREAMBULE + `
    local T = {}
    load(${JSON.stringify(talents)}, "TalentData_Forever", "t")("TaverneRoutes", T)
    for _, b in ipairs(T.talentBuilds.PALADIN) do if b.id == "paladin_shockadin_leveling" then BUILD = b end end
    function PK:GetTalentBuild() return BUILD end
  `;

  it("le profil suit le niveau : Vindicte jusqu'au 27, transition 28-29, hybride dès le 30 (Horion sacré)", () => {
    const r = executer(AVEC_MODELE + `
      local out = { "bascule=" .. tostring(PK:GearBascule(BUILD)) }
      for _, n in ipairs({ 12, 27, 28, 29, 30, 45 }) do out[#out + 1] = n .. "=" .. (PK:GearProfile(n)) end
      return table.concat(out, " ")`);
    expect(r).toBe("bascule=30 12=ret 27=ret 28=ret>shockadin@0.33 29=ret>shockadin@0.67 30=shockadin 45=shockadin");
  });

  it("les poids de transition sont un mélange des deux jeux", () => {
    const r = executer(AVEC_MODELE + `
      local w = PK.GearWeightsFor("ret>shockadin@0.50")
      return string.format("%g|%g|%g", w.STR, w.INT, w.SP)`);
    expect(r).toBe("1.8|0.65|0.275");
  });

  it("le nom affiché dit la phase, pour que la récompense mise en évidence s'explique", () => {
    const r = executer(AVEC_MODELE + `
      return PK:GearProfileName(20) .. "|" .. PK:GearProfileName(29) .. "|" .. PK:GearProfileName(31)`);
    expect(r).toBe("Shockadin (leveling hybride), en Vindicte jusqu'au niveau 30|Shockadin (leveling hybride), passage de Vindicte au niveau 30|Shockadin (leveling hybride)");
  });

  it("au niveau 20, une récompense de Force bat une récompense d'Intelligence ; au 35, l'hybride passe devant", () => {
    const r = executer(AVEC_MODELE + `
      local force = { STR = 7, AGI = 4, STA = 5 }
      local hybride = { STR = 4, INT = 5, SP = 6, HEAL = 6, STA = 5 }
      local function meilleur(n)
        local p = PK:GearProfile(n)
        return PK:ScoreStats(force, p) > PK:ScoreStats(hybride, p) and "force" or "hybride"
      end
      return meilleur(20) .. "|" .. meilleur(35)`);
    expect(r).toBe("force|hybride");
  });
});
