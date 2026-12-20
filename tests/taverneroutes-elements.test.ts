import { readFileSync } from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";
// @ts-expect-error fengari n'a pas de types
import { lauxlib, lua, lualib, to_luastring } from "fengari";

// TaverneRoutes 1.9.0 (20/12/2026) : moteur « une ligne, une vérification ». IsStepDone passe par la liste des
// éléments ; ce test le compare, sur des milliers de cas tirés au hasard, à l'ancienne fonction (1.8.0, recopiée ici).

const guide = readFileSync(path.join(process.cwd(), "addon/TaverneRoutes/Guide.lua"), "utf8");
const bloc = guide.slice(guide.indexOf("PK.Elements = {}"), guide.indexOf("--- /tr etape"));

const ANCIEN = `
local function hasConditions(step)
    return step.accept or step.complete or step.turnin or step.level or step.bind
end
function ANCIEN(self, step, index)
    if self.char.skipped[index] then return true end
    if step.xp then return self:NiveauJoueur() >= step.xp end
    if not self:IsOwnStep(step) and self:IsCompanionStep(step) then
        return self:CompanionPassed(step, index)
    end
    if step.teleport then
        if self.SautInutile and self:SautInutile(index) then return true end
        return self.TeleportFaite and self:TeleportFaite(step) or false
    end
    if self.RetourInutile and self:RetourInutile(step, index) then return true end
    if step.achat == "hv" then return self.AchatHVFait and self:AchatHVFait(step) or false end
    if step.achat and self.AchatInutile and self:AchatInutile(step) then return true end
    if step.manual then
        return self.TrainerStepDone and self:TrainerStepDone(step) or false
    end
    if not hasConditions(step) then
        if step.deathskip and self.DeathSkipStepObsolete and self:DeathSkipStepObsolete(step) then return true end
        if step.at then return self.char.reached[index] == true end
        return false
    end
    local function skippable(q) return step.optional and not self:IsInLog(q) and not self:IsTurnedIn(q) end
    for _, q in ipairs(step.accept or {}) do if not self:IsAccepted(q) then return false end end
    for _, q in ipairs(step.complete or {}) do
        local fait = step.obj and self:IsObjectiveDone(q, step.obj) or self:IsObjectivesDone(q)
        if not fait and not skippable(q) then return false end
    end
    for _, q in ipairs(step.turnin or {}) do
        if not self:IsTurnedIn(q) and not skippable(q) then return false end
    end
    if step.level and UnitLevel("player") < step.level then return false end
    if step.bind and not self:IsBound(step) then return false end
    return true
end
`;

function executer(code: string): string {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  if (lauxlib.luaL_dostring(L, to_luastring(code)) !== lua.LUA_OK) throw new Error(lua.lua_tojsstring(L, -1));
  return lua.lua_tojsstring(L, -1) ?? "";
}

const MONDE = `
PK = {}
L = function(s) return s end
LF = function(f, ...) return string.format(f, ...) end
NIVEAU = 10
UnitLevel = function() return NIVEAU end
${bloc}
${ANCIEN}
math.randomseed(20122026)
local function pile() return math.random() < 0.5 end
local function q() return math.random(1, 4) end
local ecarts, n = {}, 0
for essai = 1, 6000 do
    local E = { pris = {}, rendu = {}, obj = {}, objs = {}, journal = {} }
    for i = 1, 4 do E.pris[i], E.rendu[i], E.obj[i], E.objs[i], E.journal[i] = pile(), pile(), pile(), pile(), pile() end
    local monde = {
        char = { skipped = { [3] = math.random() < 0.1 or nil }, reached = { [3] = pile() or nil } },
        NiveauJoueur = function() return 10.4 end,
        IsOwnStep = function() return math.random() < 0.85 end,
        IsCompanionStep = function() return pile() and {} or nil end,
        CompanionPassed = function() return pile() end,
        IsAccepted = function(_, x) return E.pris[x] end,
        IsTurnedIn = function(_, x) return E.rendu[x] end,
        IsInLog = function(_, x) return E.journal[x] end,
        IsObjectiveDone = function(_, x) return E.obj[x] end,
        IsObjectivesDone = function(_, x) return E.objs[x] end,
        IsBound = function() return pile() end,
    }
    -- fonctions venues d'autres fichiers : présentes ou non, fixées pour l'essai
    local f = {}
    for _, nom in ipairs({ "SautInutile", "TeleportFaite", "RetourInutile", "AchatHVFait", "AchatInutile", "TrainerStepDone", "DeathSkipStepObsolete" }) do
        if pile() then local r = pile() f[nom] = function() return r end end
    end
    for nom, fn in pairs(f) do monde[nom] = fn end
    PK.RetourInutile, PK.AchatInutile, PK.DeathSkipStepObsolete = f.RetourInutile, f.AchatInutile, f.DeathSkipStepObsolete
    -- réponses fixes pour l'essai (les deux fonctions doivent voir le même monde)
    local fixes = {}
    for _, nom in ipairs({ "IsOwnStep", "IsCompanionStep", "CompanionPassed", "IsBound" }) do
        local r = monde[nom](monde)
        fixes[nom] = function() return r end
    end
    for nom, fn in pairs(fixes) do monde[nom] = fn end
    local step = {}
    if math.random() < 0.15 then step.xp = pile() and 10.2 or 10.8 end
    if math.random() < 0.1 then step.teleport = "T" end
    if math.random() < 0.15 then step.achat = pile() and "hv" or "composant" end
    if math.random() < 0.1 then step.manual = true end
    if math.random() < 0.3 then step.accept = { q(), q() } end
    if math.random() < 0.3 then step.complete = { q() }; if pile() then step.obj = 1 end end
    if math.random() < 0.3 then step.turnin = { q() } end
    if math.random() < 0.1 then step.level = pile() and 9 or 11 end
    if math.random() < 0.1 then step.bind = { "x" } end
    if math.random() < 0.1 then step.deathskip = 1200 end
    if math.random() < 0.3 then step.at = { 50, 50 } end
    if math.random() < 0.2 then step.optional = true end
    local a = ANCIEN(monde, step, 3) and true or false
    local b = monde.char.skipped[3] and true or (PK.EtatEtape(PK.Elements, monde, step, 3))
    n = n + 1
    if a ~= b then ecarts[#ecarts + 1] = essai end
end
return n .. " " .. #ecarts`;

describe("TaverneRoutes : moteur des éléments", () => {
  it("décide de chaque étape exactement comme l'ancien IsStepDone", () => {
    expect(executer(MONDE)).toBe("6000 0");
  });

  it("dit quel élément a tranché", () => {
    const r = executer(`
PK = {}
L = function(s) return s end
LF = function(f, ...) return string.format(f, ...) end
UnitLevel = function() return 5 end
${bloc}
local m = { char = { reached = {} }, IsOwnStep = function() return true end, IsCompanionStep = function() return nil end,
  IsAccepted = function() return true end, IsTurnedIn = function() return false end, IsInLog = function() return true end,
  NiveauJoueur = function() return 5.5 end }
local function e(step) local f, qui = PK.EtatEtape(PK.Elements, m, step, 1) return tostring(f) .. ":" .. qui end
return table.concat({ e({ accept = { 1 }, turnin = { 2 } }), e({ accept = { 1 } }), e({ xp = 5.4 }), e({ at = { 1, 2 } }), e({}) }, " ")`);
    expect(r).toBe("false:turnin true:conditions true:xp false:aller false:aucun");
  });
});
