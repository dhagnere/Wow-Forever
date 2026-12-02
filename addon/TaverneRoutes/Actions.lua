-- TaverneRoutes - Boutons d'action de l'étape (barre déplaçable, touches assignables) :
--   objet de quête à utiliser · cible des monstres / du PNJ de l'étape · objet ramassé qui lance une quête ·
--   pierre de foyer quand le guide dit de rentrer.
-- Boutons sécurisés : leurs réglages ne changent que hors combat (mis à jour à la sortie du combat).
-- Infobulle des objets dont une quête du guide a besoin : « ne pas vendre ».
local _, PK = ...
local L, LF = PK.L, PK.LF

local HEARTHSTONE = 6948
local SIZE = 36
local bar
local buttons = {}
local pending, dirty
local targetNames, targetIndex = {}, 1

local function db() PK.db.actions = PK.db.actions or {}; return PK.db.actions end
function PK:ActionsEnabled() return db().enabled ~= false end

local function inCombat() return InCombatLockdown and InCombatLockdown() end

local function bagSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end
local function bagItemID(bag, slot)
    if C_Container and C_Container.GetContainerItemID then return C_Container.GetContainerItemID(bag, slot) end
end
local function bagQuestInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemQuestInfo then
        local ok, info = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
        if ok and type(info) == "table" then return info end
    end
end
local function count(id) return (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id)) or (GetItemCount and GetItemCount(id)) or 0 end
local function usable(id) return GetItemSpell and GetItemSpell(id) ~= nil end
local function icon(id)
    return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
        or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- quêtes concernées par l'étape en cours (dans le journal)
