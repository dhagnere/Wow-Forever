-- TaverneTrace - interface : deux icônes déplaçables autour de la minicarte
-- (afficher TaverneRoutes / démarrer-arrêter l'enregistrement) et fenêtre d'export.

local ADDON, TT = ...

local ICONS = {
    routes = "Interface\\Icons\\INV_Misc_Map_01",
    trace = "Interface\\Icons\\INV_Misc_Note_01",
}
local DEFAULT_ANGLES = { routes = 210, trace = 330 }
-- sur le bord de la minicarte, quelle que soit sa taille
local function bord() return (Minimap:GetWidth() or 140) / 2 + 6 end

local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

local function placeButton(button, defaultAngle)
    local saved = TT.db.buttons[button.key]
    local angle = saved and saved.angle or math.rad(defaultAngle)
    local radius = bord()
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
    background:SetSize(24, 24)
    background:SetPoint("CENTER")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICONS[key])
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    button.icon = icon
    if button.CreateMaskTexture and icon.AddMaskTexture then -- icône ronde : ses coins dépassaient de l'anneau
        local masque = button:CreateMaskTexture()
        masque:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        masque:SetAllPoints(icon)
        icon:AddMaskTexture(masque)
    end

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(54, 54)
    -- l'anneau n'occupe que le coin haut gauche de cette image : calée sur le coin du bouton, elle entoure l'icône
    border:SetPoint("TOPLEFT")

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
            GameTooltip:AddLine("Ctrl + clic : écrire une note", 0.6, 0.85, 1)
            GameTooltip:AddLine("Clic droit : mes routes (exporter, charger, renommer)", 0.75, 0.75, 0.75)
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
            local radius = bord()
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
            radius = self.radius or bord(),
        }
    end)

    placeButton(button, defaultAngle)
    return button
end

-- deux boutons de la Taverne au même endroit : celui de TaverneTrace glisse le long du bord jusqu'à une place libre
local function ecarter(button)
    if not (button and button:IsShown()) then return end
    local function gene()
        local x, y = button:GetCenter()
        for _, nom in ipairs({ "TaverneRoutesMinimapButton", "TaverneMacrosBouton", "TaverneTraceButton_routes" }) do
            local autre = _G[nom]
            if autre and autre ~= button and autre:IsShown() then
                local ax, ay = autre:GetCenter()
                if x and ax and (x - ax) ^ 2 + (y - ay) ^ 2 < 32 ^ 2 then return true end
            end
        end
    end
    for _ = 1, 40 do
        if not gene() then return end
        button.angle = button.angle + 0.08
        button:SetPoint("CENTER", Minimap, "CENTER", math.cos(button.angle) * bord(), math.sin(button.angle) * bord())
    end
end

function TT:BuildMinimapButtons()
    if self.buttons.routes or not Minimap then return end

    self.buttons.routes = createMinimapButton("routes", DEFAULT_ANGLES.routes,
        function() self:ToggleRoutesWindow() end,
        function() self:OpenRoutesOptions() end)

    self.buttons.trace = createMinimapButton("trace", DEFAULT_ANGLES.trace,
        function()
            if IsControlKeyDown and IsControlKeyDown() then self:OuvrirNote()
            elseif IsShiftKeyDown and IsShiftKeyDown() then self:StopEtCharger() else self:Toggle() end
        end,
        function() self:OuvrirRoutes() end)

    if self.db.hideButtons then
        self.buttons.routes:Hide()
        self.buttons.trace:Hide()
    end
    self:RefreshButtons()
    if C_Timer and C_Timer.After then
        C_Timer.After(2, function() ecarter(self.buttons.routes) ecarter(self.buttons.trace) end)
    end
end

