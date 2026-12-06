-- TaverneRoutes - habillage « Enseigne » : panneaux de verre noir, filets ambre,
-- losanges, chiffres romains et typographie d'enseigne. Remplace l'habillage générique.
local _, PK = ...
local L = PK.L
local S = PK.S
local C = S.C

local MEDIA = "Interface\\AddOns\\TaverneRoutes\\Media\\"
S.DIAMOND = MEDIA .. "diamant.tga"
S.ORNAMENT = MEDIA .. "ornement.tga"
S.SEAL = MEDIA .. "sceau.tga"

-- Habillage épuré (S.Pro, 1.6.0) : mêmes composants, sans ornement d'enseigne : verre noir transparent, filets
-- neutres, pastilles rondes au lieu des losanges, titres en Inter semi-gras.
local function pro() return S.Pro and S.Pro() end
S.DOT = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local NEUTRE = { 1, 1, 1, 0.10 }

local function displayFont(fs, size, flags)
    if pro() then
        pcall(fs.SetFont, fs, S.FONT_PRO_BOLD, math.max(10, (size or 18) - 4), flags or "")
        if fs:GetFont() then return end
    end
    local ok = pcall(fs.SetFont, fs, "Fonts\\MORPHEUS.TTF", size, flags or "")
    if not ok then fs:SetFont("Fonts\\FRIZQT__.TTF", size, flags or "") end
end

