import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// Une route de guerrier humain suivie par un paladin humain : quêtes de classe retirées et ajoutées, maître de classe
// remplacé, d'après les vraies données de TaverneRoutes (World_Forever.lua, Data_Forever.lua).

const addon = (f: string) => readFileSync(path.join(process.cwd(), "addon", f), "utf8");
const avecPK = (code: string) => code.replace(/^local _, PK = \.\.\./m, "local _, PK = 'TaverneRoutes', PK");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

const JEU = `
PK = {} ; JOUEUR = "PALADIN"
function UnitClass() return "Paladin", JOUEUR end
LOCALIZED_CLASS_NAMES_MALE = { PALADIN = "Paladin", WARRIOR = "Guerrier", PRIEST = "Prêtre", ROGUE = "Voleur", MAGE = "Mage", WARLOCK = "Démoniste" }
TT = {}
`;
const ADAPTATION = addon("TaverneTrace/Adaptation.lua").replace(/^local ADDON, TT = \.\.\./m, "local ADDON, TT = 'TaverneTrace', TT");

// Vallée de Northshire (Forêt d'Elwynn, carte 1429) jouée par un guerrier : 783 → 7, puis la lettre du guerrier (3100)
const ROUTE = `
ROUTE = { id = "trace-elwynn-1", name = "Forêt d'Elwynn · 1-4 · départ", race = "Human", classe = "WARRIOR",
  faction = "Alliance", minLevel = 1, maxLevel = 4, steps = {
    { accept = { 783 }, map = 1429, at = { 48.2, 42.9 } },
    { turnin = { 783 }, accept = { 7 }, map = 1429, at = { 48.9, 41.6 } },
    { complete = { 7 }, obj = 1, map = 1429, at = { 52.0, 34.0 } },
    { level = 2 },
    { turnin = { 7 }, accept = { 3100 }, map = 1429, at = { 48.9, 41.6 } },
    { turnin = { 3100 }, map = 1429, at = { 50.2, 42.3 } },
    { manual = true, class = "WARRIOR", npc = "Llane Beshere", map = 1429, at = { 50.2, 42.3 }, text = "Maître de classe (niveau 2) : apprends tes nouveaux sorts." },
    { level = 4 },
  } }
`;

