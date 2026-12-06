-- TaverneRoutes - Design system : couleurs, polices et composants communs à toutes les fenêtres
-- (panneaux plats, en-têtes, boutons, barres, bandeaux, interrupteurs, onglets)
local _, PK = ...
local L, LF = PK.L, PK.LF

local S = {}
PK.S = S

local WHITE = "Interface\\Buttons\\WHITE8x8"
S.WHITE = WHITE

-- Palette
-- Couleurs de fond proposées (Options) : fond, en-tête, carte
S.BG_THEMES = {
    { id = "noir", name = "Noir", label = function() return PK.L("Noir") end, bg = { 0.012, 0.012, 0.015 }, head = { 0.035, 0.035, 0.042 }, card = { 0.05, 0.05, 0.06 } },
    { id = "encre", name = "Encre", label = function() return PK.L("Encre") end, bg = { 0.02, 0.022, 0.03 }, head = { 0.05, 0.055, 0.07 }, card = { 0.07, 0.075, 0.09 } },
    { id = "nuit", name = "Nuit", label = function() return PK.L("Nuit") end, bg = { 0.02, 0.025, 0.045 }, head = { 0.04, 0.05, 0.08 }, card = { 0.06, 0.07, 0.11 } },
    { id = "cuir", name = "Taverne", label = function() return PK.L("Taverne") end, bg = { 0.03, 0.024, 0.018 }, head = { 0.06, 0.045, 0.03 }, card = { 0.08, 0.06, 0.04 } },
    { id = "braise", name = "Braise", label = function() return PK.L("Braise") end, bg = { 0.035, 0.015, 0.012 }, head = { 0.07, 0.03, 0.02 }, card = { 0.10, 0.045, 0.03 } },
}

function S.BgTheme()
    local want = PK.db and PK.db.ui and PK.db.ui.bgColor
    if not want and S.Pro and S.Pro() then want = "noir" end
    if not want and S.Journal and S.Journal() then want = "cuir" end
    for _, t in ipairs(S.BG_THEMES) do if t.id == want then return t end end
    return S.BG_THEMES[1]
end

-- opacité des fonds choisie (0 = transparent, 1 = opaque)
function S.BgAlpha()
    local a = PK.db and PK.db.ui and PK.db.ui.bgAlpha
    if type(a) ~= "number" and S.Pro and S.Pro() then return 0.78 end -- épuré : verre noir transparent
    return type(a) == "number" and math.max(0, math.min(1, a)) or 1
end

S.C = {
    bg      = { 0.015, 0.015, 0.02, 0.90 },
    head    = { 0.035, 0.035, 0.045, 0.94 },
    card    = { 0.03, 0.03, 0.04, 0.82 },
    hover   = { 1, 1, 1, 0.06 },
    border  = { 1, 1, 1, 0.09 },
    text    = { 0.95, 0.92, 0.85 },
    muted   = { 0.70, 0.68, 0.63 },
    faint   = { 0.50, 0.48, 0.44 },
    accent  = { 0.878, 0.635, 0.231 },
    gold    = { 1.00, 0.85, 0.45 },
    success = { 0.45, 0.85, 0.55 },
    warn    = { 1.00, 0.70, 0.30 },
    danger  = { 1.00, 0.40, 0.40 },
    group   = { 0.75, 0.60, 1.00 },
    info    = { 0.55, 0.75, 1.00 },
    rested  = { 0.45, 0.60, 1.00 },
}
local C = S.C

-- Habillage : « journal » (style officiel WoW : pierre, bordures dorées, police Friz, boutons Blizzard)
-- ou « moderne » (panneaux plats). Choisi au chargement ; un changement demande /reload.
S.SKINS = {
    { id = "pro", label = function() return PK.L("Épuré (noir transparent)") end },
    { id = "journal", label = function() return PK.L("Journal (style WoW)") end },
    { id = "moderne", label = function() return PK.L("Moderne (plat)") end },
}
-- « pro » (1.6.0, par défaut) : verre noir transparent, filets neutres, police Inter (OFL), sans ornement d'enseigne
function S.SkinId()
    local want = PK.db and PK.db.ui and PK.db.ui.skin
    if want == "moderne" or want == "journal" then return want end
    return "pro"
