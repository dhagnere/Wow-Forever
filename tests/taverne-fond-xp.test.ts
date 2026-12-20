import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneTrace 1.11.0 et TaverneRoutes 1.7.0 (20/12/2026) : étapes de fond, niveau précis et étapes d'expérience,
// avance ou retard sur la route, flèche du fantôme.

const lire = (f: string) => readFileSync(path.join(process.cwd(), f), "utf8");
const journal = lire("addon/TaverneTrace/Journal.lua");
const blocTrace = journal.slice(journal.indexOf("TT.FOND_MIN_ETAPES"), journal.indexOf("--- Une fois : étapes de fond"));
const guidance = lire("addon/TaverneRoutes/Guidance.lua");
const blocRoutes = guidance.slice(guidance.indexOf("PK.FOND_PORTEE"), guidance.indexOf("function PK:ConseilNiveau"));
const guide = lire("addon/TaverneRoutes/Guide.lua");
const blocNiveau = guide.slice(guide.indexOf("function PK.NiveauTexte"), guide.indexOf("-- Renvoie true si toutes"));
const mort = lire("addon/TaverneRoutes/DeathSkip.lua");
const blocMort = mort.slice(mort.indexOf("PK.RACCOURCI_DELAI"), mort.indexOf("-- Position du corps"));

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const TRACE = `TT = {}\n${blocTrace}\n`;
const ROUTES = `PK = {}
L = function(s) return s end
LF = function(f, ...) return string.format(f, ...) end
${blocNiveau}
${blocRoutes}
${blocMort}
`;

// Route : la quête 10 (plumes de harpie, objectif 1) commence à 1000 et finit à 1600, pendant les quêtes 20 et 30
const ETAPES = `{
  { accept = { 10 }, t = 900 },
  { accept = { 20, 30 }, t = 950 },
  { complete = { 20 }, obj = 1, t = 1200 },
  { turnin = { 20 }, t = 1300 },
  { accept = { 40 }, t = 1350, source = "rxp" },
  { complete = { 30 }, obj = 1, t = 1500 },
  { complete = { 10 }, obj = 1, t = 1600 },
  { turnin = { 10, 30 }, t = 1700 },
}`;

describe("TaverneTrace : étapes de fond", () => {
  it("marque un objectif commencé avant deux étapes d'autres quêtes", () => {
    const r = executer(`${TRACE}
local s = ${ETAPES}
return tostring(TT.FondDepuis(s, 10, 1000, 1600)) .. " " .. tostring(TT.FondDepuis(s, 10, 1350, 1600))
  .. " " .. tostring(TT.FondDepuis(s, 10, 1600, 1000))`);
    // une seule étape (1500) après 1350 : pas de fond ; les prises de quête ne comptent pas
    expect(r).toBe("1000 nil nil");
  });

  it("retrouve le début dans les journaux de séance et marque la route", () => {
    const r = executer(`${TRACE}
local s = ${ETAPES}
local idx = TT.DebutsObjectifs({
  { debut = 800, entrees = {
    { e = "debut-objectif", q = 10, o = 1, t = 200 },
    { e = "objectif", q = 10, o = 1, t = 250 },
    { e = "debut-objectif", q = 20, o = 1, t = 350 },
  } },
})
local n = TT.MarquerFond(s, idx)
return n .. " " .. tostring(s[7].fondDepuis) .. " " .. tostring(s[3].fondDepuis) .. " " .. table.concat(idx[10][1], ",")`);
    expect(r).toBe("1 1000 nil 1000");
  });
});