describe("TaverneTrace : une route de guerrier humain suivie par un paladin humain", () => {
  const donnees = [avecPK(addon("TaverneRoutes/World_Forever.lua")), avecPK(addon("TaverneRoutes/Data_Forever.lua"))];

  it("retire la quête du guerrier, ajoute celle du paladin après la quête qui la débloque, change de maître", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, ROUTE, `
local g, b = TT.Adaptation.Adapter(ROUTE, "PALADIN", PK)
local out = {}
for _, s in ipairs(g.steps) do
  local t = {}
  for _, k in ipairs({ "accept", "complete", "turnin" }) do if s[k] then t[#t + 1] = k .. ":" .. table.concat(s[k], ",") end end
  if s.manual then t[#t + 1] = "maitre:" .. tostring(s.npc) .. ":" .. tostring(s.class) end
  if s.level and #t == 0 then t[#t + 1] = "niveau:" .. s.level end
  out[#out + 1] = table.concat(t, " ")
end
return table.concat(out, "|") .. "§" .. table.concat(b.retirees, ",") .. "§" .. table.concat(b.ajoutees, ",") .. "§" .. b.maitres .. "§" .. #ROUTE.steps`);
    const [etapes, retirees, ajoutees, maitres, origine] = r.split("§");
    const l = etapes.split("|");
    expect(retirees).toBe("3100");
    expect(ajoutees.split(",")).toContain("3101");
    expect(maitres).toBe("1");
    expect(origine).toBe("8"); // la route enregistrée n'a pas bougé
    expect(etapes).not.toContain("3100");
    // la lettre du paladin vient après le rendu de « Nettoyer le camp des kobolds » (7), qui la débloque
    const rendu7 = l.findIndex((x) => x.includes("turnin:7"));
    const prise3101 = l.findIndex((x) => x === "accept:3101");
    expect(rendu7).toBeGreaterThanOrEqual(0);
    expect(prise3101).toBeGreaterThan(rendu7);
    expect(l[prise3101 + 1]).toBe("complete:3101");
    expect(l[prise3101 + 2]).toBe("turnin:3101");
    expect(etapes).toContain("maitre:Frère Sammuel:PALADIN");
    // aucune autre quête de classe étrangère au paladin
    expect(etapes).not.toMatch(/\b(1638|1667)\b/);
  });

  it("propose au personnage la route de sa race, adaptée à sa classe, et fait le bilan des autres classes", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, ROUTE, `
local pal = TT.Adaptation.PourPersonnage(ROUTE, PK)
JOUEUR = "WARRIOR"
local guer = TT.Adaptation.PourPersonnage(ROUTE, PK)
local bilan = {}
for _, x in ipairs(TT.Adaptation.Bilan(ROUTE, PK)) do bilan[#bilan + 1] = x.classe .. "+" .. x.ajoutees .. "-" .. x.retirees end
return pal.name .. "§" .. table.concat(pal.races, ",") .. "§" .. tostring(pal.adaptee) .. "§" .. guer.name .. "§" .. tostring(guer.adaptee) .. "§" .. #guer.steps .. "§" .. table.concat(bilan, " ")`);
    const [nomPal, races, adaptee, nomGuer, adapteeGuer, nGuer, bilan] = r.split("§");
    expect(nomPal).toBe("Forêt d'Elwynn · 1-4 · départ · Paladin");
    expect(races).toBe("Human");
    expect(adaptee).toBe("PALADIN");
    expect(nomGuer).toBe("Forêt d'Elwynn · 1-4 · départ · Guerrier"); // la classe jouée, ajoutée à la connexion
    expect(adapteeGuer).toBe("nil");
    expect(nGuer).toBe("8");
    expect(bilan).toMatch(/PALADIN\+\d+-1/);
    expect(bilan).not.toContain("WARRIOR");
    expect(bilan).toContain("PRIEST");
  });

  it("apprend en jeu une quête de classe inconnue de TaverneRoutes, puis la donne aux copies de cette classe", () => {
    const r = executer(JEU, ...donnees, `
HANDLERS = {}
function CreateFrame() return { RegisterEvent = function() end, SetScript = function(_, _, f) HANDLERS[#HANDLERS + 1] = f end } end
TT.db = { routes = {} } ; TT.Print = function(_, m) DERNIER = m end ; TT.RegisterGuide = function() end
TT.Position = function() return 1429, 50.4, 42.1 end
TT.QuestIdFrom = function(a, b) return b end
CIBLE = "Frère Sammuel"
function UnitExists() return true end
function UnitName() return CIBLE end
function UnitLevel() return 2 end
function UnitRace() return "Humain", "Human" end
function GetTime() return 100 end
function GetQuestID() return 990001 end
LOCALIZED_CLASS_NAMES_FEMALE = {}
JOURNAL = { { "Forêt d'Elwynn", 1, nil, true }, { "Nettoyer le camp des kobolds", 2 }, { "Paladin", 1, nil, true }, { "Le serment de Forever", 2 } }
function GetQuestLogIndexByID(q) return q == 990001 and 4 or nil end
function GetQuestLogTitle(i) local l = JOURNAL[i] if l then return l[1], l[2], l[3], l[4] end end
`, ADAPTATION, ROUTE, `
local evt = HANDLERS[#HANDLERS]
-- le joueur rend « Nettoyer le camp des kobolds » (7) à Frère Sammuel, qui lui offre la quête de Forever
evt(nil, "QUEST_COMPLETE") ; evt(nil, "QUEST_TURNED_IN", 7)
evt(nil, "QUEST_DETAIL") ; evt(nil, "QUEST_ACCEPTED", 4, 990001)
local e = TT.db.quetesClasse[990001]
local note = DERNIER
-- une quête rangée sous une zone n'est pas une quête de classe
evt(nil, "QUEST_ACCEPTED", 2, 990002)
-- quête de classe du guerrier (apprise par un guerrier) jouée dans la route : elle sort de la copie du paladin
TT.db.quetesClasse[990003] = { titre = "Épreuve du guerrier de Forever", requis = 3, classes = { WARRIOR = true }, races = { Human = true },
  donneur = { nom = "Llane Beshere", map = 1429, x = 50.2, y = 42.3 } }
table.insert(ROUTE.steps, 6, { accept = { 990003 }, map = 1429 })
local g = TT.Adaptation.Adapter(ROUTE, "PALADIN", PK)
local l = {}
for _, s in ipairs(g.steps) do for _, k in ipairs({ "accept", "turnin" }) do if s[k] then l[#l + 1] = k .. ":" .. table.concat(s[k], ",") end end end
return table.concat({ e.titre, tostring(e.prealable), e.donneur.nom, tostring(e.requis), tostring(e.classes.PALADIN), tostring(TT.db.quetesClasse[990002]),
  note, table.concat(l, " ") }, "§")`);
    const [titre, prealable, donneur, requis, paladin, autre, note, etapes] = r.split("§");
    expect(titre).toBe("Le serment de Forever");
    expect(prealable).toBe("7");
    expect(donneur).toBe("Frère Sammuel");
    expect(requis).toBe("2");
    expect(paladin).toBe("true");
    expect(autre).toBe("nil");
    expect(note).toContain("Quête de classe notée : « Le serment de Forever »");
    const l = etapes.split(" ");
    expect(l.indexOf("accept:990001")).toBeGreaterThan(l.findIndex((x) => x === "turnin:7"));
    expect(etapes).not.toContain("990003");
  });
});

