-- TaverneRoutes - Taille des fenêtres : poignée de redimensionnement, Ctrl + molette, commandes
local _, PK = ...
local L, LF = PK.L, PK.LF

local MIN_W, MAX_W = 260, 700
local MIN_SCALE, MAX_SCALE = 0.5, 2
local ARROW_MIN, ARROW_MAX = 0.3, 3 -- flèche : plage plus large
local PADDING = 10

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end

-- Largeur des textes selon la largeur de la fenêtre du guide
local function applyWidths(w)
    local t = PK.tracker
    -- la fenêtre du guide se met en page elle-même (UpdateUI) ; collé, le suivi prend sa largeur
    if t and not PK.db.tracker.detached then
        t:SetWidth(w)
        if t.body then t.body:SetWidth(w - 2 * PADDING) end
    end
end

local function applyTrackerWidth(w)
    local t = PK.tracker
    if not t then return end
    t:SetWidth(w)
    t.body:SetWidth(w - 2 * PADDING)
end

-- poignée de redimensionnement (largeur seulement) pour une fenêtre
local function addGrip(frameObj, onDone, both)
    frameObj:SetResizable(true)
    if frameObj.SetResizeBounds then
        frameObj:SetResizeBounds(MIN_W, 40, MAX_W, 2000)
    elseif frameObj.SetMinResize then
        frameObj:SetMinResize(MIN_W, 40)
        frameObj:SetMaxResize(MAX_W, 2000)
    end
    local grip = CreateFrame("Button", nil, frameObj)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function()
        if not PK.db.ui.locked then
            PK.sizing = true
            frameObj:StartSizing(both and "BOTTOMRIGHT" or "RIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function()
        frameObj:StopMovingOrSizing()
        onDone(frameObj:GetWidth())
        PK.sizing = nil
        PK:ApplyLayout()
    end)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(both and L("Glisser : largeur et hauteur\nMolette : faire défiler · Ctrl + molette : taille du texte")
            or L("Glisser pour élargir ou rétrécir\nCtrl + molette : agrandir le texte"))
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return grip
end

function PK:ApplyLayout()
    local f = self.frame
    if not f then return end
    local ui = self.db.ui
    ui.width = clamp(ui.width or 340, MIN_W, MAX_W)
    ui.scale = clamp(ui.scale or 1, MIN_SCALE, MAX_SCALE)
    f:SetWidth(ui.width)
    f:SetScale(ui.scale)
    applyWidths(ui.width)
    if self.tracker and not self.tracker.pkDocked then
        local tdb = self.db.tracker
        tdb.scale = clamp(tdb.scale or 1, MIN_SCALE, MAX_SCALE)
        tdb.width = clamp(tdb.width or ui.width, MIN_W, MAX_W)
        self.tracker:SetScale(tdb.scale)
        if tdb.detached then applyTrackerWidth(tdb.width) end
        if self.tracker.grip then
            if tdb.detached and not ui.locked then self.tracker.grip:Show() else self.tracker.grip:Hide() end
        end
    end
    local arrow = _G.TaverneRoutesArrow
    if arrow then
        self.db.arrow.scale = clamp(self.db.arrow.scale or 1, ARROW_MIN, ARROW_MAX)
        arrow:SetScale(self.db.arrow.scale)
    end
    if self.ApplyArrowStyle then self:ApplyArrowStyle() end
    if self.ApplyBackground then self:ApplyBackground() end
    if f.grip then
        if self.db.ui.locked then f.grip:Hide() else f.grip:Show() end
    end
    self:UpdateUI()
end

-- Ctrl + molette sur une fenêtre : change sa taille
local function wheelScale(frameObj, getter, setter, plain, lo, hi)
    frameObj:EnableMouseWheel(true)
    frameObj:SetScript("OnMouseWheel", function(_, delta)
        if not IsControlKeyDown() then
            if plain then plain(delta) end
            return
        end
        setter(clamp((getter() or 1) + delta * 0.05, lo or MIN_SCALE, hi or MAX_SCALE))
        PK:ApplyLayout()
    end)
end

PK:OnInit(function()
    local f = PK.frame
    if not f then return end

    -- poignées en bas à droite : glisser pour élargir ou rétrécir
    f.grip = addGrip(f, function(w)
        PK.db.ui.width = w
        if PK:ActiveTab() == "guide" then
            PK.db.ui.maxHeight = math.max(160, math.floor(f:GetHeight() - (PK.uiChrome or 60)))
        end
        local point, _, relPoint, x, y = f:GetPoint()
        PK.db.ui.point = { point, relPoint, x, y }
    end, true)
    if PK.tracker then
        local t = PK.tracker
        t.grip = addGrip(t, function(w)
            PK.db.tracker.width = w
            local point, _, relPoint, x, y = t:GetPoint()
            PK.db.tracker.point = { point, relPoint, x, y }
        end)
        local lastTW
        t:SetScript("OnSizeChanged", function(self, w)
            if PK.db.tracker.detached and w and w ~= lastTW then
                lastTW = w
                self.body:SetWidth(w - 2 * PADDING)
            end
        end)
    end

    -- largeur suivie en direct pendant le redimensionnement
    local lastW
    f:SetScript("OnSizeChanged", function(self, w)
        if w and w ~= lastW then
            lastW = w
            applyWidths(w)
            if not PK.layoutPending then
                PK.layoutPending = true
                C_Timer.After(0.05, function() PK.layoutPending = nil; PK:UpdateUI() end)
            end
        end
    end)

    wheelScale(f, function() return PK.db.ui.scale end, function(v) PK.db.ui.scale = v end,
        function(delta) PK:ScrollSteps(delta) end)
    if PK.tracker then
        wheelScale(PK.tracker, function() return PK.db.tracker.scale end, function(v) PK.db.tracker.scale = v end)
    end
    if _G.TaverneRoutesArrow then
        wheelScale(_G.TaverneRoutesArrow, function() return PK.db.arrow.scale end, function(v) PK.db.arrow.scale = v end, nil, ARROW_MIN, ARROW_MAX)
    end

    PK:ApplyLayout()
end)

