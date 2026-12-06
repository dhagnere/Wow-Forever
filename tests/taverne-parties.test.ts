import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace : le guide en tranches (1-20 … 50-60) et en chapitres coupés aux changements de zone des routes jouées,
// races servies chapitre par chapitre, enchaînement d'une route à l'autre dans TaverneRoutes et feuille de route.

const lire = (f: string) => readFileSync(path.join(process.cwd(), "addon/TaverneTrace", f), "utf8");

function executer(...morceaux: string[]): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  for (const code of morceaux) {
    if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  }
  return lua.lua_tojsstring(L, -1) ?? "";
}

const JEU = `
local function objet() return setmetatable({}, { __index = function(_, k) if type(k) == "string" and k:match("^[A-Z]") then return function() end end end }) end
CreateFrame = function() return objet() end
SlashCmdList = {} ; C_Timer = { After = function() end } ; hooksecurefunc = function() end
unpack = table.unpack ; time = os.time ; date = os.date
RACE, CLASSE = "Gnome", "MAGE"
function UnitClass() return CLASSE, CLASSE end
function UnitRace() return RACE, RACE end
function UnitLevel() return 1 end
function UnitFactionGroup() return "Alliance" end
LOCALIZED_CLASS_NAMES_MALE = { MAGE = "Mage", SHAMAN = "Chaman", WARRIOR = "Guerrier" }
local NOMS = { [1426] = "Dun Morogh", [1429] = "Forêt d'Elwynn", [1432] = "Loch Modan", [1436] = "Marche de l'Ouest",
  [1433] = "Les Carmines", [1439] = "Sombrivage", [1455] = "Forgefer", [1431] = "Bois de la Pénombre" }
C_Map = { GetMapInfo = function(id) return { name = NOMS[id] } end }
TaverneRoutes = { guides = {}, guideOrder = {}, char = {} }
function TaverneRoutes:RegisterGuide(g) if not self.guides[g.id] then table.insert(self.guideOrder, g.id) end self.guides[g.id] = g end
function TaverneRoutes:LoadGuide(id, n) self.currentGuide = self.guides[id] self.char.guideId = id self.char.stepIndex = n end
`;

const ADDON = `
TT = {} ; assert(load(${JSON.stringify(lire("Core.lua"))}, "Core.lua", "t", _ENV))("TaverneTrace", TT)
assert(load(${JSON.stringify(lire("Adaptation.lua"))}, "Adaptation.lua", "t", _ENV))("TaverneTrace", TT)
assert(load(${JSON.stringify(lire("Parties.lua"))}, "Parties.lua", "t", _ENV))("TaverneTrace", TT)
TT.Print = function() end
-- route : { carte, nombre d'étapes, niveau atteint à la fin }, ...
local q = 0
function R(id, race, classe, debut, ...)
  local steps, mini, cur = {}, nil, nil
  for _, z in ipairs({ ... }) do
    for _ = 1, z[2] do q = q + 1 ; steps[#steps + 1] = { map = z[1], accept = { 9000000 + q } } end
    if z[3] then steps[#steps + 1] = { level = z[3] } ; cur = z[3] end
  end
  return { id = id, race = race, classe = classe, faction = (race == "Orc" or race == "Troll") and "Horde" or "Alliance",
    minLevel = 1, maxLevel = cur, debut = debut, startedAt = debut, steps = steps, quests = {} }
end
NAIN = function() return R("trace-nain", "Dwarf", "SHAMAN", 10,
  { 1426, 6, 11 }, { 1429, 4, 12 }, { 1432, 5, 14 }, { 1436, 5 }, { 1455, 1 }, { 1432, 1, 15 },
  { 1439, 4, 17 }, { 1433, 4, 19 }, { 1439, 4, 20 }) end
HUMAIN = function() return R("trace-humain", "Human", "WARRIOR", 20, { 1429, 8, 12 }) end
`;