-- Texte d'enseigne (serif)
function S.Display(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    displayFont(fs, size or 18)
    local c = color or C.gold
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

function S.Diamond(parent, size, color, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    if pro() then
        t:SetTexture(S.DOT)
        local d = math.max(4, math.floor((size or 10) * 0.7))
        t:SetSize(d, d)
    else
        t:SetTexture(S.DIAMOND)
        t:SetSize(size or 10, size or 10)
    end
    if color then t:SetVertexColor(color[1], color[2], color[3], color[4] or 1) end
    return t
end

function S.Hairline(parent, color, layer)
    if pro() and color and color[1] == C.accent[1] and color[2] == C.accent[2] then color = { 1, 1, 1, 0.08 } end
    local t = S.Rect(parent, color or (pro() and { 1, 1, 1, 0.08 }) or { C.accent[1], C.accent[2], C.accent[3], 0.25 }, layer or "ARTWORK")
    t:SetHeight(1)
    return t
end

-- Petits losanges d'angle sur les fenêtres
local function cornerDiamonds(f)
    if f.pkCorners then return end
    f.pkCorners = {}
    local pts = { { "TOPLEFT", 2, -2 }, { "TOPRIGHT", -2, -2 }, { "BOTTOMLEFT", 2, 2 }, { "BOTTOMRIGHT", -2, 2 } }
    for i, p in ipairs(pts) do
        local d = S.Diamond(f, 8, { C.accent[1], C.accent[2], C.accent[3], 0.85 }, "OVERLAY")
        d:SetPoint("CENTER", f, p[1], p[2], p[3])
        f.pkCorners[i] = d
    end
end

-- Panneau : verre noir, filet ambre, losanges d'angle pour les fenêtres
function S.Skin(f, bg, border, kind)
    if not f.SetBackdrop then return end
    kind = kind or (f.pkWindow and "window") or f.pkKind
    f.pkKind = kind
    local b = bg or C.bg
    local e = border or { C.accent[1], C.accent[2], C.accent[3], 0.32 }
    if pro() and e[1] == C.accent[1] and e[2] == C.accent[2] then e = NEUTRE end
    f:SetBackdrop({
        bgFile = S.WHITE, edgeFile = S.WHITE, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    f:SetBackdropColor(b[1], b[2], b[3], b[4] or 0.9)
    f:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 0.32)
    if kind == "window" and not pro() then cornerDiamonds(f) end
end

function S.Panel(name, parent, w, h)
    local f = CreateFrame("Frame", name, parent or UIParent, "BackdropTemplate")
    f:SetSize(w or 300, h or 100)
    f.pkWindow = true
    S.Skin(f, C.bg, { C.accent[1], C.accent[2], C.accent[3], 0.38 }, "window")
    return f
end

-- En-tête : bandeau de verre, titre d'enseigne, filet ambre en bas
function S.Header(parent, title, h)
    local head = CreateFrame("Frame", nil, parent)
    head:SetHeight(h or 30)
    head:SetPoint("TOPLEFT", 1, -1)
    head:SetPoint("TOPRIGHT", -1, -1)
    head.bg = S.Rect(head, { 0, 0, 0, 0.28 }, "BACKGROUND")
    head.bg:SetAllPoints()
    head.lineBottom = S.Hairline(head, { C.accent[1], C.accent[2], C.accent[3], 0.42 })
    head.lineBottom:SetPoint("BOTTOMLEFT")
    head.lineBottom:SetPoint("BOTTOMRIGHT")
    head.title = S.Display(head, 18, C.gold)
    head.title:SetPoint("LEFT", 10, 0)
    head.title:SetText(title or "")
    head.buttons = {}
    function head:AddButton(btn)
        local prev = self.buttons[#self.buttons]
        if prev then btn:SetPoint("RIGHT", prev, "LEFT", -2, 0) else btn:SetPoint("RIGHT", self, "RIGHT", -5, 0) end
        self.buttons[#self.buttons + 1] = btn
        return btn
    end
    return head
end

-- Bouton : plaque de verre et filet ambre ; primaire = plaque ambre
function S.Button(parent, text, w, onClick, primary, tip)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w or 120, 24)
    b.pkPrimary = primary
    local bg = primary and { 0.30, 0.22, 0.07, 0.92 } or { 0, 0, 0, 0.30 }
    local border = primary and { C.accent[1], C.accent[2], C.accent[3], 0.90 } or { C.accent[1], C.accent[2], C.accent[3], 0.22 }
    if pro() then
        bg = primary and { 1, 1, 1, 0.14 } or { 1, 1, 1, 0.04 }
        border = primary and { 1, 1, 1, 0.22 } or { 1, 1, 1, 0.10 }
    end
    S.Skin(b, bg, border)
    b.baseText = (primary and not pro()) and { 1, 0.95, 0.85 } or C.text
    b.text = S.Text(b, "small", b.baseText)
    b.text:SetPoint("CENTER")
    b.text:SetJustifyH("CENTER")
    b.text:SetWordWrap(false)
    b.text:SetText(text)
    b.hl = S.Rect(b, pro() and { 1, 1, 1, 0.08 } or { C.accent[1], C.accent[2], C.accent[3], 0.12 }, "ARTWORK")
    b.hl:SetAllPoints()
    b.hl:Hide()
    b:SetScript("OnClick", onClick)
    S.Tooltip(b, tip)
    function b:SetLabel(t) self.text:SetText(t) end
    b:HookScript("OnEnter", function(self)
        self.hl:Show()
        self.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    end)
    b:HookScript("OnLeave", function(self)
        self.hl:Hide()
        local c = self.baseText
        self.text:SetTextColor(c[1], c[2], c[3])
    end)
    return b
end

-- Interrupteur : losange allumé / éteint
function S.Toggle(parent, label, get, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(24)
    b.diamond = S.Diamond(b, 9, { C.accent[1], C.accent[2], C.accent[3], 0.30 })
    b.diamond:SetPoint("LEFT", 0, 0)
    b.label = S.Text(b, "small", C.muted)
    b.label:SetPoint("LEFT", b.diamond, "RIGHT", 8, 0)
    b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
    b.label:SetWordWrap(false)
    b.label:SetText(label)
    b.hl = S.Rect(b, { 1, 1, 1, 0.04 }, "BACKGROUND")
    b.hl:SetAllPoints()
    b.hl:Hide()
    b:SetScript("OnEnter", function(self) self.hl:Show() end)
    b:SetScript("OnLeave", function(self) self.hl:Hide() end)
    function b:Refresh()
        local on = get() and true or false
        self.on = on
        if on then
            self.diamond:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1)
            self.label:SetTextColor(C.text[1], C.text[2], C.text[3])
        else
            self.diamond:SetVertexColor(0.38, 0.36, 0.33, 0.55)
            self.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        end
    end
    b:SetScript("OnClick", function(self) onClick(); self:Refresh() end)
    S.Tooltip(b, tip)
    b:Refresh()
    return b
end

-- Titre de section : puce ambre et petites capitales
function S.Section(parent, text)
    local fs = S.Text(parent, "label", C.gold)
    local hex = string.format("|cff%02x%02x%02x", math.floor(C.accent[1] * 255), math.floor(C.accent[2] * 255), math.floor(C.accent[3] * 255))
    fs:SetText(hex .. "•|r  " .. tostring(text))
    return fs
end

-- Pastille : losange + texte, sans cadre
function S.Badge(parent, kind)
    local b = CreateFrame("Frame", nil, parent)
    b:SetHeight(16)
    b.diamond = S.Diamond(b, 6, C.accent)
    b.diamond:SetPoint("LEFT", 0, 0)
    b.text = S.Text(b, kind or "tiny", C.text)
    b.text:SetPoint("LEFT", b.diamond, "RIGHT", 4, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    function b:Set(text, c)
        c = c or C.muted
        self.text:SetText(text)
        self.text:SetTextColor(c[1], c[2], c[3])
        self.diamond:SetVertexColor(c[1], c[2], c[3], 1)
        self:SetWidth(math.floor((self.text:GetStringWidth() or 30) + 14))
    end
    return b
end

-- Séparateur : filet et losange central
function S.Divider(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(8)
    f.left = S.Hairline(f, { C.accent[1], C.accent[2], C.accent[3], 0.22 })
    f.left:SetPoint("LEFT")
    f.left:SetPoint("RIGHT", f, "CENTER", -7, 0)
    f.right = S.Hairline(f, { C.accent[1], C.accent[2], C.accent[3], 0.22 })
    f.right:SetPoint("LEFT", f, "CENTER", 7, 0)
    f.right:SetPoint("RIGHT")
    f.diamond = S.Diamond(f, 7, C.accent)
    f.diamond:SetPoint("CENTER")
    if pro() then
        f.diamond:Hide()
        f.left:SetPoint("RIGHT", f, "CENTER", 0, 0); f.right:SetPoint("LEFT", f, "CENTER", 0, 0)
    end
    return f
end

-- Fermer : croix d'enseigne
function S.CloseButton(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(22, 22)
    b.text = S.Display(b, 18, C.muted)
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetText("×")
    b.hl = S.Rect(b, { C.accent[1], C.accent[2], C.accent[3], 0.10 }, "BACKGROUND")
    b.hl:SetAllPoints()
    b.hl:Hide()
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self) self.hl:Show(); self.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end)
    b:SetScript("OnLeave", function(self) self.hl:Hide(); self.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end)
    return b
end

-- Ornement horizontal (filet + volutes) pour le menu
function S.Ornament(parent, width, height)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(S.ORNAMENT)
    t:SetSize(width or 110, height or 14)
    t:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], pro() and 0 or 0.55)
    return t
end


-- Barres de progression : filet et losange de tête
local baseBar = S.Bar
if baseBar then
    function S.Bar(parent, h, color)
        local f = baseBar(parent, h, color)
        f.head = S.Diamond(f, 7, color or C.accent)
        f.head:SetPoint("RIGHT", f.fill, "RIGHT", 0, 0)
        local baseSet = f.SetProgress
        function f:SetProgress(frac, col, ...)
            baseSet(self, frac, col, ...)
            self.head:SetShown((frac or 0) > 0 and not pro())
            if col then self.head:SetVertexColor(col[1], col[2], col[3], 1) end
            self.head:ClearAllPoints()
            self.head:SetPoint("RIGHT", self.fill, "RIGHT", 0, 0)
        end
        return f
    end
end

-- Barre d'onglets en haut d'une fenêtre : libellés sobres, l'onglet actif est souligné d'un filet ambre.
-- tabs = { { key, label } } ; onSelect(key). Renvoie la barre ; bar:Select(key) marque l'onglet actif,
-- bar:SetLabel(key, texte) change un libellé (compteur de quêtes…).
function S.TabBar(parent, tabs, onSelect, h)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(h or 24)
    bar.base = S.Hairline(bar, { 1, 1, 1, 0.08 })
    bar.base:SetPoint("BOTTOMLEFT"); bar.base:SetPoint("BOTTOMRIGHT")
    bar.buttons = {}
    local prev
    for i, t in ipairs(tabs) do
        local b = CreateFrame("Button", nil, bar)
        b:SetHeight(h or 24)
        b.key = t.key
        b.text = S.Text(b, "small", C.muted)
        b.text:SetPoint("CENTER", 0, 1)
        b.text:SetWordWrap(false)
        b.text:SetText(t.label)
        b.line = S.Rect(b, C.accent, "OVERLAY")
        b.line:SetPoint("BOTTOMLEFT", 4, 0); b.line:SetPoint("BOTTOMRIGHT", -4, 0)
        b.line:SetHeight(2)
        b.line:Hide()
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("LEFT", bar, "LEFT", 0, 0) end
        b:SetScript("OnClick", function() onSelect(t.key) end)
        b:SetScript("OnEnter", function(self) if not self.on then self.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end end)
        b:SetScript("OnLeave", function(self)
            local c = self.on and C.text or C.muted
            self.text:SetTextColor(c[1], c[2], c[3])
        end)
        function b:Fit()
            local w = (self.text.GetStringWidth and self.text:GetStringWidth() or 50) + 18
            self:SetWidth(math.max(48, w))
        end
        b:Fit()
        bar.buttons[i] = b
        prev = b
    end
    function bar:Select(key)
        for _, b in ipairs(self.buttons) do
            b.on = b.key == key
            b.line:SetShown(b.on)
            local c = b.on and C.text or C.muted
            b.text:SetTextColor(c[1], c[2], c[3])
        end
    end
    function bar:SetLabel(key, text)
        for _, b in ipairs(self.buttons) do
            if b.key == key then b.text:SetText(text); b:Fit() end
        end
    end
    return bar
end

-- Variante « pastilles » (fenêtre du guide, version B choisie par Jobwow le 17/11) : une piste discrète,
-- des onglets de même largeur, l'onglet actif sur fond ambre léger et texte or.
function S.PillBar(parent, tabs, onSelect, h)
    h = h or 24
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(h + 4)
    bar.track = S.Rect(bar, { 1, 1, 1, 0.05 }, "BACKGROUND")
    bar.track:SetAllPoints()
    bar.buttons = {}
    local n = #tabs
    for i, t in ipairs(tabs) do
        local b = CreateFrame("Button", nil, bar)
        b:SetHeight(h)
        b.key = t.key
        b.bg = S.Rect(b, pro() and { 1, 1, 1, 0.10 } or { C.accent[1], C.accent[2], C.accent[3], 0.22 }, "ARTWORK")
        b.bg:SetAllPoints()
        b.bg:Hide()
        b.text = S.Text(b, "small", C.muted)
        b.text:SetPoint("CENTER", 0, 0)
        b.text:SetWordWrap(false)
        b.text:SetText(t.label)
        b:SetScript("OnClick", function() onSelect(t.key) end)
        b:SetScript("OnEnter", function(self) if not self.on then self.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end end)
        b:SetScript("OnLeave", function(self)
            local c = self.on and C.gold or C.muted
            self.text:SetTextColor(c[1], c[2], c[3])
        end)
        function b:Fit() end
        bar.buttons[i] = b
    end
    -- largeur égale pour chaque onglet, recalculée quand la fenêtre change de taille
    local function layout()
        local w = bar:GetWidth() or 0
        if w <= 0 then return end
        local bw = (w - 4 - 2 * (n - 1)) / n
        for i, b in ipairs(bar.buttons) do
            b:ClearAllPoints()
            b:SetPoint("LEFT", bar, "LEFT", 2 + (i - 1) * (bw + 2), 0)
            b:SetWidth(bw)
        end
    end
    bar:SetScript("OnSizeChanged", layout)
    bar.Layout = layout
    function bar:Select(key)
        layout()
        for _, b in ipairs(self.buttons) do
            b.on = b.key == key
            b.bg:SetShown(b.on)
            local c = b.on and C.gold or C.muted
            b.text:SetTextColor(c[1], c[2], c[3])
        end
    end
    function bar:SetLabel(key, text)
        for _, b in ipairs(self.buttons) do if b.key == key then b.text:SetText(text) end end
    end
    return bar
end
