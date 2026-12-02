-- TaverneRoutes - Signaler un bug ou proposer une idée.
-- Les addons WoW n'ont aucun accès à Internet : impossible d'envoyer un mail depuis le jeu. La fenêtre prépare donc un
-- message complet (contexte du joueur compris) à copier, puis à coller sur la page de contact du site de La Taverne Éternelle.
local _, PK = ...
local L, LF = PK.L, PK.LF
local S = PK.S
local C = S.C

local W, H = 440, 430
local frame

local function context()
    local r1, raceToken, c1, classToken
    if UnitRace then r1, raceToken = UnitRace("player") end
    if UnitClass then c1, classToken = UnitClass("player") end
    raceToken, classToken = raceToken or r1, classToken or c1
    local g = PK.currentGuide
    local pos, total = 0, 0
    if g and PK.VisibleStepPos then pos, total = PK:VisibleStepPos(g, PK.char and PK.char.stepIndex or 1) end
    local where = ""
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if map and C_Map.GetPlayerMapPosition then
        local p = C_Map.GetPlayerMapPosition(map, "player")
        if p then local x, y = p:GetXY(); if x then where = string.format("%d %.1f,%.1f", map, x * 100, y * 100) end end
    end
    return string.format("v%s %s %s | %s %s %d | %s | %s %d/%d (#%d) | %s",
        PK.version or "?", PK.flavor or "Era", PK.locale or "?",
        raceToken or "?", classToken or "?", UnitLevel and UnitLevel("player") or 0,
        PK:IsHardcore() and "HC" or "normal",
        g and g.id or "-", pos, total, PK.char and PK.char.stepIndex or 0, where)
end

local function build()
    local f = S.Panel("TaverneRoutesReport", UIParent, W, H)
    -- au-dessus du panneau TaverneRoutes (même strate sinon : la fenêtre passait derrière ses éléments), fond opaque
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    if f.SetToplevel then f:SetToplevel(true) end
    if f.SetBackdropColor then local c = S.C.bg; f:SetBackdropColor(c[1], c[2], c[3], 1) end
    f:EnableMouse(true)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    S.Draggable(f)
    local head = S.Header(f, L("Signaler un bug ou une idée"), 30)
    head:AddButton(S.CloseButton(head, function() f:Hide() end))
    f.kind = "bug"

    local y = 42
    local function label(text)
        local t = S.Text(f, "small", C.muted)
        t:SetPoint("TOPLEFT", 14, -y)
        t:SetWidth(W - 28)
        t:SetText(text)
        return t
    end

    -- type
    f.bug = S.Button(f, L("Bug"), 100, function() f.kind = "bug"; f:Refresh() end)
    f.bug:SetPoint("TOPLEFT", 14, -y)
    f.idea = S.Button(f, L("Idée d'amélioration"), 150, function() f.kind = "idea"; f:Refresh() end)
    f.idea:SetPoint("LEFT", f.bug, "RIGHT", 6, 0)
    y = y + 34

    -- description
    f.l1 = label(L("Décris le problème ou ton idée (où, quelle étape, ce qui s'est passé) :"))
    y = y + 18
    f.input = CreateFrame("EditBox", "TaverneRoutesReportInput", f, "BackdropTemplate")
    S.Skin(f.input, { 0, 0, 0, 0.35 }, C.border)
    f.input:SetPoint("TOPLEFT", 14, -y)
    f.input:SetSize(W - 28, 96)
    f.input:SetMultiLine(true)
    f.input:SetFontObject(S.Fonts.body)
    f.input:SetTextInsets(8, 8, 6, 6)
    f.input:SetMaxLetters(500)
    f.input:SetAutoFocus(false)
    f.input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    y = y + 104

    f.make = S.Button(f, L("Préparer le message"), 170, function() f:Make() end, true)
    f.make:SetPoint("TOPLEFT", 14, -y)
    y = y + 34

    f.l2 = label(L("Message à copier : clique dedans, Ctrl+A puis Ctrl+C."))
    y = y + 18
    f.out = CreateFrame("EditBox", "TaverneRoutesReportOutput", f, "BackdropTemplate")
    S.Skin(f.out, { 0, 0, 0, 0.5 }, C.accent)
    f.out:SetPoint("TOPLEFT", 14, -y)
    f.out:SetSize(W - 28, 80)
    f.out:SetMultiLine(true)
    f.out:SetFontObject(S.Fonts.small)
    f.out:SetTextInsets(8, 8, 6, 6)
    f.out:SetAutoFocus(false)
    -- lecture seule : toute frappe remet le message préparé
    f.out:SetScript("OnTextChanged", function(self, user) if user and f.message then self:SetText(f.message); self:HighlightText() end end)
    f.out:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    f.out:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    y = y + 88

    f.help = label("")
    f.help:SetSpacing(2)

    function f:Refresh()
        local isBug = self.kind == "bug"
        if self.bug.pkBlizz or self.bug.pkJournalButton then
            S.Mark(self.bug, isBug); S.Mark(self.idea, not isBug)
        else
            S.Skin(self.bug, isBug and { C.accent[1], C.accent[2], C.accent[3], 0.35 } or C.card, isBug and C.accent or C.border)
            S.Skin(self.idea, (not isBug) and { C.accent[1], C.accent[2], C.accent[3], 0.35 } or C.card, (not isBug) and C.accent or C.border)
        end
        -- un addon n'a pas accès à Internet : le joueur colle le message sur la page de contact du site
        self.help:SetText(LF("Colle-le sur la page de contact du site de La Taverne Éternelle (taverne-eternelle.fr) : je lis tous les messages. Merci !"))
    end

    function f:Make()
        local text = (self.input:GetText() or ""):gsub("[\r\n]+", " / ")
        if text:gsub("%s", "") == "" then
            PK:Print(L("Décris d'abord le problème ou l'idée."))
            self.input:SetFocus()
            return
        end
        local subject = self.kind == "bug" and "[TaverneRoutes] Bug" or "[TaverneRoutes] Suggestion"
        self.message = string.format("%s\n%s\n%s", subject, text, context())
        self.out:SetText(self.message)
        self.out:SetFocus()
        self.out:HighlightText()
    end

    f:Refresh()
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "TaverneRoutesReport") end
    return f
end

function PK:ToggleReport(kind)
    frame = frame or build()
    if frame:IsShown() and not kind then frame:Hide(); return end
    if kind then frame.kind = kind end
    frame:Refresh()
    frame:Show()
    if frame.Raise then frame:Raise() end
    frame.input:SetFocus()
end

PK.ReportContext = context
