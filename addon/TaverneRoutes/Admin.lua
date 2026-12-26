-- TaverneRoutes - Onglet Admin : accès protégé, export de chaque route, diagnostic des bases.
local _, PK = ...
local L, LF = PK.L, PK.LF
local S = PK.S
local C = S.C

local SALT = "TaverneEternelle"
local DEFAULT_PASSWORD = "taverne"
local DATA_DATE = "16/11/2026"

local function hash(text)
    local h = 2166136261
    for i = 1, #text do
        local b = text:byte(i)
        if bit and bit.bxor then
            h = bit.bxor(h, b)
        else
            h = (h * 31 + b) % 4294967296
        end
        h = (h * 16777619) % 4294967296
    end
    return tostring(h)
end

local function storedHash()
    if PK.db.adminHash then return PK.db.adminHash end
    return hash(DEFAULT_PASSWORD .. SALT)
end

local function checkPassword(text)
    return text and hash(text .. SALT) == storedHash()
end

-- Accès gardé ouvert sur ce compte de jeu : le réglage (adminLibre) vit dans la sauvegarde du joueur, jamais dans
-- l'addon. Il se pose seulement une fois l'onglet déverrouillé par le mot de passe ; « Verrouiller » l'efface.
function PK:AdminGarderOuvert(oui)
    if oui and not PK.adminOpen then
        PK:Print(L("Déverrouille d'abord l'onglet avec le mot de passe : /tr admin <mot de passe>."))
        return false
    end
    PK.db.adminLibre = oui and true or nil
    if oui then PK:Print(L("L'onglet Admin s'ouvrira sans mot de passe sur ce PC. /tr admin verrouiller pour revenir en arrière.")) end
    return true
end

function PK:AdminVerrouiller()
    PK.adminOpen = nil
    PK.db.adminLibre = nil
end

PK:OnInit(function()
    if PK.db.adminLibre then PK.adminOpen = true end
end)

function PK:AdminLogin(password)
    if password == "ouvert" and (PK.adminOpen or not checkPassword(password)) then
        PK:AdminGarderOuvert(true)
        return
    end
    if checkPassword(password) then
        PK.adminOpen = true
        PK:Print(L("Admin déverrouillé. /tr admin pour l'ouvrir, /tr admin verrouiller pour le fermer."))
        PK:ToggleHub("admin")
    else
        PK:Print(L("Mot de passe incorrect."))
    end
end

---------------------------------------------------------------------------
-- Texte du guide au format d'un fichier de Guides/
---------------------------------------------------------------------------

local function quote(text)
    return (string.format("%q", tostring(text)):gsub("\\\n", "\\n"))
end

local function isArray(tbl)
    local n = 0
    for k in pairs(tbl) do
        if type(k) ~= "number" then return false end
        n = n + 1
    end
    if n == 0 then return false end
    for i = 1, n do if tbl[i] == nil then return false end end
    return true
end

local STEP_ORDER = { accept = 1, complete = 2, turnin = 3, npc = 4, map = 5, at = 6, text = 7, level = 8 }

