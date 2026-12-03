-- TaverneTrace - interface : deux icônes déplaçables autour de la minicarte
-- (afficher TaverneRoutes / démarrer-arrêter l'enregistrement) et fenêtre d'export.

local ADDON, TT = ...

local ICONS = {
    routes = "Interface\\Icons\\INV_Misc_Map_01",
    trace = "Interface\\Icons\\INV_Misc_Note_01",
}
local DEFAULT_ANGLES = { routes = 210, trace = 330 }
local DEFAULT_RADIUS = 84

local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local function placeButton(button, defaultAngle)
    local saved = TT.db.buttons[button.key]
    local angle = saved and saved.angle or math.rad(defaultAngle)
    local radius = saved and saved.radius or DEFAULT_RADIUS
    button.angle, button.radius = angle, radius
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function createMinimapButton(key, defaultAngle, onClick, onRightClick)
    local name = "TaverneTraceButton_" .. key
    local button = CreateFrame("Button", name, Minimap)
    button:SetSize(32, 32)
    button:SetFrameStrata("MEDIUM")
    if Minimap.GetFrameLevel then
        button:SetFrameLevel((Minimap:GetFrameLevel() or 0) + 5)
    end
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetMovable(true)
    button.key = key

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(32, 32)
    background:SetPoint("CENTER")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICONS[key])
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", -11, 11)

    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    button:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            onRightClick()
        else
            onClick()
        end
    end)

    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if key == "routes" then
            GameTooltip:AddLine("TaverneRoutes", 0.88, 0.64, 0.23)
            GameTooltip:AddLine("Clic : afficher / masquer le guide", 1, 1, 1)
            GameTooltip:AddLine("Clic droit : réglages de TaverneRoutes", 0.75, 0.75, 0.75)
        else
            GameTooltip:AddLine("TaverneTrace", 0.88, 0.64, 0.23)
            if TT.recording then
                GameTooltip:AddLine("Enregistrement EN COURS — clic pour arrêter", 1, 0.4, 0.4)
            elseif TT.rec and #(TT.rec.steps or {}) > 0 then
                GameTooltip:AddLine("Enregistrement en pause — clic pour reprendre", 1, 0.75, 0.3)
            else
                GameTooltip:AddLine("Clic : démarrer l'enregistrement", 1, 1, 1)
            end
            if TT.recording or (TT.rec and #(TT.rec.steps or {}) > 0) then
                GameTooltip:AddLine("Maj + clic : arrêter et ouvrir la route dans TaverneRoutes", 0.4, 1, 0.4)
            elseif TT.db.lastId then
                GameTooltip:AddLine("Maj + clic : ouvrir la dernière route dans TaverneRoutes", 0.4, 1, 0.4)
            end
            GameTooltip:AddLine("Clic droit : exporter la dernière route", 0.75, 0.75, 0.75)
        end
        GameTooltip:AddLine("Glisser : déplacer autour de la minicarte", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)

    button:SetScript("OnDragStart", function(self)
        self.dragging = true
        self:SetScript("OnUpdate", function(btn)
            local mx, my = Minimap:GetCenter()
            if not (mx and my) then return end
            local scale = (Minimap.GetEffectiveScale and Minimap:GetEffectiveScale()) or 1
            local cx, cy = GetCursorPosition()
            if not (cx and cy) then return end
            cx, cy = cx / scale, cy / scale
            local dx, dy = cx - mx, cy - my
            local radius = math.sqrt(dx * dx + dy * dy)
            if radius < 56 then radius = 56 elseif radius > 110 then radius = 110 end
            local angle = atan2(dy, dx)
            btn.angle, btn.radius = angle, radius
            btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self.dragging = false
        self:SetScript("OnUpdate", nil)
        TT.db.buttons[key] = {
            angle = self.angle or math.rad(defaultAngle),
            radius = self.radius or DEFAULT_RADIUS,
        }
    end)

    placeButton(button, defaultAngle)
    return button
end

function TT:BuildMinimapButtons()
    if self.buttons.routes or not Minimap then return end

    self.buttons.routes = createMinimapButton("routes", DEFAULT_ANGLES.routes,
        function() self:ToggleRoutesWindow() end,
        function() self:OpenRoutesOptions() end)

    self.buttons.trace = createMinimapButton("trace", DEFAULT_ANGLES.trace,
        function()
            if IsShiftKeyDown and IsShiftKeyDown() then self:StopEtCharger() else self:Toggle() end
        end,
        function() self:Export() end)

    if self.db.hideButtons then
        self.buttons.routes:Hide()
        self.buttons.trace:Hide()
    end
    self:RefreshButtons()
end

function TT:RefreshButtons()
    local trace = self.buttons and self.buttons.trace
    if not (trace and trace.icon) then return end
    if self.recording then
        trace.icon:SetVertexColor(1, 0.3, 0.3)
    elseif self.rec and #(self.rec.steps or {}) > 0 then
        trace.icon:SetVertexColor(1, 0.75, 0.3)
    else
        trace.icon:SetVertexColor(1, 1, 1)
    end
end

function TT:ToggleButtons()
    self.db.hideButtons = not self.db.hideButtons
    if self.buttons.routes and self.buttons.trace then
        self.buttons.routes:SetShown(not self.db.hideButtons)
        self.buttons.trace:SetShown(not self.db.hideButtons)
    end
    self:Print("Icônes de la minicarte " .. (self.db.hideButtons and "masquées." or "affichées."))
end

function TT:ResetButtons()
    self.db.buttons = {}
    if self.buttons.routes and self.buttons.trace then
        placeButton(self.buttons.routes, DEFAULT_ANGLES.routes)
        placeButton(self.buttons.trace, DEFAULT_ANGLES.trace)
    end
    self:Print("Icônes replacées autour de la minicarte.")
end

---------------------------------------------------------------------------
-- Icône TaverneRoutes : afficher / masquer le guide
---------------------------------------------------------------------------

function TT:ToggleRoutesWindow()
    local PK = _G.TaverneRoutes
    if not (PK and PK.db and PK.db.ui) then
        self:Print("TaverneRoutes n'est pas chargé.")
        return
    end
    if SlashCmdList and SlashCmdList.TAVERNEROUTES then
        SlashCmdList.TAVERNEROUTES(PK.db.ui.shown and "hide" or "show")
    else
        PK.db.ui.shown = not PK.db.ui.shown
        if PK.UpdateUI then PK:UpdateUI() end
    end
end

function TT:OpenRoutesOptions()
    local PK = _G.TaverneRoutes
    if not (PK and SlashCmdList and SlashCmdList.TAVERNEROUTES) then
        self:Print("TaverneRoutes n'est pas chargé.")
        return
    end
    SlashCmdList.TAVERNEROUTES("options")
end

---------------------------------------------------------------------------
-- Export : fenêtre avec le code du guide à copier
---------------------------------------------------------------------------

local exportFrame

local function createExportFrame()
    local frame = CreateFrame("Frame", "TaverneTraceExportFrame", UIParent)
    frame:SetSize(680, 480)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOP", 0, -16)
    frame.title:SetText("Exporter une route")

    local hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.hint = hint
    hint:SetPoint("BOTTOMLEFT", 20, 20)
    hint:SetPoint("BOTTOMRIGHT", -120, 20)
    hint:SetJustifyH("LEFT")
    hint:SetText("Ctrl+A puis Ctrl+C pour copier. Colle le code dans TaverneRoutes/Guides/ et ajoute le fichier au .toc.")

    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(100, 24)
    close:SetPoint("BOTTOMRIGHT", -16, 14)
    close:SetText("Fermer")
    close:SetScript("OnClick", function() frame:Hide() end)

    local scroll = CreateFrame("ScrollFrame", "TaverneTraceExportScroll", frame)
    scroll:SetPoint("TOPLEFT", 20, -48)
    scroll:SetPoint("BOTTOMRIGHT", -20, 52)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local current = (self.GetVerticalScroll and self:GetVerticalScroll()) or 0
        local maximum = (self.GetVerticalScrollRange and self:GetVerticalScrollRange()) or 0
        current = current - delta * 32
        if current < 0 then current = 0 elseif current > maximum then current = maximum end
        if self.SetVerticalScroll then self:SetVerticalScroll(current) end
    end)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetFontObject(ChatFontNormal)
    edit:SetWidth(620)
    edit:SetHeight(2000)
    edit:SetAutoFocus(false)
    edit:SetTextInsets(4, 4, 4, 4)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll:SetScrollChild(edit)

    frame.edit = edit
    frame.scroll = scroll
    return frame
end

local CONSIGNE_ROUTE = "Ctrl+A puis Ctrl+C pour copier. Colle le code dans TaverneRoutes/Guides/ et ajoute le fichier au .toc."

-- Fenêtre de texte à copier (export d'une route, butin relevé)
function TT:ShowTextWindow(titre, texte, consigne)
    if not exportFrame then exportFrame = createExportFrame() end
    exportFrame.title:SetText(titre)
    exportFrame.hint:SetText(consigne or CONSIGNE_ROUTE)
    exportFrame.edit:SetText(texte)
    local height = exportFrame.edit.GetStringHeight and exportFrame.edit:GetStringHeight() or 0
    if height and height > 0 then exportFrame.edit:SetHeight(height + 40) end
    exportFrame.edit:HighlightText()
    exportFrame.edit:SetFocus()
    if exportFrame.scroll and exportFrame.scroll.SetVerticalScroll then
        exportFrame.scroll:SetVerticalScroll(0)
    end
    exportFrame:Show()
end

function TT:ShowExportWindow(guide)
    if not exportFrame then exportFrame = createExportFrame() end
    exportFrame.title:SetText("Exporter — " .. (guide.name or guide.id))
    exportFrame.hint:SetText(CONSIGNE_ROUTE)
    exportFrame.edit:SetText(self:SourceFor(guide))
    local height = exportFrame.edit.GetStringHeight and exportFrame.edit:GetStringHeight() or 0
    if height and height > 0 then exportFrame.edit:SetHeight(height + 40) end
    exportFrame.edit:HighlightText()
    exportFrame.edit:SetFocus()
    if exportFrame.scroll and exportFrame.scroll.SetVerticalScroll then
        exportFrame.scroll:SetVerticalScroll(0)
    end
    exportFrame:Show()
end