describe("TaverneTrace : maître de classe absent de la carte de la visite enregistrée", () => {
  const donnees = [avecPK(addon("TaverneRoutes/World_Forever.lua")), avecPK(addon("TaverneRoutes/Data_Forever.lua"))];
  // Un chasseur nain passe chez Dargh Trueaim au pavillon des pérégrins (Loch Modan, 1432), puis vole vers Forgefer
  // (1455) : le Loch Modan n'a pas de maître démoniste, la visite passe à Forgefer, juste après l'arrivée.
  const RETOUR = `
ROUTE = { id = "trace-loch-1", name = "Loch Modan · 18-19", race = "Dwarf", classe = "HUNTER", faction = "Alliance",
  minLevel = 18, maxLevel = 19, steps = {
    { manual = true, text = "Rendre visite au pavillon", map = 1432, at = { 82.0, 62.0 } },
    { manual = true, class = "HUNTER", npc = "Dargh Trueaim", map = 1432, at = { 82.4, 62.4 }, text = "Maître de classe (niveau 18) : apprends tes nouveaux sorts." },
    { manual = true, text = "Prendre le vol pour Forgefer", map = 1432, at = { 33.9, 50.9 } },
    { manual = true, text = "Arrivée à Forgefer", map = 1455, at = { 55.5, 47.7 } },
    { manual = true, text = "Plus loin dans Forgefer", map = 1455, at = { 60.0, 40.0 } },
  } }
`;
  it("déplace la visite à la première carte suivante qui a un maître de la classe jouée", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, RETOUR, `
local g, b = TT.Adaptation.Adapter(ROUTE, "WARLOCK", PK)
local out = {}
for _, s in ipairs(g.steps) do
  out[#out + 1] = (s.class == "WARLOCK" and ("maitre:" .. tostring(s.npc) .. "@" .. tostring(s.map)) or tostring(s.text))
end
return table.concat(out, "|") .. "§" .. tostring(b.maitresDeplaces)`);
    const [etapes, deplaces] = r.split("§");
    const l = etapes.split("|");
    expect(deplaces).toBe("1");
    expect(l[1]).toBe("Prendre le vol pour Forgefer");
    expect(l[2]).toBe("Arrivée à Forgefer");
    expect(l[3]).toMatch(/^maitre:.+@1455$/);
    expect(l.length).toBe(5);
  });

  it("garde la visite sans maître quand aucune carte suivante n'en a", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, RETOUR, `
table.remove(ROUTE.steps, 5); table.remove(ROUTE.steps, 4)
local g, b = TT.Adaptation.Adapter(ROUTE, "WARLOCK", PK)
local s = g.steps[2]
return tostring(s.class) .. " " .. tostring(s.npc) .. " " .. tostring(s.at) .. " " .. tostring(b.maitresDeplaces)`);
    expect(r).toBe("WARLOCK nil nil nil");
  });
});