function TT:RefreshButtons()
    local trace = self.buttons and self.buttons.trace
    if not (trace and trace.icon) then return end
    if not trace.pulse and trace.icon.CreateAnimationGroup then
        local ag = trace.icon:CreateAnimationGroup()
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.3); a:SetDuration(0.8)
        ag:SetLooping("BOUNCE")
        trace.pulse = ag
    end
    if self.recording then
        trace.icon:SetVertexColor(1, 0.3, 0.3)
        if trace.pulse and not trace.pulse:IsPlaying() then trace.pulse:Play() end
    else
        if trace.pulse then trace.pulse:Stop() end
        trace.icon:SetAlpha(1)
        if self.rec and #(self.rec.steps or {}) > 0 then
            trace.icon:SetVertexColor(1, 0.75, 0.3)
        else
            trace.icon:SetVertexColor(1, 1, 1)
        end
    end
    if self.RafraichirRoutes then pcall(self.RafraichirRoutes, self) end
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

---------------------------------------------------------------------------
-- Fenêtre « Mes routes » : toutes les routes enregistrées, de la plus récente à la plus ancienne
---------------------------------------------------------------------------

local routesFrame
local LIGNE = 30

local function bouton(parent, texte, largeur, action)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(largeur, 22)
    b:SetText(texte)
    b:SetScript("OnClick", action)
    return b
end

-- Petite fenêtre pour renommer une route. TaverneTrace n'utilise pas les fenêtres de dialogue du jeu (StaticPopup) :
-- y écrire depuis un addon « salit » ces fenêtres, et le jeu bloque ensuite les siennes (« action réservée à
-- l'interface Blizzard ») en accusant TaverneTrace, par exemple pour détruire un objet ou relâcher l'esprit.
local renommerFrame
local function OuvrirRenommer(id, titre)
    local g = TT.db.routes[id]
    if not g then return end
    if not renommerFrame then
        local f = CreateFrame("Frame", "TaverneTraceRenommerFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        f:SetSize(380, 116)
        f:SetPoint("CENTER", 0, 120)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        if f.SetBackdrop then
            f:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 32,
                insets = { left = 11, right = 12, top = 12, bottom = 11 },
            })
        end
        f.titre = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.titre:SetPoint("TOP", 0, -18)
        local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        box:SetSize(320, 22)
        box:SetPoint("TOP", 0, -42)
        box:SetAutoFocus(true)
        box:SetMaxLetters(120)
        f.box = box
        local function valider()
            if f.id then TT:RenommerRoute(f.id .. " " .. (box:GetText() or "")) end
            f:Hide()
        end
        box:SetScript("OnEnterPressed", valider)
        box:SetScript("OnEscapePressed", function() f:Hide() end)
        local ok = bouton(f, "Valider", 100, valider)
        ok:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 16)
        local annuler = bouton(f, "Annuler", 100, function() f:Hide() end)
        annuler:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 16)
        f:SetScript("OnHide", function() box:ClearFocus() end)
        renommerFrame = f
    end
    renommerFrame.id = id
    renommerFrame.titre:SetText(titre or "Nouveau nom de la route (vide : nom automatique)")
    renommerFrame.box:SetText(g.name or "")
    renommerFrame:Show()
    renommerFrame.box:SetFocus()
    renommerFrame.box:HighlightText()
end

