-- TaverneTrace - prise de notes en jeu.
--
-- /trace note ouvre une petite fenêtre où écrire une remarque (Entrée enregistre, Maj+Entrée va à la ligne, Échap ferme) ;
-- /trace note <texte> l'enregistre sans fenêtre. Un raccourci clavier peut aussi l'ouvrir (Options > Raccourcis >
-- TaverneTrace). Chaque note garde sa date, la position, la zone, le niveau et le personnage. Pendant un enregistrement,
-- elle est rattachée à la route (étape en cours, `step.note`, et liste `notes` de la route) ; hors enregistrement, elle
-- va dans le carnet. Toutes les notes sont aussi gardées dans le carnet du compte (`TaverneTraceDB.notes`) : /trace notes
-- les affiche, prêtes à copier.
--
-- La fenêtre est faite à la main : TaverneTrace n'écrit jamais dans les fenêtres de dialogue du jeu (StaticPopup).

local _, TT = ...

local MAX_NOTES = 500 -- carnet du compte : les plus anciennes partent au-delà

local function Position()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return nil end
    local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return map end
    local x, y = pos:GetXY()
    if not x then return map end
    return map, math.floor(x * 1000 + 0.5) / 10, math.floor(y * 1000 + 0.5) / 10
end

local function Zone()
    local zone = GetRealZoneText and GetRealZoneText() or nil
    local sous = GetSubZoneText and GetSubZoneText() or nil
    if sous and sous ~= "" and sous ~= zone then return (zone or "?") .. " · " .. sous end
    return zone
end

--- Contexte de la note : où, quand, qui, quelle route
function TT:ContexteNote()
    local map, x, y = Position()
    local c = {
        t = time and time() or nil,
        map = map, x = x, y = y,
        zone = Zone(),
        niveau = UnitLevel and UnitLevel("player") or nil,
        perso = UnitName and UnitName("player") or nil,
    }
    if self.recording and self.rec then
        c.route = self.rec.id
        c.etape = #(self.rec.steps or {})
    end
    return c
end

