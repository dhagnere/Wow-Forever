-- TaverneRoutes - Monstres de quête : icône sur leur barre de nom et ligne dans leur infobulle
-- (« pour « Les Maudits » : 4/6 »), quand une quête du journal en a besoin.
local _, PK = ...
local L, LF = PK.L, PK.LF

local byName -- [nom dans la langue du jeu] = { quêtes }
local function build()
    byName = {}
    for name, quests in pairs(PK.questMobs or {}) do
        for _, n in ipairs({ name, L(name) }) do
            byName[n] = byName[n] or {}
            for _, q in ipairs(quests) do table.insert(byName[n], q) end
        end
    end
end

local function secret(v) return issecretvalue and issecretvalue(v) end

local function unitName(unit)
    local ok, name = pcall(UnitName, unit)
    if not ok or name == nil or secret(name) or type(name) ~= "string" then return nil end
    return name
end

-- quêtes du journal (objectifs pas finis) qui ont besoin de ce monstre
function PK:QuestsForMob(name)
    if not name then return nil end
    if not byName then build() end
    local list = byName[name]
    if not list then return nil end
    local out
    for _, q in ipairs(list) do
        if self:IsInLog(q) and not self:IsObjectivesDone(q) then out = out or {}; out[#out + 1] = q end
    end
    return out
end

local function db()
    PK.db.questMobs = PK.db.questMobs or {}
    local d = PK.db.questMobs
    if d.plates == nil then d.plates = true end
    if d.tooltip == nil then d.tooltip = true end
    return d
end

---------------------------------------------------------------------------
-- Barres de nom
---------------------------------------------------------------------------
local icons = {}
local function plateIcon(unit)
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
    if not plate then return nil end
    local f = icons[plate]
    if not f then
        f = plate:CreateTexture(nil, "OVERLAY")
        f:SetSize(18, 18)
        f:SetPoint("BOTTOM", plate, "TOP", 0, -2)
        f:SetTexture("Interface\\GossipFrame\\AvailableQuestIcon")
        f:Hide() -- une texture neuve est visible : cachée tant qu'on n'a pas vérifié le monstre
        icons[plate] = f
    end
    return f
end

-- icône seulement sur un monstre attaquable (pas un joueur) dont une quête du journal a besoin
local function wanted(unit)
    if UnitIsPlayer and UnitIsPlayer(unit) then return false end
    local canAttack = UnitCanAttack and UnitCanAttack("player", unit)
    if secret(canAttack) or canAttack ~= true then return false end
    return PK:QuestsForMob(unitName(unit)) ~= nil
end

local function updatePlate(unit)
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
    if plate and icons[plate] then icons[plate]:Hide() end
    if not (PK.db and db().plates) then return end
    local ok, show = pcall(wanted, unit)
    if not (ok and show) then return end
    pcall(function() local f = plateIcon(unit); if f then f:Show() end end)
end

PK:On("NAME_PLATE_UNIT_ADDED", function(_, unit) updatePlate(unit) end)
PK:On("NAME_PLATE_UNIT_REMOVED", function(_, unit)
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
    if plate and icons[plate] then icons[plate]:Hide() end
end)
PK:On("QUEST_LOG_UPDATE", function()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit then updatePlate(unit) end
    end
end)

---------------------------------------------------------------------------
-- Infobulle des monstres
---------------------------------------------------------------------------
local function onUnitTooltip(tt)
    if not (PK.db and db().tooltip) then return end
    pcall(function()
        local unit = "mouseover"
        if tt.GetUnit then
            local _, u = tt:GetUnit()
            if u and not secret(u) then unit = u end
        end
        local qs = PK:QuestsForMob(unitName(unit))
        if not qs then return end
        for _, q in ipairs(qs) do
            local goal = ""
            local e = PK.questLog and PK.questLog[q]
            if e and e.index and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
                for i = 1, GetNumQuestLeaderBoards(e.index) or 0 do
                    local txt, _, done = GetQuestLogLeaderBoard(i, e.index)
                    if type(txt) == "string" and not done then goal = goal .. " — " .. txt end
                end
            end
            tt:AddLine(LF("|cffe0a23bTaverneRoutes|r : pour « %s »%s", PK:GetQuestName(q) or q, goal), 1, 0.82, 0.3, true)
        end
        tt:Show()
    end)
end

PK:OnInit(function()
    db()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) if tt == GameTooltip then onUnitTooltip(tt) end end)
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", onUnitTooltip)
    end
end)

function PK:QuestMobsCommand(arg)
    arg = (arg or ""):lower()
    local d = db()
    if arg == "infobulle" or arg == "tooltip" then d.tooltip = not d.tooltip
    else
        d.plates = not d.plates
        if not d.plates then for _, f in pairs(icons) do f:Hide() end end
    end
    self:Print(LF("Monstres de quête : icône sur la barre de nom %s, infobulle %s.",
        d.plates and L("activée") or L("désactivée"), d.tooltip and L("activée") or L("désactivée")))
end
