-- TaverneRoutes - Étape « rendre et reprendre » : si le PNJ ne propose pas la quête suivante (chaîne changée dans
-- WoW Forever, niveau trop bas, quête déjà faite ailleurs…), l'étape ne doit pas rester bloquée après le rendu.
-- À la fermeture de la fenêtre du PNJ, si tout est rendu et qu'aucune des quêtes à prendre ne t'a été proposée,
-- l'étape est passée automatiquement.
local _, PK = ...
local L, LF = PK.L, PK.LF

local offered = {}   -- quêtes proposées pendant la conversation en cours
local talking = false
local turnedHere = false

local function startTalk()
    if not talking then offered = {}; turnedHere = false end
    talking = true
end

local function noteOffered(id) if id and id > 0 then offered[id] = true end end

PK:On("GOSSIP_SHOW", function()
    startTalk()
    if C_GossipInfo and C_GossipInfo.GetAvailableQuests then
        for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do noteOffered(q.questID) end
    end
end)
PK:On("QUEST_GREETING", function()
    startTalk()
    for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
        if GetAvailableQuestInfo then noteOffered(select(5, GetAvailableQuestInfo(i))) end
    end
end)
PK:On("QUEST_DETAIL", function() startTalk(); noteOffered(GetQuestID and GetQuestID()) end)
PK:On("QUEST_PROGRESS", startTalk)
PK:On("QUEST_COMPLETE", startTalk)
PK:On("QUEST_TURNED_IN", function() turnedHere = true end)

local function finishTalk()
    if not talking then return end
    if not PK.flavor then talking = false; return end -- WoW Forever seulement (chaînes de quêtes revues)
    talking = false
    if not turnedHere then return end
    C_Timer.After(0.6, function()
        if talking or not PK.currentGuide then return end
        local step, index = PK:GetCurrentStep()
        if not (step and index and step.turnin and step.accept) then return end
        for _, q in ipairs(step.turnin) do if not PK:IsTurnedIn(q) then return end end
        local missing = {}
        for _, q in ipairs(step.accept) do
            if not PK:IsAccepted(q) then
                if offered[q] then return end -- proposée mais pas prise : à toi de voir
                missing[#missing + 1] = q
            end
        end
        if #missing == 0 then return end
        PK.char.skipped[index] = true
        PK.hold = false
        PK:Print(LF("Quête suivante non proposée par le PNJ (%s) : étape passée.", PK:GetQuestName(missing[1])))
        if PK.ScheduleRefresh then PK.ScheduleRefresh() end
    end)
end
PK:On("GOSSIP_CLOSED", finishTalk)
PK:On("QUEST_FINISHED", finishTalk)
