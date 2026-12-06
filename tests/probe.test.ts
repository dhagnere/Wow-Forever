import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it, vi } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";
import { corrigerGuide, guideDepuisRoute, lireRouteTrace, porteeConseillee, sourceRoute, texteCorrectif, verifierGuide, versParcoursReleves, comparerAvecPublie, lireChaineTrace } from "@/lib/probe";

vi.mock("server-only", () => ({}));

// Route de TaverneTrace (/trace site) fabriquée à la main : un orc chasseur dans la vallée des Épreuves (Durotar, carte 1411).
function route(etapes: string[], opts: { tronquer?: boolean; entete?: string; extra?: string[] } = {}): string {
  const tout = ["TTG1", "v|1.6.0", opts.entete ?? "r|trace-durotar-1|Orc|HUNTER|Horde|1|2|1796000000|Durotar · niv. 1-2 · Chasseur",
    ...(opts.extra ?? []), "q|4641|Votre place en ce monde", ...etapes];
  tout.push(`fin|${tout.length + 1}`);
  const texte = tout.join("\n");
  return opts.tronquer ? texte.slice(0, Math.floor(texte.length / 2)) : texte;
}

const SEANCE = [
  "e|1|prendre|4641|1411|43.6|68.9|",
  "e|2|rendre|4641|1411|43.6|68.9|",
  "e|3|prendre|788|1411|43.6|68.9|",
  "e|4|faire|788|1411|45.0|64.0|1",
  "e|5|niveau|2|||",
  "e|6|rendre|788|1411|43.6|68.9|",
];

describe("lecture de la route de TaverneTrace (/trace site)", () => {
  it("lit l'en-tête, les quêtes et les étapes", () => {
    const r = lireRouteTrace(route(SEANCE));
    expect(r).toMatchObject({ route: "trace-durotar-1", raceFichier: "Orc", classeFichier: "HUNTER", faction: "Horde", niveaux: [1, 2] });
    expect(r.quetes.get(4641)).toBe("Votre place en ce monde");
    expect(r.etapes).toHaveLength(SEANCE.length);
    expect(r.etapes[3]).toEqual({ n: 4, action: "faire", id: 788, carte: 1411, x: 45, y: 64 });
  });

  it("accepte les fins de ligne Windows", () => {
    const r = lireRouteTrace(route(SEANCE).replace(/\n/g, "\r\n"));
    expect(r.etapes).toHaveLength(SEANCE.length);
  });

  it("refuse une route coupée au collage, un autre texte, une étape illisible", () => {
    expect(() => lireRouteTrace(route(SEANCE, { tronquer: true }))).toThrow(/incomplète/);
    expect(() => lireRouteTrace("EP1:abcd")).toThrow(/TTG1/);
    expect(() => lireRouteTrace("")).toThrow(/Aucune route/);
    expect(() => lireRouteTrace(route(["e|1|danser|4641|1411|1|1|"]))).toThrow(/illisible/);
    expect(() => lireRouteTrace(route(SEANCE, { entete: "r||Orc|HUNTER|Horde|1|2||x" }))).toThrow(/identifiant/);
  });
});

