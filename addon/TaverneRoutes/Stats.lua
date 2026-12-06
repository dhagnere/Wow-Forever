-- TaverneRoutes - Chrono des étapes, XP réelle des quêtes et prévision de niveau
local _, PK = ...
local L, LF = PK.L, PK.LF

-- XP nécessaire pour passer chaque niveau en Classic (valeurs de référence)
local XP_TO_LEVEL = {
    400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600,
    8800, 10100, 11400, 12900, 14400, 16000, 17700, 19400, 21300, 23200,
    25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400,
    50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700,
}

-- Réduction de l'XP de quête quand le joueur dépasse le niveau de la quête
local function levelFactor(playerLevel, questLevel)
    local diff = playerLevel - questLevel
    if diff <= 5 then return 1 end
    if diff == 6 then return 0.8 end
    if diff == 7 then return 0.6 end
    if diff == 8 then return 0.4 end
    if diff == 9 then return 0.2 end
    return 0.1
end
PK.QuestXPFactor = levelFactor

-- Estimation de l'XP pleine d'une quête : valeur observée si on l'a déjà rendue, sinon approximation
function PK:EstimateQuestXP(q)
    local seen = self.db.questXP and self.db.questXP[q]
    local ql = self.questLevel and self.questLevel[q] or UnitLevel("player")
    if seen and seen.xp and seen.xp > 0 then
        return seen.xp / levelFactor(seen.level or ql, ql), true
    end
    return math.max(100, 80 * ql - 100), false
end

PK:OnInit(function()
    PK.db.questXP = PK.db.questXP or {}
    PK.char.timings = PK.char.timings or {}
end)

-- XP réelle reçue à chaque rendu : sert à affiner les prévisions (partagé entre personnages)
PK:On("QUEST_TURNED_IN", function(_, questID, xp)
    if questID and xp and xp > 0 then
        PK.db.questXP[questID] = { xp = xp, level = UnitLevel("player") }
    end
end)

---------------------------------------------------------------------------
-- Chrono : temps et XP gagnée sur chaque étape
---------------------------------------------------------------------------
local current -- { key, start, xp }

local function sessionXP() return PK.xpSession and PK.xpSession.gained or 0 end

function PK:OnStepChanged(oldKey, newKey)
    local now = GetTime()
    if current and current.key == oldKey and oldKey then
        local g, i = oldKey:match("^(.+):(%w+)$")
        local list = self.char.timings
        list[#list + 1] = {
            g = g, i = tonumber(i) or i,
            sec = math.floor(now - current.start + 0.5),
            xp = sessionXP() - current.xp,
            lvl = UnitLevel("player"),
            t = time and time() or 0,
        }
        while #list > 3000 do table.remove(list, 1) end
    end
    current = newKey and { key = newKey, start = now, xp = sessionXP() } or nil
end

-- une étape en cours au moment de la déconnexion ne compte pas (la durée serait fausse)
PK:On("PLAYER_LOGOUT", function() current = nil end)

local function fmtTime(sec)
    if sec >= 3600 then return string.format("%dh%02d", sec / 3600, (sec % 3600) / 60) end
    if sec >= 60 then return LF("%d min", sec / 60) end
    return LF("%s s", sec)
end

function PK:PrintStats()
    local g = self.currentGuide
    if not g then return end
    local total, xp, rows = 0, 0, {}
    for _, r in ipairs(self.char.timings) do
        if r.g == g.id and r.sec < 3600 then -- plus d'une heure : probablement absent
            total = total + r.sec
            xp = xp + (r.xp or 0)
            rows[#rows + 1] = r
        end
    end
    if #rows == 0 then self:Print(L("Pas encore de temps enregistré pour ce guide.")); return end
    self:Print(LF("%s : %s sur %d étapes, %s XP (%s XP/h).", g.name and L(g.name) or g.id, fmtTime(total), #rows,
        xp, total > 0 and math.floor(xp / total * 3600) or 0))
    table.sort(rows, function(a, b) return a.sec > b.sec end)
    for k = 1, math.min(5, #rows) do
        local r = rows[k]
        local step = g.steps[r.i]
        local label = step and (step.text or step.npc) and L(step.text or step.npc) or "?"
        self:Print(LF("  étape %s : %s (%s XP) - %s", tostring(r.i), fmtTime(r.sec), r.xp or 0, label:sub(1, 50)))
    end
    self:Print(L("Fichier à m'envoyer : WTF\\Account\\<compte>\\<royaume>\\<personnage>\\SavedVariables\\TaverneRoutes.lua"))
end

---------------------------------------------------------------------------
-- Prévision : niveau atteint en fin de guide avec les seules quêtes
---------------------------------------------------------------------------
function PK:ForecastGuide()
    local g = self.currentGuide
    if not g or self.finished then return nil end
    local lvl, xp, max = UnitLevel("player"), UnitXP("player"), UnitXPMax("player")
    local target, counted = nil, {}
    for i = self.char.stepIndex, #g.steps do
        local step = g.steps[i]
        if self:IsOwnStep(step) then
            if step.level then target = math.max(target or 0, step.level) end
            for _, q in ipairs(step.turnin or {}) do
                if not counted[q] and not self:IsTurnedIn(q) then
                    counted[q] = true
                    local full = self:EstimateQuestXP(q)
                    local ql = self.questLevel and self.questLevel[q] or lvl
                    xp = xp + math.floor(full * levelFactor(lvl, ql))
                    while xp >= max and lvl < 60 do
                        xp = xp - max
                        lvl = lvl + 1
                        max = XP_TO_LEVEL[lvl] or math.floor(max * 1.07)
                    end
                end
            end
        end
    end
    local projected = lvl >= 60 and 60 or math.min(60, lvl + xp / max)
    target = target or g.maxLevel
    -- XP manquante pour atteindre l'objectif
    local missing = 0
    if target and projected < target then
        local l, x = lvl, xp
        while l < target do
            missing = missing + ((XP_TO_LEVEL[l] or max) - x)
            x = 0
            l = l + 1
        end
    end
    return projected, target, missing
end

function PK:GetForecastText()
    local projected, target, missing = self:ForecastGuide()
    if not projected then return nil end
    local base = LF("Fin du guide : niv. %.1f", projected)
    if target and projected + 0.05 < target then
        return base .. LF("  |cffd8a060·  objectif %d : ~%s XP de monstres|r", target,
            missing >= 1000 and string.format("%.1fk", missing / 1000) or missing)
    end
    return base .. L("  |cff60d888·  objectif atteint avec les quêtes|r")
end
