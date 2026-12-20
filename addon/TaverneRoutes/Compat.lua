-- TaverneRoutes - Compatibilité : WoW Forever (sortie du 5 novembre) a retiré les anciennes fonctions du jeu
-- (GetItemInfo, GetQuestLogTitle…) au profit des versions C_Item / C_QuestLog / C_Spell / C_Container.
-- Chaque fonction absente est recréée à partir de sa remplaçante ; si l'ancienne existe, on n'y touche pas.
local _, PK = ...

PK.compatDefined = {}
local function define(name, fn)
    if _G[name] == nil and fn then
        _G[name] = fn
        PK.compatDefined[#PK.compatDefined + 1] = name
    end
end

---------------------------------------------------------------------------
-- Objets
---------------------------------------------------------------------------
if C_Item then
    define("GetItemInfo", C_Item.GetItemInfo)
    define("GetItemInfoInstant", C_Item.GetItemInfoInstant)
    define("GetItemStats", C_Item.GetItemStats)
    define("GetItemCount", C_Item.GetItemCount)
    define("GetItemQualityColor", C_Item.GetItemQualityColor)
    define("EquipItemByName", C_Item.EquipItemByName)
    define("IsEquippableItem", C_Item.IsEquippableItem)
    define("GetItemSpell", C_Item.GetItemSpell)
    define("GetItemIcon", C_Item.GetItemIconByID)
end

if C_Container then
    define("GetContainerNumSlots", C_Container.GetContainerNumSlots)
    define("GetContainerItemLink", C_Container.GetContainerItemLink)
    define("GetContainerItemID", C_Container.GetContainerItemID)
    define("PickupContainerItem", C_Container.PickupContainerItem)
    define("UseContainerItem", C_Container.UseContainerItem)
    if C_Container.GetContainerItemInfo then
        define("GetContainerItemInfo", function(bag, slot)
            local i = C_Container.GetContainerItemInfo(bag, slot)
            if not i then return nil end
            return i.iconFileID, i.stackCount, i.isLocked, i.quality, i.isReadable, i.hasLoot, i.hyperlink,
                i.isFiltered, i.hasNoValue, i.itemID, i.isBound
        end)
    end
end

---------------------------------------------------------------------------
-- Journal de quêtes
---------------------------------------------------------------------------
if C_QuestLog then
    local Q = C_QuestLog
    define("IsQuestFlaggedCompleted", Q.IsQuestFlaggedCompleted)
    define("GetQuestLogIndexByID", Q.GetLogIndexForQuestID)
    if Q.GetNumQuestLogEntries then
        define("GetNumQuestLogEntries", function() return Q.GetNumQuestLogEntries() end)
    end
    local function info(i) return Q.GetInfo and Q.GetInfo(i) end
    if Q.GetInfo then
        define("GetQuestLogTitle", function(i)
            local q = info(i)
            if not q then return nil end
            local complete = q.isComplete
            if complete == nil and q.questID and q.questID > 0 and Q.IsComplete then complete = Q.IsComplete(q.questID) end
            if complete == true then complete = 1 elseif complete == false then complete = nil end
            return q.title, q.level, q.suggestedGroup, q.isHeader, q.isCollapsed, complete, q.frequency, q.questID
        end)
    end
    -- quête sélectionnée (index du journal) : sert aux fonctions sans index
    local selected
    local function questAt(i)
        if i then local q = info(i); return q and q.questID end
        if selected then local q = info(selected); return q and q.questID end
        return Q.GetSelectedQuest and Q.GetSelectedQuest()
    end
    define("SelectQuestLogEntry", function(i)
        selected = i
        local id = questAt(i)
        if id and Q.SetSelectedQuest then Q.SetSelectedQuest(id) end
    end)
    define("GetQuestLogSelection", function() return selected or 0 end)
    if Q.GetQuestObjectives then
        define("GetNumQuestLeaderBoards", function(i)
            local id = questAt(i)
            local o = id and Q.GetQuestObjectives(id)
            return o and #o or 0
        end)
        define("GetQuestLogLeaderBoard", function(j, i)
            local id = questAt(i)
            local o = id and Q.GetQuestObjectives(id)
            local x = o and o[j]
            if not x then return nil end
            return x.text, x.type, x.finished, x.numFulfilled, x.numRequired
        end)
    end
    if Q.IsPushableQuest then
        define("GetQuestLogPushable", function() local id = questAt(); return id and Q.IsPushableQuest(id) end)
    end
    if Q.AbandonQuest then define("AbandonQuest", Q.AbandonQuest) end
end

---------------------------------------------------------------------------
-- Sorts et livre de sorts
---------------------------------------------------------------------------
if C_Spell then
    if C_Spell.GetSpellInfo then
        define("GetSpellInfo", function(id)
            local s = id and C_Spell.GetSpellInfo(id)
            if not s then return nil end
            local rank = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id) or nil
            return s.name, rank, s.iconID, s.castTime, s.minRange, s.maxRange, s.spellID
        end)
    end
    define("GetSpellTexture", C_Spell.GetSpellTexture)
    define("IsSpellKnown", C_Spell.IsSpellKnown or (C_SpellBook and C_SpellBook.IsSpellKnown))