describe("TaverneTrace : niveau précis et étapes d'expérience", () => {
  it("suit le niveau d'une séance d'après l'expérience gagnée", () => {
    const r = executer(`${TRACE}
local pts = TT.NiveauxJournal({ debut = 0, entrees = {
  { e = "xp", n = 300, t = 10 },
  { e = "xp", n = 600, t = 20 },
  { e = "niveau", n = 3, t = 21 },
  { e = "xp", n = 700, t = 30 },
} })
local function g(v) return string.format("%g", v) end
return g(TT.NiveauA(pts, 15)) .. " " .. g(TT.NiveauA(pts, 25)) .. " " .. g(TT.NiveauA(pts, 40)) .. " " .. tostring(TT.NiveauA(pts, 5))`);
    // niveau 2 (900 points) : 0 au départ ; 300/900 ; puis niveau 3 (1400 points) : 700/1400
    expect(r).toBe("2.33 3 3.5 nil");
  });

  it("repère une suite de monstres tués hors quête, au même endroit", () => {
    const entrees: string[] = [];
    for (let i = 0; i < 10; i++) {
      entrees.push(`{ e = "xp", n = 60, nom = "${i % 3 === 0 ? "Sanglier" : "Loup"}", m = 1429, x = ${40 + (i % 3)}, y = 50, t = ${100 + i * 15} }`);
    }
    // un monstre lié à une quête (objectif juste après) n'est pas du farm
    entrees.push(`{ e = "xp", n = 60, nom = "Kobold", m = 1429, x = 41, y = 50, t = 260 }`);
    entrees.push(`{ e = "objectif", q = 7, o = 1, pnjnom = "Kobold", t = 262 }`);
    const r = executer(`${TRACE}
local f = TT.Farms({ debut = 1000, entrees = { ${entrees.join(",\n")} } }, nil, 5)
local s = TT.EtapeFarm(f[1], 5.42)
return #f .. " " .. f[1].monstres .. " " .. f[1].xp .. " " .. f[1].t .. " " .. table.concat(f[1].noms, "+") .. " | " .. s.xp .. " " .. s.text`);
    expect(r).toBe("1 10 600 1235 Loup+Sanglier | 5.4 Monte au niveau 5,4 ici en tuant : Loup, Sanglier (10 monstres)");
  });

  it("ne fait pas d'étape pour quelques monstres en passant", () => {
    const r = executer(`${TRACE}
local f = TT.Farms({ debut = 0, entrees = {
  { e = "xp", n = 60, nom = "Loup", m = 1429, x = 40, y = 50, t = 10 },
  { e = "xp", n = 60, nom = "Loup", m = 1429, x = 40, y = 50, t = 30 },
  { e = "prendre", q = 5, t = 40 },
  { e = "xp", n = 60, nom = "Loup", m = 1429, x = 40, y = 50, t = 50 },
} }, nil, 5)
return tostring(#f)`);
    expect(r).toBe("0");
  });

  it("complète une route déjà enregistrée : niveaux et étape d'expérience à son heure", () => {
    const r = executer(`${TRACE}
local steps = { { accept = { 1 }, t = 100 }, { turnin = { 1 }, t = 500 }, { accept = { 2 }, t = 900 } }
local seances = { { debut = 50, fin = 1000, points = { { 60, 4.2 }, { 450, 4.6 }, { 800, 5.1 } } } }
local farms = { { t = 700, debut = 550, xp = 900, monstres = 12, map = 1429, x = 40, y = 50, noms = { "Loup" }, nv = 4.95 } }
local a, b = TT.CompleterRoute(steps, seances, farms)
local a2, b2 = TT.CompleterRoute(steps, seances, farms)
return a .. " " .. b .. " " .. #steps .. " " .. tostring(steps[3].xp) .. " " .. steps[2].nv .. " " .. steps[4].nv .. " " .. b2`);
    expect(r).toBe("3 1 4 4.9 4.6 5.1 0");
  });
});

