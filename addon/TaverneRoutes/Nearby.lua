-- TaverneRoutes - Autour de toi : quêtes disponibles et rendus tout près de toi (« pendant que tu es là »),
-- services les plus proches (marchand, réparation, aubergiste, maître de vol, banque, hôtel des ventes, écurie),
-- rangement du journal (quêtes grises hors de ta route) et alerte des quêtes à temps.
-- Données : World.lua / World_Forever.lua (gen_world.py).
local _, PK = ...
local L, LF = PK.L, PK.LF

local RADIUS = 70          -- yards : « tout près »
local told = {}            -- [clé] = true : déjà signalé pendant la session
local lastSay = 0

local function db()
    PK.db.nearby = PK.db.nearby or {}
    local d = PK.db.nearby
    if d.enabled == nil then d.enabled = true end
    if d.sound == nil then d.sound = true end
    if d.timed == nil then d.timed = true end
    return d
end
function PK:NearbyEnabled() return self.db and db().enabled end

local function worldPos(m, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local cont, pos = C_Map.GetWorldPosFromMapPos(m, CreateVector2D(x / 100, y / 100))
    if cont and pos then local wx, wy = pos:GetXY(); return cont, wx, wy end
end

local function playerWhere()
    local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not m then return nil end
    local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(m, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    return m, x * 100, y * 100
end

local function distance(m, x, y, pm, px, py)
    local c1, a1, b1 = worldPos(m, x, y)
    local c2, a2, b2 = worldPos(pm, px, py)
    if not (c1 and c2) or c1 ~= c2 then return nil end
    return math.sqrt((a1 - a2) ^ 2 + (b1 - b2) ^ 2)
end

-- titre d'une quête (journal, guides, sinon base du monde)
function PK:WorldQuestTitle(q)
    local e = self.worldQuests and self.worldQuests[q]
    local log = self.questLog and self.questLog[q]
    if log and log.title then return log.title end
    local g = self.currentGuide and self.currentGuide.quests and self.currentGuide.quests[q]
    if type(g) == "string" and g ~= "" then return L(g) end
    -- titre traduit par le jeu (le nom anglais des données ne sert qu'en dernier recours)
    if C_QuestLog and C_QuestLog.GetQuestInfo then
        local ok, title = pcall(C_QuestLog.GetQuestInfo, q)
        if ok and type(title) == "string" and title ~= "" and not (issecretvalue and issecretvalue(title)) then return title end
    end
    if e and e[15] and e[15] ~= "" then return L(e[15]) end
    return self:GetQuestName(q) or ("#" .. tostring(q))
end

-- quêtes de campement : « Camping 101 » réservée au métier qu'elle concerne, une seule « Great Outdoors »
local campProf, outdoors
local function campData()
    if campProf then return end
    campProf, outdoors = {}, {}
    for token, list in pairs(PK.profCamping or {}) do
        for _, row in ipairs(list) do campProf[row[1]] = token end
    end
    for _, row in ipairs(PK.profGreatOutdoors or {}) do outdoors[row[1]] = true end
end

function PK:CampQuestBlocked(q)
    campData()
    local token = campProf[q]
    if token then
        if self.ScanProfessions and not self.profKnown then self:ScanProfessions() end
        if not (self.profKnown and self.profKnown[token]) then return true end
        -- même métier : une seule Camping 101 (plusieurs donneurs la proposent)
        for other, t in pairs(campProf) do
            if t == token and other ~= q and (self:IsTurnedIn(other) or self:IsInLog(other)) then return true end
        end
    end
    if outdoors[q] then
        for other in pairs(outdoors) do
            if other ~= q and (self:IsTurnedIn(other) or self:IsInLog(other)) then return true end
        end
    end
    return false
end

local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }

-- quête disponible pour toi maintenant (niveau, race, classe, prérequis, pas déjà faite ni dans le journal)
function PK:QuestAvailable(q)
    local e = self.worldQuests and self.worldQuests[q]
    if not e then return false end
    if self:IsTurnedIn(q) or self:IsInLog(q) then return false end
    if self:CampQuestBlocked(q) then return false end
    local lvl = UnitLevel and UnitLevel("player") or 1
    if (e[2] or 0) > lvl then return false end
    if e[1] < lvl - 6 then return false end -- quête grise : pas la peine
    local _, _, rid = UnitRace("player")
    if self.RaceMaskOK and not self.RaceMaskOK(e[3], rid) then return false end
    local cls = select(2, UnitClass("player"))
    if e[4] and e[4] > 0 and CLASS_BIT[cls] and bit and bit.band(e[4], CLASS_BIT[cls]) == 0 then return false end
    for _, p in ipairs(e[5]) do if not self:IsTurnedIn(p) then return false end end
    if #e[6] > 0 then
        local ok = false
        for _, p in ipairs(e[6]) do if self:IsTurnedIn(p) or self:IsInLog(p) then ok = true end end
        if not ok then return false end
    end
    return true
end

-- { { kind = "pickup"|"turnin", q, name, npc, dist, m, x, y } } triés par distance
function PK:NearbyQuests(radius)
    radius = radius or RADIUS
    local pm, px, py = playerWhere()
    local out = {}
    if not pm or not self.worldQuests then return out end
    for q, e in pairs(self.worldQuests) do
        if e[7] == pm and self:QuestAvailable(q) then
            local d = distance(e[7], e[8], e[9], pm, px, py)
            if d and d <= radius then
                out[#out + 1] = { kind = "pickup", q = q, npc = e[10], dist = d, m = e[7], x = e[8], y = e[9] }
            end
        end
    end
    for q, entry in pairs(self.questLog or {}) do
        local e = self.worldQuests[q]
        if e and entry.complete and e[11] == pm then
            local d = distance(e[11], e[12], e[13], pm, px, py)
            if d and d <= radius then
                out[#out + 1] = { kind = "turnin", q = q, npc = e[14], dist = d, m = e[11], x = e[12], y = e[13] }
            end
        end
    end
    table.sort(out, function(a, b) return a.dist < b.dist end)
    return out
end

local function inRoute(q)
    local g = PK.currentGuide
    if not g then return false end
    local _, i = PK:GetCurrentStep()
    for j = (i or 1), math.min(#g.steps, (i or 1) + 25) do
        local s = g.steps[j]
        for _, key in ipairs({ "accept", "turnin" }) do
            for _, x in ipairs(s[key] or {}) do if x == q then return true end end
        end
    end
    return false
end

-- capitales : trop de PNJ et de quêtes, on ne signale rien en passant (/tr proches liste reste là)
local CAPITALS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }

-- quête utile à ton niveau (ni grise, ni trop haute)
local function goodLevel(q)
    local e = PK.worldQuests and PK.worldQuests[q]
    local lvl = UnitLevel and UnitLevel("player") or 1
    if not e or not e[1] or e[1] <= 0 then return true end
    return e[1] <= lvl + 3 and e[1] >= lvl - 6
end

local function scan()
    if not (PK.db and PK:NearbyEnabled()) then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
    if GetTime and GetTime() - lastSay < 8 then return end
    local pm = playerWhere()
    if pm and CAPITALS[pm] then return end
    local found = {}
    for _, n in ipairs(PK:NearbyQuests()) do
        local key = n.kind .. n.q
        -- les quêtes que la route prend ou rend tout de suite ne sont pas répétées ici
        if not told[key] and not inRoute(n.q) and (n.kind == "turnin" or goodLevel(n.q)) then
            told[key] = true
            found[#found + 1] = n
        end
    end
    if #found == 0 then return end
    -- un seul message, même s'il y a plusieurs quêtes au même endroit
    if #found == 1 then
        local n = found[1]
        local name = PK:WorldQuestTitle(n.q)
        if n.kind == "turnin" then
            PK:Notify(LF("Pendant que tu es là : rends « %s » à %s (%d m).", name, L(n.npc), math.floor(n.dist)), "nearby")
        else
            PK:Notify(LF("Pendant que tu es là : « %s » chez %s (%d m), hors de ta route.", name, L(n.npc), math.floor(n.dist)), "nearby")
        end
    else
        local parts = {}
        for i, n in ipairs(found) do
            if i > 3 then break end
            parts[#parts + 1] = LF("« %s » (%s)", PK:WorldQuestTitle(n.q), L(n.npc))
        end
        local more = #found > 3 and LF(" et %d autre(s)", #found - 3) or ""
        PK:Notify(LF("Pendant que tu es là, %d quêtes hors de ta route tout près : %s%s. Liste : /tr proches liste.", #found, table.concat(parts, ", "), more), "nearby")
    end
    if db().sound and PlaySound then PlaySound(SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_OPEN or 875) end
    lastSay = GetTime and GetTime() or 0
end

PK:OnInit(function()
    db()
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(3, scan) end
end)

---------------------------------------------------------------------------
-- Services les plus proches : /tr marchand, reparer, auberge, vol, banque, ventes, ecurie
---------------------------------------------------------------------------
local SERVICE = {
    V = { "Marchand", "marchand", "vendeur", "vendor" }, R = { "Réparation", "reparer", "réparer", "repair" },
    I = { "Aubergiste", "auberge", "aubergiste", "inn" }, F = { "Maître de vol", "vol", "griffon", "flight" },
    B = { "Banque", "banque", "bank" }, A = { "Hôtel des ventes", "ventes", "hv", "ah" }, S = { "Écurie", "ecurie", "écurie", "stable" },
}
local _ = function() return L("Marchand"), L("Réparation"), L("Aubergiste"), L("Maître de vol"), L("Banque"), L("Hôtel des ventes"), L("Écurie") end

function PK:NearestService(kind)
    local pm, px, py = playerWhere()
    if not pm or not self.worldServices then return nil end
    local fac = (UnitFactionGroup and UnitFactionGroup("player")) == "Alliance" and "A" or "H"
    local best, bestD
    for _, s in ipairs(self.worldServices[pm] or {}) do
        if s[1]:find(kind, 1, true) and s[5]:find(fac, 1, true) then
            local d = distance(pm, s[2], s[3], pm, px, py)
            if d and (not bestD or d < bestD) then best, bestD = s, d end
        end
    end
    return best, bestD, pm
end

function PK:ServiceKindFromWord(w)
    w = (w or ""):lower()
    for k, names in pairs(SERVICE) do
        for i = 2, #names do if names[i] == w then return k end end
    end
end

function PK:GoToService(kind)
    local s, d, m = self:NearestService(kind)
    local label = L(SERVICE[kind][1])
    if not s then self:Print(LF("%s : aucun dans cette zone.", label)); return end
    self:SetFocus(m, s[2], s[3], s[4])
    self:Print(LF("%s le plus proche : %s (%d m). La flèche y va (clic droit sur la flèche pour revenir au guide).", label, L(s[4]), math.floor(d or 0)))
end

function PK:ServicesCommand()
    local parts = {}
    for _, kind in ipairs({ "V", "R", "I", "F", "B", "A", "S" }) do
        local s, d = self:NearestService(kind)
        if s then parts[#parts + 1] = LF("%s : %s (%d m)", L(SERVICE[kind][1]), L(s[4]), math.floor(d or 0)) end
    end
    if #parts == 0 then self:Print(L("Aucun service connu dans cette zone.")); return end
    self:Print(L("Services proches (/tr marchand, reparer, auberge, vol, banque, ventes, ecurie pour y aller) :"))
    for _, p in ipairs(parts) do self:Print("  " .. p) end
end

---------------------------------------------------------------------------
-- Journal : quêtes grises hors de ta route, quêtes à temps
---------------------------------------------------------------------------
function PK:QuestLogCleanup()
    local lvl = UnitLevel and UnitLevel("player") or 1
    local list = {}
    for q, e in pairs(self.questLog or {}) do
        local ql = e.level or (self.questLevel and self.questLevel[q]) or lvl
        local guide = self.guideQuests and self.guideQuests[q]
        if ql < lvl - 7 and not guide and not e.complete then list[#list + 1] = { q = q, title = e.title or self:GetQuestName(q), lvl = ql } end
    end
    table.sort(list, function(a, b) return a.lvl < b.lvl end)
    if #list == 0 then self:Print(L("Journal rangé : aucune quête grise hors de ta route.")); return list end
    self:Print(LF("%d quête(s) grise(s) hors de ta route, à abandonner si tu veux de la place (journal, clic droit > Abandonner) :", #list))
    for _, it in ipairs(list) do self:Print(LF("  [%d] %s", it.lvl, it.title or "?")) end
    return list
end

local warned = {}
local function timeLeft(q, e)
    if C_QuestLog and C_QuestLog.GetTimeAllowed then
        local ok, total, elapsed = pcall(C_QuestLog.GetTimeAllowed, q)
        if ok and total and elapsed and total > 0 then return total - elapsed end
    end
end
local function timedCheck()
    if not (PK.db and db().timed) then return end
    for q, e in pairs(PK.questLog or {}) do
        if not e.complete then
            local left = timeLeft(q, e)
            if left and left > 0 then
                local mark = left <= 60 and 60 or (left <= 300 and 300) or nil
                if mark and warned[q] ~= mark then
                    warned[q] = mark
                    local msg = LF("Quête à temps « %s » : %d min %02d s restantes.", e.title or PK:WorldQuestTitle(q), math.floor(left / 60), math.floor(left % 60))
                    PK:Notify(msg, "timed" .. q)
                    if RaidNotice_AddMessage and RaidWarningFrame then RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo and ChatTypeInfo.RAID_WARNING or {}) end
                end
            end
        end
    end
end
PK:OnInit(function() if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(10, timedCheck) end end)

function PK:NearbyCommand(arg)
    arg = (arg or ""):lower()
    local d = db()
    if arg == "son" or arg == "sound" then d.sound = not d.sound
    elseif arg == "liste" or arg == "list" then
        local list = self:NearbyQuests(200)
        if #list == 0 then self:Print(L("Rien à prendre ni à rendre à moins de 200 m.")) end
        for _, n in ipairs(list) do
            self:Print(LF("  %s « %s » — %s, %d m", n.kind == "turnin" and L("Rendre") or L("Prendre"),
                self:WorldQuestTitle(n.q), L(n.npc), math.floor(n.dist)))
        end
        return
    else d.enabled = not d.enabled end
    self:Print(d.enabled and L("Pendant que tu es là : activé (quêtes et rendus à moins de 70 m, hors de ta route).")
        or L("Pendant que tu es là : désactivé."))
    if self.UpdateOptions then self:UpdateOptions() end
end