end
function S.Journal() return S.SkinId() == "journal" end
function S.Pro() return S.SkinId() == "pro" end

local PRO = {
    bg      = { 0.02, 0.02, 0.025, 0.78 },
    head    = { 0, 0, 0, 0.30 },
    card    = { 1, 1, 1, 0.045 },
    hover   = { 1, 1, 1, 0.07 },
    border  = { 1, 1, 1, 0.10 },
    text    = { 0.93, 0.94, 0.96 },
    muted   = { 0.66, 0.68, 0.73 },
    faint   = { 0.48, 0.50, 0.55 },
    accent  = { 0.96, 0.73, 0.32 },
    gold    = { 0.98, 0.95, 0.88 },
}

local JOURNAL = {
    bg      = { 0.015, 0.015, 0.02, 0.90 },
    head    = { 0.035, 0.035, 0.045, 0.94 },
    card    = { 0.03, 0.03, 0.04, 0.82 },
    hover   = { 1, 0.82, 0.30, 0.10 },
    border  = { 0.55, 0.42, 0.18, 1 },
    text    = { 0.95, 0.90, 0.78 },
    muted   = { 0.78, 0.72, 0.58 },
    faint   = { 0.60, 0.52, 0.38 },
    accent  = { 0.878, 0.635, 0.231 },
    gold    = { 1.00, 0.85, 0.45 },
}
S.GOLD_LINE = { 0.68, 0.52, 0.20 }
S.ROCK = "Interface\\FrameGeneral\\UI-Background-Rock"
S.EDGE = "Interface\\Tooltips\\UI-Tooltip-Border"
S.HILITE = "Interface\\QuestFrame\\UI-QuestTitleHighlight"
S.PARCHMENT = "Interface\\QuestFrame\\QuestBG"

-- remplace les couleurs sur place : les fichiers qui ont gardé une référence (C.text…) suivent
function S.ApplySkin()
    if S.applied then return end
    S.applied = true
    local palette = (S.Pro() and PRO) or (S.Journal() and JOURNAL) or nil
    if not palette then return end
    for k, v in pairs(palette) do
        local c = C[k]
        if c then for i = 1, 4 do c[i] = v[i] end end
    end
end

function S.Hex(c) return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) end
function S.Color(c, text) return S.Hex(c) .. tostring(text) .. "|r" end

-- Polices : Arial Narrow (moderne, compacte) ou Friz (classique), taille de base réglable
S.FONT_MODERN = "Fonts\\ARIALN.TTF"
S.FONT_CLASSIC = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
S.FONT_PRO = "Interface\\AddOns\\TaverneRoutes\\Media\\Inter-Regular.ttf"
S.FONT_PRO_BOLD = "Interface\\AddOns\\TaverneRoutes\\Media\\Inter-SemiBold.ttf"
local fonts = {}
local SIZES = { title = 3, body = 0, small = -2, tiny = -3, big = 5, label = -3 }
for key in pairs(SIZES) do fonts[key] = CreateFont and CreateFont("TaverneRoutesFont_" .. key) end
S.Fonts = fonts

-- kind : titres (title, big) en Friz dans le style journal, le reste en Arial Narrow (lisible et compact),
-- sauf choix explicite du joueur (police classique ou moderne partout)
local TITLE_KINDS = { title = true, big = true }
function S.FontFile(kind)
    local db = PK.db and PK.db.ui
    if db and db.font == "classic" then return S.FONT_CLASSIC end
    if db and db.font == "modern" then return S.FONT_MODERN end
    if S.Pro() then return (kind and TITLE_KINDS[kind]) and S.FONT_PRO_BOLD or S.FONT_PRO end
    if S.Journal() and (kind == nil or TITLE_KINDS[kind]) then return S.FONT_CLASSIC end
    return S.FONT_MODERN
end