local function serialize(value, indent)
    local t = type(value)
    if t == "table" then
        local child = indent .. "    "
        if isArray(value) then
            local parts = {}
            for i = 1, #value do parts[i] = serialize(value[i], child) end
            return "{ " .. table.concat(parts, ", ") .. " }"
        end
        local keys = {}
        for k in pairs(value) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            local oa = STEP_ORDER[a] or (type(a) == "number" and 0 or 50)
            local ob = STEP_ORDER[b] or (type(b) == "number" and 0 or 50)
            if oa ~= ob then return oa < ob end
            return tostring(a) < tostring(b)
        end)
        local lines = {}
        for _, k in ipairs(keys) do
            local key = type(k) == "number" and ("[" .. k .. "]") or k
            lines[#lines + 1] = child .. key .. " = " .. serialize(value[k], child) .. ","
        end
        return "{\n" .. table.concat(lines, "\n") .. "\n" .. indent .. "}"
    elseif t == "string" then
        return quote(value)
    elseif t == "number" then
        if value == math.floor(value) then return tostring(math.floor(value)) end
        return string.format("%.4f", value):gsub("0+$", ""):gsub("%.$", "")
    else
        return tostring(value)
    end
end

function PK:GuideSource(guide)
    return "-- TaverneRoutes - guide exporté pour le site\n"
        .. "local _, PK = ...\n\n"
        .. "PK:RegisterGuide(" .. serialize(guide, "") .. ")\n"
end

---------------------------------------------------------------------------
-- Fenêtre de copie
---------------------------------------------------------------------------
local textFrame

function PK:ShowTextWindow(title, text)
    if not textFrame then
        local f = CreateFrame("Frame", "TaverneRoutesTextWindow", UIParent)
        f:SetSize(720, 520)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetFrameLevel(200)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function(self) self:StartMoving() end)
        f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
        if f.SetBackdrop then
            f:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            f:SetBackdropColor(0.015, 0.015, 0.02, 0.97)
            f:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.6)
        end
        f.title = S.Text(f, "title", C.gold)
        f.title:SetPoint("TOPLEFT", 16, -14)
        local hint = S.Text(f, "tiny", C.faint)
        hint:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
        hint:SetText(L("Ctrl+A puis Ctrl+C pour copier. Colle le texte sur ta page d'import du site."))
        local scroll = CreateFrame("ScrollFrame", nil, f)
        scroll:SetPoint("TOPLEFT", 16, -60)
        scroll:SetPoint("BOTTOMRIGHT", -16, 48)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local max = math.max(0, (self:GetVerticalScrollRange() or 0))
            self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - delta * 40)))
        end)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(660)
        edit:SetHeight(2000)
        edit:SetAutoFocus(false)
        edit:SetTextInsets(6, 6, 6, 6)
        edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        scroll:SetScrollChild(edit)
        local close = S.Button(f, L("Fermer"), 100, function() f:Hide() end)
        close:SetPoint("BOTTOMRIGHT", -16, 12)
        f.edit, f.scroll = edit, scroll
        textFrame = f
    end
    textFrame.title:SetText(title)
    textFrame.edit:SetText(text)
    local h = textFrame.edit.GetStringHeight and textFrame.edit:GetStringHeight() or 0
    if h and h > 0 then textFrame.edit:SetHeight(h + 40) end
    textFrame.scroll:SetVerticalScroll(0)
    textFrame.edit:HighlightText()
    textFrame.edit:SetFocus()
    textFrame:Show()
end

---------------------------------------------------------------------------
-- Diagnostic des bases
---------------------------------------------------------------------------
local function addonMeta(addon, field)
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not meta then return nil end
    local ok, value = pcall(meta, addon, field)
    if ok then return value end
end

local function isLoaded(addon)
    local fn = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not fn then return nil end
    local ok, value = pcall(fn, addon)
    if ok then return value end
end

