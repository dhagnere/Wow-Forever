-- TaverneRoutes - Duo : étape du partenaire, synchro des journaux, partage auto des quêtes,
-- surveillance de la vie et de la portée du partenaire (addon requis chez les deux joueurs)
local _, PK = ...
local L, LF = PK.L, PK.LF

local PREFIX = "TaverneRoutes"
local partners = {} -- [nom] = { guideId, index, quests = { [id] = true }, time }
PK.partners = partners
local lastStep, lastQuests

local function inGroup() return IsInGroup and IsInGroup() and not (IsInRaid and IsInRaid()) end
local function send(msg) if inGroup() then C_ChatInfo.SendAddonMessage(PREFIX, msg, "PARTY") end end

local function partner(name)
    partners[name] = partners[name] or { quests = nil }
    return partners[name]
end

---------------------------------------------------------------------------
-- Envoi : étape courante et liste des quêtes du journal
---------------------------------------------------------------------------
function PK:BroadcastStep(force)
    if not inGroup() or not self.currentGuide then return end
    local msg = "S:" .. self.currentGuide.id .. ":" .. tostring(self.finished and 0 or self.char.stepIndex)
    if msg == lastStep and not force then return end
    lastStep = msg
    send(msg)
end

function PK:BroadcastRole()
    if inGroup() and self.GetMyRole then send("R:" .. self:GetMyRole()) end
end

function PK:BroadcastQuests(force)
    if not inGroup() then return end
    local ids = {}
    for q in pairs(self.questLog) do ids[#ids + 1] = q end
    table.sort(ids)
    local msg = "Q:" .. table.concat(ids, ",")
    if msg == lastQuests and not force then return end
    lastQuests = msg
    send(msg)
end

PK:OnInit(function()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
    end
    PK.db.duo = PK.db.duo or {}
    if PK.db.duo.share == nil then PK.db.duo.share = true end
    if PK.db.duo.watch == nil then PK.db.duo.watch = true end
    PK.db.duo.lowHealth = PK.db.duo.lowHealth or 0.35
end)

PK:On("CHAT_MSG_ADDON", function(_, prefix, text, _, sender)
    if prefix ~= PREFIX or not text then return end
    local name = Ambiguate and Ambiguate(sender, "short") or sender
    if PK.IsMe(sender) or PK.IsMe(name) or not PK.IsPartyMate(name) then return end
    if text == "REQ" then
        PK:BroadcastStep(true)
        PK:BroadcastQuests(true)
        PK:BroadcastRole()
        return
    end
    local role = text:match("^R:(%u+)$")
    if role then
        partner(name).role = role
        if PK.OnGroupChanged then PK:OnGroupChanged() end
        return
    end
    local guideId, index = text:match("^S:([^:]+):(%d+)$")
    if guideId then
        local p = partner(name)
        p.guideId, p.index, p.time = guideId, tonumber(index), GetTime()
        PK:UpdateUI()
        return
    end
    local list = text:match("^Q:(.*)$")
    if list then
        local p = partner(name)
        p.quests = {}
        for id in list:gmatch("%d+") do p.quests[tonumber(id)] = true end
        if PK.UpdateTracker then PK:UpdateTracker() end
    end
end)

PK:On("GROUP_ROSTER_UPDATE", function()
    for name in pairs(partners) do
        if not UnitInParty(name) or PK.IsMe(name) then partners[name] = nil end
    end
    if inGroup() then
        lastStep, lastQuests = nil, nil
        PK:BroadcastStep(true)
        PK:BroadcastQuests(true)
        PK:BroadcastRole()
        send("REQ")
    end
    PK:UpdateUI()
end)

-- après chaque lecture du journal, on renvoie la liste si elle a changé
PK:On("QUEST_LOG_UPDATE", function() C_Timer.After(0.5, function() PK:BroadcastQuests() end) end)

---------------------------------------------------------------------------
-- Partage automatique : une quête du guide que le partenaire n'a pas
---------------------------------------------------------------------------
-- true si au moins un partenaire connu n'a pas la quête (et ne l'a pas déjà rendue : on ne le sait pas,
-- le jeu refusera simplement le partage dans ce cas)
function PK:PartnerMissing(q)
    for name, p in pairs(partners) do
        if p.quests and not p.quests[q] then return name end
    end
end

local pushed = {}
function PK:ShareQuest(q)
    local entry = self.questLog[q]
    if not entry or not QuestLogPushQuest then return false end
    SelectQuestLogEntry(entry.index)
    if GetQuestLogPushable and not GetQuestLogPushable() then return false end
    QuestLogPushQuest()
    pushed[q] = GetTime()
    return true
end