--- Une ligne lisible : « 05/12 14h02 · Dun Morogh · Kharanos (30.1, 72.4) · niv. 5 · Asham · étape 12 : texte »
function TT.LigneNote(n)
    local morceaux = {}
    if n.t and date then morceaux[#morceaux + 1] = date("%d/%m %Hh%M", n.t) end
    local ou = n.zone or "?"
    if n.x and n.y then ou = ou .. (" (%.1f, %.1f)"):format(n.x, n.y) end
    morceaux[#morceaux + 1] = ou
    if n.niveau then morceaux[#morceaux + 1] = "niv. " .. n.niveau end
    if n.perso then morceaux[#morceaux + 1] = n.perso end
    if n.route then morceaux[#morceaux + 1] = "étape " .. (n.etape or 0) end
    return table.concat(morceaux, " · ") .. " : " .. (n.texte or "")
end

--- Enregistre une note ; rend l'entrée gardée, ou nil si le texte est vide
function TT:EnregistrerNote(texte)
    texte = (texte or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if texte == "" then return nil end
    local n = self:ContexteNote()
    n.texte = texte
    self.db.notes = self.db.notes or {}
    table.insert(self.db.notes, n)
    while #self.db.notes > MAX_NOTES do table.remove(self.db.notes, 1) end
    if self.recording and self.rec then
        self.rec.notes = self.rec.notes or {}
        table.insert(self.rec.notes, n)
        local steps = self.rec.steps or {}
        local step = steps[#steps]
        if step then step.note = step.note and (step.note .. " · " .. texte) or texte end
        self.db.current = self.rec
        self:Print(("Note enregistrée avec la route (étape %d)."):format(#steps))
    else
        self:Print("Note enregistrée dans le carnet (/trace notes pour les relire).")
    end
    return n
end

--- /trace note [texte] : sans texte, la fenêtre
function TT:Note(texte)
    if texte and texte:match("%S") then
        self:EnregistrerNote(texte)
    elseif self.OuvrirNote then
        self:OuvrirNote()
    end
end

--- /trace notes [mot | effacer] : toutes les notes du carnet, les plus récentes d'abord, à copier
function TT:ListeNotes(arg)
    arg = (arg or ""):lower()
    self.db.notes = self.db.notes or {}
    if arg == "effacer" then
        self:Print(("%d note(s) dans le carnet. /trace notes effacer confirmer pour tout effacer."):format(#self.db.notes))
        return
    elseif arg == "effacer confirmer" then
        self.db.notes = {}
        self:Print("Carnet de notes vidé (les notes rattachées aux routes restent avec elles).")
        return
    end
    local lignes = {}
    for i = #self.db.notes, 1, -1 do
        local n = self.db.notes[i]
        local ligne = TT.LigneNote(n)
        if arg == "" or ligne:lower():find(arg, 1, true) then lignes[#lignes + 1] = ligne end
    end
    if #lignes == 0 then
        self:Print(arg == "" and "Aucune note. /trace note pour en écrire une." or "Aucune note ne contient « " .. arg .. " ».")
        return
    end
    local texte = table.concat(lignes, "\n")
    if self.ShowTextWindow then
        self:ShowTextWindow(("Mes notes (%d)"):format(#lignes), texte, "Ctrl+A puis Ctrl+C pour copier. /trace notes <mot> pour filtrer.")
    else
        for _, l in ipairs(lignes) do self:Print(l) end
    end
end

---------------------------------------------------------------------------
-- Fenêtre de note
---------------------------------------------------------------------------

local noteFrame

local function Bouton(parent, texte, largeur, action)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(largeur, 22)
    b:SetText(texte)
    b:SetScript("OnClick", action)
    return b
end

local function CreerFenetre()
    local f = CreateFrame("Frame", "TaverneTraceNoteFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(440, 250)
    f:SetPoint("CENTER", 0, 120)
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
    f.titre:SetText("Note")

    f.contexte = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.contexte:SetPoint("TOPLEFT", 20, -40)
    f.contexte:SetPoint("TOPRIGHT", -20, -40)
    f.contexte:SetJustifyH("LEFT")

    -- zone de saisie sur plusieurs lignes
    local fond = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    fond:SetPoint("TOPLEFT", 18, -58)
    fond:SetPoint("BOTTOMRIGHT", -18, 92)
    if fond.SetBackdrop then
        fond:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        if fond.SetBackdropColor then fond:SetBackdropColor(0, 0, 0, 0.6) end
    end
    local scroll = CreateFrame("ScrollFrame", "TaverneTraceNoteScroll", fond)
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -8, 6)
    local box = CreateFrame("EditBox", "TaverneTraceNoteBox", scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal or GameFontHighlight)
    box:SetWidth(380)
    box:SetMaxLetters(1000)
    scroll:SetScrollChild(box)
    fond:EnableMouse(true)
    fond:SetScript("OnMouseDown", function() box:SetFocus() end)
    f.box = box

    local function Enregistrer()
        local n = TT:EnregistrerNote(box:GetText())
        if n then
            box:SetText("")
            f:Hide()
        else
            TT:Print("Note vide : rien n'est enregistré.")
        end
    end
    f.enregistrer = Enregistrer
    box:SetScript("OnEnterPressed", function(self)
        if IsShiftKeyDown and IsShiftKeyDown() then self:Insert("\n") else Enregistrer() end
    end)
    box:SetScript("OnEscapePressed", function() f:Hide() end)

    -- les trois dernières notes, pour ne pas écrire deux fois la même chose
    f.dernieres = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.dernieres:SetPoint("BOTTOMLEFT", 20, 46)
    f.dernieres:SetPoint("BOTTOMRIGHT", -20, 46)
    f.dernieres:SetJustifyH("LEFT")
    f.dernieres:SetJustifyV("BOTTOM")
    if f.dernieres.SetMaxLines then f.dernieres:SetMaxLines(3) end

    local annuler = Bouton(f, "Annuler", 90, function() f:Hide() end)
    annuler:SetPoint("BOTTOMRIGHT", -16, 14)
    local ok = Bouton(f, "Enregistrer", 110, Enregistrer)
    ok:SetPoint("RIGHT", annuler, "LEFT", -6, 0)
    local toutes = Bouton(f, "Mes notes", 100, function() TT:ListeNotes("") end)
    toutes:SetPoint("BOTTOMLEFT", 16, 14)
    local aide = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    aide:SetPoint("LEFT", toutes, "RIGHT", 8, 0)
    aide:SetPoint("RIGHT", ok, "LEFT", -8, 0)
    aide:SetJustifyH("LEFT")
    aide:SetText("Entrée : enregistrer · Maj+Entrée : ligne")
    f:Hide()
    return f
end

function TT:OuvrirNote()
    noteFrame = noteFrame or CreerFenetre()
    local c = self:ContexteNote()
    local ou = c.zone or "?"
    if c.x and c.y then ou = ou .. (" (%.1f, %.1f)"):format(c.x, c.y) end
    local dest = c.route and ("avec la route en cours, étape %d"):format(c.etape or 0) or "dans le carnet"
    noteFrame.contexte:SetText(ou .. (c.niveau and (" · niv. " .. c.niveau) or "") .. " · " .. dest)
    local notes, l = self.db.notes or {}, {}
    for i = #notes, math.max(1, #notes - 2), -1 do
        local t = notes[i].texte or ""
        if #t > 70 then t = t:sub(1, 67) .. "…" end
        l[#l + 1] = "• " .. t
    end
    noteFrame.dernieres:SetText(#l > 0 and ("|cff999999Dernières notes :|r\n" .. table.concat(l, "\n")) or "")
    noteFrame:Show()
    noteFrame.box:SetFocus()
end

-- Raccourci clavier (Bindings.xml)
BINDING_HEADER_TAVERNETRACE = "TaverneTrace"
BINDING_NAME_TAVERNETRACE_NOTE = "Écrire une note"
function TaverneTrace_Note() TT:OuvrirNote() end