// Vallée des Frigères (Dun Morogh, carte 1426) jouée par un guerrier nain : la rune du guerrier nain (3106), une quête de
// toute l'Alliance (98319). Un gnome démarre au même endroit : la route le sert, avec sa note de service à la place.
const ROUTE_NAIN = `
ROUTE = { id = "trace-dun-1", name = "Dun Morogh · 1-4 · départ", race = "Dwarf", raceNom = "Nain", classe = "WARRIOR",
  classeNom = "Guerrier", faction = "Alliance", minLevel = 1, maxLevel = 4, steps = {
    { accept = { 3106 }, map = 1426, at = { 29.7, 71.2 } },
    { turnin = { 3106 }, map = 1426, at = { 28.8, 67.2 } },
    { accept = { 98319 }, map = 1426, at = { 29.9, 71.2 } },
    { complete = { 98319 }, map = 1426, at = { 30.0, 74.0 } },
    { turnin = { 98319 }, map = 1426, at = { 29.9, 71.2 } },
    { level = 4 },
  } }
`;

describe("TaverneTrace : une route de guerrier nain suivie par les autres races de Dun Morogh", () => {
  const donnees = [avecPK(addon("TaverneRoutes/World_Forever.lua")), avecPK(addon("TaverneRoutes/Data_Forever.lua"))];
  const decrire = `
function DECRIRE(g)
  local out = {}
  for _, s in ipairs(g.steps) do
    for _, k in ipairs({ "accept", "complete", "turnin" }) do if s[k] then out[#out + 1] = k .. ":" .. table.concat(s[k], ",") end end
  end
  return table.concat(out, " ")
end`;

  it("sert le nain et le gnome, refait la route pour un gnome (quêtes de race), garde la route d'un humain intacte", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, ROUTE_NAIN, decrire, `
LOCALIZED_CLASS_NAMES_MALE.SHAMAN = "Chaman"
RACE = "Gnome" ; JOUEUR = "WARRIOR"
function UnitRace() return RACE, RACE end
local gnomeGuer = TT.Adaptation.PourPersonnage(ROUTE, PK)
JOUEUR = "MAGE"
local gnomeMage = TT.Adaptation.PourPersonnage(ROUTE, PK)
RACE = "Human" ; JOUEUR = "WARRIOR"
local humain = TT.Adaptation.PourPersonnage(ROUTE, PK)
RACE = "Dwarf"
local nain = TT.Adaptation.PourPersonnage(ROUTE, PK)
local br = {}
for _, x in ipairs(TT.Adaptation.BilanRaces(ROUTE, PK)) do br[#br + 1] = x.race .. "+" .. x.ajoutees .. "-" .. x.retirees end
return table.concat({ table.concat(gnomeGuer.races, ","), gnomeGuer.name, DECRIRE(gnomeGuer), tostring(gnomeGuer.adapteeRace), tostring(gnomeGuer.adaptee),
  gnomeMage.name, DECRIRE(gnomeMage), humain.name, DECRIRE(humain), tostring(humain.adapteeRace), nain.name, DECRIRE(nain), table.concat(br, " "), #ROUTE.steps }, "§")`);
    const [races, nomGG, etGG, raceGG, classeGG, nomGM, etGM, nomH, etH, raceH, nomN, etN, bilan, origine] = r.split("§");
    expect(races).toBe("Dwarf,Gnome");
    expect(nomGG).toBe("Dun Morogh · 1-4 · départ · Guerrier");
    expect(etGG).not.toContain("3106"); // rune du nain retirée
    expect(etGG).toContain("accept:3112"); // note de service du guerrier gnome ajoutée
    expect(etGG).toContain("accept:98319"); // la quête de toute l'Alliance reste
    expect(raceGG).toBe("Gnome");
    expect(classeGG).toBe("nil");
    expect(nomGM).toBe("Dun Morogh · 1-4 · départ · Mage");
    expect(etGM).toContain("accept:3114");
    expect(etGM).not.toMatch(/\b(3106|3112)\b/);
    // un humain ne démarre pas à Dun Morogh : route non proposée (races), quêtes enregistrées telles quelles s'il la charge
    expect(nomH).toBe("Dun Morogh · 1-4 · départ · Guerrier");
    expect(etH).toContain("accept:3106");
    expect(raceH).toBe("nil");
    expect(nomN).toBe("Dun Morogh · 1-4 · départ · Guerrier");
    expect(etN).toContain("accept:3106");
    expect(bilan).toBe("Gnome+1-1");
    expect(origine).toBe("6"); // la route enregistrée n'a pas bougé
  });

  it("donne une route jouée hors des zones de départ à toute la faction", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, `
local loch = { id = "trace-loch", name = "Loch Modan · 11-14", race = "Dwarf", classe = "WARRIOR", minLevel = 11, maxLevel = 14,
  steps = { { accept = { 416 }, map = 1432 } } }
local tard = { id = "trace-dun-tard", name = "Dun Morogh · 14-15", race = "Dwarf", classe = "WARRIOR", minLevel = 14, maxLevel = 15,
  steps = { { accept = { 1 }, map = 1426 } } }
local horde = { id = "trace-durotar", race = "Troll", classe = "SHAMAN", minLevel = 1, maxLevel = 6, steps = { { map = 1411 } } }
return table.concat(TT.Adaptation.Races(loch), ",") .. "§" .. table.concat(TT.Adaptation.Races(tard), ",") .. "§" .. table.concat(TT.Adaptation.Races(horde), ",")`);
    expect(r.split("§")).toEqual(["Human,Dwarf,NightElf,Gnome,Skyborne", "Human,Dwarf,NightElf,Gnome,Skyborne", "Orc,Troll"]);
  });

  it("sur une route commune, retire les quêtes de classe du joueur enregistré et ajoute celles de la classe jouée, en détour", () => {
    const r = executer(JEU, ...donnees, ADAPTATION, decrire, `
-- Loch Modan joué par un chaman nain : sa chaîne « Call of Water » (Forgefer, puis Loch Modan) et une quête commune
local loch = { id = "trace-loch", name = "Loch Modan · 12-20", race = "Dwarf", classe = "SHAMAN", faction = "Alliance", minLevel = 12, maxLevel = 20,
  steps = {
    { accept = { 94494 }, map = 1455 }, { turnin = { 94494 }, accept = { 94495 }, map = 1432 },
    { accept = { 416 }, map = 1432 }, { complete = { 416 }, map = 1432 }, { turnin = { 416 }, map = 1432 },
    { level = 16 }, { level = 20 },
  } }
RACE = "Dwarf" ; JOUEUR = "PALADIN"
function UnitRace() return RACE, RACE end
local pal, bpal = TT.Adaptation.Adapter(loch, "PALADIN", PK, nil, "Dwarf")
local detours = 0
for _, st in ipairs(pal.steps) do if st.detour and st.accept then detours = detours + 1 end end
local mage = TT.Adaptation.Adapter(loch, "MAGE", PK, nil, "Gnome")
local textes = {}
for _, st in ipairs(mage.steps) do if st.accept and st.text then textes[#textes + 1] = st.text end end
local sham = TT.Adaptation.Adapter(loch, "SHAMAN", PK, nil, "Dwarf")
return table.concat({ DECRIRE(pal), detours, DECRIRE(mage), table.concat(textes, " / "), DECRIRE(sham), bpal.detours or 0 }, "§")`);
    const [pal, detours, mage, textes, sham, bdet] = r.split("§");
    expect(pal).not.toMatch(/\b9449[45]\b/); // la chaîne du chaman sort
    expect(pal).toContain("accept:416"); // la quête commune reste
    expect(pal).toContain("accept:1655"); // quête de paladin donnée au Loch Modan : sur le chemin
    expect(pal).toContain("accept:1647"); // « Le Tome de divinité » du nain, à Forgefer : en détour
    expect(pal).not.toMatch(/\b1645\b/); // sa version isolée du même titre s'efface devant la chaîne
    expect(pal).toContain("accept:1784"); // la chaîne reste entière, même quand elle repasse par Dun Morogh
    expect(pal).not.toMatch(/\b(1641|3000|3681)\b/); // versions de Hurlevent et versions humaines écartées
    expect(Number(detours)).toBeGreaterThan(0);
    expect(Number(bdet)).toBe(Number(detours));
    expect(mage).toMatch(/accept:1920.*accept:1921.*accept:1941/); // chaîne de la robe du mage gnome, dans l'ordre
    expect(mage).not.toMatch(/\b(1959|1960)\b/); // versions de la Horde
    expect(textes).toContain("Quête de classe, hors du chemin : Trouver le Solitaire bleu");
    expect(sham).toContain("accept:94494"); // le même chaman nain : rien ne change
  });
});

