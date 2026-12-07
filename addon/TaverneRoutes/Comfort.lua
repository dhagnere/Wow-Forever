-- TaverneRoutes - Automatismes de confort (chacun réglable, Maj maintenue = on ne touche à rien) :
--   vente des objets gris, réparation (banque de guilde au choix), vol conseillé vers l'étape (et départ
--   automatique au choix), dialogues à une seule option, invocations et résurrections, refus des duels et des
--   invitations de guilde, « Tout apprendre » chez le maître, rappel de la monture au niveau 40.
local _, PK = ...
local L, LF = PK.L, PK.LF

local DEFAULTS = {
    sellGrey = true, repair = true, guildRepair = false,
    flightHint = true, flightTake = false,
    skipGossip = true,
    summons = false, resurrect = false,
    declineDuels = false, declineGuild = false,
    trainAll = true, riding = true,
}

local function db()
    PK.db.comfort = PK.db.comfort or {}
    local c = PK.db.comfort
    for k, v in pairs(DEFAULTS) do if c[k] == nil then c[k] = v end end
    return c
end
function PK:ComfortOn(key) return self.db and db()[key] and true or false end

local function shift() return IsShiftKeyDown and IsShiftKeyDown() end
local function money(c)
    if GetCoinTextureString then return GetCoinTextureString(c) end
    return string.format("%d po %d pa %d pc", math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end

---------------------------------------------------------------------------
-- Marchand : objets gris, réparation
---------------------------------------------------------------------------
local function bagSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

function PK:SellGreyItems()
    local total, n = 0, 0
    for bag = 0, 4 do
        for slot = 1, bagSlots(bag) do
            local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
            if type(info) == "table" and info.quality == 0 and not info.hasNoValue and not info.isLocked then
                local id = info.itemID
                if not (id and self.ItemNeededBy and self:ItemNeededBy(id)) then
                    local price = id and select(11, GetItemInfo(id)) or 0
                    total = total + (price or 0) * (info.stackCount or 1)
                    n = n + 1
                    C_Container.UseContainerItem(bag, slot)
                end
            end
        end
    end
    if n > 0 then self:Notify(LF("Objets gris vendus : %d (%s).", n, money(total))) end
end

PK:On("MERCHANT_SHOW", function()
    if not PK.db or shift() then return end
    local c = db()
    if c.sellGrey then PK:SellGreyItems() end
    if c.repair and CanMerchantRepair and CanMerchantRepair() and GetRepairAllCost then
        local cost, can = GetRepairAllCost()
        if can and cost and cost > 0 then
            local guild = c.guildRepair and CanGuildBankRepair and CanGuildBankRepair()
            if guild or (GetMoney and GetMoney() >= cost) then
                RepairAllItems(guild and true or nil)
                PK:Notify(guild and LF("Réparé par la banque de guilde : %s.", money(cost)) or LF("Réparé : %s.", money(cost)))
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Maître de vol : vol le plus proche de la destination du guide
---------------------------------------------------------------------------
local function taxiNodes()
    local out = {}
    local mapID = GetTaxiMapID and GetTaxiMapID()
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and mapID then
        for _, n in ipairs(C_TaxiMap.GetAllTaxiNodes(mapID) or {}) do
            if n.position then
                local x, y = n.position:GetXY()
                out[#out + 1] = { slot = n.slotIndex, name = n.name, state = n.state, x = x, y = y, map = mapID }
            end
        end
    elseif NumTaxiNodes then
        for i = 1, NumTaxiNodes() do
            local x, y = TaxiNodePosition(i)
            out[#out + 1] = { slot = i, name = TaxiNodeName(i), type = TaxiNodeGetType(i), x = x, y = y, map = mapID }
        end
    end
    return out
end

local function reachable(n)
    if n.type then return n.type == "REACHABLE" end
    -- Enum.FlightPathState : 0 = actuel, 1 = accessible, 2 = inaccessible
    return n.state == 1 or (Enum and Enum.FlightPathState and n.state == Enum.FlightPathState.Reachable)
end
local function isCurrent(n)
    if n.type then return n.type == "CURRENT" end
    return n.state == 0
end

function PK:SuggestedFlight()
    local t = self:GetTarget()
    if t and t.destCont and t.destWx then t = { cont = t.destCont, wx = t.destWx, wy = t.destWy } end -- flèche sur un maître de vol (Guide.lua)
    if not (t and t.cont and t.wx) then return nil end
    local here
    local best, bestD
    for _, n in ipairs(taxiNodes()) do
        if n.map and n.x and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
            local cont, pos = C_Map.GetWorldPosFromMapPos(n.map, CreateVector2D(n.x, n.y))
            if cont == t.cont and pos then
                local wx, wy = pos:GetXY()
                local d = math.sqrt((wx - t.wx) ^ 2 + (wy - t.wy) ^ 2)
                if isCurrent(n) then here = d
                elseif reachable(n) and (not bestD or d < bestD) then best, bestD = n, d end
            end
        end
    end
    -- seulement si le vol rapproche nettement de la destination
    if best and here and bestD < here * 0.6 and here > 500 then return best, bestD end
end

PK:On("TAXIMAP_OPENED", function()
    if not PK.db or shift() then return end
    local c = db()
    if not (c.flightHint or c.flightTake) then return end
    if C_Timer then C_Timer.After(0.2, function()
        local n = PK:SuggestedFlight()
        if not n then return end
        if c.flightTake and TakeTaxiNode and not (InCombatLockdown and InCombatLockdown()) then
            PK:Notify(LF("Vol vers %s (destination du guide).", n.name or "?"))
            TakeTaxiNode(n.slot)
        else
            PK:Notify(LF("Vol conseillé : %s (le plus proche de l'étape).", n.name or "?"))
        end
    end) end
end)

---------------------------------------------------------------------------
-- Dialogues à une seule option (PNJ sans quête)
---------------------------------------------------------------------------
local SAFE_ICON = { [132050] = true, [132057] = true } -- bavardage, vol
PK:On("GOSSIP_SHOW", function()
    if not (PK.db and db().skipGossip) or shift() then return end
    if not (C_GossipInfo and C_GossipInfo.GetOptions) then return end
    local avail = C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests() or {}
    local active = C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests() or {}
    if #avail > 0 or #active > 0 then return end
    local opts = C_GossipInfo.GetOptions() or {}
    if #opts ~= 1 then return end
    local o = opts[1]
    -- jamais d'option à confirmer, de lien de foyer ni de banque : seulement bavardage et maître de vol
    local okType = (o.icon and SAFE_ICON[o.icon]) or o.type == "gossip" or o.type == "taxi"
    if not okType or (o.flags and o.flags ~= 0) then return end
    if C_GossipInfo.SelectOption and o.gossipOptionID then C_GossipInfo.SelectOption(o.gossipOptionID) end
end)

---------------------------------------------------------------------------
-- Invocations, résurrections, duels, guildes
---------------------------------------------------------------------------
PK:On("CONFIRM_SUMMON", function()
    if not (PK.db and db().summons) then return end
    if C_Timer then C_Timer.After(0.5, function()
        if C_SummonInfo and C_SummonInfo.ConfirmSummon and not (UnitAffectingCombat and UnitAffectingCombat("player")) then
            C_SummonInfo.ConfirmSummon(); if StaticPopup_Hide then StaticPopup_Hide("CONFIRM_SUMMON") end
        end
    end) end
end)
PK:On("RESURRECT_REQUEST", function()
    if not (PK.db and db().resurrect) then return end
    if AcceptResurrect then AcceptResurrect(); if StaticPopup_Hide then StaticPopup_Hide("RESURRECT_NO_TIMER"); StaticPopup_Hide("RESURRECT") end end
end)
PK:On("DUEL_REQUESTED", function(_, who)
    if not (PK.db and db().declineDuels) then return end
    if CancelDuel then CancelDuel(); if StaticPopup_Hide then StaticPopup_Hide("DUEL_REQUESTED") end end
    PK:Notify(LF("Duel refusé (%s).", who or "?"))
end)
PK:On("GUILD_INVITE_REQUEST", function(_, who, guild)
    if not (PK.db and db().declineGuild) then return end
    if DeclineGuild then DeclineGuild(); if StaticPopup_Hide then StaticPopup_Hide("GUILD_INVITE") end end
    PK:Notify(LF("Invitation de guilde refusée (%s, %s).", who or "?", guild or "?"))
end)

---------------------------------------------------------------------------
-- Maître de classe : « Tout apprendre »
---------------------------------------------------------------------------
local trainBtn
function PK:TrainAll()
    -- un seul achat par appel : la liste du maître change après chaque achat (rappelé tant qu'il reste quelque chose)
    if not (GetNumTrainerServices and GetTrainerServiceInfo and BuyTrainerService) then return 0, 0 end
    for i = 1, GetNumTrainerServices() do
        local _, _, kind = GetTrainerServiceInfo(i)
        if kind == "available" then
            local c = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0
            if not GetMoney or GetMoney() >= c then
                BuyTrainerService(i)
                return 1, c
            end
        end
    end
    return 0, 0
end

PK:On("TRAINER_SHOW", function()
    if not (PK.db and db().trainAll) then return end
    local parent = _G.ClassTrainerFrame
    if not parent or not CreateFrame then return end
    if not trainBtn then
        trainBtn = CreateFrame("Button", "TaverneRoutesTrainAllButton", parent, "UIPanelButtonTemplate")
        trainBtn:SetSize(110, 22)
        trainBtn:SetText(L("Tout apprendre"))
        trainBtn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -30, -28)
        trainBtn:SetScript("OnClick", function()
            local total, spent = 0, 0
            local function step()
                local n, c = PK:TrainAll()
                total, spent = total + (n or 0), spent + (c or 0)
                if n and n > 0 and total < 40 and C_Timer then C_Timer.After(0.3, step)
                elseif total > 0 then PK:Print(LF("Appris : %d sort(s) pour %s.", total, money(spent)))
                else PK:Print(L("Rien à apprendre pour l'instant (niveau ou argent).")) end
            end
            step()
        end)
    end
    trainBtn:Show()
end)

---------------------------------------------------------------------------
-- Monture : niveau 40 (environ 100 po avec l'apprentissage et la monture)
---------------------------------------------------------------------------
PK:On("PLAYER_LEVEL_UP", function(_, lvl)
    if not (PK.db and db().riding) then return end
    lvl = tonumber(lvl) or (UnitLevel and UnitLevel("player")) or 0
    if lvl == 38 then
        PK:Notify(L("Monture au niveau 40 : prévois environ 100 po (apprentissage + monture)."))
    elseif lvl == 40 then
        PK:Notify(L("Niveau 40 : tu peux apprendre la monte chez le maître de monte de ta race (environ 100 po avec la monture)."))
    end
end)

---------------------------------------------------------------------------
-- Commande
---------------------------------------------------------------------------
local KEYS = {
    gris = "sellGrey", grey = "sellGrey", reparer = "repair", ["réparer"] = "repair", repair = "repair",
    guilde = "guildRepair", vol = "flightHint", flight = "flightHint", volauto = "flightTake",
    dialogue = "skipGossip", gossip = "skipGossip", invocation = "summons", summon = "summons",
    rez = "resurrect", resurrection = "resurrect", duel = "declineDuels", invitguilde = "declineGuild",
    apprendre = "trainAll", train = "trainAll", monture = "riding",
}
PK.COMFORT_LABELS = {
    { "sellGrey", function() return L("Vendre les objets gris") end },
    { "repair", function() return L("Réparer chez le marchand") end },
    { "guildRepair", function() return L("Réparer avec la banque de guilde") end },
    { "flightHint", function() return L("Conseiller le vol vers l'étape") end },
    { "flightTake", function() return L("Prendre ce vol automatiquement") end },
    { "skipGossip", function() return L("Passer les dialogues à une seule option") end },
    { "summons", function() return L("Accepter les invocations") end },
    { "resurrect", function() return L("Accepter les résurrections") end },
    { "declineDuels", function() return L("Refuser les duels") end },
    { "declineGuild", function() return L("Refuser les invitations de guilde") end },
    { "trainAll", function() return L("Bouton « Tout apprendre » chez le maître") end },
    { "riding", function() return L("Rappel de la monture (niveau 40)") end },
}

function PK:ComfortCommand(arg)
    arg = (arg or ""):lower()
    local c = db()
    local key = KEYS[arg]
    if key then
        c[key] = not c[key]
        for _, e in ipairs(PK.COMFORT_LABELS) do
            if e[1] == key then self:Print(LF("%s : %s", e[2](), c[key] and L("activé") or L("désactivé"))) end
        end
    else
        local parts = {}
        for _, e in ipairs(PK.COMFORT_LABELS) do
            parts[#parts + 1] = (c[e[1]] and "|cff40ff40" or "|cff808080") .. e[2]() .. "|r"
        end
        self:Print(L("Confort (/tr confort gris|reparer|guilde|vol|volauto|dialogue|invocation|rez|duel|invitguilde|apprendre|monture) :"))
        self:Print(table.concat(parts, " · "))
    end
    if self.UpdateOptions then self:UpdateOptions() end
end

PK:OnInit(function() db() end)
