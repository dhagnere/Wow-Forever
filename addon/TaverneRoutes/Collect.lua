-- TaverneRoutes - Mode collecte (/tr collecte) : relève dans le jeu les données définitives de WoW Forever
-- (arbres de talents, statistiques des objets, quêtes, butin) pour mettre à jour l'addon. Tout est stocké dans
-- la sauvegarde TaverneRoutesCollect (WTF\Account\<compte>\SavedVariables\TaverneRoutes.lua), commune à tes personnages.
local _, PK = ...
local L, LF = PK.L, PK.LF

local C                      -- TaverneRoutesCollect
local tip                    -- infobulle cachée pour lire les textes
local RATE = 5               -- demandes d'objets au serveur par seconde (prudent : à 30 le jeu a planté)
local MAX_PENDING = 6
local TIMEOUT = 10
-- identifiants d'objets à demander : ceux que le client connaît (CollectData_Forever.lua) ; à défaut, la plage
-- des objets de Classic
local function runs() return PK.COLLECT_ITEMS or { 1, 25000 } end

---------------------------------------------------------------------------
-- Outils
---------------------------------------------------------------------------
local function pack(...) return { n = select("#", ...), ... } end

local function tipLines()
    local out = {}
    local nl = tip:NumLines()
    for i = 1, (type(nl) == "number" and nl or 0) do
        local l = _G["TaverneRoutesCollectTipTextLeft" .. i]
        local r = _G["TaverneRoutesCollectTipTextRight" .. i]
        local lt, rt = l and l:GetText(), r and r:GetText()
        if lt and lt ~= "" then
            out[#out + 1] = (rt and rt ~= "") and (lt .. "\t" .. rt) or lt
        end
    end
    return out
end

local function ensureTip()
    if tip then return end
    tip = CreateFrame("GameTooltip", "TaverneRoutesCollectTip", UIParent, "GameTooltipTemplate")
end

local function pos()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not map then return nil end
    local p = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not p then return { map } end
    local x, y = p:GetXY()
    return { map, math.floor((x or 0) * 10000) / 100, math.floor((y or 0) * 10000) / 100 }
end

-- « Creature-0-1234-0-12-299-0000ABCD » -> "c", 299
local function guidID(guid)
    if not guid or PK.Secret(guid) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    id = tonumber(id)
    if not id then return nil end
    if kind == "Creature" or kind == "Vehicle" then return "c", id end
    if kind == "GameObject" then return "o", id end
    return nil
end

local function db()
    TaverneRoutesCollect = TaverneRoutesCollect or {}
    C = TaverneRoutesCollect
    C.items = C.items or {}
    C.miss = C.miss or {}
    C.talents = C.talents or {}
    C.spells = C.spells or {}
    C.book = C.book or {}
    C.quests = C.quests or {}
    C.loot = C.loot or {}
    C.scan = C.scan or {}
    if GetBuildInfo then
        local v, b = GetBuildInfo()
        C.build = tostring(v) .. "." .. tostring(b)
    end
    C.flavor = PK.flavor
    return C
end

---------------------------------------------------------------------------
-- Talents : arbre de ta classe tel que le serveur le donne, et textes de tous les talents de Forever
---------------------------------------------------------------------------
-- Talents de Forever : on ne connaît pas encore leur système. Relevé des fonctions du jeu liées aux talents,
-- puis lecture complète si c'est le système moderne (C_ClassTalents / C_Traits).
local function shallow(v, depth)
    depth = depth or 0
    local t = type(v)
    if t ~= "table" then return (t == "function" or t == "userdata") and ("<" .. t .. ">") or v end
    if depth >= 3 then return "<table>" end
    local out, n = {}, 0
    for k, x in pairs(v) do
        n = n + 1
        if n > 60 then out["…"] = true break end
        out[tostring(k)] = shallow(x, depth + 1)
    end
    return out
end

function PK:CollectTalentAPI()
    db()
    local api = { globals = {}, namespaces = {}, calls = {} }
    -- le cadre des talents est parfois chargé à la demande
    for _, name in ipairs({ "Blizzard_TalentUI", "Blizzard_ClassTalentUI", "Blizzard_PlayerSpells" }) do
        local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        if load then api.calls["load " .. name] = shallow({ pcall(load, name) }) end
    end
    for k, v in pairs(_G) do
        if type(k) == "string" and (k:find("[Tt]alent") or k:find("Trait") or k:find("Specializ") or k:find("Glyph")) then
            if type(v) == "function" then
                api.globals[k] = "function"
            elseif type(v) == "table" and k:match("^C_") then
                local fns = {}
                for fk, fv in pairs(v) do if type(fv) == "function" then fns[#fns + 1] = fk end end
                table.sort(fns)
                api.namespaces[k] = fns
            elseif type(v) == "table" then
                api.globals[k] = "table"
            end
        end
    end
    -- fonctions de lecture sans argument (Get…, Is…, Has…, Can…) : on note ce qu'elles renvoient
    local function try(label, fn, ...)
        if type(fn) ~= "function" then return end
        api.calls[label] = shallow({ pcall(fn, ...) })
    end
    for k in pairs(api.globals) do
        if (k:match("^Get") or k:match("^Is") or k:match("^Has") or k:match("^Can")) and type(_G[k]) == "function" then
            try(k, _G[k]); try(k .. "(1)", _G[k], 1); try(k .. "(1,1)", _G[k], 1, 1)
        end
    end
    for ns, fns in pairs(api.namespaces) do
        for _, f in ipairs(fns) do
            if f:match("^Get") or f:match("^Is") or f:match("^Has") or f:match("^Can") then
                try(ns .. "." .. f, _G[ns][f])
            end
        end
    end
    try("GetSpellInfo(133)", GetSpellInfo, 133)
    if C_Spell then try("C_Spell.GetSpellInfo(133)", C_Spell.GetSpellInfo, 133) end
    -- système moderne : arbre complet
    if C_ClassTalents and C_Traits and C_ClassTalents.GetActiveConfigID then
        local cfg = C_ClassTalents.GetActiveConfigID()
        local tree = { config = cfg, trees = {} }
        local ci = cfg and C_Traits.GetConfigInfo and C_Traits.GetConfigInfo(cfg)
        tree.configInfo = shallow(ci)
        for _, treeID in ipairs(ci and ci.treeIDs or {}) do
            local nodes = {}
            for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
                local ni = C_Traits.GetNodeInfo(cfg, nodeID)
                local e = { info = shallow(ni), entries = {} }
                for _, entryID in ipairs(ni and ni.entryIDs or {}) do
                    local ei = C_Traits.GetEntryInfo(cfg, entryID)
                    local di = ei and ei.definitionID and C_Traits.GetDefinitionInfo(ei.definitionID)
                    local sid = di and (di.spellID or di.overriddenSpellID)
                    local en = { entry = shallow(ei), def = shallow(di) }
                    if sid then
                        en.name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)) or (GetSpellInfo and GetSpellInfo(sid))
                        en.desc = (C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(sid)) or (GetSpellDescription and GetSpellDescription(sid))
                    end
                    e.entries[#e.entries + 1] = en
                end
                nodes[#nodes + 1] = e
            end
            tree.trees[treeID] = nodes
        end
        local _, cls = UnitClass("player")
        C.traits = C.traits or {}
        C.traits[cls or "?"] = tree
    end
    local _, cls = UnitClass("player")
    C.talentAPI = C.talentAPI or {}
    C.talentAPI[cls or "?"] = api
    local n = 0
    for _ in pairs(api.globals) do n = n + 1 end
    local m = 0
    for _ in pairs(api.namespaces) do m = m + 1 end
    return n, m
end

-- Textes des talents de toutes les classes, tels que le jeu les affiche (valeurs exactes) : le jeu les charge à
-- la demande, on les relit quelques secondes plus tard
function PK:CollectTalentTexts(done)
    db()
    local ids = {}
    for _, tabs in pairs(PK.talentTrees or {}) do
        for _, tab in ipairs(tabs) do
            for _, t in ipairs(tab.talents) do if t.spell then ids[#ids + 1] = t.spell end end
        end
    end
    local getDesc = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
    if not getDesc then return 0 end
    for _, id in ipairs(ids) do
        if C_Spell and C_Spell.RequestLoadSpellData then pcall(C_Spell.RequestLoadSpellData, id) end
    end
    C_Timer.After(4, function()
        C.talentText = C.talentText or {}
        local n = 0
        for _, id in ipairs(ids) do
            local ok, d = pcall(getDesc, id)
            if ok and type(d) == "string" and d ~= "" then C.talentText[id] = d; n = n + 1 end
        end
        if done then done(n, #ids) end
    end)
    return #ids
end

function PK:CollectTalents()
    db(); ensureTip()
    local _, cls = UnitClass("player")
    if not (cls and GetNumTalentTabs and GetTalentInfo) then return 0 end
    local tree = { tabs = {} }
    local n = 0
    for t = 1, GetNumTalentTabs() do
        local tab = { info = pack(GetTalentTabInfo(t)), talents = {} }
        for i = 1, (GetNumTalents and GetNumTalents(t) or 0) do
            local info = pack(GetTalentInfo(t, i))
            local entry = { info = info }
            if GetTalentPrereqs then entry.pre = pack(GetTalentPrereqs(t, i)) end
            if tip.SetTalent then
                tip:SetOwner(WorldFrame, "ANCHOR_NONE"); tip:ClearLines()
                if pcall(tip.SetTalent, tip, t, i) then entry.tip = tipLines() end
            end
            tab.talents[i] = entry
            n = n + 1
        end
        tree.tabs[t] = tab
    end
    C.talents[cls] = tree
    return n
end

-- textes des sorts de chaque rang de talent (toutes les classes : les données de sort sont dans le client)
local spellQueue
local function nextSpells(budget)
    if not spellQueue then return true end
    while budget > 0 and spellQueue[1] do
        local id = table.remove(spellQueue)
        if not C.spells[id] then
            local name, rank
            if GetSpellInfo then name, rank = GetSpellInfo(id) end
            if name then
                local e = { name, rank }
                if tip.SetSpellByID then
                    tip:SetOwner(WorldFrame, "ANCHOR_NONE"); tip:ClearLines()
                    if pcall(tip.SetSpellByID, tip, id) then e[3] = tipLines() end
                end
                C.spells[id] = e
            else
                C.spells[id] = false
            end
        end
        budget = budget - 1
    end
    if not spellQueue[1] then spellQueue = nil; return true end
    return false
end

local function queueSpells()
    spellQueue = {}
    for _, t in ipairs(PK.COLLECT_TALENTS or {}) do
        for _, s in ipairs(t[5]) do if C.spells[s] == nil then spellQueue[#spellQueue + 1] = s end end
    end
end

-- livre de sorts du personnage (nouvelles techniques de Forever)
function PK:CollectSpellBook()
    db()
    local _, cls = UnitClass("player")
    if not (cls and GetNumSpellTabs and GetSpellTabInfo) then return end
    local book = {}
    for t = 1, GetNumSpellTabs() do
        local tabName, _, offset, num = GetSpellTabInfo(t)
        for i = (offset or 0) + 1, (offset or 0) + (num or 0) do
            local kind, id, name, rank
            if GetSpellBookItemInfo then kind, id = GetSpellBookItemInfo(i, BOOKTYPE_SPELL or "spell") end
            if GetSpellBookItemName then name, rank = GetSpellBookItemName(i, BOOKTYPE_SPELL or "spell") end
            book[#book + 1] = { tabName, name, rank, kind, id }
        end
    end
    C.book[cls] = book
end

---------------------------------------------------------------------------
-- Objets : on demande au serveur chaque objet, à petit débit, et on note ses caractéristiques
---------------------------------------------------------------------------
local pending, npending = {}, 0
function PK:CollectPending() return npending end

local function recordItem(id)
    local name, _, q, ilvl, req, _, _, stack, loc, _, price, cid, sid, bind = GetItemInfo(id)
    if not name then return false end
    local e = { n = name, q = q, il = ilvl, rl = req, c = cid, s = sid, e = loc ~= "" and loc or nil, p = price, b = bind, st = stack }
    -- équipable ou recette : statistiques et texte complet (armure, DPS, effets « Équipé : »)
    if (loc and loc ~= "") or cid == 9 then
        local link = "item:" .. id
        if GetItemStats then
            local st = GetItemStats(link)
            if st and next(st) then e.stats = st end
        end
        tip:SetOwner(WorldFrame, "ANCHOR_NONE"); tip:ClearLines()
        if pcall(tip.SetHyperlink, tip, link) then e.tt = tipLines() end
    end
    C.items[id] = e
    C.miss[id] = nil
    return true
end

local function request(id)
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, id)
    else
        GetItemInfo(id)
    end
    pending[id] = GetTime(); npending = npending + 1
end

-- prochain identifiant à traiter (nil = fini). C.scan.k = paire en cours, C.scan.id = prochain numéro.
local function advance()
    local s, R = C.scan, runs()
    s.k = s.k or 1
    while R[s.k] do
        local first, count = R[s.k], R[s.k + 1]
        s.id = s.id or first
        if s.id >= first + count then
            s.k = s.k + 2; s.id = nil
        else
            local id = s.id
            s.id = id + 1
            if not C.items[id] and not C.miss[id] then return id end
        end
    end
    return nil
end

local function finishedList() local R = runs(); return not R[C.scan.k or 1] end

local function itemsLeft()
    local s, R = C.scan, runs()
    local total, done = 0, 0
    for k = 1, #R, 2 do
        total = total + R[k + 1]
        if k < (s.k or 1) then done = done + R[k + 1]
        elseif k == (s.k or 1) and s.id then done = done + (s.id - R[k]) end
    end
    return done, math.max(1, total)
end

local scanner, budget, lastPct = nil, 0, -1
local function stopScanner()
    if scanner then scanner:SetScript("OnUpdate", nil) end
end

local itemsTick
local function tick(self, elapsed)
    -- une erreur ici se répéterait à chaque image : on arrête tout et on la garde pour le rapport
    local ok, err = xpcall(function() return itemsTick(self, elapsed) end,
        function(e) return tostring(e) .. (debugstack and (" | " .. (debugstack(2, 3, 0) or "")) or "") end)
    if not ok then
        stopScanner()
        if C then C.scan.running = false; C.err = tostring(err) end
        PK:Print(L("Collecte arrêtée après une erreur (notée dans les données)."))
        PK:ReportError("collecte", err)
    end
end

function itemsTick(_, elapsed)
    if not C then stopScanner(); return end
    if InCombatLockdown and InCombatLockdown() then return end
    -- textes des talents : quelques-uns par image
    if spellQueue then nextSpells(4) end
    if not C.scan.running then
        if not spellQueue then stopScanner() end
        return
    end
    local now = GetTime()
    -- demandes sans réponse : on réessaie une fois, puis on note l'objet comme introuvable
    for id, t in pairs(pending) do
        if now - t > TIMEOUT then
            pending[id] = nil; npending = npending - 1
            if not recordItem(id) then
                C.scan.retry = C.scan.retry or {}
                if C.scan.retry[id] then C.miss[id] = true; C.scan.retry[id] = nil
                else C.scan.retry[id] = true; request(id) end
            end
        end
    end
    budget = math.min(RATE, budget + (elapsed or 0.1) * RATE)
    local guard = 3     -- au plus 3 objets lus par image (lecture de l'infobulle)
    while budget >= 1 and npending < MAX_PENDING and guard > 0 do
        guard = guard - 1
        local id = advance()
        if not id then break end
        if not recordItem(id) then request(id); budget = budget - 1 end
    end
    local done, total = itemsLeft()
    local pct = math.floor(done * 100 / total)
    if pct >= lastPct + 10 then
        lastPct = pct - pct % 10
        if pct < 100 then PK:Print(LF("Collecte des objets : %d %%", pct)) end
    end
    -- fini : plus rien à demander ni en attente
    local s = C.scan
    if finishedList() and npending == 0 then
        s.running = false; s.finished = time and time() or true
        stopScanner()
        local n = 0
        for _ in pairs(C.items) do n = n + 1 end
        PK:Print(LF("Collecte terminée : %d objets relevés. Fais /reload (ou déconnecte-toi) pour enregistrer, puis envoie le fichier TaverneRoutes.lua du dossier WTF\\Account\\…\\SavedVariables.", n))
    end
end

local function startScanner()
    ensureTip()
    scanner = scanner or CreateFrame("Frame")
    lastPct = -1
    scanner:SetScript("OnUpdate", tick)
    PK.collectScanner = scanner
end

PK:On("GET_ITEM_INFO_RECEIVED", function(_, id, ok)
    if not (C and pending[id]) then return end
    pending[id] = nil; npending = npending - 1
    if ok == false then
        C.miss[id] = true
    elseif not recordItem(id) then
        C.miss[id] = true
    end
end)

---------------------------------------------------------------------------
-- Quêtes : qui donne, où, quels objectifs, où ils avancent, qui reçoit
---------------------------------------------------------------------------
local function questEntry(id)
    local q = C.quests[id]
    if not q then q = {}; C.quests[id] = q end
    return q
end

local function npcInfo()
    local k, id = guidID(PK.SafeUnit(UnitGUID, "npc"))
    return k and { k, id, PK.SafeUnit(UnitName, "npc") } or nil
end

local function logIndex(qid)
    for i = 1, (GetNumQuestLogEntries and GetNumQuestLogEntries() or 0) do
        local title, level, _, header, _, _, _, id = GetQuestLogTitle(i)
        if not header and id == qid then return i, title, level end
    end
end

local function objectives(index)
    local out = {}
    for j = 1, (GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(index) or 0) do
        local text, kind, done = GetQuestLogLeaderBoard(j, index)
        out[j] = { text, kind, done and true or false }
    end
    return out
end

PK:On("QUEST_DETAIL", function()
    if not (C and C.scan.quests) then return end
    local id = GetQuestID and GetQuestID()
    if not id or id == 0 then return end
    local q = questEntry(id)
    q.title = GetTitleText and GetTitleText() or q.title
    q.start = { npc = npcInfo(), at = pos(), lvl = UnitLevel("player") }
end)

local snap = {}
PK:On("QUEST_ACCEPTED", function(_, a, b)
    if not (C and C.scan.quests) then return end
    local qid = b or a
    local idx, title, level = logIndex(qid)
    if not idx then return end
    local q = questEntry(qid)
    q.title, q.level = title, level
    q.obj = objectives(idx)
    if not q.start then q.start = { at = pos(), lvl = UnitLevel("player") } end
    snap[qid] = {}
    for j, o in ipairs(q.obj) do snap[qid][j] = o[1] end
end)

-- avancée d'un objectif : on note l'endroit et la cible (8 relevés au plus par objectif)
local lastLog = 0
PK:On("QUEST_LOG_UPDATE", function()
    if not (C and C.scan.quests) then return end
    local now = GetTime()
    if now - lastLog < 0.3 then return end
    lastLog = now
    for i = 1, (GetNumQuestLogEntries and GetNumQuestLogEntries() or 0) do
        local _, _, _, header, _, _, _, qid = GetQuestLogTitle(i)
        if not header and qid then
            local cur = objectives(i)
            local old = snap[qid]
            if old then
                for j, o in ipairs(cur) do
                    if old[j] and o[1] ~= old[j] then
                        local q = questEntry(qid)
                        q.prog = q.prog or {}
                        q.prog[j] = q.prog[j] or {}
                        if #q.prog[j] < 8 then
                            local k, tid = guidID(PK.SafeUnit(UnitGUID, "target"))
                            q.prog[j][#q.prog[j] + 1] = { at = pos(), t = tid and { k, tid, PK.SafeUnit(UnitName, "target") } or nil, txt = o[1] }
                        end
                    end
                end
            end
            snap[qid] = {}
            for j, o in ipairs(cur) do snap[qid][j] = o[1] end
        end
    end
end)

PK:On("QUEST_COMPLETE", function()
    if not (C and C.scan.quests) then return end
    local id = GetQuestID and GetQuestID()
    if not id or id == 0 then return end
    local q = questEntry(id)
    q.title = q.title or (GetTitleText and GetTitleText())
    q.finish = { npc = npcInfo(), at = pos(), lvl = UnitLevel("player") }
end)

PK:On("QUEST_TURNED_IN", function(_, id, xp, money)
    if not (C and C.scan.quests) then return end
    local q = questEntry(id)
    q.xp, q.money, q.done = xp, money, true
end)

-- butin : objets de quête et objets verts ou mieux, par créature ou objet du décor
PK:On("LOOT_OPENED", function()
    if not (C and C.scan.quests) or not GetNumLootItems then return end
    local seen = {}
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink and GetLootSlotLink(slot)
        local item = link and tonumber(link:match("item:(%d+)"))
        local src = GetLootSourceInfo and GetLootSourceInfo(slot)
        local k, sid = guidID(src)
        if item and sid then
            local _, _, q, _, _, _, _, _, _, _, _, cid = GetItemInfo(item)
            if cid == 12 or (q or 0) >= 2 then
                local key = k .. sid
                local l = C.loot[key]
                if not l then l = { kills = 0, items = {} }; C.loot[key] = l end
                if not seen[key] then seen[key] = true; l.kills = l.kills + 1; l.at = l.at or pos() end
                l.items[item] = (l.items[item] or 0) + 1
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Commande
---------------------------------------------------------------------------
function PK:CollectStatus()
    db()
    local items, miss, quests = 0, 0, 0
    for _ in pairs(C.items) do items = items + 1 end
    for _ in pairs(C.miss) do miss = miss + 1 end
    for _ in pairs(C.quests) do quests = quests + 1 end
    local done, total = itemsLeft()
    local classes = {}
    for k in pairs(C.talents) do classes[#classes + 1] = k end
    table.sort(classes)
    return { items = items, miss = miss, quests = quests, pct = math.floor(done * 100 / total),
        classes = classes, running = C.scan.running and true or false }
end

function PK:CollectCommand(arg)
    db()
    arg = (arg or ""):lower()
    if arg == "stop" or arg == "arret" or arg == "arrêt" then
        C.scan.running = false; C.scan.quests = false
        stopScanner()
        self:Print(L("Collecte arrêtée. Ce qui a été relevé est gardé."))
        return
    end
    if arg == "etat" or arg == "état" or arg == "status" then
        local s = self:CollectStatus()
        self:Print(LF("Collecte : %d objets (%d introuvables), %d %% parcouru, %d quêtes, talents : %s.", s.items, s.miss,
            s.pct, s.quests, #s.classes > 0 and table.concat(s.classes, ", ") or "-"))
        return
    end
    if arg == "effacer" or arg == "reset" then
        TaverneRoutesCollect = nil; db()
        self:Print(L("Données de collecte effacées."))
        return
    end
    if arg == "talents" then
        local n, m = self:CollectTalentAPI()
        local t = self:CollectTalents()
        self:Print(LF("Talents : %d fonctions et %d groupes de fonctions du jeu relevés, %d talents lus. Fais /reload pour enregistrer.", n, m, t))
        self:CollectTalentTexts(function(got, total)
            self:Print(LF("Textes des talents : %d sur %d relevés. Fais /reload pour enregistrer.", got, total))
        end)
        return
    end
    if arg == "objets" or arg == "items" then
        C.scan.running = true
        startScanner()
        self:Print(L("Collecte des objets lancée, à petite vitesse (environ 5 par seconde, pause en combat). « /tr collecte stop » pour l'arrêter à tout moment."))
        return
    end
    -- démarrer : talents, textes des talents et quêtes (léger, sans demandes au serveur)
    local n = self:CollectTalents()
    self:CollectSpellBook()
    queueSpells()
    C.scan.quests = true
    startScanner()
    self:Print(LF("Collecte lancée : %d talents de ta classe relevés, les quêtes que tu prends et rends sont notées. Pour les objets (plus lourd) : « /tr collecte objets ». « /tr collecte etat » pour suivre, « /tr collecte stop » pour arrêter.", n))
end

-- après un /reload ou une reconnexion : on reprend seulement la partie légère (talents, quêtes) ;
-- la collecte des objets attend une nouvelle commande
PK:On("PLAYER_LOGIN", function()
    db()
    if C.scan.running then
        C.scan.running = false
        PK:Print(L("Collecte des objets en pause. « /tr collecte objets » pour la reprendre là où elle s'était arrêtée."))
    end
    if C.scan.quests then
        PK:CollectTalents()
        queueSpells()
        startScanner()
    end
end)
-- les talents changent quand tu dépenses des points : on garde la dernière version
PK:On("CHARACTER_POINTS_CHANGED", function() if C and C.scan.quests then PK:CollectTalents() end end)