function S.ApplyFonts()
    local base = (PK.db and PK.db.ui and PK.db.ui.fontSize) or 13
    for key, delta in pairs(SIZES) do
        local f = fonts[key]
        local file = S.FontFile(key)
        -- Arial Narrow est plus petit à taille égale : +1 ; Inter plus grand : -1
        local bump = (file == S.FONT_MODERN and 1) or ((file == S.FONT_PRO or file == S.FONT_PRO_BOLD) and -1) or 0
        if f and f.SetFont then
            pcall(f.SetFont, f, file, base + delta + bump, "")
            if file ~= S.FONT_MODERN and not f:GetFont() then
                f:SetFont(S.FONT_MODERN, base + delta + 1, "") -- police absente (fichier manquant) : Arial Narrow
            end
            f:SetShadowOffset(1, -1)
            f:SetShadowColor(0, 0, 0, 0.9)
            f:SetJustifyH("LEFT")                      -- CreateFont centre par défaut
            f:SetTextColor(C.text[1], C.text[2], C.text[3])
        end
    end
end

-- Texte
function S.Text(parent, kind, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFontObject(fonts[kind or "body"] or "GameFontHighlight")
    local c = color or C.text
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end

-- Rectangle de couleur
function S.Rect(parent, color, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    return t
end

-- Panneau plat (fond sombre, bord fin)
-- re-teinte d'une fenêtre (thème et opacité choisis) en gardant son habillage
function S.TintWindow(f, c, alpha, borderAlpha)
    if not (f and f.SetBackdropColor) then return end
    if S.Journal() and f.pkKind == "window" then
        f:SetBackdropColor(c[1], c[2], c[3], alpha)
        f:SetBackdropBorderColor(S.GOLD_LINE[1], S.GOLD_LINE[2], S.GOLD_LINE[3], borderAlpha and math.min(1, borderAlpha * 12) or 1)
        if f.parchment then f.parchment:SetAlpha(math.min(1, alpha)) end
    else
        f:SetBackdropColor(c[1], c[2], c[3], alpha)
        f:SetBackdropBorderColor(1, 1, 1, borderAlpha or 0.08)
    end
end

-- marge intérieure des fenêtres (bordure dorée du style journal)
function S.Inset() return S.Journal() and 4 or 1 end

function S.Panel(name, parent, w, h)
    local f = CreateFrame("Frame", name, parent or UIParent, "BackdropTemplate")
    f:SetSize(w or 300, h or 100)
    f.pkWindow = true
    S.Skin(f)
    return f
end

-- kind : "window" (fenêtre : pierre + bordure dorée), "card" (encadré à coins arrondis), sinon trait fin.
-- Les fenêtres créées par S.Panel restent des fenêtres même quand on les re-teinte.
function S.Skin(f, bg, border, kind)
    if not f.SetBackdrop then return end
    if f.pkJournalButton then S.JournalButtonState(f, f.pkOn); return end
    kind = kind or (f.pkWindow and "window") or f.pkKind
    f.pkKind = kind
    local b, e = bg or C.bg, border or C.border
    if S.Journal() and kind == "window" then
        f:SetBackdrop({ bgFile = WHITE, edgeFile = S.EDGE, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(b[1], b[2], b[3], b[4] or 1)
        f:SetBackdropBorderColor(S.GOLD_LINE[1], S.GOLD_LINE[2], S.GOLD_LINE[3], 1)
        return
    elseif S.Journal() and kind == "card" then
        f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
        f:SetBackdropColor(b[1], b[2], b[3], b[4] or 1)
        f:SetBackdropBorderColor(S.GOLD_LINE[1], S.GOLD_LINE[2], S.GOLD_LINE[3], 0.55)
        return
    else
        f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    end
    f:SetBackdropColor(b[1], b[2], b[3], b[4] or 1)
    f:SetBackdropBorderColor(e[1], e[2], e[3], e[4] or 1)
end

-- Fenêtre déplaçable (respecte le verrouillage), position sauvée dans db[key]
function S.Draggable(f, store)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", function(self) if not (PK.db and PK.db.ui.locked) then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if store then
            local p, _, rp, x, y = self:GetPoint()
            store(p, rp, x, y)
        end
    end)
end

local function tooltip(widget, text, sub)
    widget:SetScript("OnEnter", function(self)
        if self.hl then self.hl:Show() end
        if self.icon and self.iconHover then self.icon:SetVertexColor(C.text[1], C.text[2], C.text[3]) end
        if not text then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(type(text) == "function" and text() or text, 1, 1, 1, 1, true)
        if sub then GameTooltip:AddLine(sub, C.muted[1], C.muted[2], C.muted[3], true) end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function(self)
        if self.hl then self.hl:Hide() end
        if self.icon and self.iconHover then self.icon:SetVertexColor(C.muted[1], C.muted[2], C.muted[3]) end
        GameTooltip:Hide()
    end)
end
S.Tooltip = tooltip

-- Bouton plat avec un glyphe (texte) ou une icône, surbrillance au survol
function S.IconButton(parent, glyph, tip, onClick, size, sub)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size or 22, size or 22)
    b.hl = S.Rect(b, C.hover, "BACKGROUND")
    b.hl:SetAllPoints()
    b.hl:Hide()
    if S.Journal() then
        b.hl:SetTexture(S.HILITE); b.hl:SetBlendMode("ADD"); b.hl:SetVertexColor(1, 1, 1, 1)
    end
    if glyph:find("\\") then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize((size or 22) - 8, (size or 22) - 8)
        b.icon:SetPoint("CENTER")
        b.icon:SetTexture(glyph)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    else
        b.label = S.Text(b, "title", C.muted)
        b.label:SetPoint("CENTER", 0, 1)
        b.label:SetJustifyH("CENTER")
        b.label:SetText(glyph)
    end
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", onClick)
    tooltip(b, tip, sub)
    local enter, leave = b:GetScript("OnEnter"), b:GetScript("OnLeave")
    b:SetScript("OnEnter", function(self) enter(self); if self.label then self.label:SetTextColor(C.text[1], C.text[2], C.text[3]) end end)
    b:SetScript("OnLeave", function(self) leave(self); if self.label then self.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end end)
    return b
end

-- Bouton menu (trois barres) dessiné avec des rectangles
function S.MenuButton(parent, tip, onClick)
    local b = S.IconButton(parent, " ", tip, onClick)
    for i = -1, 1 do
        local bar = S.Rect(b, C.muted, "ARTWORK")
        bar:SetSize(12, 2)
        bar:SetPoint("CENTER", 0, i * 4)
        b["bar" .. (i + 2)] = bar
    end
    return b
end

-- Bouton texte plat (primaire = couleur d'accent)
function S.Button(parent, text, w, onClick, primary, tip)
    if S.Journal() then
        -- bouton plat, filet doré, texte or (style WoW moderne) ; primaire = fond doré
        local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
        b:SetSize(w or 120, 24)
        b.pkJournalButton, b.pkPrimary = true, primary
        b.text = S.Text(b, "small", primary and { 1, 0.95, 0.8 } or C.gold)
        b.text:SetPoint("CENTER")
        b.text:SetJustifyH("CENTER")
        b.text:SetWordWrap(false)
        b.text:SetText(text)
        b.hl = b:CreateTexture(nil, "ARTWORK")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(1, 0.82, 0.3, 0.10)
        b.hl:Hide()
        S.JournalButtonState(b, false)
        b:SetScript("OnClick", onClick)
        tooltip(b, tip)
        function b:SetLabel(t) self.text:SetText(t) end
        b:HookScript("OnEnter", function(self) self:SetBackdropBorderColor(1, 0.82, 0.3, 1) end)
        b:HookScript("OnLeave", function(self) S.JournalButtonState(self, self.pkOn) end)
        return b
    end
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w or 120, 24)
    local bg = primary and { C.accent[1] * 0.55, C.accent[2] * 0.55, C.accent[3] * 0.55, 1 } or { 1, 1, 1, 0.07 }
    S.Skin(b, bg, primary and { C.accent[1], C.accent[2], C.accent[3], 0.6 } or C.border)
    b.text = S.Text(b, "small", C.text)
    b.text:SetPoint("CENTER")
    b.text:SetJustifyH("CENTER")
    b.text:SetWordWrap(false)
    b.text:SetText(text)
    b.hl = S.Rect(b, C.hover, "ARTWORK")
    b.hl:SetAllPoints()
    b.hl:Hide()
    b:SetScript("OnClick", onClick)
    tooltip(b, tip)
    function b:SetLabel(t) self.text:SetText(t) end
    return b
end

function S.JournalButtonState(b, on)
    b.pkOn = on
    b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    local g = S.GOLD_LINE
    if on or b.pkPrimary then
        b:SetBackdropColor(0.30, 0.22, 0.07, 0.95)
        b:SetBackdropBorderColor(1, 0.82, 0.3, 0.95)
        if b.text then b.text:SetTextColor(1, 0.95, 0.8) end
    else
        b:SetBackdropColor(0.03, 0.03, 0.04, 0.95)
        b:SetBackdropBorderColor(g[1], g[2], g[3], 0.7)
        if b.text then b.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end
    end
end

-- Bouton sélectionné ou non (choix parmi plusieurs : style, thème, langue, mode…)
function S.Mark(b, on, k)
    if b.pkJournalButton then S.JournalButtonState(b, on); return end
    if b.pkBlizz then
        if on then b:LockHighlight() else b:UnlockHighlight() end
        if b.text then
            if on then b.text:SetTextColor(1, 1, 1) else b.text:SetTextColor(1, 0.82, 0) end
        end
        return
    end
    k = k or 0.5
    S.Skin(b, on and { C.accent[1] * k, C.accent[2] * k, C.accent[3] * k, 1 } or { 1, 1, 1, 0.06 },
        on and { C.accent[1], C.accent[2], C.accent[3], 0.7 } or C.border)
end

-- Barre de progression fine
function S.Bar(parent, h, color)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(h or 3)
    f.bg = S.Rect(f, { 1, 1, 1, 0.08 }, "BACKGROUND")
    f.bg:SetAllPoints()
    f.extra = S.Rect(f, { 1, 1, 1, 0 }, "BORDER")   -- second remplissage (XP de repos)
    f.extra:SetPoint("TOPLEFT"); f.extra:SetPoint("BOTTOMLEFT")
    f.extra:Hide()
    f.fill = S.Rect(f, color or C.accent, "ARTWORK")
    f.fill:SetPoint("TOPLEFT"); f.fill:SetPoint("BOTTOMLEFT")
    function f:SetProgress(frac, c, extraFrac, ec)
        frac = math.max(0, math.min(1, frac or 0))
        local w = self:GetWidth() or 100
        if c then self.fill:SetColorTexture(c[1], c[2], c[3], c[4] or 1) end
        self.fill:SetWidth(math.max(0.001, w * frac))
        if frac <= 0 then self.fill:Hide() else self.fill:Show() end
        if extraFrac and extraFrac > 0 then
            local ew = math.min(w, w * (frac + extraFrac))
            self.extra:SetWidth(ew)
            if ec then self.extra:SetColorTexture(ec[1], ec[2], ec[3], ec[4] or 0.45) end
            self.extra:Show()
        else
            self.extra:Hide()
        end
        self.frac = frac
    end
    return f
end

-- Pastille (texte coloré sur fond teinté)
function S.Badge(parent, kind)
    local b = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    b:SetHeight(16)
    b.text = S.Text(b, kind or "tiny", C.text)
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetJustifyH("CENTER")
    b.text:SetWordWrap(false)
    function b:Set(text, c)
        self.text:SetText(text)
        c = c or C.muted
        S.Skin(self, { c[1], c[2], c[3], 0.16 }, { c[1], c[2], c[3], 0.35 })
        self.text:SetTextColor(c[1], c[2], c[3])
        self:SetWidth(math.floor((self.text:GetStringWidth() or 30) + 12))
    end
    return b
end

-- Interrupteur on/off (remplace les cases à cocher)
function S.Toggle(parent, label, get, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(24)
    b.track = CreateFrame("Frame", nil, b, "BackdropTemplate")
    b.track:SetSize(30, 16)
    b.track:SetPoint("LEFT", 0, 0)
    b.knob = S.Rect(b.track, C.text, "ARTWORK")
    b.knob:SetSize(12, 12)
    b.label = S.Text(b, "small", C.text)
    b.label:SetPoint("LEFT", b.track, "RIGHT", 8, 0)
    b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
    b.label:SetWordWrap(false)
    b.label:SetText(label)
    b.hl = S.Rect(b, C.hover, "BACKGROUND")
    b.hl:SetAllPoints()
    b.hl:Hide()
    if S.Journal() then
        -- case à cocher Blizzard
        b.track:SetBackdrop(nil)
        b.track:SetSize(22, 22)
        b.knob:Hide()
        b.box = b.track:CreateTexture(nil, "ARTWORK")
        b.box:SetAllPoints()
        b.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
        b.check = b.track:CreateTexture(nil, "OVERLAY")
        b.check:SetAllPoints()
        b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", b.track, "RIGHT", 4, 0)
        b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
        b.hl:SetTexture(S.HILITE); b.hl:SetBlendMode("ADD"); b.hl:SetVertexColor(1, 1, 1, 0.6)
    end
    function b:Refresh()
        local on = get() and true or false
        self.on = on
        if self.check then
            self.check:SetShown(on)
            self.label:SetTextColor(on and C.text[1] or C.muted[1], on and C.text[2] or C.muted[2], on and C.text[3] or C.muted[3])
            return
        end
        local c = on and C.accent or { 0.3, 0.32, 0.38, 1 }
        S.Skin(self.track, { c[1], c[2], c[3], on and 0.85 or 0.6 }, { 1, 1, 1, 0.1 })
        self.knob:ClearAllPoints()
        self.knob:SetPoint(on and "RIGHT" or "LEFT", self.track, on and "RIGHT" or "LEFT", on and -2 or 2, 0)
        self.label:SetTextColor(on and C.text[1] or C.muted[1], on and C.text[2] or C.muted[2], on and C.text[3] or C.muted[3])
    end
    b:SetScript("OnClick", function(self) onClick(); self:Refresh() end)
    tooltip(b, tip)
    b:Refresh()
    return b
end

-- Titre de section (petites capitales grises)
function S.Section(parent, text)
    local fs = S.Text(parent, "label", S.Journal() and C.gold or C.faint)
    fs:SetText(text)   -- déjà en capitales (string.upper ignore les accents)
    return fs
end

-- Séparateur horizontal
function S.Divider(parent)
    local t = S.Rect(parent, S.Journal() and { S.GOLD_LINE[1], S.GOLD_LINE[2], S.GOLD_LINE[3], 0.45 } or C.border, "ARTWORK")
    t:SetHeight(1)
    return t
end

-- En-tête de fenêtre : titre, sous-titre, boutons à droite (ajoutés de droite à gauche)
function S.Header(parent, title, h)
    local head = CreateFrame("Frame", nil, parent)
    head:SetHeight(h or 30)
    local inset = S.Inset()
    head:SetPoint("TOPLEFT", inset, -inset)
    head:SetPoint("TOPRIGHT", -inset, -inset)
    head.bg = S.Rect(head, C.head, "BACKGROUND")
    head.bg:SetAllPoints()
    if S.Journal() then
        -- bandeau brun à filets dorés, titre or (comme le journal des donjons)
        local g = S.GOLD_LINE
        head.lineTop = S.Rect(head, { g[1], g[2], g[3], 0.65 }, "ARTWORK")
        head.lineTop:SetPoint("TOPLEFT"); head.lineTop:SetPoint("TOPRIGHT"); head.lineTop:SetHeight(1)
        head.lineBottom = S.Rect(head, { g[1], g[2], g[3], 0.45 }, "ARTWORK")
        head.lineBottom:SetPoint("BOTTOMLEFT"); head.lineBottom:SetPoint("BOTTOMRIGHT"); head.lineBottom:SetHeight(1)
    end
    head.title = S.Text(head, "body", S.Journal() and { 0.96, 0.79, 0.25 } or C.text)
    head.title:SetPoint("LEFT", 10, 0)
    head.title:SetWordWrap(false)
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

-- Bouton fermer (croix dessinée)
function S.CloseButton(parent, onClick)
    if S.Journal() then
        local b = CreateFrame("Button", nil, parent, "UIPanelCloseButton")
        b:SetSize(24, 24)
        b:SetScript("OnClick", onClick)
        return b
    end
    return S.IconButton(parent, "x", L("Fermer"), onClick)
end

-- Réserve de cadres réutilisables
function S.Pool(make)
    local pool = { items = {}, used = 0 }
    function pool:Get()
        self.used = self.used + 1
        local it = self.items[self.used]
        if not it then it = make(self.used); self.items[self.used] = it end
        it:Show()
        return it
    end
    function pool:Reset() self.used = 0 end
    function pool:HideRest() for i = self.used + 1, #self.items do self.items[i]:Hide() end end
    return pool
end

PK:OnInit(function() S.ApplySkin(); S.ApplyFonts() end)

-- polices utilisables dès le chargement (avant la base sauvegardée) : une police sans fichier ferait une erreur
S.ApplyFonts()
