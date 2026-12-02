-- TaverneRoutes - Fenêtres regroupées en onglets : Guide · Quêtes · Métiers dans la même fenêtre.
-- Les onglets sont en haut de la fenêtre, sous l'en-tête et la barre de progression.
-- Les fenêtres Suivi et Métiers sont « rangées » dans la fenêtre du guide (même cadre, même place) ;
-- /tr onglets les rend à nouveau séparées.
local _, PK = ...
local L, LF = PK.L, PK.LF

local HEADER_H = 32
local TAB_H = 28       -- hauteur de la barre d'onglets (pastilles de 24 dans une piste de 28)
local TAB_GAP = 10     -- marge au-dessus (8) et en dessous (2) de la piste
local TABS = {
    { key = "guide", label = "Guide" },
    { key = "quests", label = "Quêtes" },
    { key = "prof", label = "Métiers" },
}
local strip

function PK:TabsOn() return self.db and self.db.ui and self.db.ui.tabs ~= false end
-- place prise en haut de la fenêtre par la barre d'onglets (0 si les onglets sont coupés)
function PK:TabsHeight() return self:TabsOn() and (TAB_H + TAB_GAP) or 0 end
function PK:ActiveTab()
    if not self:TabsOn() then return "guide" end
    return self.db.ui.tab or "guide"
end
-- fenêtre rangée dans un onglet
function PK:IsDocked(key) return self:TabsOn() and (key == "quests" or key == "prof") end
function PK:TabShown(key) return self:IsDocked(key) and self:ActiveTab() == key and self.db.ui.shown ~= false end

local function panelFor(key)
    if key == "quests" then return PK.tracker end
    if key == "prof" then return PK.profFrame end
end

local function setChrome(p, on)
    for _, r in ipairs(p.pkChrome or {}) do r:SetShown(on) end
    if p.grip then p.grip:SetShown(on and not (PK.db.ui.locked)) end
end

-- range une fenêtre dans le guide (on) ou la rend libre (off)
local function dock(p, on)
    local f = PK.frame
    if not (p and f) then return end
    if on then
        if p:GetParent() ~= f then p:SetParent(f) end
        p:SetScale(1)
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -(HEADER_H + 10 + PK:TabsHeight()) + (p.pkBodyTop or 30))
        p:SetWidth(f:GetWidth() - 8)
        if p.body then p.body:SetWidth(f:GetWidth() - 24) end
        p:SetFrameLevel(f:GetFrameLevel() + 4)
        p:EnableMouse(false)
        if p.SetBackdropColor then p:SetBackdropColor(0, 0, 0, 0); p:SetBackdropBorderColor(0, 0, 0, 0) end
        if p.parchment then p.parchment:Hide() end
        setChrome(p, false)
        p.pkDocked = true
    elseif p.pkDocked then
        p.pkDocked = nil
        p:SetParent(UIParent)
        p:EnableMouse(true)
        if p.parchment then p.parchment:Show() end
        setChrome(p, true)
        PK.S.Skin(p)
        if p == PK.tracker then
            PK:AnchorTracker()
            if PK.RefreshTrackerBackground then PK:RefreshTrackerBackground() end
        elseif p.pkRestore then
            p.pkRestore()
        end
        if PK.ApplyBackground then PK:ApplyBackground() end
    end
end

local function tabLabel(key, label)
    label = L(label)
    if key == "quests" and PK.questLog then
        local n = 0
        for _ in pairs(PK.questLog) do n = n + 1 end
        if n > 0 then label = label .. " " .. PK.S.Color(PK.S.C.faint, "(" .. n .. ")") end
    end
    return label
end

local function createStrip()
    local f, S = PK.frame, PK.S
    local list = {}
    for i, t in ipairs(TABS) do list[i] = { key = t.key, label = L(t.label) } end
    strip = S.PillBar(f, list, function(key) PK:SelectTab(key) end, TAB_H - 4)
    -- en haut de la fenêtre, juste sous la barre de progression de l'en-tête (version B : pastilles)
    local top = f.progress or f.head
    strip:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 12, -8)
    strip:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", -12, -8)
    strip:SetFrameLevel(f:GetFrameLevel() + 6)
    strip.tabs = strip.buttons
    PK.tabStrip = strip
end

local function refreshStrip()
    if not strip then return end
    strip:SetShown(PK:TabsOn())
    local active = PK:ActiveTab()
    for _, t in ipairs(TABS) do strip:SetLabel(t.key, tabLabel(t.key, t.label)) end
    strip:Select(active)
end

-- après chaque mise à jour d'un onglet rangé : la fenêtre du guide prend sa hauteur
function PK:RefreshDock()
    local f = self.frame
    if not f then return end
    refreshStrip()
    local key = self:ActiveTab()
    if key == "guide" then return end
    local p = panelFor(key)
    if not (p and p:IsShown()) then return end
    dock(p, true)
    if f.grip then f.grip:SetFrameLevel(p:GetFrameLevel() + 3) end
    local body = p:GetHeight() - (p.pkBodyTop or 30)
    if not PK.sizing then f:SetHeight(HEADER_H + 10 + PK:TabsHeight() + math.max(24, body) + 6) end
end

local GUIDE_PARTS = { "tip", "scroll", "more", "counter", "modeBadge", "groupBadge", "party", "forecast", "xpBar", "xp" }

-- appelée par UpdateUI : vrai si un autre onglet que le guide occupe la fenêtre
function PK:ShowDockedTab()
    local f = self.frame
    if not f then return false end
    local key = self:ActiveTab()
    if key == "guide" then
        f.scroll:Show(); f.xpBar:Show()
        refreshStrip()
        return false
    end
    for _, k in ipairs(GUIDE_PARTS) do if f[k] then f[k]:Hide() end end
    if key == "quests" then self:UpdateTracker() else self:UpdateProfFrame() end
    self:RefreshDock()
    return true
end

function PK:SelectTab(key)
    if not self:TabsOn() then return end
    self.db.ui.tab = key
    -- les autres fenêtres rangées se cachent
    for _, t in ipairs(TABS) do
        local p = panelFor(t.key)
        if p and t.key ~= key then p:Hide() end
    end
    self:UpdateUI()
    if key == "guide" then
        if self.UpdateTracker then self:UpdateTracker() end
    end
end

function PK:ApplyTabs()
    if not self.frame then return end
    if not strip then createStrip() end
    local on = self:TabsOn()
    for _, t in ipairs(TABS) do
        local p = panelFor(t.key)
        if p then
            if on then dock(p, true); if t.key ~= self:ActiveTab() then p:Hide() end
            else dock(p, false) end
        end
    end
    if not on then self.db.ui.tab = nil end
    refreshStrip()
    if self.ApplyLayout then self:ApplyLayout() else self:UpdateUI() end
    if self.UpdateProfFrame then self:UpdateProfFrame() end
end

function PK:ToggleTabs()
    self.db.ui.tabs = not self:TabsOn()
    self:ApplyTabs()
    self:Print(self:TabsOn() and L("Fenêtres regroupées en onglets : Guide · Quêtes · Métiers (en haut de la fenêtre).")
        or L("Onglets désactivés : le suivi et les métiers sont à nouveau des fenêtres séparées."))
end

PK:OnInit(function()
    if PK.db.ui.tabs == nil then PK.db.ui.tabs = true end
    if not PK.frame then return end
    createStrip()
    PK:ApplyTabs()
end)

PK:On("QUEST_LOG_UPDATE", function() refreshStrip() end)