describe("TaverneRoutes : étapes de fond", () => {
  it("affiche les objectifs commencés avant l'étape en cours", () => {
    const r = executer(`${ROUTES}
local s = {
  { accept = { 10 }, t = 900 },
  { complete = { 20 }, obj = 1, t = 1200 },
  { adapte = true },
  { complete = { 30 }, obj = 1, t = 1500, fondDepuis = 1400 },
  { complete = { 10 }, obj = 1, t = 1600, fondDepuis = 1000 },
  { complete = { 50 }, obj = 2, t = 1700, fondDepuis = 1100 },
}
local function actif(st, q) return q ~= 50 end
local a = PK.EtapesDeFond(s, 2, actif)
local b = PK.EtapesDeFond(s, 3, actif)
local c = PK.EtapesDeFond(s, 1, actif)
local function l(x) local o = {} for _, f in ipairs(x) do o[#o + 1] = f.q .. "@" .. f.k end return table.concat(o, ",") end
return l(a) .. " | " .. l(b) .. " | " .. l(c)`);
    // étape 2 (1200) : la quête 10 a commencé à 1000 ; la 30 commence plus tard ; la 50 est finie
    expect(r).toBe("10@5 | 10@5 | ");
  });
});

describe("TaverneRoutes : niveau et expérience", () => {
  it("écrit les niveaux, les niveaux gris et l'expérience qui manque", () => {
    const r = executer(`${ROUTES}
return PK.NiveauTexte(12) .. " " .. PK.NiveauTexte(12.53) .. " " .. PK.NiveauGris(5) .. " " .. PK.NiveauGris(20)
  .. " " .. PK.NiveauGris(45) .. " " .. PK.XPManquante(2.5, 3.5) .. " " .. PK.XPManquante(5, 4)`);
    // 0,5 × 900 + 0,5 × 1400
    expect(r).toBe("12 12,5 0 13 35 1150 0");
  });

  it("dit le retard ou l'avance sur la route", () => {
    const r = executer(`${ROUTES}
local a = PK.TexteEcart(11.3, 12.1)
local b = PK.TexteEcart(12, 12.3)
local c, genre = PK.TexteEcart(14.2, 12.5, { nom = "14-15 Marche de l'Ouest", niveau = 14 })
return a .. " || " .. tostring(b) .. " || " .. c .. " " .. genre`);
    expect(r).toBe(
      "Retard sur la route : niveau 12,1 ici quand elle a été jouée, tu es 11,3. Tue ce qui croise ton chemin ; une quête difficile peut attendre. || nil || " +
        "Avance sur la route : tu es 14,2, elle était à 12,5 ici. Les quêtes grises sont facultatives. Le chapitre « 14-15 Marche de l'Ouest » commence au niveau 14 : /tr chapitre pour y passer. xp",
    );
  });

  it("prend le niveau de la dernière étape qui en a un", () => {
    const r = executer(`${ROUTES}
local s = { { nv = 3.2 }, { nv = 3.6 }, {}, {} }
return tostring(PK.NiveauPrevu(s, 4)) .. " " .. tostring(PK.NiveauPrevu({ {} }, 1))`);
    expect(r).toBe("3.6 nil");
  });
});

describe("TaverneRoutes : flèche du fantôme", () => {
  it("mène au corps, ou à l'ange le plus proche après un raccourci par la mort", () => {
    const r = executer(`${ROUTES}
local corps = { map = 1429, x = 40, y = 60 }
local anges = { { map = 1429, x = 80, y = 70 }, { map = 1429, x = 30, y = 50 }, { map = 1426, x = 31, y = 50 } }
local joueur = { map = 1429, x = 32, y = 52 }
local a = PK.CibleFantome(false, corps, anges, joueur)
local b = PK.CibleFantome(true, corps, anges, joueur)
local c = PK.CibleFantome(true, corps, {}, joueur)
local d = PK.CibleFantome(false, nil, anges, joueur)
return a.fantome .. a.x .. " " .. b.fantome .. b.x .. " " .. c.fantome .. " " .. tostring(d)`);
    expect(r).toBe("corps40 ange30 corps nil");
  });
});