describe("TaverneTrace : couverture d'une faction", () => {
  it("dit quelles races ont leur départ, quelles tranches communes manquent et quelles classes enregistrer à part", () => {
    const r = executer(JEU, ADAPTATION, `
LOCALIZED_CLASS_NAMES_MALE.SHAMAN = "Chaman" ; LOCALIZED_CLASS_NAMES_MALE.HUNTER = "Chasseur" ; LOCALIZED_CLASS_NAMES_MALE.DRUID = "Druide"
local routes = {
  a = { race = "Dwarf", classe = "SHAMAN", faction = "Alliance", minLevel = 1, maxLevel = 11, steps = { { map = 1426 } }, prive = "rxp" },
  b = { race = "Dwarf", classe = "SHAMAN", faction = "Alliance", minLevel = 12, maxLevel = 18, steps = { { map = 1432 } } },
  c = { race = "Dwarf", classe = "SHAMAN", faction = "Alliance", minLevel = 18, maxLevel = 22, steps = { { map = 1437 } } },
  h = { race = "Orc", classe = "WARRIOR", faction = "Horde", minLevel = 1, maxLevel = 10, steps = { { map = 1411 } } },
}
local c = TT.Adaptation.Couverture(routes, "Alliance")
local races = {}
for _, x in ipairs(c.races) do races[#races + 1] = x.race .. ":" .. x.etat .. ":" .. x.jusqua end
local f = {} for _, t in ipairs(c.communes) do f[#f + 1] = t[1] .. "-" .. t[2] end
local t = {} for _, x in ipairs(c.trous) do t[#t + 1] = x[1] .. "-" .. x[2] end
return table.concat({ table.concat(races, ","), table.concat(f, ","), table.concat(t, ","), table.concat(c.aPart, ","), table.concat(c.adaptees, ",") }, "§")`);
    const [races, communes, trous, apart, adaptees] = r.split("§");
    expect(races).toBe("Human:manque:0,Dwarf:jouee:11,NightElf:manque:0,Gnome:adaptee:11");
    expect(communes).toBe("12-22");
    expect(trous).toBe("23-60");
    expect(apart).toBe("HUNTER,WARLOCK");
    expect(adaptees).toBe("DRUID,MAGE,PALADIN,PRIEST,ROGUE,WARRIOR");
  });

  it("dit à l'arrêt d'un enregistrement ce que la nouvelle route ajoute", () => {
    const r = executer(JEU, ADAPTATION, `
LOCALIZED_CLASS_NAMES_MALE.SHAMAN = "Chaman"
local routes = { a = { race = "Dwarf", classe = "SHAMAN", faction = "Alliance", minLevel = 12, maxLevel = 18, steps = { { map = 1432 } } } }
local avant = TT.Adaptation.Couverture(routes, "Alliance")
routes.b = { race = "Gnome", classe = "WARRIOR", faction = "Alliance", minLevel = 1, maxLevel = 10, steps = { { map = 1426 } } }
routes.c = { race = "Gnome", classe = "WARRIOR", faction = "Alliance", minLevel = 16, maxLevel = 24, steps = { { map = 1437 } } }
local l1 = TT.Adaptation.Apport(avant, TT.Adaptation.Couverture(routes, "Alliance"))
local rien = TT.Adaptation.Apport(avant, avant)
return table.concat(l1, " | ") .. "§" .. #rien`);
    const [l1, rien] = r.split("§");
    expect(l1).toBe("Nain : départ servi par adaptation | Gnome : départ joué | routes communes : 19-24 en plus | première route jouée en Guerrier");
    expect(rien).toBe("0");
  });
  it("suit une chaîne de classe chez le PNJ qui reçoit la quête précédente, même hors des cartes de la route", () => {
    const donneesJeu = [avecPK(addon("TaverneRoutes/World_Forever.lua")), avecPK(addon("TaverneRoutes/Data_Forever.lua"))];
    const r = executer(JEU.replace('JOUEUR = "PALADIN"', 'JOUEUR = "WARLOCK"'), ...donneesJeu, ADAPTATION, `
-- route de chasseur humain en Forêt d'Elwynn, de 5 à 11, sans passer par Hurlevent
local steps = {}
for k = 1, 12 do steps[#steps + 1] = { accept = { 9200000 + k }, map = 1429, at = { 40 + k, 60 } } end
steps[#steps + 1] = { level = 10 }
for k = 13, 20 do steps[#steps + 1] = { accept = { 9200000 + k }, map = 1429, at = { 30 + k, 70 } } end
steps[#steps + 1] = { level = 11 }
local g = { id = "trace-elwynn-5", race = "Human", classe = "HUNTER", faction = "Alliance", minLevel = 5, maxLevel = 11, steps = steps }
local a = TT.Adaptation.Adapter(g, "WARLOCK", PK)
local ordre = {}
for _, st in ipairs(a.steps) do for _, q in ipairs(st.accept or {}) do if q < 9000000 then ordre[#ordre + 1] = q end end end
return table.concat(ordre, ",")`);
    // Convocation de Gakin (1685), puis Surena Caledon (1688) et Le lien (1689) chez Gakin, à Hurlevent
    const ids = r.split(",");
    expect(ids).toContain("1685");
    expect(ids.indexOf("1688")).toBeGreaterThan(ids.indexOf("1685"));
    expect(ids.indexOf("1689")).toBeGreaterThan(ids.indexOf("1688"));
  });
  it("complète la base de TaverneRoutes par les quêtes de classe de Forever du site, et écarte celles que Forever n'a plus", () => {
    const donneesJeu = [avecPK(addon("TaverneRoutes/World_Forever.lua")), avecPK(addon("TaverneRoutes/Data_Forever.lua"))];
    const site = addon("TaverneTrace/QuetesClasse_Forever.lua").replace(/^local _, TT = \.\.\./m, "local _, TT = 'TaverneTrace', TT");
    const r = executer(JEU, ...donneesJeu, site, ADAPTATION, `
local function route(mini, maxi, carte)
  local steps = {}
  for k = 1, 10 do steps[#steps + 1] = { accept = { 9300000 + k }, map = carte, at = { 40 + k, 50 } } end
  steps[#steps + 1] = { level = maxi }
  return { id = "trace-r" .. mini, race = "Human", classe = "HUNTER", faction = "Alliance", minLevel = mini, maxLevel = maxi + 1, steps = steps,
    chapitre = { dernier = true } }
end
local function ids(g) local l = {} for _, st in ipairs(g.steps) do for _, q in ipairs(st.accept or {}) do if q < 9000000 then l[#l + 1] = q end end end return l end
local function rang(l, q) for i, x in ipairs(l) do if x == q then return i end end return 0 end
local pal12 = ids(TT.Adaptation.Adapter(route(11, 12, 1436), "PALADIN", PK, nil, "Human"))
local pal20 = TT.Adaptation.Adapter(route(19, 20, 1433), "PALADIN", PK, nil, "Human")
local l20 = ids(pal20)
local use
for _, st in ipairs(pal20.steps) do if st.accept and st.accept[1] == 1649 then use = st.use end end
local dem20 = ids(TT.Adaptation.Adapter(route(19, 20, 1433), "WARLOCK", PK, nil, "Human"))
local base = TT.Adaptation.Base(PK)
return table.concat({ rang(pal12, 1642), rang(pal12, 1643), rang(pal12, 1641), rang(l20, 1649), rang(l20, 1650), tostring(use),
  rang(l20, 1655), rang(dem20, 1717), rang(dem20, 1716), rang(dem20, 1738), tostring(base[1641] == nil), tostring(PK.worldQuests[1641] ~= nil) }, ",")`);
    const [p1642, p1643, p1641, p1649, p1650, use, p1655, d1717, d1716, d1738, sansAncienne, tavIntacte] = r.split(",");
    expect(Number(p1642)).toBeGreaterThan(0); // Le Tome de divinité, commencé par un objet : absent de TaverneRoutes
    expect(Number(p1643)).toBeGreaterThan(Number(p1642));
    expect(p1641).toBe("0"); // version que Forever n'a plus
    expect(Number(p1650)).toBeGreaterThan(Number(p1649));
    expect(use).toBe("6776"); // ouvrir le Tome de valeur
    expect(p1655).toBe("0");
    expect(Number(d1716)).toBeGreaterThan(Number(d1717));
    expect(Number(d1738)).toBeGreaterThan(Number(d1716));
    expect(sansAncienne).toBe("true");
    expect(tavIntacte).toBe("true"); // la base de TaverneRoutes n'est pas modifiée
  });
});