-- À l'arrêt d'un enregistrement : nom proposé sur le modèle « Zone · niveaux » (la classe s'ajoute à la connexion)
function TT:OuvrirRenommer(id, titre)
    OuvrirRenommer(id, titre or "Route enregistrée — son nom (Entrée pour garder celui-ci)")
end

local function creerLigne(frame, i)
    local row = CreateFrame("Frame", nil, frame.contenu)
    row:SetHeight(LIGNE)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * LIGNE)
    row:SetPoint("RIGHT", frame.contenu, "RIGHT", 0, 0)
    local fond = row:CreateTexture(nil, "BACKGROUND")
    fond:SetAllPoints()
    fond:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.04 or 0)

    -- case à cocher : routes à rassembler en une seule
    row.coche = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.coche:SetSize(22, 22)
    row.coche:SetPoint("LEFT", 0, 0)
    row.coche:SetScript("OnClick", function(self)
        if not row.routeId then return end
        frame.coches[row.routeId] = self:GetChecked() and true or nil
        TT:RafraichirSelection()
    end)
    row.num = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.num:SetPoint("LEFT", 22, 0)
    row.num:SetWidth(20)
    row.num:SetJustifyH("RIGHT")
    row.nom = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.nom:SetPoint("TOPLEFT", 48, -3)
    row.nom:SetWidth(326)
    row.nom:SetJustifyH("LEFT")
    row.nom:SetWordWrap(false)
    row.info = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.info:SetPoint("TOPLEFT", row.nom, "BOTTOMLEFT", 0, -1)
    row.info:SetJustifyH("LEFT")

    row.suppr = bouton(row, "Suppr.", 58, function(self)
        local id = row.routeId
        if not id then return end
        -- deux clics pour supprimer : la route n'est pas récupérable
        if self.confirme == id then
            self.confirme = nil
            TT:DeleteRoute(id)
        else
            self.confirme = id
            self:SetText("Sûr ?")
            C_Timer.After(3, function() if self.confirme == id then self.confirme = nil; self:SetText("Suppr.") end end)
        end
    end)
    row.suppr:SetPoint("RIGHT", -2, 0)
    row.renommer = bouton(row, "Renommer", 76, function()
        if row.routeId then OuvrirRenommer(row.routeId) end
    end)
    row.renommer:SetPoint("RIGHT", row.suppr, "LEFT", -2, 0)
    row.charger = bouton(row, "Charger", 66, function() if row.routeId then TT:LoadRoute(row.routeId) end end)
    row.charger:SetPoint("RIGHT", row.renommer, "LEFT", -2, 0)
    row.exporter = bouton(row, "Exporter", 70, function() if row.routeId then TT:Export(row.routeId) end end)
    row.exporter:SetPoint("RIGHT", row.charger, "LEFT", -2, 0)
    row.site = bouton(row, "Site", 46, function() if row.routeId then TT:ExportSite(row.routeId) end end)
    row.site:SetPoint("RIGHT", row.exporter, "LEFT", -2, 0)
    return row
end

