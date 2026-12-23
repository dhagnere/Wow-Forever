-- TaverneRoutes - Panneau central (bouton menu de la fenêtre, bouton de la minimap, /tr options) :
-- onglets en haut du panneau (Parcours, Équipement, Enregistrer, Talents, Groupe, Métiers, Réglages, Aide, Admin).
-- Remplace les anciennes fenêtres Options et Groupe.
local _, PK = ...
local L, LF = PK.L, PK.LF
local S = PK.S
local C = S.C

local W, H, HEAD, TABS_H, FOOT = 620, 620, 44, 30, 26
local PAGE_W = W - 32   -- largeur utile d'une page (les onglets sont en haut : toute la largeur sert)
local hub
local pages, tabButtons = {}, {}
-- rafraîchit une page du panneau si elle est affichée (après un import de talents, par exemple)
function PK:RefreshHubPage(id)
    local pg = pages[id]
    if pg and pg.Refresh and pg:IsShown() then pg:Refresh() end
end
local function run(cmd) SlashCmdList.TAVERNEROUTES(cmd) end

-- textes construits à l'appel (la langue est choisie après le chargement des fichiers)
local function TABS() return {
    { id = "guide", label = L("Parcours"), sub = L("Route et étapes") },
    { id = "gear", label = L("Équipement"), sub = L("Meilleurs objets") },
    { id = "trace", label = L("Enregistrer"), sub = L("Mes routes") },
    { id = "talents", label = L("Talents"), sub = L("Modèles et points") },
    { id = "group", label = L("Groupe"), sub = L("Membres et rôles") },
    { id = "prof", label = L("Métiers"), sub = L("Suivi et conseils") },
    { id = "settings", label = L("Réglages"), sub = L("Affichage") },
    { id = "help", label = L("Aide"), sub = L("Commandes") },
    { id = "admin", label = L("Admin"), sub = L("Exports et bases") },
} end

function PK:HubTabList() return TABS() end

local function cycle(list, current)
    for i, v in ipairs(list) do if v == current then return list[i % #list + 1] end end
    return list[1]
end

---------------------------------------------------------------------------
-- Petits composants propres au panneau
---------------------------------------------------------------------------
-- curseur plat : libellé + valeur au-dessus, barre et poignée
local function slider(parent, name, label, get, set, lo, hi, step, fmt)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(250, 34)
    f.label = S.Text(f, "small", C.muted)
    f.label:SetPoint("TOPLEFT", 0, 0)
    f.value = S.Text(f, "small", C.text)
    f.value:SetPoint("TOPRIGHT", 0, 0)
    f.value:SetJustifyH("RIGHT")
    f.label:SetText(label)
    local sl = CreateFrame("Slider", name, f)
    sl:SetPoint("TOPLEFT", 0, -18)
    sl:SetPoint("TOPRIGHT", 0, -18)
    sl:SetHeight(14)
    sl:SetOrientation("HORIZONTAL")
    sl.track = S.Rect(sl, { 1, 1, 1, 0.1 }, "BACKGROUND")
    sl.track:SetPoint("LEFT"); sl.track:SetPoint("RIGHT"); sl.track:SetHeight(4)
    sl.thumb = sl:CreateTexture(nil, "OVERLAY")
    sl.thumb:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    sl.thumb:SetSize(8, 14)
    sl:SetThumbTexture(sl.thumb)
    sl:EnableMouse(true)
    sl:SetMinMaxValues(lo, hi)
    sl:SetValueStep(step)
    sl:SetObeyStepOnDrag(true)
    sl.step, sl.updating = step, false
    sl:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / self.step + 0.5) * self.step
        f.value:SetText(string.format(fmt or "%.2f", v))
        if not self.updating then set(v) end
    end)
    function f:Refresh()
        sl.updating = true
        sl:SetValue(get())
        sl.updating = false
        f.value:SetText(string.format(fmt or "%.2f", get()))
    end
    f.slider = sl
    return f
end

-- ligne cliquable (liste des guides, conseils)
local function listRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(24)
    r.hl = S.Rect(r, C.hover, "BACKGROUND")
    r.hl:SetAllPoints(); r.hl:Hide()
    r.dot = S.Rect(r, C.faint, "ARTWORK")
    r.dot:SetSize(6, 6)
    r.dot:SetPoint("LEFT", 8, 0)
    r.text = S.Text(r, "small", C.text)
    r.text:SetPoint("LEFT", 22, 0)
    r.text:SetWordWrap(false)
    r.right = S.Text(r, "tiny", C.faint)
    r.right:SetPoint("RIGHT", -8, 0)
    r.right:SetJustifyH("RIGHT")
    r.right:SetWordWrap(false)
    r:SetScript("OnEnter", function(self) self.hl:Show() end)
    r:SetScript("OnLeave", function(self) self.hl:Hide() end)
    return r
end

---------------------------------------------------------------------------
-- Menu déroulant « Choisir un guide » : tous les guides de ta faction, par niveau
---------------------------------------------------------------------------
local DD_ROW, DD_MAX = 22, 16
local dropdown

local function guideChoices(dungeons)
    local faction = UnitFactionGroup("player")
    local route = {}
    for _, id in ipairs(PK:GetRaceChain()) do route[id] = true end
    local list = {}
    for i, id in ipairs(PK.guideOrder) do
        local g = PK.guides[id]
        if g and (not g.faction or g.faction == faction) and ((g.kind == "dungeon") == (dungeons and true or false)) then
            list[#list + 1] = { id = id, g = g, route = route[id], order = i }
        end
    end
    table.sort(list, function(a, b)
        local la, lb = a.g.minLevel or 0, b.g.minLevel or 0
        if la ~= lb then return la < lb end
        if (a.route and 1 or 0) ~= (b.route and 1 or 0) then return a.route ~= nil end
        return a.order < b.order
    end)
    return list
end

local function buildDropdown()
    local f = CreateFrame("Frame", "TaverneRoutesGuideDropdown", UIParent, "BackdropTemplate")
    S.Skin(f, C.bg, { 1, 1, 1, 0.16 }, "window")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    f.scroll = CreateFrame("ScrollFrame", nil, f)
    f.scroll:SetPoint("TOPLEFT", 4, -4)
    f.scroll:SetPoint("BOTTOMRIGHT", -4, 4)
    f.list = CreateFrame("Frame", nil, f.scroll)
    f.scroll:SetScrollChild(f.list)
    f.scroll:EnableMouseWheel(true)
    f.scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, (f.list:GetHeight() or 0) - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - d * DD_ROW * 3)))
    end)
    f.rows = S.Pool(function() return listRow(f.list) end)
    -- un clic ailleurs ferme le menu
    f.catcher = CreateFrame("Button", nil, UIParent)
    f.catcher:SetAllPoints(UIParent)
    f.catcher:SetFrameStrata("FULLSCREEN")
    f.catcher:Hide()
    f.catcher:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnShow", function() f.catcher:Show() end)
    f:SetScript("OnHide", function() f.catcher:Hide() end)
    if UISpecialFrames then table.insert(UISpecialFrames, "TaverneRoutesGuideDropdown") end -- Échap ferme le menu

    function f:Open(anchor, onPick, dungeons)
        local list = guideChoices(dungeons)
        local lvl = UnitLevel("player") or 1
        local w = 340
        self:SetWidth(w)
        self.list:SetWidth(w - 8)
        self.rows:Reset()
        local y, curY, derniere = 0, 0, nil
        for _, e in ipairs(list) do
            -- chapitres du guide de 1 à 60 : une ligne de titre à chaque tranche
            local k = type(e.g.chapitre) == "table" and e.g.chapitre.tranche or nil
            if k and k ~= derniere then
                local t = PK.TRANCHES and PK.TRANCHES[k]
                local h = self.rows:Get()
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -y)
                h:SetWidth(w - 8)
                h:SetHeight(DD_ROW)
                h.dot:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
                h.text:SetText(t and LF("TRANCHE %d-%d", t[1], t[2]) or L("TRANCHE"))
                h.text:SetWidth(w - 100)
                h.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
                h.right:SetText("")
                h:SetScript("OnClick", nil)
                y = y + DD_ROW
            end
            derniere = k
            local r = self.rows:Get()
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -y)
            r:SetWidth(w - 8)
            r:SetHeight(DD_ROW)
            local cur = PK.currentGuide == e.g
            if cur then curY = y end
            local col = cur and C.accent or (e.route and C.success or C.faint)
            r.dot:SetColorTexture(col[1], col[2], col[3], 1)
            r.text:SetText(L(e.g.name) or e.id)
            r.text:SetWidth(w - 100)
            local tc = (cur or e.route) and C.text or C.muted
            r.text:SetTextColor(tc[1], tc[2], tc[3])
            if dungeons then
                -- donjon à ton niveau : en vert
                local fits = lvl >= (e.g.minLevel or 0) - 2 and lvl <= (e.g.maxLevel or 60)
                if fits and not cur then
                    r.dot:SetColorTexture(C.success[1], C.success[2], C.success[3], 1)
                    r.text:SetTextColor(C.text[1], C.text[2], C.text[3])
                end
                r.right:SetText(cur and L("en cours") or (fits and L("à ton niveau") or ""))
                r.right:SetTextColor(C.success[1], C.success[2], C.success[3])
            else
                r.right:SetText(cur and L("en cours") or (e.route and L("ta route") or ""))
            end
            r.right:SetTextColor(col[1], col[2], col[3])
            r:SetScript("OnClick", function() self:Hide(); onPick(e.id) end)
            y = y + DD_ROW
        end
        self.rows:HideRest()
        self.list:SetHeight(math.max(1, y))
        self:SetHeight(math.min(y, DD_ROW * DD_MAX) + 8)
        self:ClearAllPoints()
        self:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
        self:Show()
        -- guide en cours visible à l'ouverture
        local max = math.max(0, y - self.scroll:GetHeight())
        self.scroll:SetVerticalScroll(math.max(0, math.min(max, curY - DD_ROW * 3)))
    end
    return f
end

function PK:OpenGuideDropdown(anchor, onPick, dungeons)
    dropdown = dropdown or buildDropdown()
    if dropdown:IsShown() and dropdown.anchor == anchor then dropdown:Hide(); return end
    dropdown.anchor = anchor
    dropdown:Open(anchor, onPick or function(id) run("load " .. id) end, dungeons)
end