-- partage toutes les quêtes du guide qui manquent au partenaire (/tr share)
function PK:ShareMissing(silent)
    local n = 0
    for q in pairs(self.questLog) do
        if self.guideQuests and self.guideQuests[q] and self:PartnerMissing(q) then
            if self:ShareQuest(q) then n = n + 1 end
        end
    end
    if not silent then
        self:Print(n > 0 and LF("%d quête(s) partagée(s) avec ton duo.", n) or L("Ton duo a déjà toutes les quêtes du guide."))
    end
end

PK:On("QUEST_ACCEPTED", function(_, a, b)
    local questID = b or a -- Classic : (index, questID) ; nouvelle API : (questID)
    if not (PK.db.duo.share and inGroup() and questID and PK.guideQuests and PK.guideQuests[questID]) then return end
    -- on attend que le partenaire ait renvoyé son journal (il a pu recevoir la quête en même temps)
    C_Timer.After(2, function()
        if pushed[questID] and GetTime() - pushed[questID] < 60 then return end
        if PK:PartnerMissing(questID) then PK:ShareQuest(questID) end
    end)
end)

---------------------------------------------------------------------------
-- Surveillance du partenaire : vie basse, hors de portée en combat
---------------------------------------------------------------------------
local lastAlert = {}
local function alertOnce(key, delay, text)
    local now = GetTime()
    if lastAlert[key] and now - lastAlert[key] < delay then return end
    lastAlert[key] = now
    PK:Alert(text)
end

local function partyUnits()
    local units = {}
    for i = 1, 4 do
        local u = "party" .. i
        if UnitExists(u) then units[#units + 1] = u end
    end
    return units
end

PK:On("UNIT_HEALTH", function(_, unit)
    if not PK.db.duo.watch or not unit or not unit:match("^party%d$") then return end
    if UnitIsDeadOrGhost(unit) then return end
    local max, hp = UnitHealthMax(unit), UnitHealth(unit)
    -- WoW Forever : en combat, la vie des autres joueurs est une valeur « secrète » illisible par les addons
    if issecretvalue and (issecretvalue(max) or issecretvalue(hp)) then return end
    if type(max) ~= "number" or type(hp) ~= "number" then return end
    if max > 0 and hp / max < PK.db.duo.lowHealth then
        alertOnce("hp" .. unit, 8, LF("%s : %d%% de vie !", PK.SafeUnit(UnitName, unit) or unit, math.floor(hp / max * 100)))
    end
end)

PK:OnInit(function()
    C_Timer.NewTicker(1, function()
        if not PK.db.duo.watch or not UnitAffectingCombat("player") or not UnitInRange then return end
        -- la portée de soin ne concerne que les soigneurs
        if PK.GetMyRole and PK:GetMyRole() ~= "HEAL" then return end
        for _, u in ipairs(partyUnits()) do
            local inRange, checked = UnitInRange(u)
            if issecretvalue and (issecretvalue(inRange) or issecretvalue(checked)) then return end
            if checked ~= false and inRange == false and UnitIsConnected(u) and not UnitIsDeadOrGhost(u) then
                alertOnce("range" .. u, 15, LF("%s est hors de portée de soin !", PK.SafeUnit(UnitName, u) or u))
            end
        end
    end)
end)

---------------------------------------------------------------------------
-- Ligne affichée dans la fenêtre du guide
---------------------------------------------------------------------------
function PK:GetPartyText()
    local out = {}
    for name in pairs(partners) do
        if PK.IsMe(name) then partners[name] = nil end
    end
    for name, p in pairs(partners) do
        local g = self.currentGuide
        local line
        if not p.guideId then
            line = LF("%s : en attente…", name)
        elseif p.index == 0 then
            line = LF("%s : guide terminé", name)
        elseif not g or p.guideId ~= g.id then
            local other = self.guides[p.guideId]
            line = LF("%s : autre guide (%s)", name, other and other.name and L(other.name) or p.guideId)
        else
            -- même compteur que la fenêtre : étapes qui me concernent (le numéro brut compte celles des autres classes)
            local mine = self:VisibleStepPos(g, self.char.stepIndex)
            local theirs = self:VisibleStepPos(g, p.index)
            local diff = theirs - mine
            local where = diff == 0 and L("|cff40ff40même étape|r")
                or (diff > 0 and LF("|cffffd100+%d étape(s) devant|r", diff)
                or LF("|cffffd100%d étape(s) derrière|r", -diff))
            line = LF("%s : étape %d (%s)", name, theirs, where)
        end
        local role = p.role and PK.RoleName and PK.RoleName(p.role)
        line = line .. (role and (" [" .. role .. "]") or "")
        out[#out + 1] = next(partners, next(partners)) and LF("Groupe · %s", line) or LF("Duo · %s", line)
    end
    table.sort(out)
    return table.concat(out, "\n")
end