local function creerFenetreRoutes()
    local frame = CreateFrame("Frame", "TaverneTraceRoutesFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    frame:SetSize(760, 494)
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
    tinsert(UISpecialFrames, "TaverneTraceRoutesFrame") -- Échap ferme la fenêtre

    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    frame.title:SetPoint("TOP", 0, -16)
    frame.title:SetText("Mes routes")
    -- feuille de route : les six parties du guide pour ce personnage (Parties.lua)
    local feuille = bouton(frame, "Feuille de route", 130, function() TT:OuvrirFeuille() end)
    feuille:SetPoint("TOPRIGHT", -20, -14)
    -- rassemblements proposés : séances d'un même personnage, tranche par tranche, avec le titre du modèle
    frame.propositions = bouton(frame, "Propositions", 120, function() TT:OuvrirPropositions() end)
    frame.propositions:SetPoint("RIGHT", feuille, "LEFT", -6, 0)
    frame.propositions:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Rassemblements proposés", 1, 1, 1)
        GameTooltip:AddLine("Les séances d'un même personnage qui s'enchaînent sans trou de niveau, réunies tranche par tranche (1-20, 20-30…), avec le titre du modèle. Tu coches, tu corriges le titre si besoin, puis « Assembler ».", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    frame.propositions:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- bandeau : l'enregistrement en cours n'est pas encore une route
    frame.enCours = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.enCours:SetPoint("TOPLEFT", 22, -44)
    frame.enCours:SetWidth(470)
    frame.enCours:SetJustifyH("LEFT")
    frame.enCours:SetWordWrap(false)
    frame.arreter = bouton(frame, "Arrêter et charger", 140, function() TT:StopEtCharger() end)
    frame.arreter:SetPoint("TOPRIGHT", -126, -40)
    frame.sauver = bouton(frame, "Sauvegarder", 104, function() ReloadUI() end)
    frame.sauver:SetPoint("TOPRIGHT", -18, -40)
    frame.sauver:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Sauvegarder maintenant", 1, 1, 1)
        GameTooltip:AddLine("Recharge l'interface : le jeu écrit alors les routes sur le disque. Sans cela, un plantage ou Alt+F4 perd tout ce qui a été fait depuis la connexion.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    frame.sauver:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local libelle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    libelle:SetPoint("TOPLEFT", 22, -72)
    libelle:SetText("Chercher (nom, zone) :")
    local filtre = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    filtre:SetSize(220, 20)
    filtre:SetPoint("LEFT", libelle, "RIGHT", 10, 0)
    filtre:SetAutoFocus(false)
    filtre:SetScript("OnTextChanged", function() TT:RafraichirRoutes() end)
    filtre:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    frame.filtre = filtre
    frame.compte = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.compte:SetPoint("LEFT", filtre, "RIGHT", 12, 0)

    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 18, -96)
    scroll:SetPoint("BOTTOMRIGHT", -18, 52)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local cur = (self.GetVerticalScroll and self:GetVerticalScroll()) or 0
        local max = (self.GetVerticalScrollRange and self:GetVerticalScrollRange()) or 0
        cur = cur - delta * LIGNE * 2
        if cur < 0 then cur = 0 elseif cur > max then cur = max end
        if self.SetVerticalScroll then self:SetVerticalScroll(cur) end
    end)
    local contenu = CreateFrame("Frame", nil, scroll)
    contenu:SetSize(720, 10)
    scroll:SetScrollChild(contenu)
    frame.scroll, frame.contenu, frame.lignes, frame.coches = scroll, contenu, {}, {}

    frame.vide = contenu:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    frame.vide:SetPoint("TOPLEFT", 8, -8)
    frame.vide:SetText("Aucune route. Clic sur l'icône de TaverneTrace pour en enregistrer une.")

    local fermer = bouton(frame, "Fermer", 100, function() frame:Hide() end)
    fermer:SetPoint("BOTTOMRIGHT", -16, 14)
    local tout = bouton(frame, "Tout exporter", 120, function() TT:ExportTout(frame.filtre:GetText()) end)
    tout:SetPoint("RIGHT", fermer, "LEFT", -6, 0)
    -- rassembler les routes cochées en une seule (même personnage), par exemple Dun Morogh 1-11
    frame.rassembler = bouton(frame, "Rassembler la sélection", 190, function()
        local ids = {}
        for id in pairs(frame.coches) do if TT.db.routes[id] then ids[#ids + 1] = id end end
        frame.coches = {}
        TT:Rassembler(ids)
        TT:RafraichirRoutes()
    end)
    frame.rassembler:SetPoint("RIGHT", tout, "LEFT", -6, 0)
    frame.rassembler:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Rassembler les routes cochées", 1, 1, 1)
        GameTooltip:AddLine("Une seule route, étapes dans l'ordre joué, niveaux de la plus basse à la plus haute, nommée par sa zone et ses niveaux (Dun Morogh · 1-11) : TaverneRoutes y ajoute la classe du personnage connecté. Même race et même classe. /trace separer la défait.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    frame.rassembler:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- ce que les routes couvrent pour la faction du personnage, et quoi enregistrer ensuite (dans le chat)
    local couverture = bouton(frame, "Couverture", 100, function() TT:Couverture() end)
    couverture:SetPoint("RIGHT", frame.rassembler, "LEFT", -6, 0)
    couverture:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Couverture de ta faction", 1, 1, 1)
        GameTooltip:AddLine("Dans le chat : le départ de chaque race (joué, servi par adaptation ou à enregistrer), les niveaux des routes communes faits et à faire, les classes à enregistrer à part. /trace couverture horde pour l'autre camp.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    couverture:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local note = bouton(frame, "Note", 70, function() TT:OuvrirNote() end)
    note:SetPoint("RIGHT", couverture, "LEFT", -6, 0)
    local aide = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    aide:SetPoint("BOTTOMLEFT", 22, 20)
    aide:SetPoint("RIGHT", note, "LEFT", -10, 0)
    aide:SetJustifyH("LEFT")
    aide:SetText("Coche pour rassembler · /trace charger 2")
    return frame
end

function TT:RafraichirRoutes()
    local frame = routesFrame
    if not (frame and frame:IsShown()) then return end
    local texte, n, actif = self:EnCours()
    if texte then
        frame.enCours:SetText((actif and "|cffff5555● |r" or "|cffffbf4d● |r") .. texte)
        frame.arreter:SetText(actif and "Arrêter et charger" or "Enregistrer et charger")
        frame.arreter:Show()
    else
        frame.enCours:SetText("|cff999999Aucun enregistrement en cours.|r")
        frame.arreter:Hide()
    end
    local numeros = {}
    for i, g in ipairs(self:RoutesTriees()) do numeros[g.id] = i end
    local liste = self:RoutesTriees(frame.filtre:GetText())
    for i, g in ipairs(liste) do
        local row = frame.lignes[i] or creerLigne(frame, i)
        frame.lignes[i] = row
        row.routeId = g.id
        row.coche:SetChecked(frame.coches[g.id] and true or false)
        row.num:SetText(numeros[g.id] .. ".")
        row.nom:SetText(g.name or g.id)
        row.info:SetText(self:InfoRoute(g) .. (g.id == self.db.lastId and " · dernière enregistrée" or ""))
        row.suppr.confirme = nil
        row.suppr:SetText("Suppr.")
        row:Show()
    end
    for i = #liste + 1, #frame.lignes do frame.lignes[i].routeId = nil; frame.lignes[i]:Hide() end
    frame.contenu:SetHeight(math.max(10, #liste * LIGNE))
    frame.vide:SetShown(#liste == 0)
    local total = 0
    for _ in pairs(self.db.routes or {}) do total = total + 1 end
    frame.compte:SetText(#liste == total and (total .. " route(s)") or (#liste .. " / " .. total .. " route(s)"))
    for id in pairs(frame.coches) do if not self.db.routes[id] then frame.coches[id] = nil end end
    self:RafraichirSelection()
    if frame.propositions and self.Parties and self.Parties.Propositions then
        local n = #self.Parties.Propositions(self.db.routes)
        frame.propositions:SetText(n > 0 and ("Propositions (" .. n .. ")") or "Propositions")
    end
end

-- Bouton « Rassembler » : actif à partir de deux routes cochées
function TT:RafraichirSelection()
    local frame = routesFrame
    if not frame then return end
    local n = 0
    for _ in pairs(frame.coches) do n = n + 1 end
    frame.rassembler:SetText(n >= 2 and ("Rassembler les " .. n .. " routes") or "Rassembler la sélection")
    if n >= 2 then frame.rassembler:Enable() else frame.rassembler:Disable() end
end

function TT:OuvrirRoutes(filtre)
    if not routesFrame then routesFrame = creerFenetreRoutes() end
    routesFrame:Show()
    routesFrame.filtre:SetText(filtre or "")
    self:RafraichirRoutes()
end

---------------------------------------------------------------------------
-- Feuille de route : les tranches du guide et, dans chacune, les chapitres du chemin de ce personnage
---------------------------------------------------------------------------

local feuilleFrame
local HAUT_LIGNE = 22

local function creerFeuille()
    local f = CreateFrame("Frame", "TaverneTraceFeuilleFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(600, 470)
    f:SetPoint("CENTER", 0, 30)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end
    f.titre = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.titre:SetPoint("TOP", 0, -16)
    f.sous = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.sous:SetPoint("TOP", 0, -38)
    local scroll = CreateFrame("ScrollFrame", "TaverneTraceFeuilleScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -56)
    scroll:SetPoint("BOTTOMRIGHT", -36, 46)
    local contenu = CreateFrame("Frame", nil, scroll)
    contenu:SetSize(540, 10)
    scroll:SetScrollChild(contenu)
    f.contenu, f.lignes = contenu, {}
    local fermer = bouton(f, "Fermer", 90, function() f:Hide() end)
    fermer:SetPoint("BOTTOMRIGHT", -16, 14)
    local couverture = bouton(f, "Couverture", 100, function() TT:Couverture() end)
    couverture:SetPoint("RIGHT", fermer, "LEFT", -6, 0)
    f:Hide()
    return f
end

local function ligneFeuille(f, n)
    local l = f.lignes[n]
    if l then return l end
    l = {}
    l.texte = f.contenu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l.texte:SetPoint("TOPLEFT", 4, -(n - 1) * HAUT_LIGNE - 4)
    l.texte:SetWidth(440)
    l.texte:SetJustifyH("LEFT")
    l.bouton = bouton(f.contenu, "Charger", 76, function() if l.id then TT:ChargerChapitre(l.id) end end)
    l.bouton:SetPoint("TOPRIGHT", -2, -(n - 1) * HAUT_LIGNE)
    l.bouton:SetHeight(20)
    f.lignes[n] = l
    return l
end

function TT:OuvrirFeuille()
    feuilleFrame = feuilleFrame or creerFeuille()
    local f = feuilleFrame
    local P = self.Parties
    if not (P and P.FeuilleDeRoute) then return end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local race = UnitRace and select(2, UnitRace("player"))
    local classe = UnitClass and select(2, UnitClass("player"))
    local n, chapitres = 0, 0
    for _, t in ipairs(P.FeuilleDeRoute(_G.TaverneRoutes, race, classe)) do
        n = n + 1
        local l = ligneFeuille(f, n)
        l.id = nil
        l.texte:SetText(("|cffffd100Tranche %d-%d|r %s"):format(t.tranche[1], t.tranche[2],
            #t.chapitres == 0 and "|cffff8866— à enregistrer|r" or ("|cff999999(" .. #t.chapitres .. " chapitres)|r")))
        l.bouton:Hide()
        for _, c in ipairs(t.chapitres) do
            n, chapitres = n + 1, chapitres + 1
            local lc = ligneFeuille(f, n)
            lc.id = c.id
            lc.texte:SetText("    " .. c.nom .. (c.etat == "toi" and "  |cff66dd66joué par toi|r"
                or ("  |cffe8c890" .. (self.Personnage and self.Personnage(c.guide) or "autre personnage") .. ", adapté|r")))
            lc.bouton:Show()
        end
    end
    for k = n + 1, #f.lignes do f.lignes[k].texte:SetText(""); f.lignes[k].bouton:Hide(); f.lignes[k].id = nil end
    f.contenu:SetHeight(math.max(10, n * HAUT_LIGNE + 8))
    f.titre:SetText("Feuille de route — " .. tostring(faction))
    f.sous:SetText(chapitres > 0 and ("%d chapitre(s) sur ton chemin. « Charger » le lance dans TaverneRoutes, à la bonne étape."):format(chapitres)
        or "Aucun chapitre pour ce personnage : TaverneRoutes est-il chargé, une route enregistrée ?")
    f:Show()
end

---------------------------------------------------------------------------
-- Propositions de rassemblement : une ligne par ensemble de séances, case à cocher, titre proposé (modifiable),
-- puis « Assembler les cochées »
---------------------------------------------------------------------------

local propFrame
local HAUT_PROP = 58

local function creerPropositions()
    local f = CreateFrame("Frame", "TaverneTracePropositionsFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(640, 420)
    f:SetPoint("CENTER", 0, 40)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    end
    tinsert(UISpecialFrames, "TaverneTracePropositionsFrame")
    f.titre = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.titre:SetPoint("TOP", 0, -16)
    f.titre:SetText("Rassemblements proposés")
    f.sous = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.sous:SetPoint("TOP", 0, -38)
    f.sous:SetWidth(580)
    local scroll = CreateFrame("ScrollFrame", "TaverneTracePropositionsScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -58)
    scroll:SetPoint("BOTTOMRIGHT", -36, 46)
    local contenu = CreateFrame("Frame", nil, scroll)
    contenu:SetSize(580, 10)
    scroll:SetScrollChild(contenu)
    f.contenu, f.lignes, f.cochees = contenu, {}, {}
    local fermer = bouton(f, "Fermer", 90, function() f:Hide() end)
    fermer:SetPoint("BOTTOMRIGHT", -16, 14)
    f.assembler = bouton(f, "Assembler les cochées", 180, function() TT:AssemblerPropositions() end)
    f.assembler:SetPoint("RIGHT", fermer, "LEFT", -6, 0)
    f.vide = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.vide:SetPoint("CENTER", 0, 10)
    f.vide:SetWidth(520)
    f.vide:SetText("Rien à rassembler : chaque suite de séances ne compte qu'une route.")
    f:Hide()
    return f
end

local function lignePropositions(f, n)
    local l = f.lignes[n]
    if l then return l end
    l = CreateFrame("Frame", nil, f.contenu)
    l:SetSize(580, HAUT_PROP)
    l:SetPoint("TOPLEFT", 0, -(n - 1) * HAUT_PROP)
    local fond = l:CreateTexture(nil, "BACKGROUND")
    fond:SetAllPoints()
    fond:SetColorTexture(1, 1, 1, n % 2 == 0 and 0.04 or 0)
    l.coche = CreateFrame("CheckButton", nil, l, "UICheckButtonTemplate")
    l.coche:SetSize(24, 24)
    l.coche:SetPoint("TOPLEFT", 2, -4)
    l.coche:SetScript("OnClick", function(self)
        f.cochees[n] = self:GetChecked() and true or nil
        TT:RafraichirAssembler()
    end)
    l.boite = CreateFrame("EditBox", nil, l, "InputBoxTemplate")
    l.boite:SetSize(520, 20)
    l.boite:SetPoint("TOPLEFT", 36, -6)
    l.boite:SetAutoFocus(false)
    l.boite:SetMaxLetters(120)
    l.boite:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    l.boite:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    l.info = l:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    l.info:SetPoint("TOPLEFT", 32, -30)
    l.info:SetWidth(540)
    l.info:SetJustifyH("LEFT")
    l.info:SetWordWrap(true)
    -- survol : les routes réunies, dans l'ordre joué
    l:EnableMouse(true)
    l:SetScript("OnEnter", function(self)
        if not self.prop then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Routes réunies, dans l'ordre joué", 1, 1, 1)
        for _, g in ipairs(self.prop.routes) do GameTooltip:AddLine((g.name or g.id), 0.8, 0.8, 0.8) end
        GameTooltip:Show()
    end)
    l:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.lignes[n] = l
    return l
end

function TT:RafraichirAssembler()
    local f = propFrame
    if not f then return end
    local n = 0
    for _ in pairs(f.cochees) do n = n + 1 end
    f.assembler:SetText(n > 1 and ("Assembler les " .. n .. " cochées") or n == 1 and "Assembler la cochée" or "Assembler les cochées")
    if n > 0 then f.assembler:Enable() else f.assembler:Disable() end
end

function TT:OuvrirPropositions()
    propFrame = propFrame or creerPropositions()
    local f = propFrame
    local P = self.Parties
    if not (P and P.Propositions) then return end
    f.liste = P.Propositions(self.db.routes)
    f.cochees = {}
    for k, p in ipairs(f.liste) do
        local l = lignePropositions(f, k)
        l.prop = p
        l.coche:SetChecked(false)
        l.boite:SetText(p.titre)
        l.boite:SetCursorPosition(0)
        local etat = p.complete and "|cff66dd66tranche faite en entier|r"
            or ("|cffffbf4dtranche à finir : niveaux %d-%d joués|r — tu pourras la rassembler de nouveau avec les séances suivantes"):format(p.debut, p.fin)
        l.info:SetText(("%s · %d séances · %s"):format(p.personnage or "?", #p.routes, etat))
        l:Show()
    end
    for k = #f.liste + 1, #f.lignes do f.lignes[k].prop = nil; f.lignes[k]:Hide() end
    f.contenu:SetHeight(math.max(10, #f.liste * HAUT_PROP))
    f.vide:SetShown(#f.liste == 0)
    f.sous:SetText(#f.liste > 0 and "Coche ce qu'il faut assembler, corrige le titre si tu veux, puis « Assembler ». /trace separer défait un rassemblement."
        or "")
    self:RafraichirAssembler()
    f:Show()
end

function TT:AssemblerPropositions()
    local f = propFrame
    if not (f and f.liste) then return end
    local faits = 0
    for k, p in ipairs(f.liste) do
        if f.cochees[k] then
            local refs = {}
            for _, g in ipairs(p.routes) do if self.db.routes[g.id] then refs[#refs + 1] = g.id end end
            local titre = f.lignes[k] and f.lignes[k].boite:GetText() or p.titre
            if #refs >= 2 and self:Rassembler(refs, titre) then faits = faits + 1 end
        end
    end
    if faits > 0 then self:Print(("%d rassemblement(s) fait(s)."):format(faits)) end
    if self.RafraichirRoutes then self:RafraichirRoutes() end
    self:OuvrirPropositions()
end