describe("conversion en guide et vérification", () => {
  const g = guideDepuisRoute(lireRouteTrace(route(SEANCE)));

  it("donne la race, la classe, la partie et les étapes de la zone dans l'ordre joué", () => {
    expect(g).toMatchObject({ race: "orc", classe: "chasseur", faction: "horde", partie: "depart", route: "trace-durotar-1" });
    expect(g.zones).toEqual([{ lieu: "durotar", etapes: ["prendre:4641", "rendre:4641", "prendre:788", "faire:788", "rendre:788"] }]);
    expect(g.niveaux).toEqual([1, 2]);
    expect(g.inconnues).toEqual([]);
  });

  it("vérifie que l'ordre reste jouable pour toutes les classes de la race", () => {
    expect(porteeConseillee(g)).toBe("race");
    const v = verifierGuide(g, "race");
    expect(v.problemes).toEqual([]);
    expect(v.ok).toBe(true);
    expect(v.pages.length).toBeGreaterThan(1);
    expect(v.pages.every((p) => p.race === "orc")).toBe(true);
    expect(v.reconnues).toBe(5);
  });

  it("une étape avant toute carte connue (capitale) rejoint la première zone relevée", () => {
    const g2 = guideDepuisRoute(lireRouteTrace(route(["e|1|prendre|4641|||", "e|2|rendre|4641|1411|43.6|68.9|"])));
    expect(g2.zones).toEqual([{ lieu: "durotar", etapes: ["prendre:4641", "rendre:4641"] }]);
  });

  it("refuse un ordre où une quête se rend avant d'être prise", () => {
    const mauvais = guideDepuisRoute(lireRouteTrace(route(["e|1|rendre|788|1411|40|60|", "e|2|prendre|788|1411|40|60|"])));
    const v = verifierGuide(mauvais, "race");
    expect(v.ok).toBe(false);
    expect(v.problemes.join(" ")).toMatch(/se rendrait avant d'être prise/);
  });

  it("propose des correctifs : la quête fautive sort du parcours relevé, le reste de l'ordre joué est gardé", () => {
    const mauvais = guideDepuisRoute(lireRouteTrace(route([
      "e|1|prendre|4641|1411|40|60|", "e|2|rendre|4641|1411|40|60|", "e|3|rendre|788|1411|40|60|", "e|4|prendre|788|1411|40|60|",
    ])));
    const avant = verifierGuide(mauvais, "race");
    expect(avant.ok).toBe(false);
    expect(avant.defauts?.some((d) => d.id === 788 && d.lieu === "durotar")).toBe(true);
    const c = corrigerGuide(mauvais, "race");
    expect(c.correctifs).toEqual([expect.objectContaining({ lieu: "durotar", id: 788, etapes: ["rendre:788", "prendre:788"] })]);
    expect(c.guide.zones).toEqual([{ lieu: "durotar", etapes: ["prendre:4641", "rendre:4641"] }]);
    expect(c.verification.ok).toBe(true);
    expect(texteCorrectif(c.correctifs[0])).toMatch(/Durotar : « .+ » \(se rendrait avant d'être prise[^)]*\) retirée du parcours relevé \(2 étapes\)/);
    expect(mauvais.zones[0].etapes).toHaveLength(4); // l'original n'est pas modifié
  });

  it("ne propose rien quand le problème ne tient pas à une quête", () => {
    const sansQuete = guideDepuisRoute(lireRouteTrace(route(["e|1|niveau|2|1411|40|60"])));
    const c = corrigerGuide(sansQuete, "race");
    expect(c.correctifs).toEqual([]);
    expect(c.verification.ok).toBe(false);
  });

  it("étend une partie commune à toute la faction", () => {
    const releves = versParcoursReleves(g, "faction", "essai");
    expect(new Set(releves.map((r) => r.race))).toEqual(new Set(["orc", "mort-vivant", "tauren", "troll", "skyborne-horde"]));
    expect(releves.every((r) => r.classe === null)).toBe(true);
  });

  it("signale les quêtes que le guide ne connaît pas", () => {
    const g3 = guideDepuisRoute(lireRouteTrace(route(["e|1|prendre|99999|1411|40|60|"], { extra: ["q|99999|Une quête de Forever"] })));
    expect(g3.inconnues).toEqual([{ id: 99999, titre: "Une quête de Forever", lieu: "durotar" }]);
  });

  it("publie la route sous le nom de TaverneTrace, sans autre mention", () => {
    expect(sourceRoute(g, 3)).toBe("TaverneTrace, Durotar · niv. 1-2 · Chasseur, route n° 3");
  });
});

describe("de bout en bout : la route produite par TaverneTrace se lit sur le site", () => {
  it("TexteSite d'une route enregistrée donne un guide", () => {
    const L = lauxlib.luaL_newstate();
    lualib.luaL_openlibs(L);
    const core = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
    const morceaux = [
      // le strict nécessaire de WoW pour charger Core.lua, puis une route enregistrée telle que la garde la sauvegarde
      `local function objet() return setmetatable({}, { __index = function(_, k)
          if type(k) == "string" and k:match("^[A-Z]") then return function() end end end }) end
       CreateFrame = function() return objet() end
       SlashCmdList = {} ; C_Timer = { After = function() end } ; hooksecurefunc = function() end
       unpack = table.unpack ; time = os.time ; date = os.date`,
      `local TT = {} ; assert(load(${JSON.stringify(core)}, "Core.lua", "t", _ENV))("TaverneTrace", TT)
       TT.db = { routes = {}, journaux = {} }
       local g = { id = "trace-durotar-1796000000", name = "Durotar · niv. 1-2 · Chasseur", race = "Orc", classe = "HUNTER",
         faction = "Horde", minLevel = 1, maxLevel = 2, debut = 1796000000, prive = "rxp",
         quests = { [4641] = "Votre place en ce monde", [788] = "Nettoyer la vallée" },
         steps = {
           { accept = { 4641 }, map = 1411, at = { 43.6, 68.9 }, npc = "Kaltunk" },
           { turnin = { 4641 }, accept = { 788 }, map = 1411, at = { 42.1, 68.3 } },
           { complete = { 788 }, obj = 1, map = 1411, at = { 45.0, 64.0 } },
           { map = 1411, at = { 44, 60 }, text = "Sortez de la grotte", source = "rxp" },
           { level = 2 },
           { turnin = { 788 }, map = 1411, at = { 42.1, 68.3 } },
         } }
       return TT:TexteSite(g)`,
    ];
    for (const m of morceaux) {
      if (lauxlib.luaL_dostring(L, to_luastring(m)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
    }
    const texte = lua.lua_tojsstring(L, -1) as string;
    expect(texte.startsWith("TTG1\n")).toBe(true);
    const r = lireRouteTrace(texte);
    expect(texte).not.toMatch(/RestedXP|RXP|\nc\|/);
    const g = guideDepuisRoute(r);
    expect(g).toMatchObject({ race: "orc", classe: "chasseur", partie: "depart", niveaux: [1, 2] });
    expect(g.zones).toEqual([{ lieu: "durotar", etapes: ["prendre:4641", "rendre:4641", "prendre:788", "faire:788", "rendre:788"] }]);
    expect(verifierGuide(g, "race").ok).toBe(true);
  });
});

describe("comparaison avec l'ordre publié", () => {
  it("met côte à côte, zone par zone, l'ordre publié et l'ordre avec la route", () => {
    const g = guideDepuisRoute(lireRouteTrace(route(SEANCE)));
    const zones = comparerAvecPublie(g, "race");
    expect(zones.map((z) => z.lieu)).toEqual(["durotar"]);
    const z = zones[0];
    expect(z.apres.length).toBe(z.total);
    // la route passe en tête de la zone, dans l'ordre joué
    expect(z.apres.slice(0, 2).map((e) => e.cle)).toEqual(["prendre:4641", "rendre:4641"]);
    expect(z.deplacees).toBe(z.apres.filter((e) => e.avant !== e.apres).length);
    for (const e of z.apres) expect(e.apres).toBe(z.apres.indexOf(e) + 1);
  });
});

describe("chaîne de routes collée d'un coup (départ, puis suites)", () => {
  const depart = route(SEANCE.slice(0, 4), { entete: "r|trace-a|Orc|HUNTER|Horde|1|2|1796000000|Orc Chasseur · Durotar · 1-2 · départ" });
  const suite = route(["e|1|rendre|788|1411|43.6|68.9|"], { entete: "r|trace-b|Orc|HUNTER|Horde|2|3|1796003600|Orc Chasseur · Durotar · 2-3 · suite" });

  it("assemble les routes dans l'ordre joué, même collées dans le désordre", () => {
    const r = lireChaineTrace(`${suite}\n${depart}`);
    expect(r.route).toBe("trace-a+trace-b");
    expect(r.nom).toBe("Orc Chasseur · chaîne de 2 routes · 1-3");
    expect(r.niveaux).toEqual([1, 3]);
    expect(r.etapes.map((e) => `${e.n}:${e.action}:${e.id}`)).toEqual(["1:prendre:4641", "2:rendre:4641", "3:prendre:788", "4:faire:788", "5:rendre:788"]);
    expect(r.morceaux?.map((m) => m.route)).toEqual(["trace-a", "trace-b"]);
  });

  it("vérifie le parcours entier : une quête prise dans une route et rendue dans la suivante passe", () => {
    const g = guideDepuisRoute(lireChaineTrace(`${depart}\n${suite}`));
    expect(g.zones).toEqual([{ lieu: "durotar", etapes: ["prendre:4641", "rendre:4641", "prendre:788", "faire:788", "rendre:788"] }]);
    expect(g.morceaux).toHaveLength(2);
    expect(verifierGuide(g, "race").ok).toBe(true);
  });

  it("une seule route se lit comme avant ; deux personnages différents sont refusés", () => {
    expect(lireChaineTrace(route(SEANCE)).morceaux).toBeUndefined();
    const autre = route(SEANCE, { entete: "r|trace-c|Troll|MAGE|Horde|1|2|1796000000|Troll Mage · Durotar · 1-2 · départ" });
    expect(() => lireChaineTrace(`${depart}\n${autre}`)).toThrow(/pas du même personnage/);
    expect(() => lireChaineTrace(`${depart}\n${route(SEANCE, { tronquer: true })}`)).toThrow(/Route 2 sur 2/);
  });
});

describe("de bout en bout : la chaîne exportée par TaverneTrace se lit sur le site", () => {
  it("ChaineDe remonte au départ et suit les suites ; le site assemble les blocs", () => {
    const L = lauxlib.luaL_newstate();
    lualib.luaL_openlibs(L);
    const core = readFileSync(path.join(process.cwd(), "addon/TaverneTrace/Core.lua"), "utf8");
    const morceaux = [
      `local function objet() return setmetatable({}, { __index = function(_, k)
          if type(k) == "string" and k:match("^[A-Z]") then return function() end end end }) end
       CreateFrame = function() return objet() end
       SlashCmdList = {} ; C_Timer = { After = function() end } ; hooksecurefunc = function() end
       unpack = table.unpack ; time = os.time ; date = os.date`,
      `local TT = {} ; assert(load(${JSON.stringify(core)}, "Core.lua", "t", _ENV))("TaverneTrace", TT)
       TT.db = { routes = {}, journaux = {} } ; TT.RegisterGuide = function() end ; TT.Print = function() end
       local function R(id, debut, a, b, steps) return { id = id, name = id, race = "Orc", classe = "HUNTER", faction = "Horde",
         minLevel = a, maxLevel = b, debut = debut, quests = { [4641] = "Votre place en ce monde", [788] = "Nettoyer la vallée" }, steps = steps } end
       TT.db.routes.a = R("a", 1796000000, 1, 2, {
         { accept = { 4641 }, map = 1411, at = { 43.6, 68.9 } }, { turnin = { 4641 }, accept = { 788 }, map = 1411, at = { 42.1, 68.3 } },
         { complete = { 788 }, obj = 1, map = 1411, at = { 45.0, 64.0 } } })
       TT.db.routes.b = R("b", 1796003600, 2, 3, { { turnin = { 788 }, map = 1411, at = { 42.1, 68.3 } } })
       TT:Chainer()
       local blocs = {}
       for _, g in ipairs(TT:ChaineDe(TT.db.routes.b)) do blocs[#blocs + 1] = TT:TexteSite(g) end
       return table.concat(blocs, "\\n")`,
    ];
    for (const m of morceaux) {
      if (lauxlib.luaL_dostring(L, to_luastring(m)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
    }
    const g = guideDepuisRoute(lireChaineTrace(lua.lua_tojsstring(L, -1) as string));
    expect(g.morceaux?.map((m) => m.route)).toEqual(["a", "b"]);
    expect(g.zones).toEqual([{ lieu: "durotar", etapes: ["prendre:4641", "rendre:4641", "prendre:788", "faire:788", "rendre:788"] }]);
    expect(verifierGuide(g, "race").ok).toBe(true);
  });
});