end

if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
    local SB = C_SpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    define("GetNumSpellTabs", SB.GetNumSpellBookSkillLines)
    define("GetSpellTabInfo", function(t)
        local l = SB.GetSpellBookSkillLineInfo(t)
        if not l then return nil end
        return l.name, l.iconID, l.itemIndexOffset, l.numSpellBookItems
    end)
    if SB.GetSpellBookItemInfo then
        define("GetSpellBookItemInfo", function(i)
            local x = SB.GetSpellBookItemInfo(i, bank)
            if not x then return nil end
            local kinds = Enum and Enum.SpellBookItemType
            local kind = "SPELL"
            if kinds and x.itemType == kinds.Flyout then kind = "FLYOUT" elseif kinds and x.itemType == kinds.FutureSpell then kind = "FUTURESPELL" end
            return kind, x.spellID or x.actionID
        end)
        define("GetSpellBookItemName", function(i)
            local x = SB.GetSpellBookItemInfo(i, bank)
            if not x then return nil end
            return x.name, x.subName
        end)
    end
end

---------------------------------------------------------------------------
-- Divers
---------------------------------------------------------------------------
if C_CVar then define("GetCVar", C_CVar.GetCVar) end
if C_AddOns then
    define("IsAddOnLoaded", C_AddOns.IsAddOnLoaded)
    define("GetAddOnMetadata", C_AddOns.GetAddOnMetadata)
end