-- Commandes : /tr width 400, /tr scale 0.9, /tr trackerscale 0.8, /tr arrowscale 1.2, /tr resetlayout
function PK:LayoutCommand(cmd, arg, silent)
    local n = tonumber(arg)
    if cmd == "width" and n then
        self.db.ui.width = n
    elseif cmd == "scale" and n then
        self.db.ui.scale = n
    elseif cmd == "trackerscale" and n then
        self.db.tracker.scale = n
    elseif cmd == "height" and n then
        self.db.ui.maxHeight = clamp(n, 160, 1200)
    elseif cmd == "trackerwidth" and n then
        self.db.tracker.width = n
    elseif cmd == "fontsize" and n then
        self.db.ui.fontSize = clamp(math.floor(n), 10, 20)
        self:ApplyFonts()
    elseif cmd == "arrowscale" and n then
        self.db.arrow.scale = n
    elseif cmd == "opacite" or cmd == "opacity" then
        -- /tr opacite 60 (en %) ou 0.6
        if not n then return false end
        if n > 1 then n = n / 100 end
        self.db.ui.bgAlpha = clamp(n, 0, 1)
    elseif cmd == "fond" or cmd == "bgcolor" then
        local ok
        for _, t in ipairs(self.S.BG_THEMES) do if t.id == arg then ok = true end end
        if not ok then
            local ids = {}
            for _, t in ipairs(self.S.BG_THEMES) do ids[#ids + 1] = t.id end
            self:Print(LF("Couleurs du fond : %s.", table.concat(ids, ", ")))
            return true
        end
        self.db.ui.bgColor = arg
    elseif cmd == "fleche" or cmd == "arrowstyle" then
        if arg == "tomtom" then
            self.db.arrow.tomtom = true
            self:Print(L("Flèche : TomTom (waypoint et flèche de TomTom)."))
            if self.UpdateArrowTarget then self:UpdateArrowTarget() end
            return true
        elseif arg == "interne" or arg == "internal" then
            self.db.arrow.tomtom = false
            self:Print(L("Flèche : interne à TaverneRoutes."))
            if self.UpdateArrowTarget then self:UpdateArrowTarget() end
            return true
        end
        local ok
        for _, s in ipairs(self.ARROW_STYLES or {}) do if s.id == arg then ok = true end end
        if not ok then
            local ids = {}
            for _, s in ipairs(self.ARROW_STYLES or {}) do ids[#ids + 1] = s.id end
            self:Print(LF("Styles de flèche : %s.", table.concat(ids, ", ")))
            return true
        end
        self.db.arrow.style = arg
    elseif cmd == "habillage" or cmd == "skin" then
        if arg == "epure" or arg == "épuré" then arg = "pro" end
        if arg ~= "journal" and arg ~= "moderne" and arg ~= "pro" then
            self:Print(L("Habillages : pro (épuré, noir transparent), journal (style WoW), moderne (plat)."))
            return true
        end
        self.db.ui.skin = arg
        if not silent then
            self:Print(arg == self.S.SkinId() and LF("Habillage : %s.", arg)
                or LF("Habillage : %s. Recharge l'interface (/reload) pour l'appliquer.", arg))
        end
        return true
    elseif cmd == "resetlayout" then
        self.db.ui.width, self.db.ui.scale, self.db.ui.point, self.db.ui.maxHeight, self.db.ui.fontSize = 340, 1, nil, 300, 13
        self.db.tracker.scale, self.db.arrow.scale, self.db.arrow.point = 1, 1, nil
        self.db.ui.bgAlpha, self.db.ui.bgColor, self.db.arrow.style = 1, nil, nil
        self.db.tracker.width, self.db.tracker.point = nil, nil
        if self.frame then
            self.frame:ClearAllPoints()
            self.frame:SetPoint("RIGHT", UIParent, "RIGHT", -40, 120)
        end
        self:AnchorTracker()
        local arrow = _G.TaverneRoutesArrow
        if arrow then
            arrow:ClearAllPoints()
            arrow:SetPoint("TOP", UIParent, "TOP", 0, -120)
        end
    else
        return false
    end
    self:ApplyLayout()
    if silent then return true end
    if cmd == "fleche" or cmd == "arrowstyle" then
        self:Print(LF("Flèche : style %s.", self:GetArrowStyle().label())); return true
    elseif cmd == "fond" or cmd == "bgcolor" or cmd == "opacite" or cmd == "opacity" then
        self:Print(LF("Fond : %s, opacité %d %%.", self.S.BgTheme().label(), math.floor(self.S.BgAlpha() * 100 + 0.5))); return true
    end
    self:Print(LF("Fenêtre %d px de large, %d px de hauteur d'étape, guide x%.2f, suivi x%.2f, flèche x%.2f.",
        self.db.ui.width, self.db.ui.maxHeight or 220, self.db.ui.scale, self.db.tracker.scale, self.db.arrow.scale or 1))
    return true
end