local function stepQuests(step)
    local out, seen = {}, {}
    if not step then return out end
    for _, key in ipairs({ "complete", "turnin", "accept" }) do
        for _, q in ipairs(step[key] or {}) do
            if type(q) == "number" and not seen[q] and PK:IsInLog(q) then seen[q] = true; out[#out + 1] = q end
        end
    end
    return out
end

-- objet à utiliser pour l'étape : objet spécial du journal, objets fournis par la quête, objet de quête utilisable
function PK:StepUseItem(step)
    step = step or self:GetCurrentStep()
    local quests = stepQuests(step)
    for _, q in ipairs(quests) do
        local e = self.questLog and self.questLog[q]
        if e and e.index and GetQuestLogSpecialItemInfo then
            local ok, link = pcall(GetQuestLogSpecialItemInfo, e.index)
            local id = ok and type(link) == "string" and tonumber(link:match("item:(%d+)"))
            if id and count(id) > 0 then return id, q end
        end
    end
    for _, q in ipairs(quests) do
        local it = self.questItems and self.questItems[q]
        for _, list in ipairs(it or {}) do
            for _, id in ipairs(list) do
                if count(id) > 0 and usable(id) then return id, q end
            end
        end
    end
    -- objet de quête du sac lié à une quête de l'étape et utilisable
    local want = {}
    for _, q in ipairs(quests) do want[q] = true end
    for bag = 0, 4 do
        for slot = 1, bagSlots(bag) do
            local id = bagItemID(bag, slot)
            if id then
                local info = bagQuestInfo(bag, slot)
                if info and info.questID and want[info.questID] and usable(id) then return id, info.questID end
            end
        end
    end
end

-- objet ramassé qui lance une quête pas encore prise
function PK:QuestStarterItem()
    for bag = 0, 4 do
        for slot = 1, bagSlots(bag) do
            local info = bagQuestInfo(bag, slot)
            if info and info.questID and not info.isActive and not self:IsTurnedIn(info.questID) then
                return bagItemID(bag, slot), info.questID
            end
        end
    end
end

-- noms à cibler : monstres de l'étape (tuer, ramasser sur), sinon son PNJ
function PK:StepTargetNames(step)
    step = step or self:GetCurrentStep()
    local names, seen = {}, {}
    local function add(n)
        if type(n) == "string" and n ~= "" then
            n = L(n)
            if not seen[n] then seen[n] = true; names[#names + 1] = n end
        end
    end
    if step then
        local quests = {}
        for _, q in ipairs(step.complete or {}) do quests[#quests + 1] = q end
        local pq = self.PendingObjective and self:PendingObjective(step)
        if pq then quests[#quests + 1] = pq end
        for _, q in ipairs(quests) do
            if not self:IsObjectivesDone(q) then
                for _, h in ipairs((self.questHow or {})[q] or {}) do
                    if h[1] == "kill" or h[1] == "loot" then for _, n in ipairs(h[3] or {}) do add(n) end end
                end
            end
        end
        if #names == 0 and step.npc then add(step.npc) end
    end
    return names
end

-- monstres de l'étape avec leur identifiant (portrait) : { { id, nom dans la langue du jeu } }
function PK:StepTargetMobs(step)
    step = step or self:GetCurrentStep()
    local out, seen = {}, {}
    if not step then return out end
    local wanted = {}
    for _, n in ipairs(self:StepTargetNames(step)) do wanted[n] = true end
    local quests = {}
    for _, q in ipairs(step.complete or {}) do quests[#quests + 1] = q end
    local pq = self.PendingObjective and self:PendingObjective(step)
    if pq then quests[#quests + 1] = pq end
    for pass = 1, 2 do
        for _, q in ipairs(quests) do
            if not self:IsObjectivesDone(q) then
                for _, t in ipairs((self.questTargets or {})[q] or {}) do
                    local name = L(t[2])
                    if not seen[t[1]] and (pass == 2 or wanted[name]) then
                        seen[t[1]] = true
                        out[#out + 1] = { id = t[1], name = name, q = q }
                    end
                end
            end
        end
        if #out > 0 then break end
    end
    while #out > 4 do table.remove(out) end
    return out
end

local function macroFor(names, first)
    local lines = { "/cleartarget" }
    -- la dernière ligne trouvée l'emporte : le nom choisi en dernier
    local n = #names
    for i = 1, n do
        local k = ((first - 1 + i) % n) + 1
        lines[#lines + 1] = "/targetexact " .. names[k]
    end
    return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Barre et boutons
---------------------------------------------------------------------------
local function makeButton(key, tip)
    local b = CreateFrame("Button", "TaverneRoutes" .. key .. "Button", bar, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.border = b:CreateTexture(nil, "OVERLAY")
    b.border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    b.border:SetPoint("TOPLEFT", -15, 15); b.border:SetPoint("BOTTOMRIGHT", 15, -15)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.hotkey = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    b.hotkey:SetPoint("TOPRIGHT", -2, -2)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints()
    b.glow = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.glow:SetBlendMode("ADD")
    b.glow:SetAllPoints()
    b.glow:Hide()
    b.key = key
    b.tip = tip
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.itemID then GameTooltip:SetItemByID(self.itemID) else GameTooltip:SetText(self.tip(), 1, 1, 1, 1, true) end
        local k = GetBindingKey and GetBindingKey("CLICK " .. self:GetName() .. ":LeftButton")
        GameTooltip:AddLine(k and LF("Touche : %s", k) or L("Touche assignable : Options du jeu > Raccourcis > AddOns > TaverneRoutes"), 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    buttons[key] = b
    return b
end

local function setItem(b, id)
    b.itemID = id
    b:SetAttribute("type", "item")
    b:SetAttribute("item", id and ("item:" .. id) or nil)
    b.icon:SetTexture(id and icon(id) or nil)
end

local function refreshCounts()
    for _, b in pairs(buttons) do
        if b:IsShown() and b.itemID then
            local n = count(b.itemID)
            b.count:SetText(n > 1 and n or "")
            local start, dur = 0, 0
            if C_Container and C_Container.GetItemCooldown then start, dur = C_Container.GetItemCooldown(b.itemID) end
            if b.cd.SetCooldown and start and dur and dur > 1.5 then b.cd:SetCooldown(start, dur) end
        end
        local k = GetBindingKey and GetBindingKey("CLICK " .. b:GetName() .. ":LeftButton")
        b.hotkey:SetText(k and (GetBindingText and GetBindingText(k, true) or k) or "")
    end
end

local function layout()
    local x = 0
    for _, key in ipairs({ "Item", "Starter", "Target", "Hearth" }) do
        local b = buttons[key]
        if b and b:IsShown() then
            b:ClearAllPoints()
            b:SetPoint("LEFT", bar, "LEFT", x, 0)
            x = x + SIZE + 6
        end
    end
    bar:SetWidth(math.max(SIZE, x - 6))
end

local function update()
    pending = false
    if not bar then return end
    if inCombat() then dirty = true; return end
    dirty = false
    local on = PK:ActionsEnabled() and PK.db.ui and PK.db.ui.shown ~= false
    local step = PK:GetCurrentStep()
    -- objet de l'étape
    local id = on and PK:StepUseItem(step)
    if id then setItem(buttons.Item, id); buttons.Item:Show() else buttons.Item:Hide(); buttons.Item.itemID = nil end
    -- objet qui lance une quête : brille jusqu'à ce que la quête soit prise
    local sid = on and db().starters ~= false and PK:QuestStarterItem()
    if sid and sid ~= id then
        setItem(buttons.Starter, sid); buttons.Starter.glow:Show(); buttons.Starter:Show()
    else buttons.Starter:Hide(); buttons.Starter.itemID = nil end
    -- cible
    targetNames = on and db().target ~= false and PK:StepTargetNames(step) or {}
    if #targetNames > 0 then
        if targetIndex > #targetNames then targetIndex = 1 end
        local b = buttons.Target
        b:SetAttribute("type", "macro")
        b:SetAttribute("macrotext", macroFor(targetNames, targetIndex))
        if b.SetNormalTexture then b:SetNormalTexture(nil) end
        if b.GetNormalTexture then
            local nt = b:GetNormalTexture()
            if nt then nt:SetAlpha(0) end
        end
        b.icon:SetTexture("Interface\\AddOns\\TaverneRoutes\\Media\\diamant.tga")
        b.icon:SetVertexColor(PK.S.C.accent[1], PK.S.C.accent[2], PK.S.C.accent[3], 1)
        b:Show()
    else buttons.Target:Hide() end
    -- un seul bouton de ciblage, sans image de monstre
    -- pierre de foyer quand l'étape dit de rentrer
    if on and step and step.hearth and count(HEARTHSTONE) > 0 then
        setItem(buttons.Hearth, HEARTHSTONE); buttons.Hearth:Show()
    else buttons.Hearth:Hide(); buttons.Hearth.itemID = nil end
    layout()
    local any = buttons.Item:IsShown() or buttons.Starter:IsShown() or buttons.Target:IsShown() or buttons.Hearth:IsShown()
    bar:SetShown(any)
    refreshCounts()
end

function PK:UpdateActions()
    if pending then return end
    pending = true
    if C_Timer and C_Timer.After then C_Timer.After(0.1, update) else update() end
end

local function create()
    bar = CreateFrame("Frame", "TaverneRoutesActionBar", UIParent)
    bar:SetSize(SIZE, SIZE)
    bar:SetFrameStrata("MEDIUM")
    local p = db().point
    if p then bar:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    elseif _G.TaverneRoutesArrow then bar:SetPoint("TOP", _G.TaverneRoutesArrow, "BOTTOM", 0, -8)
    else bar:SetPoint("CENTER", UIParent, "CENTER", 0, -200) end
    -- poignée pour déplacer la barre (les boutons sécurisés gardent le clic)
    local handle = CreateFrame("Frame", nil, bar)
    handle:SetSize(10, SIZE)
    handle:SetPoint("RIGHT", bar, "LEFT", -2, 0)
    handle.tex = handle:CreateTexture(nil, "ARTWORK")
    handle.tex:SetAllPoints()
    handle.tex:SetColorTexture(1, 0.82, 0.3, 0.25)
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    bar:SetMovable(true)
    bar:SetClampedToScreen(true)
    handle:SetScript("OnDragStart", function() if not (PK.db.ui.locked or inCombat()) then bar:StartMoving() end end)
    handle:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        local a, _, rp, x, y = bar:GetPoint()
        db().point = { a, rp, x, y }
    end)
    handle:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(L("Glisser pour déplacer les boutons de TaverneRoutes"), 1, 1, 1); GameTooltip:Show()
    end)
    handle:SetScript("OnLeave", function() GameTooltip:Hide() end)

    makeButton("Item", function() return L("Objet de l'étape") end)
    makeButton("Starter", function() return L("Objet qui lance une quête : clique pour la lire") end)
    local t = makeButton("Target", function()
        return #targetNames > 0 and LF("Cibler : %s", table.concat(targetNames, ", ")) or L("Cibler")
    end)
    -- chaque clic passe au nom suivant (réglage modifiable hors combat seulement)
    t:HookScript("PostClick", function(_, _, down)
        if down or inCombat() or #targetNames < 2 then return end
        targetIndex = targetIndex % #targetNames + 1
        t:SetAttribute("macrotext", macroFor(targetNames, targetIndex))
    end)
    makeButton("Hearth", function() return L("Pierre de foyer") end)
    bar:Hide()

    _G["BINDING_NAME_CLICK TaverneRoutesItemButton:LeftButton"] = L("Utiliser l'objet de l'étape")
    _G["BINDING_NAME_CLICK TaverneRoutesTargetButton:LeftButton"] = L("Cibler le monstre ou le PNJ de l'étape")
    _G["BINDING_NAME_CLICK TaverneRoutesStarterButton:LeftButton"] = L("Lire l'objet qui lance une quête")
    _G["BINDING_NAME_CLICK TaverneRoutesHearthButton:LeftButton"] = L("Pierre de foyer (étape du guide)")
end

PK:OnInit(function()
    create()
    PK:UpdateActions()
end)

for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "PLAYER_ENTERING_WORLD", "UPDATE_BINDINGS" }) do
    PK:On(ev, function() PK:UpdateActions() end)
end
PK:On("PLAYER_REGEN_ENABLED", function() if dirty then PK:UpdateActions() end end)
PK:On("BAG_UPDATE_COOLDOWN", function() if bar and bar:IsShown() then refreshCounts() end end)

function PK:ActionsCommand(arg)
    arg = (arg or ""):lower()
    local d = db()
    if arg == "cible" or arg == "target" then d.target = d.target == false
    elseif arg == "butin" or arg == "starters" then d.starters = d.starters == false
    elseif arg == "reset" then d.point = nil; if bar and not inCombat() then bar:ClearAllPoints(); bar:SetPoint("CENTER", UIParent, "CENTER", 0, -200) end
    else d.enabled = not self:ActionsEnabled() end
    self:Print(self:ActionsEnabled() and L("Boutons d'action : affichés quand l'étape en a besoin (objet, cible, butin de quête, foyer).")
        or L("Boutons d'action : masqués."))
    self:UpdateActions()
    if self.UpdateOptions then self:UpdateOptions() end
end

---------------------------------------------------------------------------
-- Infobulle : objet dont une quête du journal (ou du guide) a besoin
---------------------------------------------------------------------------
local needIndex
local function buildNeed()
    needIndex = {}
    for q, lists in pairs(PK.questItems or {}) do
        for _, list in ipairs(lists) do
            for _, id in ipairs(list) do
                needIndex[id] = needIndex[id] or {}
                table.insert(needIndex[id], q)
            end
        end
    end
end

function PK:ItemNeededBy(id)
    if not needIndex then buildNeed() end
    for _, q in ipairs(needIndex[id] or {}) do
        if self:IsInLog(q) or (self.guideQuests and self.guideQuests[q] and not self:IsTurnedIn(q)) then return q end
    end
end

PK:OnInit(function()
    PK:HookItemTooltip(function(tt)
        if not (PK.db and PK:ActionsEnabled()) then return end
        local _, link = tt:GetItem()
        local id = link and tonumber(link:match("item:(%d+)"))
        local q = id and PK:ItemNeededBy(id)
        if q then
            tt:AddLine(LF("|cffe0a23bTaverneRoutes|r : pour « %s » — ne pas vendre", PK:GetQuestName(q) or q), 1, 0.82, 0.3, true)
            tt:Show()
        end
    end)
end)
