import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneMacros hors du jeu : macros de chaque classe (base et au choix), installation de la sélection.

const lire = (f: string) =>
  readFileSync(path.join(process.cwd(), "addon/TaverneMacros", f), "utf8").replace(/^local (\w+), ns = \.\.\./m, 'local $1, ns = "TaverneMacros", NS');

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

const JEU = `
NS = {}
JOUEUR = { classe = "WARRIOR", faction = "Horde" }
MACROS_JEU, MAX_CHARACTER_MACROS, MESSAGES = {}, 18, {}
function UnitClass() return "Guerrier", JOUEUR.classe end
function UnitFactionGroup() return JOUEUR.faction end
function GetSpellInfo() return nil end
function InCombatLockdown() return false end
function GetNumMacros() local n = 0 for _ in pairs(MACROS_JEU) do n = n + 1 end return 0, n end
function GetMacroIndexByName(nom) return MACROS_JEU[nom] and 1 or 0 end
function CreateMacro(nom, icone, corps) MACROS_JEU[nom] = corps return 1 end
function EditMacro(i, nom, icone, corps) MACROS_JEU[nom] = corps end
function DeleteMacro() end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) MESSAGES[#MESSAGES + 1] = m end }
SlashCmdList = {}
`;

describe("TaverneMacros", () => {
  const MACROS = lire("Macros.lua");
  const ADDON = lire("TaverneMacros.lua");
  const EQUIP = lire("Equipement.lua");

  it("a des macros de base et au choix pour les neuf classes, valides pour le jeu", () => {
    const r = executer(JEU, MACROS, EQUIP, ADDON, `
local out, erreurs = {}, {}
for _, classe in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
  for _, faction in ipairs({ "Horde", "Alliance" }) do
    JOUEUR.classe, JOUEUR.faction = classe, faction
    local _, macros = TaverneMacros.Classe()
    local base, choix, noms = 0, 0, {}
    for _, m in ipairs(macros) do
      if m.base then base = base + 1 else choix = choix + 1 end
      if noms[m.nom] then erreurs[#erreurs + 1] = classe .. " doublon " .. m.nom end
      noms[m.nom] = true
      if #m.nom > 16 then erreurs[#erreurs + 1] = classe .. " nom long " .. m.nom end
      local corps = TaverneMacros.CorpsDe(m)
      if corps:find("{", 1, true) then erreurs[#erreurs + 1] = classe .. " sort inconnu dans " .. m.nom end
      if #TaverneMacros.Corps(m.modele) > 255 then erreurs[#erreurs + 1] = classe .. " trop longue " .. m.nom end
    end
    if base > 18 then erreurs[#erreurs + 1] = classe .. " trop de macros de base" end
    if faction == "Horde" then out[#out + 1] = classe .. ":" .. base .. "+" .. choix end
  end
end
return table.concat(erreurs, "; ") .. "|" .. table.concat(out, " ")`);
    const [erreurs, comptes] = r.split("|");
    expect(erreurs).toBe("");
    for (const c of comptes.split(" ")) {
      const [, base, choix] = c.match(/:(\d+)\+(\d+)/)!;
      expect(Number(base)).toBeGreaterThanOrEqual(8);
      expect(Number(choix)).toBeGreaterThanOrEqual(10);
    }
  });

  it("installe la sélection : macros de base, ajout d'une macro au choix, retrait d'une macro décochée", () => {
    const r = executer(JEU, MACROS, ADDON, `
JOUEUR.classe = "WARRIOR"
TaverneMacros.Installer(false)
local n1 = 0 for _ in pairs(MACROS_JEU) do n1 = n1 + 1 end
SlashCmdList.TAVERNEMACROS("ajouter tourbillon")
SlashCmdList.TAVERNEMACROS("enlever charge")
TaverneMacros.Installer(false)
return n1 .. " " .. tostring(MACROS_JEU["Tourbillon"] ~= nil) .. " " .. tostring(TaverneMacrosDB.creees["Charge"] == nil)
  .. " " .. tostring(MACROS_JEU["Tourbillon"]:find("Tourbillon", 1, true) ~= nil)`);
    expect(r).toBe("9 true true true");
  });

  it("ajoute la macro raciale du personnage (cochée d'office) et les macros communes à toutes les classes", () => {
    const r = executer(JEU, MACROS, ADDON, `
local res = {}
-- race connue du jeu
JOUEUR.classe = "PRIEST"
function UnitRace() return "Orc", "Orc" end
local _, macros = TaverneMacros.Classe()
local raciale, communes = nil, 0
for _, m in ipairs(macros) do
  if m.nom == "Raciale" then raciale = m end
  if m.genre == "commune" then communes = communes + 1 end
end
res[#res + 1] = tostring(raciale and raciale.base) .. ":" .. TaverneMacros.CorpsDe(raciale) .. ":" .. communes
-- race que la table ne connaît pas : reconnue à la capacité raciale apprise (Skyborne)
function UnitRace() return "Célestien", "Inconnue" end
function IsPlayerSpell(id) return id == 1259705 end
local _, m2 = TaverneMacros.Classe()
for _, m in ipairs(m2) do if m.nom == "Raciale" then res[#res + 1] = TaverneMacros.CorpsDe(m) end end
-- installation : la macro raciale part avec les macros de base
function UnitRace() return "Humain", "Human" end
IsPlayerSpell = nil
TaverneMacros.Installer(false)
res[#res + 1] = tostring(MACROS_JEU["Raciale"] ~= nil) .. ":" .. tostring(MACROS_JEU["Foyer"] == nil)
return table.concat(res, "|")`);
    const [orc, skyborne, installe] = r.split("|");
    expect(orc).toMatch(/^true:/);
    expect(orc).toContain("Fureur sanguinaire");
    expect(orc).toContain("Bris de malédictions");
    expect(orc.endsWith(":6")).toBe(true);
    expect(skyborne).toContain("Lecture des lignes telluriques");
    expect(installe).toBe("true:true");
  });

  it("garde les téléportations de mage à la faction du personnage", () => {
    const r = executer(JEU, MACROS, ADDON, `
JOUEUR.classe, JOUEUR.faction = "MAGE", "Alliance"
local _, macros = TaverneMacros.Classe()
for _, m in ipairs(macros) do if m.nom == "Téléport" then return TaverneMacros.CorpsDe(m) end end`);
    expect(r).toContain("Hurlevent");
    expect(r).not.toContain("Orgrimmar");
  });

  // Inventaire simulé, en français : deux jeux d'armes, poisons, repas, mana, canne, monture.
  const OBJETS = `
OBJ = {
  [100] = { "Hache à deux mains du test", 20, "Haches à deux mains", 2, 1 },
  [101] = { "Épée courte", 20, "Épées à une main", 2, 7 },
  [102] = { "Bouclier de chêne", 20, "Boucliers", 4, 6 },
  [103] = { "Épée longue", 25, "Épées à une main", 2, 7 },
  [200] = { "Poison instantané II", 28, "Consommables", 0, 0, "Poison instantané II" },
  [201] = { "Poison instantané", 20, "Consommables", 0, 0, "Poison instantané" },
  [202] = { "Poison mortel", 30, "Consommables", 0, 0, "Poison mortel" },
  [203] = { "Poison affaiblissant", 20, "Consommables", 0, 0, "Poison affaiblissant" },
  [300] = { "Pain de seigle", 5, "Consommables", 0, 0, "Nourriture" },
  [301] = { "Muffin invoqué", 1, "Consommables", 0, 0, "Nourriture" },
  [302] = { "Eau glacée", 15, "Consommables", 0, 0, "Boisson" },
  [400] = { "Potion de mana inférieure", 14, "Consommables", 0, 0, "Restauration de mana" },
  [401] = { "Agate de mana", 28, "Consommables", 0, 0, "Restauration de mana" },
  [402] = { "Huile de mana mineure", 30, "Consommables", 0, 0, "Huile de mana" },
  [500] = { "Canne à pêche", 1, "Cannes à pêche", 2, 20 },
  [600] = { "Rênes du bélier noir", 40, "Monture", 15, 5, "Bélier noir" },
}
SACS = { 103, 102, 200, 201, 202, 203, 300, 301, 302, 400, 401, 402, 500, 600 }
PORTE = { [16] = 100 }
function GetItemInfo(id) local o = OBJ[id] if o then return o[1], nil, 2, 1, o[2], nil, o[3], 1, nil, nil, 0, o[4], o[5] end end
function GetItemInfoInstant(id) local o = OBJ[id] if o then return id, nil, o[3], nil, nil, o[4], o[5] end end
function GetItemSpell(id) local o = OBJ[id] return o and o[6] end
function GetInventoryItemID(_, slot) return PORTE[slot] end
function GetContainerNumSlots(sac) return sac == 0 and #SACS or 0 end
function GetContainerItemID(sac, place) return sac == 0 and SACS[place] or nil end
function GetSpellInfo(id) return ({ [71] = "Posture défensive", [2457] = "Posture de combat", [2458] = "Posture berserker", [7620] = "Pêche" })[id] end
function GetLocale() return "frFR" end
function GetMacroInfo(i) return nil, nil, nil end
TaverneMacrosDB = {}
`;

  it("macros d'équipement : bascule d'armes, posture et armes du guerrier, poisons, repas, mana, pêche, monture", () => {
    const r = executer(JEU, OBJETS, MACROS, EQUIP, ADDON, `
local E, out = TaverneMacros.ns.Equipement, {}
out.sans = E.Armes()
-- jeu 1 : hache à deux mains ; jeu 2 : épée et bouclier
PORTE = { [16] = 100 } ; E.Memoriser(1)
PORTE = { [16] = 101, [17] = 102 } ; E.Memoriser(2)
out.armes = E.Armes()
out.tank = E.TankDps()
-- deux jeux aux mêmes types : Maj choisit le jeu 2
TaverneMacrosDB.armes = { { [16] = 101 }, { [16] = 103 } }
out.memes = E.Armes()
TaverneMacrosDB.armes = { { [16] = 100 }, { [16] = 101, [17] = 102 } }
out.poison = E.Poison(17)
out.repas = E.Repas()
out.mana = E.Mana()
out.peche = E.Peche()
out.monture = E.Monture()
E.ChoisirMonture("|cffffffff|Hspell:23161|h[Destrier de l'effroi]|h|r")
out.montureSort = E.Monture()
local r = {}
for _, k in ipairs({ "sans", "armes", "tank", "memes", "poison", "repas", "mana", "peche", "monture", "montureSort" }) do r[#r + 1] = k .. "=" .. out[k] end
return table.concat(r, "\\n§")`);
    const o = Object.fromEntries(r.split("\n§").map((x) => [x.slice(0, x.indexOf("=")), x.slice(x.indexOf("=") + 1)]));
    expect(o.sans).toContain("/tm armes 1");
    // le bouclier n'est que dans le jeu 2 : porté, on remet la hache ; sinon l'épée et le bouclier
    expect(o.armes).toBe("#showtooltip item:101\n/equipslot [equipped:Boucliers] 16 item:100; 16 item:101\n/equipslot [noequipped:Boucliers] 17 item:102");
    expect(o.tank).toBe("#showtooltip\n/cast [equipped:Boucliers] Posture de combat; Posture défensive\n/equipslot [equipped:Boucliers] 16 item:100; 16 item:101\n/equipslot [noequipped:Boucliers] 17 item:102");
    expect(o.memes).toBe("#showtooltip item:103\n/equipslot [mod:shift] 16 item:103; 16 item:101");
    expect(o.poison).toBe("#showtooltip\n/use [mod:shift] item:202; [mod:ctrl] item:203; item:200\n/use 17");
    expect(o.repas).toBe("#showtooltip\n/use [mod:shift] item:302; item:301");
    expect(o.mana).toBe("#showtooltip\n/use [mod:shift] item:401; item:400");
    expect(o.peche).toBe("#showtooltip Pêche\n/equipslot [mod:shift] 16 item:100\n/equip [nomod,noequipped:Cannes à pêche] item:500\n/cast [nomod,equipped:Cannes à pêche] Pêche");
    expect(o.monture).toBe("#showtooltip\n/dismount [mounted]\n/use [nomounted,outdoors] item:600");
    expect(o.montureSort).toBe("#showtooltip\n/dismount [mounted]\n/cast [nomounted,outdoors] Destrier de l'effroi");
    for (const v of Object.values(o)) expect(v.length).toBeLessThanOrEqual(255);
  });

  it("met à jour seule une macro d'équipement installée quand les sacs changent, jamais en combat", () => {
    const r = executer(JEU, OBJETS, MACROS, EQUIP, ADDON, `
JOUEUR.classe = "ROGUE"
SlashCmdList.TAVERNEMACROS("ajouter poison md")
TaverneMacros.Installer(false)
local avant = MACROS_JEU["Poison MD"]
SACS = { 202 } -- plus que du poison mortel
local combat = InCombatLockdown
InCombatLockdown = function() return true end
TaverneMacros.MettreAJour()
local pendant = MACROS_JEU["Poison MD"]
InCombatLockdown = combat
TaverneMacros.MettreAJour()
return avant .. "§" .. pendant .. "§" .. MACROS_JEU["Poison MD"]`);
    const [avant, pendant, apres] = r.split("§");
    expect(avant).toContain("item:200");
    expect(pendant).toBe(avant);
    expect(apres).toBe("#showtooltip\n/use item:202\n/use 16");
  });
});
