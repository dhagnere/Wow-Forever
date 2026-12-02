-- TaverneRoutes - Positions corrigées : quand tu prends ou rends une quête loin de l'endroit indiqué par le guide
-- (PNJ déplacé dans WoW Forever, par exemple), TaverneRoutes note la vraie position et l'utilise ensuite pour
-- toutes les étapes de cette quête (flèche, carte, repère). Les corrections sont communes à tes personnages et
-- servent aussi à corriger les guides dans les mises à jour (/tr positions pour les voir).
local _, PK = ...
local L, LF = PK.L, PK.LF

local MIN_GAP = 2.5 -- écart minimum (en % de la carte) pour corriger

local function playerPos()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local p = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not p then return nil end
    local x, y = p:GetXY()
    if not x or (x == 0 and y == 0) then return nil end
    return map, math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10
end

local function has(list, q)
    for _, x in ipairs(list or {}) do if x == q then return true end end
    return false
end

-- Applique une correction à toutes les étapes concernées (guides chargés en mémoire)
local function applyFix(key, fix)
    local kind, q = key:match("^(%a):(%d+)$")
    q = tonumber(q)
    if not q then return 0 end
    local field = kind == "a" and "accept" or kind == "c" and "complete" or "turnin"
    local n = 0
    for _, g in pairs(PK.guides or {}) do
        for _, step in ipairs(g.steps or {}) do
            if step.at and (step.map or g.map) == fix[1] and has(step[field], q) then
                -- seulement les étapes qui ne visent que ce PNJ (pas une étape commune à plusieurs PNJ éloignés)
                step.atOriginal = step.atOriginal or { step.at[1], step.at[2] }
                step.at = { fix[2], fix[3] }
                n = n + 1
            end
        end
    end
    return n
end

function PK:ApplyPositionFixes()
    for key, fix in pairs(self.db.posFix or {}) do applyFix(key, fix) end
end

-- Interaction avec le PNJ : compare sa position à celle du guide
local function check(kind)
    if not (PK.db and PK.flavor) then return end
    local q = GetQuestID and GetQuestID()
    if not q or q == 0 then return end
    local map, x, y = playerPos()
    if not map then return end
    local field = kind == "a" and "accept" or "turnin"
    local g = PK.currentGuide
    if not g then return end
    for _, step in ipairs(g.steps or {}) do
        local orig = step.atOriginal or step.at
        if orig and (step.map or g.map) == map and has(step[field], q) then
            local gap = math.sqrt((orig[1] - x) ^ 2 + (orig[2] - y) ^ 2)
            local key = kind .. ":" .. q
            if gap >= MIN_GAP then
                local old = PK.db.posFix[key]
                if not old or math.abs(old[2] - x) + math.abs(old[3] - y) > 1 then
                    PK.db.posFix[key] = { map, x, y, PK.SafeUnit(UnitName, "npc"), orig[1], orig[2] }
                    applyFix(key, PK.db.posFix[key])
                    PK:Print(LF("Position corrigée : %s n'est plus en %.0f, %.0f mais en %.0f, %.0f. Le guide en tient compte.",
                        PK.SafeUnit(UnitName, "npc") or L("le PNJ"), orig[1], orig[2], x, y))
                    if PK.UpdateArrowTarget then PK:UpdateArrowTarget() end
                end
            end
            return
        end
    end
end

-- Objectif utilisé sur place (puits, totem, objet à cliquer) loin de l'endroit du guide
local snap = {}
local function checkObjectives()
    if not (PK.db and PK.flavor and PK.GetCurrentStep) then return end
    local step = PK:GetCurrentStep()
    local g = PK.currentGuide
    if not (step and g and step.complete) then return end
    local orig = step.atOriginal or step.at
    for _, q in ipairs(step.complete) do
        local objs = PK:GetObjectives(q) or {}
        local old = snap[q]
        snap[q] = { done = {} }
        for j, o in ipairs(objs) do
            snap[q][j] = o.text
            snap[q].done[j] = o.done
            -- seulement quand l'objectif passe à « terminé » (les textes changent parfois ailleurs, au rendu par exemple)
            local wasDone = old and old.done and old.done[j]
            if old and old[j] and old[j] ~= o.text and o.done and not wasDone and (o.kind == "object" or o.kind == "event") and orig
                    and PK:IsInLog(q) and not PK:IsTurnedIn(q) then
                local map, x, y = playerPos()
                if map and map == (step.map or g.map) then
                    local gap = math.sqrt((orig[1] - x) ^ 2 + (orig[2] - y) ^ 2)
                    local key = "c:" .. q
                    if gap >= MIN_GAP and not PK.db.posFix[key] then
                        PK.db.posFix[key] = { map, x, y, PK:GetQuestName(q), orig[1], orig[2], v = 2 }
                        applyFix(key, PK.db.posFix[key])
                        PK:Print(LF("Position corrigée : l'objectif de %s n'est plus en %.0f, %.0f mais en %.0f, %.0f. Le guide en tient compte.",
                            PK:GetQuestName(q), orig[1], orig[2], x, y))
                    end
                end
            end
        end
    end
end
PK:On("QUEST_LOG_UPDATE", function() if C_Timer then C_Timer.After(0.2, checkObjectives) else checkObjectives() end end)

PK:On("QUEST_DETAIL", function() check("a") end)
PK:On("QUEST_COMPLETE", function() check("t") end)
PK:On("QUEST_PROGRESS", function() check("t") end)

PK:OnInit(function()
    PK.db.posFix = PK.db.posFix or {}
    -- corrections d'objectif des versions 0.25.30 à 0.25.34 : pas assez fiables, effacées
    for key, f in pairs(PK.db.posFix) do
        if key:match("^c:") and not f.v then PK.db.posFix[key] = nil end
    end
    PK:ApplyPositionFixes()
end)

function PK:PositionsCommand(arg)
    local fixes = self.db.posFix or {}
    if arg == "effacer" or arg == "reset" then
        for _, g in pairs(self.guides or {}) do
            for _, step in ipairs(g.steps or {}) do
                if step.atOriginal then step.at = step.atOriginal; step.atOriginal = nil end
            end
        end
        self.db.posFix = {}
        self:Print(L("Positions corrigées effacées."))
        return
    end
    local n = 0
    for key, f in pairs(fixes) do
        n = n + 1
        self:Print(string.format("%s : %s (%.1f, %.1f -> %.1f, %.1f)", key, tostring(f[4] or "?"), f[5] or 0, f[6] or 0, f[2], f[3]))
    end
    if n == 0 then self:Print(L("Aucune position corrigée pour l'instant.")) end
end
