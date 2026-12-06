-- TaverneRoutes - Prise et rendu automatiques des quêtes (maintenir Maj pour ignorer)
local _, PK = ...
local L, LF = PK.L, PK.LF

local function wanted(questID)
    if IsShiftKeyDown() then return false end
    if not PK.db.auto.onlyGuideQuests then return true end
    return questID ~= nil and PK.guideQuests ~= nil and PK.guideQuests[questID] == true
end

local function acceptOn() return PK.db.auto.accept end
local function turninOn() return PK.db.auto.turnin end

-- Fenêtre de dialogue d'un PNJ (gossip) : on sélectionne la bonne quête
PK:On("GOSSIP_SHOW", function()
    if IsShiftKeyDown() or not C_GossipInfo then return end
    if turninOn() and C_GossipInfo.GetActiveQuests then
        for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
            if q.isComplete and wanted(q.questID) then
                C_GossipInfo.SelectActiveQuest(q.questID)
                return
            end
        end
    end
    if acceptOn() and C_GossipInfo.GetAvailableQuests then
        for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            if wanted(q.questID) then
                C_GossipInfo.SelectAvailableQuest(q.questID)
                return
            end
        end
    end
end)

-- PNJ sans gossip qui proposent plusieurs quêtes (QuestGreeting)
PK:On("QUEST_GREETING", function()
    if IsShiftKeyDown() then return end
    if turninOn() and GetActiveQuestID then
        for i = 1, GetNumActiveQuests() do
            local _, isComplete = GetActiveTitle(i)
            if isComplete and wanted(GetActiveQuestID(i)) then SelectActiveQuest(i); return end
        end
    end
    if acceptOn() and GetAvailableQuestInfo then
        for i = 1, GetNumAvailableQuests() do
            local questID = select(5, GetAvailableQuestInfo(i))
            if wanted(questID) then SelectAvailableQuest(i); return end
        end
    end
end)

PK:On("QUEST_DETAIL", function()
    if acceptOn() and wanted(GetQuestID()) then AcceptQuest() end
end)

PK:On("QUEST_PROGRESS", function()
    if turninOn() and IsQuestCompletable() and wanted(GetQuestID()) then CompleteQuest() end
end)

PK:On("QUEST_COMPLETE", function()
    local choices = GetNumQuestChoices()
    if not (turninOn() and wanted(GetQuestID())) then
        -- rendu à la main : on indique quand même la meilleure récompense
        if choices > 1 and PK.db.gear and PK.db.gear.enabled and PK.ChooseQuestReward then PK:ChooseQuestReward(choices, nil, true) end
        return
    end
    if choices <= 1 then
        GetQuestReward(choices)
    elseif PK.ChooseQuestReward and PK.db.gear and PK.db.gear.enabled then
        PK:ChooseQuestReward(choices)
    else
        PK:Print(LF("Choisis ta récompense (%d options).", choices))
    end
end)

-- Escorte lancée par le partenaire : confirmation automatique
PK:On("QUEST_ACCEPT_CONFIRM", function()
    if acceptOn() and not IsShiftKeyDown() and ConfirmAcceptQuest then ConfirmAcceptQuest() end
end)