-- Métiers : sans GetSkillLineInfo, on passe par GetProfessions / GetProfessionInfo (rangs et plafonds)
if not GetNumSkillLines and GetProfessions and GetProfessionInfo then
    PK.ProfessionsFallback = function()
        local list = {}
        local a, b, c, d, e, f = GetProfessions()
        for _, idx in ipairs({ a, b, c, d, e, f }) do
            local name, _, rank, max = GetProfessionInfo(idx)
            if name then list[#list + 1] = { name, rank, max } end
        end
        return list
    end
end

-- Valeurs « secrètes » (WoW Forever, comme Retail) : certaines infos d'unité (nom, identifiant, vie) sont
-- illisibles par les addons dans certaines situations ; y toucher provoque une erreur
function PK.Secret(v) return issecretvalue ~= nil and v ~= nil and issecretvalue(v) or false end
function PK.SafeUnit(fn, unit)
    if not fn then return nil end
    local ok, v = pcall(fn, unit)
    if not ok or PK.Secret(v) then return nil end
    return v
end

-- nom court sans royaume, en minuscules (comparaisons de noms de joueurs)
local function shortName(n)
    if type(n) ~= "string" or PK.Secret(n) then return nil end
    n = n:gsub("%-[^%-]*$", "")
    return n:lower()
end
PK.ShortName = shortName

-- vrai si ce nom (avec ou sans royaume) est le personnage joué ; marche même si UnitName est « secret »
local myNames = {}
local function learnMe()
    for _, fn in ipairs({ UnitName, GetUnitName, UnitFullName }) do
        if fn then
            local ok, v = pcall(fn, "player")
            local s = ok and shortName(v)
            if s then myNames[s] = true end
        end
    end
end
function PK.IsMe(name)
    local s = shortName(name)
    if not s then return false end
    learnMe()
    if myNames[s] then return true end
    if UnitIsUnit then
        local ok, v = pcall(UnitIsUnit, name, "player")
        if ok and v == true then return true end
    end
    return false
end

-- vrai si ce nom est un AUTRE joueur de mon groupe (party1..4)
function PK.IsPartyMate(name)
    local s = shortName(name)
    if not s or PK.IsMe(name) then return false end
    local readable = false
    for i = 1, 4 do
        local u = "party" .. i
        if UnitExists and UnitExists(u) then
            local n = PK.SafeUnit(UnitName, u)
            if n then
                readable = true
                if shortName(n) == s then return true end
            end
        end
    end
    -- noms illisibles (valeurs secrètes) : on se fie au seul test « ce n'est pas moi »
    return not readable
end

-- liste des fonctions recréées (pour /tr debug)
function PK:CompatList()
    return PK.compatDefined or {}
end

-- Fonctions du jeu utilisées par TaverneRoutes (relevé automatique du code) : /tr debug liste celles qui manquent,
-- et la liste est gardée dans la sauvegarde (TaverneRoutesDB.missingAPI) pour corriger les incompatibilités
PK.API_USED = { "AcceptQuest", "Ambiguate", "C_AddOns.GetAddOnMetadata", "C_AddOns.IsAddOnLoaded", "C_AddOns.LoadAddOn", "C_CVar.GetCVar", "C_ChatInfo.RegisterAddonMessagePrefix", "C_ChatInfo.SendAddonMessage", "C_Container.GetContainerItemID", "C_Container.GetContainerItemInfo", "C_Container.GetContainerItemLink", "C_Container.GetContainerNumSlots", "C_Container.GetItemCooldown", "C_Container.PickupContainerItem", "C_Container.UseContainerItem", "C_DeathInfo.GetCorpseMapPosition", "C_GossipInfo.GetActiveQuests", "C_GossipInfo.GetAvailableQuests", "C_GossipInfo.SelectActiveQuest", "C_GossipInfo.SelectAvailableQuest", "C_Item.EquipItemByName", "C_Item.GetItemCount", "C_Item.GetItemIconByID", "C_Item.GetItemInfo", "C_Item.GetItemInfoInstant", "C_Item.GetItemQualityColor", "C_Item.GetItemSpell", "C_Item.GetItemStats", "C_Item.IsEquippableItem", "C_Item.RequestLoadItemDataByID", "C_Map.GetBestMapForUnit", "C_Map.GetPlayerMapPosition", "C_Map.GetWorldPosFromMapPos", "C_QuestLog.GetQuestInfo", "C_QuestLog.IsQuestFlaggedCompleted", "C_Spell.GetSpellDescription", "C_Spell.GetSpellInfo", "C_Spell.GetSpellName", "C_Spell.GetSpellSubtext", "C_Spell.GetSpellTexture", "C_Spell.IsSpellKnown", "C_Spell.RequestLoadSpellData", "C_SpellBook.GetNumSpellBookSkillLines", "C_SpellBook.IsSpellKnown", "C_Timer.After", "C_Timer.NewTicker", "ChatEdit_InsertLink", "ChatFrame_OpenChat", "CompleteQuest", "ConfirmAcceptQuest", "CreateColor", "CreateFont", "CreateVector2D", "EquipItemByName", "GetActiveQuestID", "GetActiveTitle", "GetAvailableQuestInfo", "GetBindLocation", "GetBuildInfo", "GetCVar", "GetContainerItemLink", "GetContainerNumSlots", "GetCursorPosition", "GetInventoryItemCount", "GetInventoryItemID", "GetInventoryItemLink", "GetItemCount", "GetItemIcon", "GetItemInfo", "GetItemStats", "GetLocale", "GetLootSlotLink", "GetLootSourceInfo", "GetMaxPlayerLevel", "GetNumActiveQuests", "GetNumAvailableQuests", "GetNumLootItems", "GetNumQuestChoices", "GetNumQuestLeaderBoards", "GetNumQuestLogEntries", "GetNumSpellTabs", "GetPlayerFacing", "GetQuestDifficultyColor", "GetQuestID", "GetQuestItemLink", "GetQuestLogLeaderBoard", "GetQuestLogPushable", "GetQuestLogTitle", "GetQuestReward", "GetRealZoneText", "GetSpellBookItemInfo", "GetSpellBookItemName", "GetSpellDescription", "GetSpellInfo", "GetSpellTabInfo", "GetSpellTexture", "GetTime", "GetTitleText", "GetXPExhaustion", "InCombatLockdown", "IsControlKeyDown", "IsInGroup", "IsInInstance", "IsInRaid", "IsPlayerSpell", "IsIndoors", "IsQuestCompletable", "IsQuestFlaggedCompleted", "IsResting", "IsShiftKeyDown", "PlaySound", "QuestLogPushQuest", "RaidNotice_AddMessage", "ReloadUI", "SelectActiveQuest", "SelectAvailableQuest", "SelectQuestLogEntry", "ShowUIPanel", "UnitAffectingCombat", "UnitCanAttack", "UnitClass", "UnitClassification", "UnitExists", "UnitFactionGroup", "UnitGUID", "UnitHealth", "UnitHealthMax", "UnitInParty", "UnitInRange", "UnitIsAFK", "UnitIsConnected", "UnitIsDead", "UnitIsDeadOrGhost", "UnitIsGhost", "UnitIsPlayer", "UnitLevel", "UnitName", "UnitRace", "UnitXP", "UnitXPMax" }
function PK:MissingAPI()
    local miss = {}
    for _, name in ipairs(self.API_USED) do
        local ns, fn = name:match("^(C_%w+)%.(%w+)$")
        local ok
        if ns then ok = _G[ns] and _G[ns][fn] else ok = _G[name] end
        if ok == nil then miss[#miss + 1] = name end
    end
    return miss
end

-- Infobulles d'objet : TooltipDataProcessor sur les clients récents (WoW Forever), sinon OnTooltipSetItem
function PK:HookItemTooltip(fn)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
            if tt == GameTooltip or tt == ItemRefTooltip then fn(tt) end
        end)
        return
    end
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tt and tt.HookScript then pcall(tt.HookScript, tt, "OnTooltipSetItem", fn) end
    end
end