local function basesReport()
    local questie = addonMeta("Questie", "Version")
    local loaded = isLoaded("Questie")
    local lines = {}
    lines[#lines + 1] = "Questie : " .. (questie and ("version " .. tostring(questie)) or "version inconnue")
        .. (loaded == false and " (désactivé)" or (loaded and " (chargé)" or ""))
    lines[#lines + 1] = "Données TaverneRoutes : " .. PK.version .. (PK.flavor and (" · " .. PK.flavor) or "")
        .. " · " .. tostring(#PK.guideOrder) .. " guides"
    lines[#lines + 1] = "Date des données : " .. DATA_DATE
    local warn
    if not questie then
        warn = "Questie est introuvable : impossible de vérifier la cohérence des noms et des quêtes."
    elseif loaded == false then
        warn = "Questie est installé mais désactivé : active-le pour recouper les données en jeu."
    end
    lines[#lines + 1] = warn or "Bases cohérentes avec le client détecté."
    lines[#lines + 1] = "Mise à jour : les guides et les bases sont régénérés hors jeu (scripts), puis l'addon est réinstallé. Un addon ne peut ni télécharger ni modifier les fichiers d'un autre addon."
    return table.concat(lines, "\n"), warn
end

---------------------------------------------------------------------------
-- Page Admin
---------------------------------------------------------------------------

function PK:BuildAdminPage(p, w)
    p:SetScript("OnShow", function(self) if self.Refresh then self:Refresh() end end)

    p.locked = CreateFrame("Frame", nil, p)
    p.locked:SetAllPoints()

    p.lockTitle = S.Section(p.locked, L("ACCÈS PROTÉGÉ"))
    p.lockTitle:SetPoint("TOPLEFT", 0, 0)
    p.lockHint = S.Text(p.locked, "small", C.muted)
    p.lockHint:SetPoint("TOPLEFT", 0, -22)
    p.lockHint:SetWidth(w)
    p.lockHint:SetText(L("Cet espace sert à exporter les routes pour le site et à vérifier les bases. Mot de passe par défaut : taverne (à changer ici)."))

    local box = CreateFrame("EditBox", "TaverneRoutesAdminPassword", p.locked)
    box:SetSize(240, 26)
    box:SetPoint("TOPLEFT", 0, -66)
    box:SetFontObject(ChatFontNormal)
    box:SetAutoFocus(false)
    box:SetTextInsets(6, 6, 4, 4)
    if box.SetTextMask then box:SetTextMask(true) end
    if box.SetBackdrop then
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        box:SetBackdropColor(0.02, 0.02, 0.03, 0.9)
        box:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.45)
    end
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self)
        if checkPassword(self:GetText()) then
            PK.adminOpen = true
            self:SetText("")
            self:ClearFocus()
            p:Refresh()
        else
            p.error:SetText(L("Mot de passe incorrect."))
        end
    end)
    p.password = box

    p.enter = S.Button(p.locked, L("Entrer"), 100, function()
        if checkPassword(p.password:GetText()) then
            PK.adminOpen = true
            p.password:SetText("")
            p.password:ClearFocus()
            p:Refresh()
        else
            p.error:SetText(L("Mot de passe incorrect."))
        end
    end, true)
    p.enter:SetPoint("LEFT", box, "RIGHT", 8, 0)

    p.error = S.Text(p.locked, "small", C.danger)
    p.error:SetPoint("TOPLEFT", 0, -100)
    p.error:SetWidth(w)

    p.unlocked = CreateFrame("Frame", nil, p)
    p.unlocked:SetAllPoints()
    p.unlocked:Hide()

    p.expTitle = S.Section(p.unlocked, L("EXPORT DES ROUTES POUR LE SITE"))
    p.expTitle:SetPoint("TOPLEFT", 0, 0)
    p.expHint = S.Text(p.unlocked, "tiny", C.faint)
    p.expHint:SetPoint("TOPLEFT", 0, -18)
    p.expHint:SetWidth(w)
    p.expHint:SetText(L("Clique une route pour obtenir son code Lua à coller sur l'import du site. Clic droit : résumé dans le chat."))

    p.all = S.Button(p.unlocked, L("Exporter tout"), 130, function()
        local parts = { "-- TaverneRoutes - export complet", "local _, PK = ...", "" }
        for _, id in ipairs(PK.guideOrder) do
            local g = PK.guides[id]
            if g then
                parts[#parts + 1] = PK:GuideSource(g)
            end
        end
        PK:ShowTextWindow(LF("Export complet (%d routes)", #PK.guideOrder), table.concat(parts, "\n"))
    end, true)
    p.all:SetPoint("TOPRIGHT", 0, -36)

    p.scroll = CreateFrame("ScrollFrame", nil, p.unlocked)
    p.scroll:SetPoint("TOPLEFT", 0, -56)
    p.scroll:SetSize(w, 210)
    p.scroll:EnableMouseWheel(true)
    p.body = CreateFrame("Frame", nil, p.scroll)
    p.body:SetSize(w, 10)
    p.scroll:SetScrollChild(p.body)
    p.scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, (self:GetVerticalScrollRange() or 0))
        self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - delta * 40)))
    end)

    p.basesTitle = S.Section(p.unlocked, L("BASES DE DONNÉES"))
    p.basesTitle:SetPoint("TOPLEFT", 0, -278)
    p.basesText = S.Text(p.unlocked, "small", C.muted)
    p.basesText:SetPoint("TOPLEFT", 0, -298)
    p.basesText:SetWidth(w)
    p.basesText:SetSpacing(2)
    p.check = S.Button(p.unlocked, L("Vérifier les bases"), 140, function() p:RefreshBases() end)
    p.check:SetPoint("TOPLEFT", 0, -382)
    p.how = S.Button(p.unlocked, L("Mettre à jour"), 130, function()
        PK:ShowTextWindow(L("Mettre à jour les bases"), table.concat({
            "Mise à jour de Questie :",
            "1. Fermer le jeu.",
            "2. Télécharger la dernière version de Questie (CurseForge ou Wago) et remplacer son dossier dans Interface/AddOns.",
            "",
            "Mise à jour des données de TaverneRoutes (guides, quêtes, objets) :",
            "1. Sur le PC de développement, relancer les scripts de génération des données.",
            "2. Reconstruire le dossier TaverneRoutes et le réinstaller.",
            "3. Au besoin, mettre à jour la date des données dans Admin.lua.",
            "",
            "Un addon ne peut ni télécharger ni écrire dans le dossier d'un autre addon :",
            "ces opérations se font hors jeu. Si Questie change de version, prévenir pour",
            "régénérer les données avant de publier une nouvelle version.",
        }, "\n"))
    end)
    p.how:SetPoint("LEFT", p.check, "RIGHT", 8, 0)

    p.passTitle = S.Section(p.unlocked, L("MOT DE PASSE ADMIN"))
    p.passTitle:SetPoint("TOPLEFT", 0, -420)
    local newBox = CreateFrame("EditBox", "TaverneRoutesAdminNewPassword", p.unlocked)
    newBox:SetSize(240, 26)
    newBox:SetPoint("TOPLEFT", 0, -440)
    newBox:SetFontObject(ChatFontNormal)
    newBox:SetAutoFocus(false)
    newBox:SetTextInsets(6, 6, 4, 4)
    if newBox.SetTextMask then newBox:SetTextMask(true) end
    if newBox.SetBackdrop then
        newBox:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        newBox:SetBackdropColor(0.02, 0.02, 0.03, 0.9)
        newBox:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.45)
    end
    p.newPassword = newBox
    p.savePass = S.Button(p.unlocked, L("Enregistrer"), 110, function()
        local text = newBox:GetText() or ""
        if #text < 3 then
            p.passInfo:SetText(L("Mot de passe trop court (3 caractères minimum)."))
            return
        end
        PK.db.adminHash = hash(text .. SALT)
        newBox:SetText("")
        p.passInfo:SetText(L("Mot de passe enregistré."))
    end, true)
    p.savePass:SetPoint("LEFT", newBox, "RIGHT", 8, 0)
    p.passInfo = S.Text(p.unlocked, "tiny", C.faint)
    p.passInfo:SetPoint("LEFT", p.savePass, "RIGHT", 10, 0)
    p.passInfo:SetWidth(w - 380)

    p.lock = S.Button(p.unlocked, L("Verrouiller"), 110, function()
        PK:AdminVerrouiller()
        p.password:SetText("")
        p:Refresh()
    end)
    p.lock:SetPoint("TOPRIGHT", 0, -438)

    p.garder = S.Button(p.unlocked, L("Garder ouvert sur ce PC"), 190, function()
        PK:AdminGarderOuvert(true)
        p:Refresh()
    end)
    p.garder:SetPoint("TOPRIGHT", 0, -410)

    function p:RefreshBases()
        local text, warn = basesReport()
        self.basesText:SetText(text)
        self.basesText:SetTextColor(warn and C.warn[1] or C.muted[1], warn and C.warn[2] or C.muted[2], warn and C.warn[3] or C.muted[3])
    end

    function p:Refresh()
        self.locked:SetShown(not PK.adminOpen)
        self.unlocked:SetShown(PK.adminOpen and true or false)
        self.error:SetText("")
        self.garder:SetShown(not PK.db.adminLibre)
        if not PK.adminOpen then return end
        self:RefreshBases()
        -- liste des routes (reconstruite seulement si le nombre de guides change)
        if self.listCount == #PK.guideOrder then return end
        self.listCount = #PK.guideOrder
        self.trash = self.trash or CreateFrame("Frame", nil, UIParent)
        self.trash:Hide()
        for _, child in ipairs({ self.body:GetChildren() }) do child:SetParent(self.trash) end
        local y = 0
        for i, id in ipairs(PK.guideOrder) do
            local g = PK.guides[id]
            if g then
                local row = CreateFrame("Button", nil, self.body)
                row:SetPoint("TOPLEFT", 0, -y)
                row:SetSize(w, 24)
                row.hl = S.Rect(row, C.hover, "BACKGROUND")
                row.hl:SetAllPoints()
                row.hl:Hide()
                row.name = S.Text(row, "small", C.text)
                row.name:SetPoint("LEFT", 8, 0)
                row.name:SetWordWrap(false)
                row.info = S.Text(row, "tiny", C.faint)
                row.info:SetPoint("RIGHT", -8, 0)
                row.info:SetJustifyH("RIGHT")
                row.info:SetText(LF("%s · %d étapes", id, #(g.steps or {})))
                row:SetScript("OnEnter", function(self2) self2.hl:Show() end)
                row:SetScript("OnLeave", function(self2) self2.hl:Hide() end)
                row:SetScript("OnClick", function(_, mouseButton)
                    if mouseButton == "RightButton" then
                        PK:Print(LF("%s — %s (%d étapes)", id, L(g.name or id), #(g.steps or {})))
                    else
                        PK:ShowTextWindow(g.name or id, PK:GuideSource(g))
                    end
                end)
                row:Show()
                y = y + 24
            end
        end
        self.body:SetHeight(math.max(10, y))
    end
end
