-- TaverneRoutes - Infobulle des monstres : indique les quêtes en cours qu'ils font avancer
local _, PK = ...
local L, LF = PK.L, PK.LF

local function onTooltipUnit(tooltip)
    if not PK.questMobs or not tooltip.GetUnit then return end
    local name, unit = tooltip:GetUnit()
    if not name or (unit and UnitIsPlayer(unit)) then return end
    local quests = PK.questMobs[name]
    if not quests then return end
    local added = false
    for _, q in ipairs(quests) do
        local entry = PK.questLog[q]
        if entry and not entry.complete then
            if not added then tooltip:AddLine(" ") end
            added = true
            tooltip:AddLine("|cffe0a23bTaverneRoutes|r · " .. (entry.title or PK:GetQuestName(q)), 1, 0.82, 0)
            for _, obj in ipairs(PK:GetObjectives(q) or {}) do
                if not obj.done then tooltip:AddLine("   " .. obj.text, 1, 1, 1) end
            end
        end
    end
    if added then tooltip:Show() end
end

-- Les infobulles donnent le nom du monstre dans la langue du client : on ajoute les noms traduits comme clés
-- supplémentaires (les données sont en français).
local function addTranslatedMobNames()
    local mobs = PK.questMobs
    if not mobs or not PK.TR or not next(PK.TR) then return end
    local extra = {}
    for name, quests in pairs(mobs) do
        local tr = L(name)
        if tr ~= name then extra[#extra + 1] = { tr, quests } end
    end
    for _, e in ipairs(extra) do
        local tr, quests = e[1], e[2]
        local cur = mobs[tr]
        if not cur then
            mobs[tr] = quests
        elseif cur ~= quests then
            -- nouvelle liste : ne pas modifier celle d'un autre monstre
            local merged, have = {}, {}
            for _, list in ipairs({ cur, quests }) do
                for _, q in ipairs(list) do
                    if not have[q] then merged[#merged + 1] = q; have[q] = true end
                end
            end
            mobs[tr] = merged
        end
    end
end
PK.AddTranslatedMobNames = addTranslatedMobNames

PK:OnInit(function()
    addTranslatedMobNames()
    -- clients récents : TooltipDataProcessor ; sinon l'ancien script OnTooltipSetUnit
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip)
            if tooltip == GameTooltip then onTooltipUnit(tooltip) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", onTooltipUnit)
    end
end)
PK.OnTooltipUnit = onTooltipUnit -- pour les tests