---------------------------------------------------------------------------
-- Onglet Guide
---------------------------------------------------------------------------
local function buildGuide(p)
    local w = PAGE_W
    p.card = CreateFrame("Frame", nil, p, "BackdropTemplate")
    S.Skin(p.card, C.card, C.border, "card")
    p.card:SetPoint("TOPLEFT", 0, 0)
    p.card:SetSize(w, 68)
    p.cardTitle = S.Text(p.card, "title", C.text)
    p.cardTitle:SetPoint("TOPLEFT", 12, -10)
    p.cardTitle:SetWordWrap(false)
    p.cardTitle:SetWidth(w - 180)
    -- menu déroulant : charger n'importe quel guide de ta faction (le choix est gardé)
    p.pick = S.Button(p.card, L("Choisir un guide"), 150, function(b)
        PK:OpenGuideDropdown(b, function(id) run("load " .. id); p:Refresh() end)
    end, false, L("Tous les guides de ta faction, par niveau. Ton choix est gardé ; « Détecter mon guide » revient à ta route."))
    p.pick:SetPoint("TOPRIGHT", -10, -8)
    p.pick:SetHeight(24)
    -- menu des donjons : prérequis, quêtes à prendre, entrée, rendus et suites
    p.pickDungeon = S.Button(p.card, L("Choisir un donjon"), 150, function(b)
        PK:OpenGuideDropdown(b, function(id) run("load " .. id); p:Refresh() end, true)
    end, false, L("Un guide par donjon : quêtes et prérequis à prendre, entrée, puis rendus et suites. « Détecter mon guide » te ramène sur ta route."))
    p.pickDungeon:SetPoint("TOPRIGHT", p.pick, "BOTTOMRIGHT", 0, -4)
    p.pickDungeon:SetHeight(24)
    p.pickDungeon.text:ClearAllPoints()
    p.pickDungeon.text:SetPoint("LEFT", 10, 0)
    p.pickDungeon.arrow = p.pickDungeon:CreateTexture(nil, "ARTWORK")
    p.pickDungeon.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    p.pickDungeon.arrow:SetSize(14, 14)
    p.pickDungeon.arrow:SetPoint("RIGHT", -6, -3)
    p.pick.text:ClearAllPoints()
    p.pick.text:SetPoint("LEFT", 10, 0)
    p.pick.arrow = p.pick:CreateTexture(nil, "ARTWORK")
    p.pick.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    p.pick.arrow:SetSize(14, 14)
    p.pick.arrow:SetPoint("RIGHT", -6, -3)
    p:HookScript("OnHide", function() if dropdown then dropdown:Hide() end end)
    p.cardSub = S.Text(p.card, "small", C.muted)
    p.cardSub:SetPoint("TOPLEFT", 12, -32)
    p.cardSub:SetWidth(w - 180)
    p.cardSub:SetWordWrap(false)
    p.cardBar = S.Bar(p.card, 3, C.accent)
    p.cardBar:SetPoint("BOTTOMLEFT", 12, 10)
    p.cardBar:SetWidth(w - 186) -- s'arrête avant les menus déroulants

    p.detect = S.Button(p, L("Détecter mon guide"), 150, function() run("detect"); p:Refresh() end, true,
        L("Race, classe et niveau : charge le bon guide à la bonne étape."))
    p.detect:SetPoint("TOPLEFT", p.card, "BOTTOMLEFT", 0, -10)
    p.reset = S.Button(p, L("Recommencer ce guide"), 150, function() run("reset"); p:Refresh() end)
    p.reset:SetPoint("LEFT", p.detect, "RIGHT", 8, 0)
    p.skip = S.Button(p, L("Passer l'étape"), 110, function() PK:SkipStep(); p:Refresh() end)
    p.skip:SetPoint("LEFT", p.reset, "RIGHT", 8, 0)

    p.modeLabel = S.Section(p, L("MODE DE JEU"))
    p.modeLabel:SetPoint("TOPLEFT", p.detect, "BOTTOMLEFT", 0, -16)
    p.modes = {}
    local modes = { { "auto", L("Automatique") }, { "normal", L("Normal") }, { "hardcore", L("Hardcore") } }
    for i, m in ipairs(modes) do
        local b = S.Button(p, m[2], 110, function() run("mode " .. m[1]); p:Refresh() end)
        if i == 1 then b:SetPoint("TOPLEFT", p.modeLabel, "BOTTOMLEFT", 0, -6) else b:SetPoint("LEFT", p.modes[i - 1], "RIGHT", 4, 0) end
        b.mode = m[1]
        p.modes[i] = b
    end
    p.modeHint = S.Text(p, "tiny", C.faint)
    p.modeHint:SetPoint("LEFT", p.modes[3], "RIGHT", 10, 0)
    p.modeHint:SetWidth(w - 350)

    p.listLabel = S.Section(p, L("TA ROUTE"))
    p.listLabel:SetPoint("TOPLEFT", p.modes[1], "BOTTOMLEFT", 0, -16)
    p.allBtn = S.Button(p, L("Tous les guides"), 110, function() p.showAll = not p.showAll; p.scroll:SetVerticalScroll(0); p:Refresh() end)
    p.scroll = CreateFrame("ScrollFrame", nil, p)
    p.scroll:SetPoint("TOPLEFT", p.listLabel, "BOTTOMLEFT", 0, -8)
    p.scroll:SetSize(w, 150)
    p.list = CreateFrame("Frame", nil, p.scroll)
    p.list:SetSize(w, 150)
    p.scroll:SetScrollChild(p.list)
    p.scroll:EnableMouseWheel(true)
    p.scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, (p.list:GetHeight() or 0) - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - d * 24)))
    end)
    p.allBtn:SetPoint("BOTTOMRIGHT", p.scroll, "TOPRIGHT", 0, 2)
    p.allBtn:SetHeight(20)
    -- route d'une autre race de ta faction (ex. elfe de la nuit qui part en forêt d'Elwynn après Teldrassil)
    p.routeBtn = S.Button(p, L("Changer de route"), 120, function()
        local ids = { "auto" }
        for _, g in ipairs(PK:GetRouteStarts()) do ids[#ids + 1] = g.id end
        PK:SetGroupRoute(cycle(ids, PK.char.groupRoute or "auto"))
        p:Refresh()
    end, false, L("Suivre la route d'une autre race de ta faction (zones de départ et zones suivantes différentes)"))
    p.routeBtn:SetPoint("RIGHT", p.allBtn, "LEFT", -6, 0)
    p.routeBtn:SetHeight(20)
    p.rows = S.Pool(function() return listRow(p.list) end)

    function p:Refresh()
        local g = PK.currentGuide
        if g then
            local _, i = PK:GetCurrentStep()
            local pos, total = 0, 0
            for k, s in ipairs(g.steps) do
                if PK:IsStepApplicable(s) then total = total + 1; if k <= (i or 1) then pos = total end end
            end
            self.cardTitle:SetText(L(g.name) or g.id)
            self.cardSub:SetText(PK.finished and L("Guide terminé") or LF("Étape %d sur %d  ·  niveaux %d à %d", math.max(pos, 1), total, g.minLevel or 1, g.maxLevel or 60))
            self.cardBar:SetProgress(PK.finished and 1 or (total > 0 and (pos - 1) / total or 0))
        else
            self.cardTitle:SetText(L("Aucun guide chargé"))
            self.cardSub:SetText(L("Clique sur « Détecter mon guide »."))
            self.cardBar:SetProgress(0)
        end
        local mode = PK.db.mode or "auto"
        for _, b in ipairs(self.modes) do
            local on = b.mode == mode
            S.Mark(b, on)
        end
        self.modeHint:SetText(PK:IsHardcore() and L("Actif : Hardcore (prudence, alertes)") or L("Actif : normal (quêtes de groupe dès le duo)"))

        -- liste
        local ids, seen = {}, {}
        for _, id in ipairs(PK:GetRaceChain()) do ids[#ids + 1] = id; seen[id] = true end
        local chosen = PK.char.groupRoute and PK.guides[PK.char.groupRoute]
        self.listLabel:SetText(self.showAll and L("TOUS LES GUIDES DE TA FACTION")
            or (chosen and LF("ROUTE CHOISIE : %s", PK.RouteLabel(chosen)) or L("TA ROUTE")))
        self.allBtn:SetLabel(self.showAll and L("Ma route") or L("Tous les guides"))
        if self.showAll then
            local faction = UnitFactionGroup("player")
            for _, id in ipairs(PK.guideOrder) do
                local gg = PK.guides[id]
                if not seen[id] and not gg.kind and (not gg.faction or gg.faction == faction) then ids[#ids + 1] = id end
            end
        end
        self.rows:Reset()
        -- état de chaque guide (avant tout repli : « fait » dépend de l'ordre de la route)
        local entrees, currentSeen = {}, false
        local parTranche, trancheEnCours = {}, PK.currentGuide and PK.currentGuide.chapitre and PK.currentGuide.chapitre.tranche
        for _, id in ipairs(ids) do
            local gg = PK.guides[id]
            local cur = PK.currentGuide == gg
            if cur then currentSeen = true end
            local state, col
            if cur then state, col = L("en cours"), C.accent
            elseif seen[id] and not currentSeen then state, col = L("fait"), C.success
            else state, col = (gg.minLevel and LF("niv. %s-%s", gg.minLevel, gg.maxLevel or "?") or ""), C.faint end
            local k = type(gg.chapitre) == "table" and gg.chapitre.tranche or nil
            if k then parTranche[k] = (parTranche[k] or 0) + 1 end
            entrees[#entrees + 1] = { id = id, g = gg, cur = cur, state = state, col = col, tranche = k }
        end
        -- chapitres du guide de 1 à 60 rangés par tranche : la tranche en cours dépliée, les autres repliées (clic pour
        -- ouvrir ou fermer)
        self.replies = self.replies or {}
        local function repliee(k)
            if self.replies[k] ~= nil then return self.replies[k] end
            return k ~= (trancheEnCours or 1)
        end
        local y, derniere = 0, nil
        for _, e in ipairs(entrees) do
            if e.tranche and e.tranche ~= derniere then
                derniere = e.tranche
                local k, t = e.tranche, PK.TRANCHES and PK.TRANCHES[e.tranche]
                local h = self.rows:Get()
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -y)
                h:SetWidth(w)
                h.dot:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
                h.text:SetText(t and LF("TRANCHE %d-%d", t[1], t[2]) or L("TRANCHE"))
                h.text:SetWidth(w - 110)
                h.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
                h.right:SetText((repliee(k) and "+ " or "– ") .. LF("%d chapitres", parTranche[k] or 0))
                h.right:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
                h:SetScript("OnClick", function() self.replies[k] = not repliee(k); self:Refresh() end)
                y = y + 24
            elseif not e.tranche then
                derniere = nil
            end
            if not (e.tranche and repliee(e.tranche)) then
                local r = self.rows:Get()
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", self.list, "TOPLEFT", 0, -y)
                r:SetWidth(w)
                r.dot:SetColorTexture(e.col[1], e.col[2], e.col[3], 1)
                r.text:SetText((e.tranche and "   " or "") .. (L(e.g.name) or e.id))
                r.text:SetWidth(w - 110)
                local tc = e.cur and C.text or (seen[e.id] and C.text or C.muted)
                r.text:SetTextColor(tc[1], tc[2], tc[3])
                r.right:SetText(e.state)
                r.right:SetTextColor(e.col[1], e.col[2], e.col[3])
                local id = e.id
                r:SetScript("OnClick", function() run("load " .. id); self:Refresh() end)
                y = y + 24
            end
        end
        self.rows:HideRest()
        self.list:SetHeight(math.max(1, y))
    end
end

---------------------------------------------------------------------------
-- Onglet Groupe (compatible avec l'ancienne fenêtre : TaverneRoutesGroupFrame)
---------------------------------------------------------------------------
local ROLE_COLOR = { TANK = { 0.45, 0.72, 1 }, HEAL = { 0.38, 0.86, 0.52 }, DPS = { 1, 0.5, 0.42 } }

local function factionRaces()
    return UnitFactionGroup("player") == "Horde" and { "Orc", "Troll", "Tauren", "Scourge" } or { "Human", "Dwarf", "Gnome", "NightElf" }
end

local function memberRow(parent, w)
    local r = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    S.Skin(r, C.card, C.border, "card")
    r:SetSize(w, 32)
    r.name = S.Text(r, "body", C.text)
    r.name:SetPoint("LEFT", 10, 0)
    r.name:SetWidth(140)
    r.name:SetWordWrap(false)
    r.edit = CreateFrame("EditBox", nil, r, "BackdropTemplate")
    S.Skin(r.edit, { 0, 0, 0, 0.35 }, C.border)
    r.edit:SetSize(130, 22)
    r.edit:SetPoint("LEFT", 6, 0)
    r.edit:SetFontObject(S.Fonts.body)
    r.edit:SetTextInsets(6, 6, 0, 0)
    r.edit:SetAutoFocus(false)
    r.edit:SetMaxLetters(12)
    r.edit:SetScript("OnEnterPressed", function(self)
        local m = r.member
        local new = self:GetText()
        if m and m.source == "manuel" and new ~= "" then PK.char.mates[m.mateIndex].name = new end
        self:ClearFocus()
        PK:OnGroupChanged()
    end)
    r.edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    r.race = S.Button(r, "", 104, function()
        local m = r.member
        if not (m and m.source == "manuel") then return end
        local mate = PK.char.mates[m.mateIndex]
        mate.race = cycle(factionRaces(), mate.race)
        if not tContains(PK.RACE_CLASSES[mate.race], mate.class) then mate.class = PK.RACE_CLASSES[mate.race][1] end
        PK:OnGroupChanged()
    end, nil, L("Clique pour changer la race"))
    r.race:SetPoint("LEFT", 150, 0)
    r.class = S.Button(r, "", 92, function()
        local m = r.member
        if not (m and m.source == "manuel") then return end
        local mate = PK.char.mates[m.mateIndex]
        mate.class = cycle(PK.RACE_CLASSES[mate.race], mate.class)
        mate.role = nil
        PK:OnGroupChanged()
    end, nil, L("Clique pour changer la classe"))
    r.class:SetPoint("LEFT", r.race, "RIGHT", 4, 0)
    r.role = S.Button(r, "", 76, function()
        local m = r.member
        if not m then return end
        PK:SetRole(m.name, cycle(PK.CLASS_ROLES[m.class] or { "DPS" }, m.role))
    end, nil, L("Clique pour changer le rôle"))
    r.role:SetPoint("LEFT", r.class, "RIGHT", 4, 0)
    r.remove = S.IconButton(r, "x", L("Retirer ce coéquipier"), function()
        local m = r.member
        if m and m.source == "manuel" then PK:RemoveMate(m.name) end
    end)
    r.remove:SetPoint("RIGHT", -4, 0)
    return r
end

local function buildGroup(p)
    local w = PAGE_W
    p.title = S.Section(p, L("MEMBRES"))
    p.title:SetPoint("TOPLEFT", 0, 0)
    p.rows = {}
    for i = 1, 5 do
        p.rows[i] = memberRow(p, w)
    end
    p.add = S.Button(p, L("+  Ajouter un coéquipier"), 180, function()
        local race = select(2, UnitRace("player"))
        if not PK.RACE_CLASSES[race] then race = factionRaces()[1] end
        local n = #PK.char.mates + 1
        local ok, err = PK:AddMate(LF("Coéquipier%d", n), race, PK.RACE_CLASSES[race][1])
        if not ok then PK:Print(LF("Impossible : %s", tostring(err))) end
    end, false, L("Ajoute un joueur qui n'a pas l'addon (nom, race, classe et rôle modifiables)"))
    p.routeLabel = S.Section(p, L("ROUTE COMMUNE"))
    p.route = S.Text(p, "small", C.text)
    p.route:SetWidth(w - 110)
    p.routeBtn = S.Button(p, L("Changer"), 90, function()
        local ids = { "auto" }
        for _, g in ipairs(PK:GetRouteStarts()) do ids[#ids + 1] = g.id end
        PK:SetGroupRoute(cycle(ids, PK.char.groupRoute or "auto"))
    end, false, L("Si vos races commencent à des endroits différents, choisissez une route commune"))
    p.optLabel = S.Section(p, L("OPTIONS DU GROUPE"))
    p.toggles = {
        S.Toggle(p, L("Quêtes à plusieurs"), function() return PK.db.group.groupQuests end, function() run("groupquests") end,
            L("Quêtes élites : à 3 joueurs (dont un tank ou un soigneur) en Hardcore, dès le duo en mode normal.")),
        S.Toggle(p, L("Classes des coéquipiers"), function() return PK.db.group.classSteps end, function() run("classsteps") end,
            L("Affiche les quêtes de classe des autres pour les accompagner.")),
        S.Toggle(p, L("Partage auto des quêtes"), function() return PK.db.duo and PK.db.duo.share end, function() run("autoshare") end,
            L("Partage au groupe les quêtes du guide qui leur manquent.")),
        S.Toggle(p, L("Surveillance du groupe"), function() return PK.db.duo and PK.db.duo.watch end, function() run("watch") end,
            L("Alerte quand un membre passe sous 35 % de vie.")),
        S.Toggle(p, L("Donjons en route"), function() return PK:DungeonQuestsEnabled() end, function() run("donjon") end,
            L("Prend les quêtes de donjon en route, ajoute une étape à l'entrée et leurs rendus. Automatique en groupe ; clique pour choisir toi-même.")),
    }
    p.info = S.Text(p, "tiny", C.faint)
    p.info:SetWidth(w)

    function p:Refresh()
        local members = PK:GetGroupMembers()
        self.title:SetText(LF("MEMBRES  (%d/5)", #members))
        local y = 18
        for i = 1, 5 do
            local r, m = self.rows[i], members[i]
            r.member = m
            if not m then r:Hide() else
                r:Show()
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
                local manual = m.source == "manuel"
                if manual then
                    r.name:Hide(); r.edit:Show(); r.edit:SetText(m.name or "")
                    r.remove:Show()
                else
                    r.edit:Hide(); r.name:Show()
                    local tag = "  " .. (m.me and L("(toi)") or (m.addon and L("(addon)") or L("(groupe)")))
                    r.name:SetText((m.name or "?") .. S.Color(C.faint, tag))
                    r.remove:Hide()
                end
                r.race:SetLabel(L(PK.RACE_FR[m.race] or "?"))
                r.class:SetLabel(L(PK.CLASS_FR[m.class] or "?"))
                local rc = ROLE_COLOR[m.role] or C.muted
                r.role:SetLabel(S.Color(rc, L(PK.ROLE_FR[m.role] or "?")))
                y = y + 36
            end
        end
        self.add:ClearAllPoints(); self.add:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + 2))
        self.add:SetShown(#members < 5)
        y = y + 40
        self.routeLabel:ClearAllPoints(); self.routeLabel:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
        local g = PK.char.groupRoute and PK.guides[PK.char.groupRoute]
        local rt = g and PK.RouteLabel(g) or L("Celle de ta race")
        if PK:GroupNeedsRouteChoice() and not g then rt = rt .. S.Color(C.gold, "  " .. L("(races différentes : choisis)")) end
        self.route:SetText(rt)
        self.route:ClearAllPoints(); self.route:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -(y + 20))
        self.routeBtn:ClearAllPoints(); self.routeBtn:SetPoint("TOPRIGHT", self, "TOPLEFT", w, -(y + 14))
        y = y + 48
        self.optLabel:ClearAllPoints(); self.optLabel:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
        for i, t in ipairs(self.toggles) do
            local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", self, "TOPLEFT", col * (w / 2), -(y + 16 + row * 26))
            t:SetWidth(w / 2 - 8)
            t:Refresh()
        end
        y = y + 16 + math.ceil(#self.toggles / 2) * 26 + 6
        local roles = PK:GroupRoles()
        local hc = PK:IsHardcore()
        local active = PK.db.group.groupQuests and ((not hc and #members >= 2) or (#members >= 3 and (roles.TANK > 0 or roles.HEAL > 0)))
        self.info:SetText(LF("Tank %d  ·  Soigneur %d  ·  DPS %d     Quêtes de groupe : %s", roles.TANK, roles.HEAL, roles.DPS,
            active and S.Color(C.success, L("actives")) or S.Color(C.muted, hc and L("inactives (3 joueurs dont un tank ou un soigneur)") or L("inactives (seul)"))))
        self.info:ClearAllPoints(); self.info:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
    end
end

---------------------------------------------------------------------------
-- Onglet Métiers
---------------------------------------------------------------------------
local PROF_ORDER = { "MINING", "HERBALISM", "SKINNING", "ALCHEMY", "BLACKSMITHING", "ENCHANTING", "ENGINEERING",
                     "LEATHERWORKING", "TAILORING", "FIRSTAID", "COOKING", "FISHING" }

local function buildProf(p)
    local w = PAGE_W
    p.show = S.Toggle(p, L("Afficher la fenêtre Métiers à l'écran"), function() return PK.db.prof and PK.db.prof.shown end,
        function() PK:ToggleProfFrame() end, L("Où récolter, quoi fabriquer, composants dans tes sacs, maîtres et paliers."))
    p.show:SetPoint("TOPLEFT", 0, 0)
    p.show:SetWidth(w)
    p.label = S.Section(p, L("MÉTIERS SUIVIS  (clique pour ajouter ou retirer)"))
    p.label:SetPoint("TOPLEFT", 0, -36)
    p.chips = {}
    local cw = (w - 8) / 3
    for i, token in ipairs(PROF_ORDER) do
        local b = S.Button(p, "", cw - 4, function()
            if tContains(PK:GetTrackedProfessions(), token) then PK:RemoveProfession(token) else PK:AddProfession(token) end
            p:Refresh()
        end)
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", col * cw, -(54 + row * 28))
        b.token = token
        p.chips[i] = b
    end
    p.auto = S.Button(p, L("Détection automatique"), 160, function() run("metiers auto"); p:Refresh() end, false,
        L("Suivre les métiers appris par ton personnage"))
    p.auto:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(54 + 4 * 28 + 6))
    p.recLabel = S.Section(p, L("CONSEILLÉS POUR TA CLASSE"))
    p.recLabel:SetPoint("TOPLEFT", p.auto, "BOTTOMLEFT", 0, -16)
    p.recs = S.Pool(function()
        local r = listRow(p)
        r.follow = S.Button(r, L("Suivre"), 64)
        r.follow:SetPoint("RIGHT", -4, 0)
        r.follow:SetHeight(20)
        return r
    end)
    function p:Refresh()
        PK:ScanProfessions()
        self.show:Refresh()
        local tracked = PK:GetTrackedProfessions()
        for _, b in ipairs(self.chips) do
            local on = tContains(tracked, b.token)
            local k = (PK.profKnown or {})[b.token]
            b:SetLabel(L(PK.PROFS[b.token].fr) .. (k and S.Color(C.faint, "  " .. k.rank) or ""))
            S.Mark(b, on, 0.45)
            if not (b.pkBlizz or b.pkJournalButton) then b.text:SetTextColor(on and C.text[1] or C.muted[1], on and C.text[2] or C.muted[2], on and C.text[3] or C.muted[3]) end
        end
        self.recs:Reset()
        local y = 0
        for _, rec in ipairs(PK:RecommendedProfessions()) do
            local r = self.recs:Get()
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", self.recLabel, "BOTTOMLEFT", 0, -(6 + y))
            r:SetSize(w, 26)
            r.dot:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
            r.text:SetWidth(w - 90)
            r.text:SetText(L(PK.PROFS[rec[1]].fr) .. " + " .. L(PK.PROFS[rec[2]].fr) .. S.Color(C.faint, "  ·  " .. L(rec[3])))
            r.right:SetText("")
            r.follow:SetScript("OnClick", function()
                PK:AddProfession(rec[1]); PK:AddProfession(rec[2]); PK:AddProfession("FIRSTAID"); PK:AddProfession("COOKING")
                PK.db.prof.shown = true; PK:UpdateProfFrame(); self:Refresh()
            end)
            y = y + 28
        end
        self.recs:HideRest()
    end
end

---------------------------------------------------------------------------
-- Onglet Réglages (compatible : TaverneRoutesOptionsFrame, .checks, .sliders, .role)
---------------------------------------------------------------------------
local function TOGGLES() return {
    { L("Quêtes automatiques"), function() return PK.db.auto.accept end, "auto",
      L("Prend et rend automatiquement les quêtes du guide. Maintiens Maj pour l'ignorer ponctuellement.") },
    { L("Flèche de direction"), function() return PK.db.arrow.shown end, "arrow", L("Affiche la flèche vers l'étape en cours.") },
    { L("Pendant que tu es là"), function() return PK:NearbyEnabled() end, "proches",
      L("Signale les quêtes à prendre et à rendre à moins de 70 m, hors de ta route.") },
    { L("Boutons d'action"), function() return PK:ActionsEnabled() end, "boutons",
      L("Objet de quête à utiliser, cible des monstres de l'étape, objet qui lance une quête, pierre de foyer. Touches dans les raccourcis (AddOns).") },
    { L("Vrais chemins (Shortest Path)"), function() return PK:SPFEnabled() end, "chemin",
      L("Avec l'addon Shortest Path Forever installé, le trajet suit le relief, les portes, les grottes, les ascenseurs et les vols.") },
    { L("Repères TaverneRoutes avec Shortest Path"), function() return PK.db.nav and PK.db.nav.ownMarks end, "chemin reperes",
      L("Désactivé : avec Shortest Path Forever, seuls ses repères s'affichent (sa flèche, avec les objectifs dessous, et son trajet). Activé : la flèche, l'étoile de la carte et la balise de TaverneRoutes restent aussi.") },
    { L("Suivi des objectifs"), function() if PK:IsDocked("quests") then return PK:ActiveTab() == "quests" end return PK.db.tracker.shown end, "tracker", L("Liste des quêtes en cours avec leurs objectifs.") },
    { L("Onglets groupés"), function() return PK:TabsOn() end, "onglets",
      L("Guide, quêtes en cours et métiers dans une seule fenêtre, avec des onglets en haut. Désactivé : fenêtres séparées.") },
    { L("Fond du suivi toujours visible"), function() return PK.db.tracker.background end, "trackerbg", L("Sinon, le fond n'apparaît qu'au survol.") },
    { L("Repères carte et minimap"), function() return PK.db.pins and PK.db.pins.world end, "pins", L("Étoile de l'étape sur la carte et la minimap.") },
    { L("Alertes de danger"), function() return PK.db.alerts and PK.db.alerts.enabled end, "alerts",
      L("Alerte quand un élite ou un rare approche, ou quand tu cibles un monstre bien plus fort.") },
    { L("Surveillance du groupe"), function() return PK.db.duo and PK.db.duo.watch end, "watch",
      L("Alerte quand un membre passe sous 35 % de vie (et hors de portée de soin si tu es soigneur).") },
    { L("Partage auto des quêtes"), function() return PK.db.duo and PK.db.duo.share end, "autoshare",
      L("Partage aux membres du groupe les quêtes du guide qui leur manquent.") },
    { L("Classes des coéquipiers"), function() return PK.db.group and PK.db.group.classSteps end, "classsteps",
      L("Affiche les quêtes de classe des autres membres pour les accompagner.") },
    { L("Quêtes à plusieurs"), function() return PK.db.group and PK.db.group.groupQuests end, "groupquests",
      L("Quêtes élites actives à 3 joueurs ou plus (dont un tank ou un soigneur) en Hardcore, dès le duo en normal.") },
    { L("Positions verrouillées"), function() return PK.db.ui.locked end, "lock", L("Empêche de déplacer et redimensionner les fenêtres.") },
    { L("Mode Hardcore"), function() return PK:IsHardcore() end, "mode toggle",
      L("Activé : prudence Hardcore (quêtes risquées retirées, alertes). Désactivé : mode normal. Détecté sur le serveur par défaut.") },
    { L("Panneau Métiers"), function() return PK.db.prof and PK.db.prof.shown end, "metiers",
      L("Où récolter, quoi fabriquer, composants et maîtres.") },
    { L("Police Friz"), function() return S.FontFile() == S.FONT_CLASSIC end, "font",
      L("Police d'origine du jeu. Désactivé : Arial Narrow, plus moderne et compacte.") },
    { L("Icône de minicarte"), function() return not (PK.db.minimap and PK.db.minimap.hide) end, "minimap",
      L("Clic gauche : afficher / masquer le guide. Clic droit : ce panneau.") },
    { L("Comparaison d'objets"), function() return PK.db.gear and PK.db.gear.enabled end, "equipement",
      L("Infobulle +x %, fenêtre « Équiper ? » quand un objet ramassé est meilleur, meilleure récompense de quête indiquée. Selon ton modèle de talents.") },
    { L("Meilleure récompense"), function() return PK.db.gear and PK.db.gear.autoReward end, "recompense",
      L("Avec les quêtes automatiques : prend la meilleure récompense pour toi, sinon celle qui se revend le plus cher.") },
    { L("Donjons en route"), function() return PK:DungeonQuestsEnabled() end, "donjon",
      L("Prend les quêtes de donjon en route, ajoute une étape à l'entrée et leurs rendus. Automatique en groupe ; clique pour choisir toi-même.") },
    { L("Balise dans le monde"), function() return PK.WorldWaypointEnabled and PK:WorldWaypointEnabled() end, "repere",
      L("Un losange et un faisceau lumineux posés sur la destination, visibles dans le décor, avec la distance.") },
    { L("Voyage par la mort"), function() return PK.db.deathSkip end, "mort",
      L("Mode normal seulement : propose de mourir pour réapparaître au cimetière quand il est bien plus près de la destination. Jamais en Hardcore.") },
} end

-- Rubriques de la page Réglages, dans l'ordre de la page : chaque interrupteur de TOGGLES() y figure une fois,
-- repéré par sa commande (même fonction, même infobulle). Un interrupteur oublié ici s'ajoute à la fin de la dernière rubrique.
local function TOGGLE_GROUPS() return {
    { L("JEU ET QUÊTES"), { "mode toggle", "auto", "recompense", "equipement", "donjon", "proches" } },
    { L("GUIDAGE"), { "arrow", "chemin", "chemin reperes", "repere", "pins", "boutons", "mort" } },
    { L("FENÊTRES"), { "onglets", "tracker", "trackerbg", "metiers", "lock", "minimap", "font" } },
    { L("GROUPE ET SÉCURITÉ"), { "alerts", "watch", "autoshare", "classsteps", "groupquests" } },
} end

local function SLIDERS() return {
    { L("Texte"), "fontsize", function() return PK.db.ui.fontSize or 13 end, 10, 20, 1, "%d" },
    { L("Fenêtre du guide"), "scale", function() return PK.db.ui.scale or 1 end, 0.5, 2, 0.05, "%.2f" },
    { L("Suivi"), "trackerscale", function() return PK.db.tracker.scale or 1 end, 0.5, 2, 0.05, "%.2f" },
    { L("Flèche"), "arrowscale", function() return PK.db.arrow.scale or 1 end, 0.3, 3, 0.05, "%.2f" },
    { L("Opacité"), "opacite", function() return math.floor(S.BgAlpha() * 100 + 0.5) end, 0, 100, 5, "%d %%" },
} end

local function buildSettingsBody(p)
    local w = PAGE_W
    p.checks = {}
    p.groupLabels = {}
    local y = 0
    -- interrupteurs, rubrique par rubrique (deux colonnes)
    local byCmd, placed = {}, {}
    local toggles = TOGGLES()
    for _, t in ipairs(toggles) do byCmd[t[3]] = t end
    local groups = TOGGLE_GROUPS()
    local last = groups[#groups][2]
    for _, t in ipairs(toggles) do
        local known = false
        for _, g in ipairs(groups) do for _, c in ipairs(g[2]) do if c == t[3] then known = true end end end
        if not known then last[#last + 1] = t[3] end
    end
    for gi, g in ipairs(groups) do
        local label = S.Section(p, g[1])
        label:SetPoint("TOPLEFT", 0, -y)
        p.groupLabels[gi] = label
        local k = 0
        for _, cmd in ipairs(g[2]) do
            local t = byCmd[cmd]
            if t and not placed[cmd] then
                placed[cmd] = true
                local col, row = k % 2, math.floor(k / 2)
                local tg = S.Toggle(p, t[1], t[2], function() run(t[3]); PK:UpdateOptions() end, t[4])
                tg:SetPoint("TOPLEFT", p, "TOPLEFT", col * (w / 2), -(y + 16 + row * 25))
                tg:SetWidth(w / 2 - 8)
                tg.get = t[2]
                tg.cmd = t[3]
                p.checks[#p.checks + 1] = tg
                k = k + 1
            end
        end
        y = y + 16 + math.ceil(k / 2) * 25 + 10
        -- ton rôle se règle avec le groupe
        if gi == #groups then
            p.role = S.Button(p, "", 140, function()
                local cls = select(2, UnitClass("player"))
                local roles = PK.CLASS_ROLES[cls] or { "DPS" }
                local cur, nextRole = PK:GetMyRole(), roles[1]
                for i, r in ipairs(roles) do if r == cur then nextRole = roles[i % #roles + 1] end end
                PK:SetRole(UnitName("player"), nextRole)
                PK:UpdateOptions()
            end, false, L("Ton rôle dans le groupe : clique pour changer (tank, soigneur, DPS selon ta classe)."))
            p.role:SetPoint("TOPLEFT", 0, -y)
            y = y + 24 + 12
        end
    end
    p.label1 = p.groupLabels[1]
    -- automatismes de confort (Comfort.lua)
    p.labelComfort = S.Section(p, L("CONFORT"))
    p.labelComfort:SetPoint("TOPLEFT", 0, -y)
    for i, e in ipairs(PK.COMFORT_LABELS or {}) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local key = e[1]
        local tg = S.Toggle(p, e[2](), function() return PK:ComfortOn(key) end,
            function() PK.db.comfort[key] = not PK.db.comfort[key]; PK:UpdateOptions() end)
        tg:SetPoint("TOPLEFT", p, "TOPLEFT", col * (w / 2), -(y + 16 + row * 25))
        tg:SetWidth(w / 2 - 8)
        p.comfortChecks = p.comfortChecks or {}
        p.comfortChecks[i] = tg
    end
    y = y + 16 + math.ceil(#(PK.COMFORT_LABELS or {}) / 2) * 25 + 10

    -- apparence : style de la flèche, couleur du fond
    p.labelLook = S.Section(p, L("APPARENCE"))
    p.labelLook:SetPoint("TOPLEFT", 0, -y)
    -- habillage des fenêtres (appliqué au rechargement)
    p.skinBtns = {}
    for i, sk in ipairs(S.SKINS) do
        local b = S.Button(p, sk.label(), 128, function() run("habillage " .. sk.id); p:Refresh() end)
        if i == 1 then b:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(y + 16)) else b:SetPoint("LEFT", p.skinBtns[i - 1], "RIGHT", 4, 0) end
        b.skinId = sk.id
        p.skinBtns[i] = b
    end
    p.skinReload = S.Button(p, L("Recharger"), 100, function() ReloadUI() end, true)
    p.skinReload:SetPoint("LEFT", p.skinBtns[#p.skinBtns], "RIGHT", 12, 0)
    p.skinReload:Hide()
    y = y + 36
    p.arrowBtns = {}
    local n = #PK.ARROW_STYLES
    local aw = math.floor((w - 4 * (n - 1)) / n)
    for i, st in ipairs(PK.ARROW_STYLES) do
        local b = S.Button(p, st.label(), aw, function() run("fleche " .. st.id); p:Refresh() end)
        b:SetHeight(30)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexture(st.tex)
        if st.sheet then b.icon:SetTexCoord(0, 1 / st.sheet, 0, 1 / st.sheet) end
        b.icon:SetSize(st.sheet and 24 or 20, st.sheet and 24 or 20)
        b.icon:SetPoint("LEFT", 8, 0)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
        if i == 1 then b:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(y + 16)) else b:SetPoint("LEFT", p.arrowBtns[i - 1], "RIGHT", 4, 0) end
        b.styleId = st.id
        p.arrowBtns[i] = b
    end
    p.bgBtns = {}
    n = #S.BG_THEMES
    local cw = math.floor((w - 4 * (n - 1)) / n)
    for i, t in ipairs(S.BG_THEMES) do
        local b = S.Button(p, t.label(), cw, function() run("fond " .. t.id); p:Refresh() end)
        b.swatch = b:CreateTexture(nil, "ARTWORK")
        b.swatch:SetColorTexture(t.card[1] * 1.6, t.card[2] * 1.6, t.card[3] * 1.6, 1)
        b.swatch:SetSize(12, 12)
        b.swatch:SetPoint("LEFT", 8, 0)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", b.swatch, "RIGHT", 6, 0)
        if i == 1 then b:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(y + 16 + 36)) else b:SetPoint("LEFT", p.bgBtns[i - 1], "RIGHT", 4, 0) end
        b.themeId = t.id
        p.bgBtns[i] = b
    end

    -- dimensions : tailles et opacité, puis retour aux tailles par défaut
    y = y + 16 + 36 + 24 + 16
    p.label2 = S.Section(p, L("DIMENSIONS"))
    p.label2:SetPoint("TOPLEFT", 0, -y)
    p.sliders = {}
    for i, sd in ipairs(SLIDERS()) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local f = slider(p, "TaverneRoutesHubSlider" .. i, sd[1], sd[3], function(v) PK:LayoutCommand(sd[2], v, true) end, sd[4], sd[5], sd[6], sd[7])
        f:SetPoint("TOPLEFT", p, "TOPLEFT", col * (w / 2), -(y + 16 + row * 40))
        f:SetWidth(w / 2 - 16)
        p.sliders[i] = f.slider
        f.slider.box = f
    end
    y = y + 16 + math.ceil(#p.sliders / 2) * 40 + 8
    p.resetBtn = S.Button(p, L("Tailles par défaut"), 140, function() run("resetlayout"); PK:UpdateOptions() end)
    p.resetBtn:SetPoint("TOPLEFT", 0, -y)

    -- langue (les noms des langues ne se traduisent pas) ; appliquée au rechargement de l'interface
    y = y + 24 + 16
    p.label3 = S.Section(p, L("LANGUE"))
    p.label3:SetPoint("TOPLEFT", 0, -y)
    p.locales = {}
    local choices = { { "auto", L("Automatique") } }
    for _, loc in ipairs(PK.LOCALES) do choices[#choices + 1] = { loc, PK.LOCALE_NAMES[loc] } end
    local bw = math.floor((w - 4 * (#choices - 1)) / #choices)
    for i, c in ipairs(choices) do
        local b = S.Button(p, c[2], bw, function() PK:SetLocaleSetting(c[1]); p:Refresh() end)
        if i == 1 then b:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(y + 16)) else b:SetPoint("LEFT", p.locales[i - 1], "RIGHT", 4, 0) end
        b.locale = c[1]
        p.locales[i] = b
    end
    p.reload = S.Button(p, L("Recharger l'interface"), 150, function() ReloadUI() end, true)
    p.reload:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -(y + 16 + 30))
    p.localeHint = S.Text(p, "tiny", C.faint)
    p.localeHint:SetPoint("LEFT", p.reload, "RIGHT", 10, 0)
    p.localeHint:SetWidth(w - 160)
    p.localeHint:SetText(L("Le changement de langue s'applique après le rechargement de l'interface."))
    p.contentHeight = y + 16 + 30 + 24 + 8

    function p:Refresh()
        for _, cb in ipairs(self.checks) do cb:Refresh() end
        for _, cb in ipairs(self.comfortChecks or {}) do cb:Refresh() end
        for _, sl in ipairs(self.sliders) do sl.box:Refresh() end
        self.role:SetLabel(LF("Rôle : %s", L(PK.ROLE_FR[PK:GetMyRole()] or "?")))
        local mark = S.Mark
        local wantSkin = (PK.db.ui.skin == "moderne" or PK.db.ui.skin == "journal") and PK.db.ui.skin or "pro"
        for _, b in ipairs(self.skinBtns) do mark(b, b.skinId == wantSkin) end
        self.skinReload:SetShown(wantSkin ~= S.SkinId())
        local style = PK:GetArrowStyle().id
        for _, b in ipairs(self.arrowBtns) do mark(b, b.styleId == style) end
        local theme = S.BgTheme().id
        for _, b in ipairs(self.bgBtns) do mark(b, b.themeId == theme) end
        local want = PK.db.locale or "auto"
        for _, b in ipairs(self.locales) do
            local on = b.locale == want
            S.Mark(b, on)
        end
    end
end

-- page Options défilante (molette)
local function buildSettings(page)
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetAllPoints()
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(PAGE_W, 10)
    scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, body:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - d * 30)))
    end)
    buildSettingsBody(body)
    body:SetHeight(body.contentHeight or 10)
    page.body = body
    -- compat : les contrôles restent accessibles depuis la page (tests, rafraîchissement)
    for _, k in ipairs({ "checks", "sliders", "role", "locales", "reload", "resetBtn", "arrowBtns", "bgBtns" }) do page[k] = body[k] end
    function page:Refresh() body:Refresh() end
end

---------------------------------------------------------------------------
-- Onglet Talents : modèles de la classe, détails, mini-arbres « où mettre les points »
---------------------------------------------------------------------------
local CELL, GAP = 22, 4

local function talentCell(parent)
    local c = CreateFrame("Button", nil, parent, "BackdropTemplate")
    c:SetSize(CELL, CELL)
    S.Skin(c, { 0, 0, 0, 0.5 }, C.border)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetPoint("TOPLEFT", 1, -1); c.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- rang sur fond sombre, lisible sur toutes les icônes
    c.rankBg = S.Rect(c, { 0, 0, 0, 0.75 }, "OVERLAY")
    c.rank = S.Text(c, "tiny", C.gold)
    c.rank:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -1, 1)
    c.rank:SetJustifyH("RIGHT")
    c.rank:SetWordWrap(false)
    c.rankBg:SetPoint("TOPLEFT", c.rank, "TOPLEFT", -2, 1)
    c.rankBg:SetPoint("BOTTOMRIGHT", c.rank, "BOTTOMRIGHT", 1, -1)
    c:SetScript("OnEnter", function(self)
        if not self.talent then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name or L(self.talent.name), 1, 1, 1)
        GameTooltip:AddLine(LF("Modèle : %d/%d   ·   toi : %d/%d", self.planned or 0, self.talent.max, self.have or 0, self.talent.max),
            C.muted[1], C.muted[2], C.muted[3])
        if self.isNext then GameTooltip:AddLine(L("Prochain point à placer"), C.gold[1], C.gold[2], C.gold[3]) end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return c
end

-- couleur de la classe (filet du titre)
local function classColor(cls)
    local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(cls))
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls])
    if c and c.r then return { c.r, c.g, c.b, 1 } end
    return C.accent
end

-- arbre dominant d'un modèle : celui qui reçoit le plus de points au 60 (« 31/20/0 » → 1)
local function mainTab(build)
    local best, bi = -1, 1
    local i = 0
    for n in tostring(build and build.split or ""):gmatch("%d+") do
        i = i + 1
        if tonumber(n) > best then best, bi = tonumber(n), i end
    end
    return bi
end
PK.TalentMainTab = mainTab

-- Fenêtre « Importer un code de talents » (même effet que /tr talents importer <code>)
local function askImport()
    if not StaticPopupDialogs then return end
    StaticPopupDialogs.TAVERNEROUTES_TALENT_IMPORT = StaticPopupDialogs.TAVERNEROUTES_TALENT_IMPORT or {
        text = L("Colle un code de talents (bouton « Exporter » de la fenêtre des talents, ou un guide) :"),
        button1 = L("Importer"), button2 = CANCEL or L("Annuler"),
        hasEditBox = true, editBoxWidth = 260, timeout = 0, whileDead = true, hideOnEscape = true,
        OnAccept = function(self)
            local box = self.editBox or self.EditBox
            local code = box and box:GetText()
            if code and code:match("%S") then PK:ImportTalentString(code:gsub("%s", "")) end
            if PK.RefreshHubPage then PK:RefreshHubPage("talents") end
        end,
        EditBoxOnEnterPressed = function(self)
            local parent = self:GetParent()
            if parent and parent.button1 then parent.button1:Click() end
        end,
    }
    StaticPopup_Show("TAVERNEROUTES_TALENT_IMPORT")
end

-- Page Talents, version A « spé en vedette » (choisie par Jobwow le 19/11) : les modèles en pastilles,
-- l'arbre de la spé en grand, les prochains points et le niveau à droite, les deux autres arbres en petit,
-- puis « Pourquoi ce modèle » repliable. Mêmes fonctions qu'avant : choisir et utiliser un modèle, niveau
-- affiché, infobulles, prochain point en or, import d'un code, rappel dans le guide, aide dans la fenêtre du jeu.
local function buildTalents(p)
    local w = PAGE_W
    local cls = select(2, UnitClass("player"))

    -- en-tête : filet aux couleurs de la classe, classe · spé, niveau et points à placer
    p.bar = S.Rect(p, classColor(cls), "ARTWORK")
    p.bar:SetSize(4, 28)
    p.bar:SetPoint("TOPLEFT", 0, 0)
    p.title = S.Text(p, "body", C.text)
    p.title:SetPoint("TOPLEFT", 12, 0)
    p.title:SetWordWrap(false)
    p.subtitle = S.Text(p, "tiny", C.muted)
    p.subtitle:SetPoint("TOPLEFT", 12, -17)
    p.subtitle:SetWordWrap(false)
    p.import = S.Button(p, L("Importer un code"), 120, askImport, false,
        L("Utiliser un code de talents (bouton « Exporter » de la fenêtre des talents, guide, ami) comme modèle."))
    p.import:SetPoint("TOPRIGHT", p, "TOPLEFT", w, 2)
    p.use = S.Button(p, L("Utiliser ce modèle"), 140, function()
        if p.viewing then PK:SetTalentBuild(p.viewing) end
        p:Refresh()
    end, true)
    p.use:SetPoint("RIGHT", p.import, "LEFT", -6, 0)

    -- modèles en pastilles (3 au plus, comme avant)
    p.track = S.Rect(p, { 1, 1, 1, 0.05 }, "BACKGROUND")
    p.track:SetPoint("TOPLEFT", 0, -36)
    p.track:SetSize(w, 48)
    p.cards = {}
    local cw = (w - 4 - 4) / 3
    for i = 1, 3 do
        local c = CreateFrame("Button", nil, p)
        c:SetSize(cw, 44)
        c:SetPoint("TOPLEFT", p, "TOPLEFT", 2 + (i - 1) * (cw + 2), -38)
        c.bg = S.Rect(c, { C.accent[1], C.accent[2], C.accent[3], 0.22 }, "ARTWORK")
        c.bg:SetAllPoints(); c.bg:Hide()
        c.hl = S.Rect(c, C.hover, "BACKGROUND"); c.hl:SetAllPoints(); c.hl:Hide()
        c.name = S.Text(c, "small", C.text)
        c.name:SetPoint("TOPLEFT", 10, -7)
        c.name:SetWordWrap(false)
        c.badge = S.Text(c, "tiny", C.muted)
        c.badge:SetPoint("LEFT", c.name, "RIGHT", 6, 0)
        c.badge:SetWordWrap(false)
        c.sub = S.Text(c, "tiny", C.muted)
        c.sub:SetPoint("TOPLEFT", 10, -25)
        c.sub:SetWidth(cw - 20)
        c.sub:SetWordWrap(false)
        c:SetScript("OnEnter", function(self) self.hl:Show() end)
        c:SetScript("OnLeave", function(self) self.hl:Hide() end)
        c:SetScript("OnClick", function(self) p.viewing = self.build and self.build.id; p:Refresh() end)
        p.cards[i] = c
    end
    -- plus de trois modèles : flèches pour faire défiler les pastilles
    p.first = nil
    local function page(d)
        local n = #PK:GetTalentBuilds(cls)
        p.first = math.max(1, math.min((p.first or 1) + d, math.max(1, n - 2)))
        p:Refresh()
    end
    p.prevB = S.Button(p, "<", 18, function() page(-1) end)
    p.nextB = S.Button(p, ">", 18, function() page(1) end)
    p.prevB:SetSize(18, 44); p.nextB:SetSize(18, 44)
    p.prevB:SetPoint("TOPLEFT", p, "TOPLEFT", 1, -38)
    p.nextB:SetPoint("TOPRIGHT", p, "TOPLEFT", w - 1, -38)
    p.prevB:Hide(); p.nextB:Hide()

    -- arbres : [1] l'arbre de la spé en grand, [2] et [3] les deux autres en petit
    p.trees = {}
    for ti = 1, 3 do
        local tr = CreateFrame("Frame", nil, p)
        tr.title = S.Text(tr, ti == 1 and "small" or "tiny", ti == 1 and C.text or C.muted)
        tr.title:SetPoint("TOPLEFT", 0, 0)
        tr.title:SetWordWrap(false)
        tr.count = S.Text(tr, "tiny", C.gold)
        tr.count:SetPoint("TOPRIGHT", 0, 0)
        tr.count:SetJustifyH("RIGHT")
        tr.cells = S.Pool(function() return talentCell(tr) end)
        tr.tiers = {}
        p.trees[ti] = tr
    end

    -- colonne de droite : niveau affiché, prochains points
    p.lvlLabel = S.Text(p, "small", C.text)
    p.lvlLabel:SetWordWrap(false)
    -- sans niveau choisi, on part de ton niveau actuel (et pas du 60)
    local function shownLevel() return p.level or math.max(10, math.min(60, UnitLevel("player") or 10)) end
    p.lvlDown = S.IconButton(p, "<", L("Niveau précédent"), function() p.level = math.max(10, shownLevel() - 1); p:Refresh() end, 20)
    p.lvlUp = S.IconButton(p, ">", L("Niveau suivant"), function() p.level = math.min(60, shownLevel() + 1); p:Refresh() end, 20)
    p.lvlNow = S.Button(p, L("Mon niveau"), 80, function() p.level = nil; p:Refresh() end)
    p.lvlNow:SetHeight(20)
    p.nextLabel = S.Section(p, L("PROCHAINS POINTS"))
    p.nextRows = {}
    for k = 1, 8 do
        local r = CreateFrame("Frame", nil, p)
        r:SetHeight(18)
        r.bg = S.Rect(r, { C.accent[1], C.accent[2], C.accent[3], 0.16 }, "BACKGROUND")
        r.bg:SetAllPoints(); r.bg:Hide()
        r.lvl = S.Text(r, "tiny", C.faint)
        r.lvl:SetPoint("LEFT", 6, 0)
        r.lvl:SetWidth(22)
        r.lvl:SetJustifyH("LEFT")
        r.name = S.Text(r, "small", C.muted)
        r.name:SetPoint("LEFT", 30, 0)
        r.name:SetPoint("RIGHT", -4, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        p.nextRows[k] = r
    end

    -- « Pourquoi ce modèle » : repliable (état gardé)
    p.whyBtn = CreateFrame("Button", nil, p)
    p.whyBtn:SetSize(w, 18)
    p.whyBtn.line = S.Hairline(p.whyBtn, { 1, 1, 1, 0.08 })
    p.whyBtn.line:SetPoint("TOPLEFT"); p.whyBtn.line:SetPoint("TOPRIGHT")
    p.whyBtn.text = S.Text(p.whyBtn, "tiny", C.faint)
    p.whyBtn.text:SetPoint("LEFT", 0, -3)
    p.whyBtn:SetScript("OnClick", function()
        PK.db.talents.whyClosed = not PK.db.talents.whyClosed
        p:Refresh()
    end)
    p.whyBtn:SetScript("OnEnter", function(self) self.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end)
    p.whyBtn:SetScript("OnLeave", function(self) self.text:SetTextColor(C.faint[1], C.faint[2], C.faint[3]) end)
    p.summary = S.Text(p, "small", C.text)
    p.summary:SetWidth(w)
    p.pros = S.Text(p, "small", C.muted)
    p.pros:SetWidth(w / 2 - 8)
    p.pros:SetSpacing(2)
    p.cons = S.Text(p, "small", C.muted)
    p.cons:SetWidth(w / 2 - 8)
    p.cons:SetSpacing(2)
    p.tips = S.Text(p, "tiny", C.faint)
    p.tips:SetWidth(w)
    p.tips:SetSpacing(2)

    p.remind = S.Toggle(p, L("Rappel dans le guide"), function() return PK.db.talents.enabled end,
        function() PK.db.talents.enabled = not PK.db.talents.enabled; PK:UpdateUI() end,
        L("Bandeau « point de talent à placer » dans la fenêtre du guide, et message au passage de niveau."))
    p.overlay = S.Toggle(p, L("Aide dans la fenêtre des talents"), function() return PK.db.talents.overlay end,
        function() PK.db.talents.overlay = not PK.db.talents.overlay; PK:UpdateTalentOverlay() end,
        L("Encadre le prochain talent dans la fenêtre des talents (touche N) et affiche le modèle à côté."))

    local function badgeOf(b, current)
        if current == b then return L("Ton modèle"), C.success end
        if b.rec then return L("Conseillé"), C.gold end
        return b.kind == "raid" and L("Niveau 60") or b.kind == "import" and L("Importé") or L("Alternative"), C.muted
    end

    -- un arbre : cases, rangs « placé/prévu » (grand arbre) ou prévus (petits), paliers 0, 5, 10… à gauche du grand
    local function drawTree(tr, tab, ti, st, plan, nextId, cs, step, cols, rows, big)
        local tw = cols * step - GAP
        tr:SetSize(tw, 18 + rows * step)
        tr.title:SetWidth(tw - 40)
        if not tab then tr:Hide(); return end
        tr:Show()
        tr.title:SetText(L(tab.name))
        local placed = 0
        for _, t in ipairs(tab.talents) do placed = placed + (st.ranks[t.id] or 0) end
        tr.count:SetText(tostring(placed) .. S.Color(C.faint, " / " .. tostring(plan.split[ti] or 0)))
        tr.cells:Reset()
        for _, t in ipairs(tab.talents) do
            local c = tr.cells:Get()
            c.talent, c.name = t, L(t.name) or st.names[t.id]
            c.planned, c.have = plan.target[t.id] or 0, st.ranks[t.id] or 0
            c.isNext = nextId == t.id
            c:ClearAllPoints()
            c:SetSize(cs, cs)
            c:SetPoint("TOPLEFT", tr, "TOPLEFT", (t.c - 1) * step, -(18 + (t.t - 1) * step))
            local tex = st.icons[t.id] or (GetSpellTexture and GetSpellTexture(t.spell)) or "Interface\\Icons\\INV_Misc_QuestionMark"
            c.icon:SetTexture(tex)
            local on = c.planned > 0
            c.icon:SetDesaturated(not on)
            c.icon:SetAlpha(on and 1 or 0.3)
            local done = on and c.have >= c.planned
            if on then
                c.rank:SetText(big and (c.have .. "/" .. c.planned) or tostring(c.planned))
                c.rankBg:Show()
            else
                c.rank:SetText(""); c.rankBg:Hide()
            end
            local col = c.isNext and C.gold or (done and C.success) or (on and C.accent) or C.border
            S.Skin(c, { 0, 0, 0, 0.5 }, { col[1], col[2], col[3], on and 1 or col[4] or 1 })
            local rc = done and C.success or C.gold
            c.rank:SetTextColor(rc[1], rc[2], rc[3])
        end
        tr.cells:HideRest()
        for _, f in ipairs(tr.tiers) do f:Hide() end
        if big then
            for r = 1, rows do
                local f = tr.tiers[r]
                if not f then f = S.Text(tr, "tiny", C.faint); f:SetJustifyH("RIGHT"); f:SetWidth(20); tr.tiers[r] = f end
                f:SetText(tostring((r - 1) * 5))
                f:ClearAllPoints()
                f:SetPoint("RIGHT", tr, "TOPLEFT", -6, -(18 + (r - 1) * step + cs / 2))
                f:Show()
            end
        end
    end

    function p:Refresh()
        local builds = PK:GetTalentBuilds(cls)
        local current = PK:GetTalentBuild()
        local viewing
        for _, b in ipairs(builds) do if b.id == self.viewing then viewing = b end end
        viewing = viewing or current
        self.viewing = viewing and viewing.id
        local lvlNow = UnitLevel("player") or 1
        local many = #builds > 3
        local maxFirst = math.max(1, #builds - 2)
        if not self.first then
            -- au premier affichage, le modèle suivi est visible
            local idx = 1
            for i, b in ipairs(builds) do if b == viewing then idx = i end end
            self.first = math.max(1, math.min(idx - 2, maxFirst))
            if idx <= 3 then self.first = 1 end
        end
        self.first = math.min(self.first, maxFirst)
        local margin = many and 20 or 0
        local cw2 = (w - 8 - 2 * margin) / 3
        self.prevB:SetShown(many); self.nextB:SetShown(many)
        if self.prevB.SetEnabled then self.prevB:SetEnabled(self.first > 1); self.nextB:SetEnabled(self.first < maxFirst) end
        if self.prevB.SetAlpha then self.prevB:SetAlpha(self.first > 1 and 1 or 0.35); self.nextB:SetAlpha(self.first < maxFirst and 1 or 0.35) end
        for i, c in ipairs(self.cards) do
            local b = builds[self.first + i - 1]
            c:SetSize(cw2, 44)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", self, "TOPLEFT", 2 + margin + (i - 1) * (cw2 + 2), -38)
            if c.sub then c.sub:SetWidth(cw2 - 20) end
            c.build = b
            if not b then c:Hide() else
                c:Show()
                local on = viewing == b
                c.bg:SetShown(on)
                c.name:SetText(L(b.name))
                c.name:SetTextColor((on and C.gold or C.text)[1], (on and C.gold or C.text)[2], (on and C.gold or C.text)[3])
                c.name:SetWidth(math.min(c:GetWidth() - 80, (c.name:GetStringWidth() or 100) + 2))
                local txt, col = badgeOf(b, current)
                c.badge:SetText(txt); c.badge:SetTextColor(col[1], col[2], col[3])
                c.sub:SetText(L(b.role) .. "  ·  " .. b.split)
            end
        end
        local hidden = { self.summary, self.pros, self.cons, self.tips, self.use, self.lvlLabel, self.lvlDown, self.lvlUp,
            self.lvlNow, self.nextLabel, self.overlay, self.remind, self.whyBtn }
        if not viewing then
            self.title:SetText((UnitClass("player")))
            self.subtitle:SetText("")
            self.summary:ClearAllPoints(); self.summary:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -92)
            self.summary:SetText(PK:TalentsAvailable() and L("Pas de modèle pour cette classe.")
                or LF("Les arbres de talents de %s ont été entièrement refaits (nouveaux talents à chaque palier). Les modèles conseillés arriveront après la sortie, une fois les arbres définitifs connus.", tostring(PK.flavor)))
            for _, w2 in ipairs(hidden) do if w2 ~= self.summary then w2:Hide() end end
            self.summary:Show()
            for _, tr in ipairs(self.trees) do tr:Hide() end
            for _, r in ipairs(self.nextRows) do r:Hide() end
            return
        end
        for _, w2 in ipairs(hidden) do w2:Show() end

        local st = PK:TalentState()
        local lvl = self.level or math.max(10, math.min(60, lvlNow))
        local plan = PK:TalentPlan(viewing, st, lvl)
        local unspent = viewing == current and PK:UnspentTalentPoints() or 0
        local nextId = unspent > 0 and plan.next[1] and plan.next[1].id
        local tree = (PK.talentTrees or {})[cls] or {}
        local main = mainTab(viewing)

        -- en-tête
        self.title:SetText((UnitClass("player")) .. "  ·  " .. (tree[main] and L(tree[main].name) or ""))
        local sub = LF("Niveau %d", lvlNow)
        if unspent > 0 then sub = sub .. "  ·  " .. (unspent == 1 and L("1 point à placer") or LF("%d points à placer", unspent)) end
        self.subtitle:SetText(sub .. "  ·  " .. LF("%s au niveau 60", viewing.split))
        self.use:SetShown(viewing ~= current)

        -- tailles : cases du grand arbre et des petits, d'après le nombre réel de colonnes et de rangées
        local cols, rows = 4, 7
        for _, tab in ipairs(tree) do for _, t in ipairs(tab.talents or {}) do
            if (t.c or 0) > cols then cols = t.c end
            if (t.t or 0) > rows then rows = t.t end
        end end
        local TIER_W = 26
        local bigCs = math.max(26, math.min(40, math.floor((w * 0.46 - TIER_W) / cols) - 6))
        local bigStep = bigCs + 6
        local bigW = cols * bigStep - 6
        local rightX = TIER_W + bigW + 22
        local rightW = w - rightX
        local smallCs = math.max(12, math.min(20, math.floor((rightW - 18) / (2 * cols)) - 3))
        local smallStep = smallCs + 3
        local y = 96

        -- grand arbre (la spé du modèle)
        local big = self.trees[1]
        big:ClearAllPoints(); big:SetPoint("TOPLEFT", self, "TOPLEFT", TIER_W, -y)
        drawTree(big, tree[main], main, st, plan, nextId, bigCs, bigStep, cols, rows, true)
        local bigH = 18 + rows * bigStep

        -- niveau affiché
        self.lvlLabel:SetText(LF("Points au niveau %d", lvl) .. S.Color(C.faint, "  " .. LF("(%d points)", math.max(0, lvl - 9))))
        self.lvlLabel:ClearAllPoints(); self.lvlLabel:SetPoint("TOPLEFT", self, "TOPLEFT", rightX, -(y + 2))
        self.lvlDown:ClearAllPoints(); self.lvlDown:SetPoint("LEFT", self.lvlLabel, "RIGHT", 6, 0)
        self.lvlUp:ClearAllPoints(); self.lvlUp:SetPoint("LEFT", self.lvlDown, "RIGHT", 0, 0)
        self.lvlNow:ClearAllPoints(); self.lvlNow:SetPoint("LEFT", self.lvlUp, "RIGHT", 4, 0)

        -- prochains points : ceux du modèle suivi (ton plan réel), sinon les premiers points du modèle regardé
        self.nextLabel:ClearAllPoints(); self.nextLabel:SetPoint("TOPLEFT", self, "TOPLEFT", rightX, -(y + 28))
        local fullPlan = viewing == current and PK:TalentPlan(viewing, st) or nil
        local list = fullPlan and fullPlan.next or {}
        if not fullPlan then
            for k, id in ipairs(viewing.order) do
                if k > 8 then break end
                list[#list + 1] = { level = 9 + k, id = id }
            end
        end
        local ry = y + 46
        for k, r in ipairs(self.nextRows) do
            local n = list[k]
            if n then
                local first = k == 1 and fullPlan
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", self, "TOPLEFT", rightX, -ry); r:SetWidth(rightW)
                r.bg:SetShown(first and true or false)
                r.lvl:SetText(tostring(n.level))
                r.lvl:SetTextColor((first and C.gold or C.faint)[1], (first and C.gold or C.faint)[2], (first and C.gold or C.faint)[3])
                r.name:SetText(PK:TalentName(n.id, st) or "?")
                r.name:SetTextColor((first and C.gold or C.muted)[1], (first and C.gold or C.muted)[2], (first and C.gold or C.muted)[3])
                r:Show()
                ry = ry + 19
            else
                r:Hide()
            end
        end
        if #list == 0 then
            local r = self.nextRows[1]
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", self, "TOPLEFT", rightX, -ry); r:SetWidth(rightW)
            r.bg:Hide(); r.lvl:SetText(""); r.name:SetText(S.Color(C.success, L("Modèle complet !"))); r:Show()
            ry = ry + 19
        end

        -- les deux autres arbres, en petit, sous les prochains points
        ry = ry + 10
        local k = 0
        for ti = 1, 3 do
            if ti ~= main then
                k = k + 1
                local tr = self.trees[k + 1]
                tr:ClearAllPoints()
                tr:SetPoint("TOPLEFT", self, "TOPLEFT", rightX + (k - 1) * (cols * smallStep + 12), -ry)
                drawTree(tr, tree[ti], ti, st, plan, nextId, smallCs, smallStep, cols, rows, false)
            end
        end
        local smallH = 18 + rows * smallStep
        y = y + math.max(bigH, (ry - y) + smallH) + 14

        -- Pourquoi ce modèle
        local open = not PK.db.talents.whyClosed
        self.whyBtn:ClearAllPoints(); self.whyBtn:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
        self.whyBtn.text:SetText((open and "▾  " or "▸  ") .. L("POURQUOI CE MODÈLE"))
        y = y + 22
        for _, w2 in ipairs({ self.summary, self.pros, self.cons, self.tips }) do w2:SetShown(open) end
        if open then
            self.summary:SetText(L(viewing.summary))
            self.summary:ClearAllPoints(); self.summary:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
            y = y + self.summary:GetStringHeight() + 6
            local pros, cons = {}, {}
            for _, t in ipairs(viewing.pros or {}) do pros[#pros + 1] = S.Color(C.success, "+ ") .. L(t) end
            for _, t in ipairs(viewing.cons or {}) do cons[#cons + 1] = S.Color(C.warn, "– ") .. L(t) end
            self.pros:SetText(table.concat(pros, "\n")); self.cons:SetText(table.concat(cons, "\n"))
            self.pros:ClearAllPoints(); self.pros:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
            self.cons:ClearAllPoints(); self.cons:SetPoint("TOPLEFT", self, "TOPLEFT", w / 2 + 8, -y)
            y = y + math.max(self.pros:GetStringHeight(), self.cons:GetStringHeight()) + 6
            local prio = PK.StatPriorityText and PK:StatPriorityText(viewing)
            self.tips:SetText((L(viewing.tips) or "")
                .. (prio and prio ~= "" and ("\n" .. S.Color(C.gold, LF("Équipement : %s", prio))) or "")
                .. (viewing.source and ("\n" .. S.Color({ 0.36, 0.39, 0.45 }, L(viewing.source))) or ""))
            self.tips:ClearAllPoints(); self.tips:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
            y = y + self.tips:GetStringHeight() + 10
        end

        self.remind:ClearAllPoints(); self.remind:SetPoint("TOPLEFT", self, "TOPLEFT", 0, -y)
        self.remind:SetWidth(w / 2 - 8); self.remind:Refresh()
        self.overlay:ClearAllPoints(); self.overlay:SetPoint("TOPLEFT", self, "TOPLEFT", w / 2, -y)
        self.overlay:SetWidth(w / 2 - 8); self.overlay:Refresh()
        -- la fenêtre s'agrandit si le contenu dépasse (textes longs, arbres de 8 rangées)
        PK:FitHubHeight(self, y + 30)
    end
end

---------------------------------------------------------------------------
-- Onglet Aide : toutes les commandes, rangées par thème (même liste que /tr aide chat)
---------------------------------------------------------------------------
local function buildHelp(page)
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetAllPoints()
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(PAGE_W, 10)
    scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, body:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - d * 30)))
    end)
    local CMD_W = 196
    local pool = {}
    local function row(i)
        local r = pool[i]
        if r then return r end
        r = CreateFrame("Frame", nil, body)
        r.cmd = S.Text(r, "small", C.gold)
        r.cmd:SetPoint("TOPLEFT", 0, 0)
        r.cmd:SetWidth(CMD_W - 10)
        r.cmd:SetJustifyH("LEFT")
        r.desc = S.Text(r, "small", C.muted)
        r.desc:SetPoint("TOPLEFT", CMD_W, 0)
        r.desc:SetWidth(PAGE_W - CMD_W - 4)
        r.desc:SetJustifyH("LEFT")
        r.desc:SetWordWrap(true)
        pool[i] = r
        return r
    end
    local titles = {}
    local function title(i)
        if not titles[i] then
            titles[i] = S.Section(body, "")
            titles[i].line = S.Hairline(body, { C.accent[1], C.accent[2], C.accent[3], 0.25 })
        end
        return titles[i]
    end
    page.intro = S.Text(body, "small", C.faint)
    page.intro:SetPoint("TOPLEFT", 0, 0)
    page.intro:SetWidth(PAGE_W)
    page.intro:SetJustifyH("LEFT")
    function page:Refresh()
        self.intro:SetText(L("Commandes à taper dans la discussion, rangées dans l'ordre où l'on s'en sert. « /tr aide chat » les écrit aussi dans la discussion."))
        local y = (self.intro:GetStringHeight() or 12) + 14
        local n, t = 0, 0
        for _, sec in ipairs(PK:HelpSections()) do
            t = t + 1
            local h = title(t)
            h:SetText(string.upper and sec.title:upper() or sec.title)
            h:ClearAllPoints(); h:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y); h:Show()
            h.line:ClearAllPoints()
            h.line:SetPoint("LEFT", h, "RIGHT", 8, 0); h.line:SetPoint("RIGHT", body, "RIGHT", 0, 0); h.line:Show()
            y = y + 20
            for _, line in ipairs(sec.lines) do
                n = n + 1
                local r = row(n)
                local cmd, desc = line:match("^(/tr.-)%s+%-%s+(.*)$")
                if not cmd then cmd, desc = "", line end
                r.cmd:SetText((cmd:gsub("%s+$", "")))
                r.desc:SetText(desc)
                if cmd == "" then
                    r.desc:ClearAllPoints(); r.desc:SetPoint("TOPLEFT", 0, 0); r.desc:SetWidth(PAGE_W - 4)
                else
                    r.desc:ClearAllPoints(); r.desc:SetPoint("TOPLEFT", CMD_W, 0); r.desc:SetWidth(PAGE_W - CMD_W - 4)
                end
                local hh = math.max(r.cmd:GetStringHeight() or 12, r.desc:GetStringHeight() or 12)
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
                r:SetSize(PAGE_W, hh)
                r:Show()
                y = y + hh + 6
            end
            y = y + 10
        end
        for i = n + 1, #pool do pool[i]:Hide() end
        for i = t + 1, #titles do titles[i]:Hide(); titles[i].line:Hide() end
        body:SetHeight(y)
    end
end

local function buildGear(p) PK:BuildGearPage(p, PAGE_W) end
local BUILD = {
    gear = buildGear, guide = buildGuide, talents = buildTalents, group = buildGroup,
    prof = buildProf, settings = buildSettings, help = buildHelp,
    trace = function(p) if PK.BuildTracePage then PK:BuildTracePage(p, PAGE_W) end end,
    admin = function(p) if PK.BuildAdminPage then PK:BuildAdminPage(p, PAGE_W) end end,
}
local NAMES = { group = "TaverneRoutesGroupFrame", settings = "TaverneRoutesOptionsFrame" }

---------------------------------------------------------------------------
-- Panneau
---------------------------------------------------------------------------
-- agrandit le panneau quand une page ne tient pas dans la hauteur de base
function PK:FitHubHeight(page, contentH)
    if not hub or hub.current ~= "talents" and page ~= pages[hub.current] then return end
    local top = hub:GetTop() and page:GetTop() and (hub:GetTop() - page:GetTop()) or (HEAD + 14)
    local need = math.ceil(top + contentH + 14)
    hub:SetHeight(math.max(H, need))
end

local function pageLabel(id)
    for _, tab in ipairs(TABS()) do
        if tab.id == id then return tab.label end
    end
    return id
end

PK.SITE = "www.taverne-eternelle.fr"

local function selectTab(id)
    if not BUILD[id] then id = "guide" end
    hub.current = id
    if hub.tabs then hub.tabs:Select(id) end
    for tid, p in pairs(pages) do p:SetShown(tid == id) end
    if not pages[id] then
        local p = CreateFrame("Frame", NAMES[id], hub.content)
        p:SetPoint("TOPLEFT", hub.content, "TOPLEFT", 16, -14)
        p:SetPoint("BOTTOMRIGHT", hub.content, "BOTTOMRIGHT", -16, 12)
        BUILD[id](p)
        pages[id] = p
    end
    pages[id]:Show()
    hub:SetHeight(H)
    pages[id]:Refresh()
    hub.pageTitle:SetText(pageLabel(id))
end

local function create()
    hub = S.Panel("TaverneRoutesHub", UIParent, W, H)
    hub:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    hub:SetFrameStrata("DIALOG")
    S.Skin(hub, C.bg, { C.accent[1], C.accent[2], C.accent[3], 0.45 })
    S.Draggable(hub)
    local head = S.Header(hub, "", HEAD)
    hub.logo = head:CreateTexture(nil, "ARTWORK")
    hub.logo:SetTexture("Interface\\AddOns\\TaverneRoutes\\Media\\logo.tga")
    hub.logo:SetSize(HEAD - 12, HEAD - 12)
    hub.logo:SetPoint("LEFT", 8, 0)
    hub.word = S.Display(head, 20, C.gold)
    hub.word:SetPoint("LEFT", hub.logo, "RIGHT", 10, 5)
    hub.word:SetText("TAVERNE ROUTES")
    hub.wordSub = S.Display(head, 9, C.faint)
    hub.wordSub:SetPoint("TOPLEFT", hub.word, "BOTTOMLEFT", 1, -2)
    hub.wordSub:SetText("GUIDE & COMPAGNIE")
    hub.version = S.Text(head, "tiny", C.faint)
    hub.version:SetPoint("RIGHT", head, "RIGHT", -40, -8)
    hub.version:SetText("v" .. PK.version .. (PK.flavor and ("  ·  " .. PK.flavor) or ""))
    hub.seal = head:CreateTexture(nil, "ARTWORK")
    hub.seal:SetTexture(S.SEAL)
    hub.seal:SetSize(22, 22)
    hub.seal:SetPoint("RIGHT", head, "RIGHT", -68, 0)
    hub.seal:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.55)
    hub.pageTitle = S.Display(head, 11, C.muted)
    hub.pageTitle:SetPoint("BOTTOMRIGHT", head, "BOTTOMRIGHT", -40, 6)
    hub.pageTitle:SetJustifyH("RIGHT")
    head:AddButton(S.CloseButton(head, function() hub:Hide() end))

    -- onglets en haut, sous l'en-tête
    local list = {}
    for i, t in ipairs(TABS()) do list[i] = { key = t.id, label = t.label } end
    hub.tabs = S.TabBar(hub, list, function(id) selectTab(id) end, TABS_H - 4)
    hub.tabs:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 12, -2)
    hub.tabs:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", -12, -2)
    for i, b in ipairs(hub.tabs.buttons) do
        local t = TABS()[i]
        b:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(t.label, C.accent[1], C.accent[2], C.accent[3])
            GameTooltip:AddLine(t.sub, 0.85, 0.85, 0.85)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        tabButtons[i] = b
    end

    -- pied : signaler un souci, adresse du site
    hub.foot = CreateFrame("Frame", nil, hub)
    hub.foot:SetPoint("BOTTOMLEFT", hub, "BOTTOMLEFT", 1, 1)
    hub.foot:SetPoint("BOTTOMRIGHT", hub, "BOTTOMRIGHT", -1, 1)
    hub.foot:SetHeight(FOOT)
    hub.foot.line = S.Hairline(hub.foot, { 1, 1, 1, 0.08 })
    hub.foot.line:SetPoint("TOPLEFT"); hub.foot.line:SetPoint("TOPRIGHT")
    hub.report = CreateFrame("Button", nil, hub.foot)
    hub.report:SetPoint("LEFT", hub.foot, "LEFT", 12, 0)
    hub.report:SetSize(120, 18)
    hub.report.text = S.Text(hub.report, "tiny", C.muted)
    hub.report.text:SetPoint("LEFT", 0, 0)
    hub.report.text:SetText(L("Un souci ?"))
    hub.report:SetScript("OnClick", function() PK:ToggleReport() end)
    hub.report:SetScript("OnEnter", function(self)
        self.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("Signaler un problème"), C.accent[1], C.accent[2], C.accent[3])
        GameTooltip:AddLine(L("Bug ou idée d'amélioration : prépare un message à m'envoyer."), 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    hub.report:SetScript("OnLeave", function(self)
        self.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        GameTooltip:Hide()
    end)
    hub.site = CreateFrame("Button", nil, hub.foot)
    hub.site:SetPoint("RIGHT", hub.foot, "RIGHT", -12, 0)
    hub.site:SetSize(200, 16)
    hub.site.text = S.Text(hub.site, "tiny", C.muted)
    hub.site.text:SetPoint("RIGHT", 0, 0)
    hub.site.text:SetJustifyH("RIGHT")
    hub.site.text:SetWordWrap(false)
    hub.site.text:SetText(PK.SITE)
    hub.site:SetScript("OnClick", function() PK:ShowSiteLink() end)
    hub.site:SetScript("OnEnter", function(self)
        self.text:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("La Taverne Éternelle"), C.accent[1], C.accent[2], C.accent[3])
        GameTooltip:AddLine(L("Clic : copier l'adresse du site."), 0.85, 0.85, 0.85)
        GameTooltip:Show()
    end)
    hub.site:SetScript("OnLeave", function(self)
        self.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        GameTooltip:Hide()
    end)

    hub.content = CreateFrame("Frame", nil, hub)
    hub.content:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -TABS_H)
    hub.content:SetPoint("BOTTOMRIGHT", hub, "BOTTOMRIGHT", -1, FOOT + 1)
    hub:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "TaverneRoutesHub") end -- Échap ferme le panneau
end

function PK:ToggleHub(tab)
    if not hub then create() end
    if hub:IsShown() and (not tab or tab == hub.current) then hub:Hide(); return end
    hub:Show()
    selectTab(tab or hub.current or "guide")
end

function PK:RefreshHub()
    if hub and hub:IsShown() and hub.current and pages[hub.current] then pages[hub.current]:Refresh() end
end

-- compat : anciennes entrées
function PK:ToggleOptions() self:ToggleHub("settings") end
function PK:ToggleGroupFrame() self:ToggleHub("group") end
function PK:UpdateOptions() if pages.settings and pages.settings:IsShown() then pages.settings:Refresh() end end
function PK:UpdateGroupFrame() if pages.group and pages.group:IsShown() then pages.group:Refresh() end end

-- rafraîchit le panneau ouvert quand le guide avance
local baseUpdate
PK:OnInit(function()
    baseUpdate = PK.UpdateUI
    PK.UpdateUI = function(self, ...)
        baseUpdate(self, ...)
        if hub and hub:IsShown() and hub.current == "guide" then pages.guide:Refresh() end
    end
end)

---------------------------------------------------------------------------
-- Adresse du site : WoW n'ouvre pas de navigateur, on prépare le lien à copier
---------------------------------------------------------------------------
local siteFrame
function PK:ShowSiteLink()
    if not siteFrame then
        local f = S.Panel("TaverneRoutesSite", UIParent, 420, 160)
        f:SetFrameStrata("DIALOG")
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
        S.Skin(f, C.bg, { C.accent[1], C.accent[2], C.accent[3], 0.6 })
        S.Draggable(f)
        local title = S.Text(f, "title", C.gold)
        title:SetPoint("TOPLEFT", 16, -14)
        title:SetText(L("La Taverne Éternelle"))
        local hint = S.Text(f, "small", C.muted)
        hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
        hint:SetWidth(388)
        hint:SetText(L("WoW ne peut pas ouvrir de navigateur : l'adresse est sélectionnée, fais Ctrl+C pour la copier."))
        local box = CreateFrame("EditBox", nil, f)
        box:SetSize(388, 26)
        box:SetPoint("TOPLEFT", 16, -76)
        box:SetFontObject(ChatFontNormal)
        box:SetAutoFocus(false)
        box:SetTextInsets(6, 6, 4, 4)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
        if box.SetBackdrop then
            box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
            box:SetBackdropColor(0, 0, 0, 0.6)
            box:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.5)
        end
        local close = S.Button(f, L("Fermer"), 100, function() f:Hide() end)
        close:SetPoint("BOTTOM", 0, 12)
        f.box = box
        siteFrame = f
    end
    siteFrame:Show()
    siteFrame.box:SetText(PK.SITE)
    siteFrame.box:HighlightText()
    siteFrame.box:SetFocus()
end

---------------------------------------------------------------------------
-- Accueil (première connexion)
---------------------------------------------------------------------------
function PK:ShowWelcome()
    local f = S.Panel("TaverneRoutesWelcome", UIParent, 340, 10)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    S.Skin(f, C.bg, { C.accent[1], C.accent[2], C.accent[3], 0.5 })
    local stripe = S.Rect(f, C.accent, "ARTWORK")
    stripe:SetPoint("TOPLEFT", 1, -1); stripe:SetPoint("TOPRIGHT", -1, -1); stripe:SetHeight(3)
    if S.Journal() then stripe:Hide() end
    local logo = f:CreateTexture(nil, "ARTWORK")
    logo:SetTexture("Interface\\AddOns\\TaverneRoutes\\Media\\logo.tga")
    logo:SetSize(64, 64)
    logo:SetPoint("TOP", 0, -10)
    local t = S.Text(f, "title", C.text)
    t:SetPoint("TOPLEFT", 16, -84)
    t:SetWidth(308)
    t:SetText(L("Bienvenue à la Taverne"))
    local d = S.Text(f, "small", C.muted)
    d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
    d:SetWidth(308)
    d:SetSpacing(3)
    d:SetText(L("Ton guide est choisi automatiquement selon ta race, ta classe et ton niveau. Suis la carte du haut et la flèche : les quêtes se prennent et se rendent toutes seules.")
        .. "\n\n" .. LF("En haut du guide :  %s  étapes   ·   %s  compact   ·   %s  menu (groupe, métiers, réglages)",
            S.Color(C.text, "<  >"), S.Color(C.text, "–"), S.Color(C.text, L("trois traits"))))
    local ok = S.Button(f, L("Entrer"), 120, function() f:Hide() end, true)
    ok:SetPoint("TOPLEFT", d, "BOTTOMLEFT", 0, -14)
    local more = S.Button(f, L("Le site"), 100, function() f:Hide(); PK:ShowSiteLink() end)
    more:SetPoint("LEFT", ok, "RIGHT", 8, 0)
    f:SetHeight(70 + t:GetStringHeight() + 8 + d:GetStringHeight() + 14 + 24 + 16)
    PK.welcome = f
end

---------------------------------------------------------------------------
-- Langue : réglage PK.db.locale ("auto", "frFR", "enUS", "deDE", "esES"), appliqué au rechargement
---------------------------------------------------------------------------
local LOCALE_ARGS = { auto = "auto", automatique = "auto", fr = "frFR", frfr = "frFR", francais = "frFR", ["français"] = "frFR",
    en = "enUS", enus = "enUS", engb = "enUS", english = "enUS", anglais = "enUS",
    de = "deDE", dede = "deDE", deutsch = "deDE", allemand = "deDE",
    es = "esES", eses = "esES", esmx = "esES", espanol = "esES", ["español"] = "esES", espagnol = "esES" }

local function localeName(loc)
    if not loc or loc == "auto" then return L("Automatique") end
    return PK.LOCALE_NAMES[loc] or loc
end

function PK:SetLocaleSetting(loc)
    self.db.locale = loc
    self:UpdateOptions()
end

-- /tr langue <auto|fr|en|de|es> (alias language, lang) : appelée depuis Core.lua
function PK:LanguageCommand(arg)
    arg = strtrim and strtrim((arg or ""):lower()) or (arg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if arg == "" then
        self:Print(LF("Langue : %s (affichée : %s). Choix : /tr langue auto | fr | en | de | es",
            localeName(self.db.locale or "auto"), localeName(self.locale or "frFR")))
        return
    end
    local loc = LOCALE_ARGS[arg]
    if not loc then
        self:Print(L("Usage : /tr langue auto | fr | en | de | es"))
        return
    end
    self:SetLocaleSetting(loc)
    if loc == (self.loadedLocaleSetting or "auto") then
        self:Print(LF("Langue : %s.", localeName(loc)))
    else
        self:Print(LF("Langue : %s. Elle s'appliquera après le rechargement de l'interface (/reload).", localeName(loc)))
    end
end

PK:OnInit(function()
    PK.loadedLocaleSetting = PK.db.locale or "auto"
    if not PK.db.welcomed then
        PK.db.welcomed = true
        C_Timer.After(3, function() PK:ShowWelcome() end)
    end
end)