describe("TaverneTrace : tranches et chapitres du guide", () => {
  it("coupe une route aux changements de zone et nomme chaque chapitre", () => {
    const r = executer(JEU, ADDON, `
local l = {}
for _, c in ipairs(TT.Parties.Chapitres(NAIN())) do
  l[#l + 1] = c.nom .. "=" .. table.concat(c.races, ",") .. "@" .. c.tranche
end
return table.concat(l, "|")`);
    expect(r.split("|")).toEqual([
      "1-11 Dun Morogh=Dwarf,Gnome@1",
      "11-12 Forêt d'Elwynn (Nain/Gnome)=Dwarf,Gnome@1",
      "12-14 Loch Modan=Human,Dwarf,NightElf,Gnome,Skyborne@1",
      // l'escale à Forgefer et le crochet par le Loch Modan restent avec la Marche de l'Ouest
      "14-15 Marche de l'Ouest=Human,Dwarf,NightElf,Gnome,Skyborne@1",
      "15-17 Sombrivage I=Human,Dwarf,NightElf,Gnome,Skyborne@1",
      "17-19 Les Carmines=Human,Dwarf,NightElf,Gnome,Skyborne@1",
      "19-20 Sombrivage II=Human,Dwarf,NightElf,Gnome,Skyborne@1",
    ]);
  });

  it("donne à TaverneRoutes un chapitre par zone, enchaînés, puis relie les routes pour chaque race", () => {
    const r = executer(JEU, ADDON, `
TT.db = { routes = { ["trace-nain"] = NAIN(), ["trace-humain"] = HUMAIN() }, journaux = {} }
TT:RechainerEtNommer()
local G = TaverneRoutes.guides
local function chemin()
  local l = {}
  for _, g in ipairs(TT.Parties.Chemin(G, TaverneRoutes.guideOrder, RACE)) do l[#l + 1] = g.id:gsub("^trace%-", "") end
  return table.concat(l, ",")
end
local gnome = chemin()
local entiere = tostring(G["trace-nain"] ~= nil)
RACE, CLASSE = "Human", "WARRIOR"
TT:ReproposerTout()
local humain = chemin()
local nom = G["trace-humain-ch1"].name
local cp = TT.Parties.Couverture(TT.db.routes, "Alliance")
RACE, CLASSE = "NightElf", "DRUID"
TT:ReproposerTout()
local elfe = chemin()
return table.concat({ gnome, entiere, humain, nom, cp.n .. "/" .. cp.total, elfe }, "|")`);
    const [gnome, entiere, humain, nom, couverture, elfe] = r.split("|");
    // un elfe ne passe jamais par un chapitre réservé (ni Elwynn de l'humain, ni Dun Morogh du nain)
    expect(elfe).toBe("nain-ch3,nain-ch4,nain-ch5,nain-ch6,nain-ch7");
    expect(gnome).toBe("nain-ch1,nain-ch2,nain-ch3,nain-ch4,nain-ch5,nain-ch6,nain-ch7");
    expect(entiere).toBe("false");
    // l'humain fait Elwynn, puis rejoint la route du nain au Loch Modan (hors zone de départ : ouvert à toute l'Alliance)
    expect(humain).toBe("humain-ch1,nain-ch3,nain-ch4,nain-ch5,nain-ch6,nain-ch7");
    expect(nom).toBe("1-12 Forêt d'Elwynn · Guerrier");
    expect(couverture).toBe("1/5");
  });

  it("charge la route au chapitre de l'étape visée et dresse la feuille de route par tranche", () => {
    const r = executer(JEU, ADDON, `
TT.db = { routes = { ["trace-nain"] = NAIN(), ["trace-humain"] = HUMAIN() }, journaux = {} }
TT:RechainerEtNommer()
local PK = TaverneRoutes
local cid, n = TT:ChapitreContenant("trace-nain", 19)
local l = {}
for _, t in ipairs(TT.Parties.FeuilleDeRoute(PK, "Gnome", "MAGE")) do l[#l + 1] = t.tranche[1] .. "-" .. t.tranche[2] .. ":" .. #t.chapitres end
local premier = TT.Parties.FeuilleDeRoute(PK, "Gnome", "MAGE")[1].chapitres[1]
-- un personnage qui suivait la route entière passe au chapitre où il en est
PK.char.guideId, PK.char.stepIndex = "trace-nain", 9
TT:EnregistrerChapitres(TT.db.routes["trace-nain"])
return table.concat({ cid .. ":" .. n, table.concat(l, ","), premier.nom .. ":" .. premier.etat, PK.char.guideId .. ":" .. PK.char.stepIndex }, "|")`);
    const [contenant, feuille, premier, suivi] = r.split("|");
    expect(contenant).toBe("trace-nain-ch4:1");
    expect(feuille).toBe("1-20:7,20-30:0,30-40:0,40-50:0,50-60:0");
    expect(premier).toBe("1-11 Dun Morogh:adaptee");
    expect(suivi).toBe("trace-nain-ch2:2");
  });
  it("propose de rassembler les séances d'un même personnage, tranche par tranche, avec le titre du modèle", () => {
    const r = executer(JEU, ADDON, `
-- route : id, race, classe, date, niveau de départ, niveau d'arrivée, puis { carte, étapes, niveau atteint }
function R2(id, race, classe, debut, mini, maxi, ...)
  local g = R(id, race, classe, debut, ...)
  g.minLevel, g.maxLevel = mini, maxi
  return g
end
local routes = {}
for _, g in ipairs({
  R2("trace-a1", "Dwarf", "SHAMAN", 10, 1, 12, { 1426, 8, 11 }, { 1432, 5, 12 }),
  R2("trace-a2", "Dwarf", "SHAMAN", 20, 12, 13, { 1429, 6 }, { 1436, 5, 13 }),
  R2("trace-a3", "Dwarf", "SHAMAN", 30, 13, 14, { 1432, 6, 14 }),
  R2("trace-a4", "Dwarf", "SHAMAN", 40, 14, 16, { 1436, 6, 15 }, { 1439, 5, 16 }),
  R2("trace-a5", "Dwarf", "SHAMAN", 50, 16, 19, { 1439, 8, 19 }),
  R2("trace-a6", "Dwarf", "SHAMAN", 110, 1, 4, { 1426, 6, 4 }),          -- rejouée plus bas : à part
  R2("trace-h1", "Human", "WARRIOR", 60, 20, 25, { 1433, 6, 25 }),
  R2("trace-h2", "Human", "WARRIOR", 70, 25, 30, { 1431, 6, 30 }),
  R2("trace-h3", "Human", "WARRIOR", 80, 30, 33, { 1431, 6, 33 }),        -- tranche suivante, seule : rien
  R2("trace-g1", "Gnome", "MAGE", 90, 1, 6, { 1426, 6, 6 }),
  R2("trace-g2", "Gnome", "MAGE", 100, 9, 12, { 1426, 6, 12 }),           -- trou de niveau : rien
}) do routes[g.id] = g end
local l = {}
for _, p in ipairs(TT.Parties.Propositions(routes)) do
  local ids = {}
  for _, g in ipairs(p.routes) do ids[#ids + 1] = g.id:gsub("^trace%-", "") end
  l[#l + 1] = p.titre .. "=" .. table.concat(ids, ",") .. "=" .. tostring(p.complete)
end
-- assembler avec le titre proposé (ou corrigé) : le titre reste
TT.db = { routes = routes, journaux = {} }
local g = TT:Rassembler({ "trace-h1", "trace-h2" }, "Tranche 20-30 · Les Carmines → Bois de la Pénombre")
TT:RechainerEtNommer()
return table.concat(l, "|") .. "#" .. g.name .. "#" .. tostring(g.nomPerso) .. "#" .. g.minLevel .. "-" .. g.maxLevel`);
    const [props, nom, perso, niveaux] = r.split("#");
    expect(props.split("|")).toEqual([
      "Tranche 1-20 · Dun Morogh → Sombrivage · 1-19=a1,a2,a3,a4,a5=false",
      "Tranche 20-30 · Les Carmines → Bois de la Pénombre=h1,h2=true",
    ]);
    expect(nom).toBe("Tranche 20-30 · Les Carmines → Bois de la Pénombre");
    expect(perso).toBe("true");
    expect(niveaux).toBe("20-30");
  });
  it("sépare la vallée de départ du reste de la zone et ne réserve à la race que les zones de départ", () => {
    const r = executer(JEU, ADDON, `
local steps, q = {}, 0
local function e(x, y, niveau, carte, sz)
  q = q + 1
  steps[#steps + 1] = { map = carte or 1426, at = { x, y }, accept = { 9100000 + q }, sz = sz }
  if niveau then steps[#steps + 1] = { level = niveau } end
end
-- vallée (x 21-34, y 62-81) jusqu'au niveau 6, puis le reste de Dun Morogh, puis un crochet de 13 à 15 par le Loch Modan
for k = 1, 8 do e(22 + k, 64 + k * 2, k == 8 and 6 or nil) end
for k = 1, 8 do e(40 + k * 3, 50, k == 8 and 12 or nil) end
for k = 1, 6 do e(30, 40 + k, k == 6 and 13 or nil, 1436) end
for k = 1, 6 do e(35, 20 + k, k == 6 and 15 or nil, 1432) end
for k = 1, 6 do e(50, 50 + k, k == 6 and 17 or nil, 1439) end
local g = { id = "trace-v", race = "Dwarf", classe = "SHAMAN", faction = "Alliance", minLevel = 1, maxLevel = 17, steps = steps }
local l = {}
for _, c in ipairs(TT.Parties.Chapitres(g)) do l[#l + 1] = c.nom .. "=" .. (c.propreRace and "race" or "faction") end
-- sous-zone relevée en jeu : elle donne son nom à la vallée
for _, st in ipairs(steps) do if st.at and st.map == 1426 and st.at[2] > 60 then st.sz = "Val de Frigères" end end
local nom = TT.Parties.Chapitres(g)[1].nom
return table.concat(l, "|") .. "#" .. nom`);
    const [chapitres, nom] = r.split("#");
    expect(chapitres.split("|")).toEqual([
      "1-6 Vallée des Frigères=race",
      "6-12 Dun Morogh=race",
      "12-13 Marche de l'Ouest=faction",
      "13-15 Loch Modan=faction",
      "15-17 Sombrivage=faction",
    ]);
    expect(nom).toBe("1-6 Val de Frigères");
  });
  it("ne garde des étapes de la fenêtre du guide que ce que TaverneTrace a vu se produire", () => {
    const r = executer(JEU, ADDON, `
local g = { id = "trace-n", race = "Human", classe = "HUNTER", faction = "Alliance", minLevel = 1, maxLevel = 5, steps = {
  { accept = { 1 }, map = 1429 },                                   -- 1 vue par TaverneTrace
  { accept = { 1 }, map = 1429, source = "rxp" },                   -- 2 prise deux fois
  { complete = { 2 }, map = 1429, source = "rxp" },                 -- 3 objectif d'une quête absente du journal
  { complete = { 1 }, map = 1429, source = "rxp" },                 -- 4 objectif d'une quête prise : gardé
  { turnin = { 3 }, map = 1429, source = "rxp" },                   -- 5 rendue sans avoir été vue
  { text = "Acheter des flèches", map = 1438, source = "rxp" },     -- 6 achat vu dans la fenêtre, autre continent
  { turnin = { 1 }, map = 1429 },                                   -- 7
  { turnin = { 1 }, map = 1429, source = "rxp" },                   -- 8 déjà rendue
  { level = 5 },                                                    -- 9
  { complete = { 4 }, map = 1429 },                                 -- 10 objectif vu, quête prise avant la route
} }
local n = TT.Parties.Nettoyer(g)
local l = {}
for _, st in ipairs(n.steps) do l[#l + 1] = tostring(st._orig) end
return table.concat(l, ",") .. "#" .. n.nettoyage .. "#" .. #g.steps .. "#" .. tostring(g.steps[2].accept[1])`);
    // étapes gardées (rang d'origine), étapes retirées, route enregistrée intacte
    expect(r).toBe("1,4,7,9,10#5#10#1");
  });

  it("reprend dans un chapitre ouvert une quête commencée dans un chapitre réservé, ou la retire", () => {
    const r = executer(JEU, ADDON, `
local function e(t) return t end
local guides = {
  { racesFixees = { "Dwarf", "Gnome" }, steps = {
    { accept = { 10 }, map = 1436 },                 -- commencée dans la Marche de l'Ouest (chapitre réservé)
    { accept = { 20 }, map = 1432 },                 -- commencée au Loch Modan
    { accept = { 30 }, map = 1433 }, { turnin = { 30 }, map = 1433 },   -- préalable rendu aux Carmines
  } },
  { racesFixees = { "Human", "Dwarf", "Gnome" }, steps = {
    { complete = { 10 }, map = 1436 }, { turnin = { 10 }, map = 1436 },  -- même zone : reprise
    { turnin = { 20 }, map = 1453 },                                     -- autre zone : retirée
    { accept = { 31 }, map = 1433 }, { turnin = { 31 }, map = 1433 },    -- demande 30 : préalable repris
  } },
}
local W = { [31] = { 10, 9, 0, 0, {}, { 30 } } }
local reprises, retirees = TT.Parties.ReprendreOrphelines(guides, "Human", W)
local l = {}
for _, st in ipairs(guides[2].steps) do
  local t = {}
  for _, k in ipairs({ "accept", "complete", "turnin" }) do if st[k] then t[#t + 1] = k:sub(1, 1) .. st[k][1] end end
  l[#l + 1] = table.concat(t, "+")
end
return table.concat(l, " ") .. "#" .. reprises .. "#" .. retirees`);
    expect(r).toBe("a10 c10 t10 a30 t30 a31 t31#2#1");
  });
});
