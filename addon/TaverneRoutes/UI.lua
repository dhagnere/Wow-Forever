-- TaverneRoutes - Fenêtre du guide (refonte 0.17) : en-tête + progression, carte d'action, alertes en bandeaux,
-- liste des quêtes avec barres d'avancement, « Ensuite », barre d'XP. Mode compact : l'action et les quêtes.
local _, PK = ...
local L, LF = PK.L, PK.LF
local S = PK.S
local C = S.C

local PAD = 12
local HEADER_H = 32
local MAX_UPCOMING = 3
local frame

local KIND_COLOR = { deathskip = C.danger, accept = C.gold, turnin = C.gold, fight = C.warn, hearth = C.accent, go = C.accent, level = C.info }
-- Actions (prendre, faire, rendre) : orange tant qu'à faire, vert une fois faites ; PNJ, objet ou créature visés :
-- toujours en rouge, pour les repérer d'un coup d'œil (1.6.4)
local A_FAIRE, FAIT, CIBLE = { 1, 0.62, 0.16 }, { 0.36, 0.93, 0.45 }, { 1, 0.3, 0.3 }
local function hexa(c) return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
-- fond (1.7.0) : objectif d'une étape plus loin, fait en même temps que l'étape en cours, en orange comme une action en cours ;
-- xp (1.7.0) : palier d'expérience de la route
local ALERT_COLOR = { danger = C.danger, warn = C.warn, info = C.info, group = C.group, ok = C.success, talent = C.accent, note = C.accent,
    fond = A_FAIRE, xp = C.info }
local ALERT_ICON = { danger = "skull", warn = "warn", info = "group", group = "group", ok = "ok", talent = "level", note = "note",
    fond = "todo", xp = "level" }

-- compat : anciennes fonctions de police
function PK:ApplyFonts()
    S.ApplyFonts()
    if self.UpdateUI then self:UpdateUI() end
end

local function inner() return (frame and frame:GetWidth() or 340) - 2 * PAD end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
local function makeAlert(parent)
    local a = CreateFrame("Frame", nil, parent)
    a.bg = S.Rect(a, { 1, 1, 1, 0.05 }, "BACKGROUND")
    a.bg:SetAllPoints()
    a.stripe = S.Rect(a, C.warn, "BORDER")
    a.stripe:SetPoint("TOPLEFT"); a.stripe:SetPoint("BOTTOMLEFT"); a.stripe:SetWidth(2)
    a.icon = a:CreateTexture(nil, "ARTWORK")
    a.icon:SetSize(14, 14)
    a.icon:SetPoint("TOPLEFT", 8, -5)
    a.text = S.Text(a, "small", C.text)
    a.text:SetPoint("TOPLEFT", 28, -5)
    return a
end

local function makeQuest(parent)
    local r = CreateFrame("Button", nil, parent)
    r.hl = S.Rect(r, C.hover, "BACKGROUND")
    r.hl:SetAllPoints(); r.hl:Hide()
    r.check = r:CreateTexture(nil, "ARTWORK")
    r.check:SetTexture(S.DIAMOND)
    r.check:SetSize(10, 10)
    r.check:SetPoint("TOPLEFT", 2, -4)
    r.name = S.Text(r, "body", C.text)
    r.name:SetPoint("TOPLEFT", 20, 0)
    r.name:SetWordWrap(true)
    r.state = S.Text(r, "small", C.muted)
    r.state:SetPoint("TOPRIGHT", 0, -1)
    r.state:SetJustifyH("RIGHT")
    r.state:SetWordWrap(false)
    r.bar = S.Bar(r, 3)
    r.subs = S.Text(r, "small", C.muted)
    r.subs:SetSpacing(2)
    r:SetScript("OnEnter", function(self)
        self.hl:Show()
        if not self.q then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(PK:GetQuestName(self.q), C.gold[1], C.gold[2], C.gold[3])
        local goal = PK.questGoal and PK.questGoal[self.q]
        if goal then GameTooltip:AddLine(L(goal), 1, 1, 1, true) end
        GameTooltip:AddLine(L("Clic : flèche vers cette quête"), C.muted[1], C.muted[2], C.muted[3])
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self) if self.q and PK.FocusQuest then PK:FocusQuest(self.q) end end)
    return r
end

local function makeUpcoming(parent)
    local r = CreateFrame("Frame", nil, parent)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(12, 12)
    r.icon:SetPoint("TOPLEFT", 0, -1)
    r.icon:SetAlpha(0.7)
    r.text = S.Text(r, "small", C.muted)
    r.text:SetPoint("TOPLEFT", 18, 0)
    r.text:SetWordWrap(true)
    r.text:SetMaxLines(2)
    return r
end

-- Fond de la fenêtre du guide : couleur et opacité choisies dans les options
function PK:ApplyBackground()
    local f = self.frame
    if f then
        local t, a = S.BgTheme(), S.BgAlpha()
        S.TintWindow(f, t.bg, 0.94 * a, 0.08 * math.min(1, a * 2))
        if f.head and f.head.bg then f.head.bg:SetColorTexture(t.head[1], t.head[2], t.head[3], a) end
        if f.hero then f.hero:SetBackdropColor(t.card[1], t.card[2], t.card[3], a) end
    end
    if self.RefreshTrackerBackground then self:RefreshTrackerBackground() end
end

local function createFrame()
    local f = S.Panel("TaverneRoutesFrame", UIParent, PK.db.ui.width or 340, 200)
    f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 120)
    f:SetFrameStrata("MEDIUM")
    S.Draggable(f, function(p, rp, x, y) PK.db.ui.point = { p, rp, x, y } end)

    -- en-tête
    local head = S.Header(f, "", HEADER_H)
    f.head = head
    f.title = head.title
    f.mark = S.Diamond(head, 7, C.accent)
    f.mark:SetPoint("LEFT", 4, 0)
    -- icône de la classe jouée (1.5.6) : la route suivie est celle de cette classe, jouée ou adaptée
    f.classe = CreateFrame("Button", nil, head)
    f.classe:SetSize(18, 18)
    f.classe:SetPoint("LEFT", 5, 0)
    f.classe.icone = f.classe:CreateTexture(nil, "ARTWORK")
    f.classe.icone:SetAllPoints()
    f.classe.adaptee = S.Diamond(f.classe, 7, C.gold, "OVERLAY")
    f.classe.adaptee:SetPoint("BOTTOMRIGHT", 3, -2)
    f.classe:SetScript("OnEnter", function(self) PK:InfoClasse(self) end)
    f.classe:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.classe:Hide()
    f.title:ClearAllPoints()
    f.title:SetPoint("LEFT", f.mark, "RIGHT", 5, 0)
    f.range = S.Text(head, "small", C.faint)
    f.range:SetPoint("LEFT", f.title, "RIGHT", 6, 0)
    f.range:SetWordWrap(false)
    f.menuBtn = head:AddButton(S.MenuButton(head, L("Menu TaverneRoutes"), function(_, button)
        if button == "RightButton" then PK:ToggleOptions() else PK:ToggleHub() end
    end))
    f.nextBtn = head:AddButton(S.IconButton(head, ">", L("Passer cette étape"), function() PK:SkipStep() end))
    f.prevBtn = head:AddButton(S.IconButton(head, "<", L("Étape précédente"), function() PK:PreviousStep() end))
    f.compactBtn = head:AddButton(S.IconButton(head, "–", function()
        return PK.db.ui.compact and L("Afficher tout le guide") or L("Mode compact : l'action et les quêtes")
    end, function() PK.db.ui.compact = not PK.db.ui.compact; PK:UpdateUI() end))
    -- compat (anciens boutons et tests)
    f.optBtn, f.groupBtn, f.profBtn = f.menuBtn, f.menuBtn, f.menuBtn

    f.progress = S.Bar(f, 2, C.accent)
    f.progress:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0)
    f.progress:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT", 0, 0)

    -- ligne d'infos : étape, badges mode / groupe
    f.counter = S.Text(f, "tiny", C.muted)
    f.counter:SetPoint("TOPLEFT", f.progress, "BOTTOMLEFT", PAD - 1, -7)
    f.counter:SetWordWrap(false)
    f.modeBadge = S.Badge(f)
    f.modeBadge:SetPoint("TOPRIGHT", f.progress, "BOTTOMRIGHT", -PAD + 1, -5)
    f.groupBadge = S.Badge(f)
    f.groupBadge:SetPoint("RIGHT", f.modeBadge, "LEFT", -4, 0)

    -- zone défilante
    f.scroll = CreateFrame("ScrollFrame", nil, f)
    f.scrollChild = CreateFrame("Frame", nil, f.scroll)
    f.scroll:SetScrollChild(f.scrollChild)
    f.more = S.Text(f, "tiny", C.faint)
    f.more:SetText(L("molette : suite"))
    f.more:SetJustifyH("RIGHT")
    f.more:SetWordWrap(false)
    f.more:Hide()

    local sc = f.scrollChild
    -- carte d'action
    f.hero = CreateFrame("Button", nil, sc, "BackdropTemplate")
    S.Skin(f.hero, C.card, C.border, "card")
    f.hero.stripe = S.Rect(f.hero, C.gold, "BORDER")
    f.hero.stripe:SetPoint("TOPLEFT", 1, -1); f.hero.stripe:SetPoint("BOTTOMLEFT", 1, 1); f.hero.stripe:SetWidth(3)
    if S.Journal() then f.hero.stripe:Hide() end
    f.hero.icon = f.hero:CreateTexture(nil, "ARTWORK")
    f.hero.icon:SetSize(20, 20)
    f.hero.icon:SetPoint("TOPLEFT", 12, -9)
    f.action = S.Text(f.hero, "title", C.gold)
    f.action:SetPoint("TOPLEFT", 40, -9)
    f.where = S.Text(f.hero, "small", C.muted)
    f.where:SetWordWrap(false)
    f.hero:SetScript("OnClick", function()
        if PK.focus then PK:ClearFocus(); PK:Print(L("Flèche : retour à l'étape du guide.")) end
    end)
    S.Tooltip(f.hero, function()
        return PK.focus and L("Clic : la flèche revient à l'étape du guide") or L("Étape en cours : la flèche t'y guide")
    end)
    f.hero.hl = nil

    f.note = S.Text(sc, "small", { 0.82, 0.84, 0.88 })
    f.note:SetSpacing(2)
    f.alerts = S.Pool(function() return makeAlert(sc) end)
    f.qLabel = S.Section(sc, L("QUÊTES"))
    f.quests = S.Pool(function() return makeQuest(sc) end)
    f.nextLabel = S.Section(sc, L("ENSUITE"))
    f.ups = S.Pool(function() return makeUpcoming(sc) end)
    f.footer = S.Text(sc, "tiny", C.faint)
    f.footer:SetSpacing(2)
    f.emptyBtn = S.Button(sc, L("Détecter mon guide"), 160, function() SlashCmdList.TAVERNEROUTES("detect") end, true)
    f.emptyBtn:Hide()
    -- miroir texte de l'étape (alertes + quêtes) : lecteurs d'écran, chat et tests
    f.current = S.Text(sc, "small", C.text)
    f.current:Hide()
    f.upcoming = S.Text(sc, "tiny", C.muted)
    f.upcoming:Hide()
    f.sections = { f.action, f.where, f.note, f.footer }

    -- pied : dernière info (survol : les précédentes, clic : effacer), groupe, prévision, XP
    f.tip = CreateFrame("Button", nil, f)
    f.tip.text = S.Text(f.tip, "tiny", C.text)
    f.tip.text:SetPoint("TOPLEFT"); f.tip.text:SetPoint("TOPRIGHT")
    f.tip.text:SetJustifyH("LEFT")
    if f.tip.text.SetMaxLines then f.tip.text:SetMaxLines(3) end
    f.tip:SetScript("OnEnter", function(self) PK:ShowTipsTooltip(self) end)
    f.tip:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    f.tip:SetScript("OnClick", function() PK:DismissTip() end)
    f.tip:Hide()
    f.party = S.Text(f, "tiny", C.muted)
    f.forecast = S.Text(f, "tiny", C.muted)
    f.xpBar = S.Bar(f, 4, C.accent)
    f.xp = S.Text(f, "tiny", C.muted)
    f.xp:SetWordWrap(false)

    local p = PK.db.ui.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    f:SetScale(PK.db.ui.scale or 1)
    frame = f
    return f
end

PK:OnInit(function()
    if PK.db.ui.width == nil or PK.db.ui.width == 360 then PK.db.ui.width = 340 end
    frame = createFrame()
    PK.frame = frame
    C_Timer.NewTicker(10, function()
        PK:UpdateXPText()
        local step = PK:GetCurrentStep()
        if step and step.hearth then PK:UpdateUI() end -- temps de recharge de la pierre
    end)
end)

---------------------------------------------------------------------------
-- Remplissage
---------------------------------------------------------------------------
local function setIcon(tex, path, color)
    tex:SetTexture(path)
    if color then tex:SetVertexColor(color[1], color[2], color[3]) else tex:SetVertexColor(1, 1, 1) end
end

local function place(region, y, x, w)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", frame.scrollChild, "TOPLEFT", x or 0, -y)
    if w then region:SetWidth(w) end
end

-- Carte d'action + contenu ; renvoie la hauteur du contenu
-- Liste des quêtes de l'étape (aussi en mode compact, sans le titre)
local function fillQuests(v, y, w, compact)
    if #v.questItems > 0 then
        if compact then
            frame.qLabel:Hide(); y = y + 4
        else
            place(frame.qLabel, y + 12, 0)
            frame.qLabel:Show()
            y = y + 12 + frame.qLabel:GetStringHeight() + 4
        end
        for _, it in ipairs(v.questItems) do
            local r = frame.quests:Get()
            r.q = it.q
            local dc = it.done and FAIT or A_FAIRE
            r.check:SetTexture(S.DIAMOND)
            r.check:SetVertexColor(dc[1], dc[2], dc[3], 1)
            local stateText, stateCol
            if it.need and not it.done then
                stateText = string.format("%d/%d", it.have, it.need)
                stateCol = (it.have / math.max(1, it.need)) >= 0.5 and C.gold or C.warn
            else
                stateText = it.state
                stateCol = it.done and C.success or C.gold
            end
            r.state:SetText(stateText)
            r.state:SetTextColor(stateCol[1], stateCol[2], stateCol[3])
            local sw = r.state:GetStringWidth() + 10
            r.name:SetWidth(w - 20 - sw)
            r.name:SetText(it.name or "")
            local nc = it.done and FAIT or C.text
            r.name:SetTextColor(nc[1], nc[2], nc[3])
            local h = math.max(r.name:GetStringHeight(), 15)
            -- barre d'avancement
            if it.need and not it.done then
                r.bar:ClearAllPoints()
                r.bar:SetPoint("TOPLEFT", r, "TOPLEFT", 20, -(h + 3))
                r.bar:SetWidth(w - 20)
                r.bar:SetProgress(it.have / math.max(1, it.need), (it.have / math.max(1, it.need)) >= 0.5 and C.gold or C.warn)
                r.bar:Show()
                h = h + 7
            else
                r.bar:Hide()
            end
            -- détails : objectifs multiples, où les trouver
            local subs = {}
            if it.objs and #it.objs == 1 and not it.done and it.objs[1].text and it.objs[1].text ~= "" then
                -- un seul objectif (ex. « Poussière d'or » 0/10) : le décompte est à droite, on écrit ce qu'il faut faire
                local o = it.objs[1]
                subs[#subs + 1] = o.have and string.format("%s%d/%d|r  %s", S.Hex(C.text), o.have, o.need, o.text) or (S.Hex(C.text) .. o.text .. "|r")
            elseif it.objs and #it.objs > 1 and not it.done then
                for _, o in ipairs(it.objs) do
                    local oc = o.done and S.Hex(C.success) or S.Hex(C.text)
                    subs[#subs + 1] = o.have and string.format("%s%d/%d|r  %s", oc, o.have, o.need, o.text) or (oc .. o.text .. "|r")
                end
            end
            for _, s in ipairs(it.subs or {}) do subs[#subs + 1] = s end
            if #subs > 0 and not it.done then
                r.subs:ClearAllPoints()
                r.subs:SetPoint("TOPLEFT", r, "TOPLEFT", 20, -(h + 3))
                r.subs:SetWidth(w - 20)
                r.subs:SetText(table.concat(subs, "\n"))
                r.subs:Show()
                h = h + 3 + r.subs:GetStringHeight()
            else
                r.subs:Hide()
            end
            place(r, y + 3, 0, w)
            r:SetHeight(h + 3)
            y = y + 3 + h + 3
        end
    else
        frame.qLabel:Hide()
    end
    frame.quests:HideRest()
    return y
end

local function fillStep(step, index, compact)
    local v = PK:BuildStepView(step, index)
    local w = inner()
    local col = KIND_COLOR[v.kind or "go"] or C.gold
    if S.Pro() and col == C.gold then col = C.accent end
    local y = 0

    -- carte
    local hero = frame.hero
    hero.stripe:SetColorTexture(col[1], col[2], col[3], 1)
    setIcon(hero.icon, v.icon or PK.ICONS.go)
    local titre = S.Pro() and C.text or col
    if v.lignes or v.fait ~= nil then titre = v.fait and FAIT or A_FAIRE end
    frame.action:SetTextColor(titre[1], titre[2], titre[3])
    frame.action:SetWidth(w - 50)
    if v.lignes then
        -- rendre puis prendre chez le même PNJ : une ligne par quête, chacune avec son icône
        local t = {}
        for _, l in ipairs(v.lignes) do t[#t + 1] = "|T" .. l.icon .. ":16|t " .. hexa(l.fait and FAIT or A_FAIRE) .. l.text .. "|r" end
        frame.action:SetText(table.concat(t, "\n"))
        hero.icon:Hide()
        frame.action:SetPoint("TOPLEFT", 14, -9)
        frame.action:SetWidth(w - 24)
    else
        hero.icon:Show()
        frame.action:SetPoint("TOPLEFT", 40, -9)
        frame.action:SetText(v.actionText or v.action or "")
    end
    local ah = frame.action:GetStringHeight()
    local hh = 9 + math.max(ah, 20)
    local gauche = v.lignes and 14 or 40
    if v.whereZone then
        local dist = v.dist and string.format("  ·  %d m", math.floor(v.dist)) or ""
        local zone = (v.whereZone ~= "" and (v.whereZone .. "  ") or "")
        local nomCible = v.npc or v.cible
        local qui = nomCible and (hexa(CIBLE) .. nomCible .. "|r  ·  ") or ""
        frame.where:SetText(string.format("%s%s%.0f, %.0f%s", qui, zone, v.whereX, v.whereY, dist))
        frame.where:ClearAllPoints()
        frame.where:SetPoint("TOPLEFT", hero, "TOPLEFT", gauche, -(hh + 2))
        frame.where:SetWidth(w - gauche - 10)
        frame.where:Show()
        hh = hh + 2 + frame.where:GetStringHeight()
    else
        frame.where:SetText("")
        frame.where:Hide()
    end
    hh = hh + 9
    place(hero, y, 0, w)
    hero:SetHeight(hh)
    hero:Show()
    y = y + hh

    -- miroir texte (alertes + quêtes)
    local mirror = {}
    for _, a in ipairs(v.alerts) do mirror[#mirror + 1] = a end
    for _, q in ipairs(v.quests) do mirror[#mirror + 1] = q end
    frame.current:SetText(table.concat(mirror, "\n"))

    frame.alerts:Reset(); frame.quests:Reset(); frame.ups:Reset()
    if compact then
        frame.note:Hide(); frame.qLabel:Hide(); frame.nextLabel:Hide(); frame.footer:Hide()
        frame.alerts:HideRest(); frame.quests:HideRest(); frame.ups:HideRest()
        -- en compact : l'alerte de danger et les quêtes de l'étape
        for _, a in ipairs(v.alertItems) do
            if a.kind == "danger" then
                local al = frame.alerts:Get()
                local c = ALERT_COLOR.danger
                al.bg:SetColorTexture(c[1], c[2], c[3], 0.12); al.stripe:SetColorTexture(c[1], c[2], c[3], 1)
                setIcon(al.icon, PK.ICONS.skull)
                al.text:SetWidth(w - 36); al.text:SetText(a.text)
                local h = al.text:GetStringHeight() + 10
                place(al, y + 6, 0, w); al:SetHeight(h)
                y = y + 6 + h
                break
            end
        end
        frame.alerts:HideRest()
        -- quêtes et objectifs : le détail reste visible en compact
        return fillQuests(v, y, w, true)
    end

    -- note
    if v.note and v.note ~= "" then
        frame.note:SetText(v.note)
        place(frame.note, y + 8, 2, w - 4)
        frame.note:Show()
        y = y + 8 + frame.note:GetStringHeight()
    else
        frame.note:Hide()
    end

    -- alertes (+ point de talent à placer)
    local talent = PK.TalentAdvice and PK:TalentAdvice()
    if talent then table.insert(v.alertItems, { kind = "talent", text = LF("%s  (touche N)", talent) }) end
    for _, a in ipairs(v.alertItems) do
        local al = frame.alerts:Get()
        local c = ALERT_COLOR[a.kind] or C.info
        al.bg:SetColorTexture(c[1], c[2], c[3], 0.12)
        al.stripe:SetColorTexture(c[1], c[2], c[3], 1)
        setIcon(al.icon, PK.ICONS[ALERT_ICON[a.kind] or "warn"])
        al.text:SetWidth(w - 36)
        al.text:SetText(a.text)
        al.text:SetTextColor(math.min(1, c[1] * 0.35 + 0.65), math.min(1, c[2] * 0.35 + 0.65), math.min(1, c[3] * 0.35 + 0.65))
        local h = math.max(al.text:GetStringHeight(), 14) + 10
        place(al, y + 6, 0, w)
        al:SetHeight(h)
        y = y + 6 + h
    end
    frame.alerts:HideRest()

    y = fillQuests(v, y, w, false)

    -- ensuite
    local g = PK.currentGuide
    local ups, j, txt = {}, index + 1, {}
    while #ups < MAX_UPCOMING and g and j <= #g.steps do
        local s = g.steps[j]
        if PK:IsStepApplicable(s) then ups[#ups + 1] = s end
        j = j + 1
    end
    if #ups > 0 then
        place(frame.nextLabel, y + 12, 0)
        frame.nextLabel:Show()
        y = y + 12 + frame.nextLabel:GetStringHeight() + 4
        for k, s in ipairs(ups) do
            local r = frame.ups:Get()
            setIcon(r.icon, PK:StepIcon(s))
            r.text:SetWidth(w - 18)
            local sum = PK:SummarizeStep(s)
            r.text:SetText(sum)
            local c = k == 1 and C.muted or C.faint
            r.text:SetTextColor(c[1], c[2], c[3])
            txt[#txt + 1] = k == 1 and LF("Puis : %s", sum) or LF("Après : %s", sum)
            local h = math.max(r.text:GetStringHeight(), 13)
            place(r, y + 2, 0, w)
            r:SetHeight(h)
            y = y + 2 + h
        end
    else
        frame.nextLabel:Hide()
    end
    frame.ups:HideRest()
    frame.upcoming:SetText(table.concat(txt, "\n"))

    -- sur le chemin
    if #v.footer > 0 then
        frame.footer:SetText(table.concat(v.footer, "\n"))
        place(frame.footer, y + 8, 0, w)
        frame.footer:Show()
        y = y + 8 + frame.footer:GetStringHeight()
    else
        frame.footer:SetText(""); frame.footer:Hide()
    end
    return y
end

local function emptyState(title, msg, btnText, btnCmd)
    local w = inner()
    local hero = frame.hero
    hero.stripe:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    setIcon(hero.icon, PK.ICONS.map)
    hero.icon:Show()
    frame.action:SetPoint("TOPLEFT", 40, -9)
    frame.action:SetTextColor(C.text[1], C.text[2], C.text[3])
    frame.action:SetWidth(w - 50)
    frame.action:SetText(title)
    frame.where:SetText(msg or "")
    frame.where:SetWordWrap(true)
    frame.where:ClearAllPoints()
    frame.where:SetPoint("TOPLEFT", hero, "TOPLEFT", 40, -(9 + frame.action:GetStringHeight() + 3))
    frame.where:SetWidth(w - 50)
    frame.where:SetShown(msg ~= nil)
    local hh = 9 + frame.action:GetStringHeight() + (msg and (3 + frame.where:GetStringHeight()) or 0) + 10
    place(hero, 0, 0, w); hero:SetHeight(hh); hero:Show()
    local y = hh
    frame.note:Hide(); frame.qLabel:Hide(); frame.nextLabel:Hide(); frame.footer:Hide()
    frame.alerts:Reset(); frame.alerts:HideRest(); frame.quests:Reset(); frame.quests:HideRest(); frame.ups:Reset(); frame.ups:HideRest()
    frame.current:SetText(msg or ""); frame.upcoming:SetText("")
    if btnText then
        frame.emptyBtn:SetLabel(btnText)
        frame.emptyBtn:SetScript("OnClick", function() SlashCmdList.TAVERNEROUTES(btnCmd) end)
        place(frame.emptyBtn, y + 10, 0)
        frame.emptyBtn:Show()
        y = y + 10 + 24
    end
    return y
end

function PK:UpdateXPText()
    if not frame then return end
    frame.xp:SetText(self:GetXPText())
    local s = self:GetXPStats()
    local maxLvl = UnitLevel("player") >= (GetMaxPlayerLevel and GetMaxPlayerLevel() or 60)
    frame.xpBar:SetProgress(maxLvl and 1 or (s.pct / 100), C.accent, (not maxLvl) and (s.restedPct / 100) or 0, { C.rested[1], C.rested[2], C.rested[3], 0.45 })
end

-- Icône de la classe du personnage connecté, en tête de la fenêtre. Petit losange doré : route adaptée à la classe
-- ou à la race (enregistrée avec un autre personnage). Survol : classe, race et origine de la route.
local function nomClasse(c) return c and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]) or c end

function PK:IconeClasse(g)
    local b = frame and frame.classe
    if not b then return end
    local _, classe = UnitClass("player")
    local tc = classe and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classe]
    if not tc or (self.db and self.db.ui and self.db.ui.iconeClasse == false) then
        b:Hide(); frame.mark:Show()
        frame.title:ClearAllPoints(); frame.title:SetPoint("LEFT", frame.mark, "RIGHT", 5, 0)
        return
    end
    b.icone:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    b.icone:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
    if (g and (g.adaptee or g.adapteeRace)) then b.adaptee:Show() else b.adaptee:Hide() end
    b.guide = g
    b:Show(); frame.mark:Hide()
    frame.title:ClearAllPoints(); frame.title:SetPoint("LEFT", b, "RIGHT", 6, 0)
end

function PK:InfoClasse(owner)
    local classeNom, classe = UnitClass("player")
    local raceNom = UnitRace("player")
    local g = owner.guide
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    local c = classe and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classe]
    GameTooltip:AddLine((classeNom or "?") .. (raceNom and (" · " .. raceNom) or ""), c and c.r or 1, c and c.g or 0.82, c and c.b or 0)
    if not g then
        GameTooltip:AddLine(L("Aucun guide chargé"), 0.7, 0.7, 0.7)
    elseif g.adaptee or g.adapteeRace then
        GameTooltip:AddLine(L("Route adaptée à ton personnage"), 1, 0.82, 0.25)
        local origine = nomClasse(g.classeOrigine) or ""
        if g.raceOrigine and g.adapteeRace then origine = origine .. " · " .. tostring(g.raceNom or g.raceOrigine) end
        if origine ~= "" then GameTooltip:AddLine(LF("Enregistrée avec : %s", origine), 0.7, 0.7, 0.7, true) end
        GameTooltip:AddLine(L("Quêtes de classe ajoutées, quêtes réservées aux autres retirées."), 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine(L("Route jouée avec ta classe"), 0.4, 0.85, 0.4)
    end
    GameTooltip:Show()
end

function PK:UpdateUI()
    if not frame then return end
    if not self.db.ui.shown then
        frame:Hide()
        if self.UpdateTracker then self:UpdateTracker() end
        return
    end
    frame:Show()
    if self.ShowDockedTab and self:ShowDockedTab() then return end
    local w = frame:GetWidth()
    local compact = self.db.ui.compact
    frame.compactBtn.label:SetText(compact and "+" or "–")
    frame.emptyBtn:Hide()
    frame.where:SetWordWrap(false)

    local g = self.currentGuide
    local content, frac = 0, 0
    self:IconeClasse(g)
    if not g then
        frame.title:SetText("TaverneRoutes")
        frame.range:SetText("")
        frame.counter:SetText(L("Aucun guide"))
        content = emptyState(L("Aucun guide chargé"), L("TaverneRoutes détecte ta race, ta classe et ton niveau et choisit le bon guide."),
            L("Détecter mon guide"), "detect")
    elseif self.finished then
        frame.title:SetText(g.name and L(g.name):gsub("%s*%(.-%)$", "") or g.id)
        frame.range:SetText(g.minLevel and g.maxLevel and (g.minLevel .. "-" .. g.maxLevel) or "")
        frame.counter:SetText(L("Guide terminé"))
        frac = 1
        content = emptyState(L("Guide terminé !"), g.next and L("Le guide suivant de ta route est prêt.") or L("Fin de la route."),
            g.next and L("Guide suivant") or nil, g.next and ("load " .. g.next) or nil)
    else
        local step, i = self:GetCurrentStep()
        local name = g.name and L(g.name) or g.id
        frame.title:SetText((name:gsub("%s*%(.-%)$", "")))
        frame.range:SetText(name:match("%((.-)%)$") or "")
        local pos, total = self:VisibleStepPos(g, i)
        frac = total > 0 and (pos - 1) / total or 0
        -- chapitre du guide de 1 à 60 (TaverneTrace 1.9) : rang du chapitre et tranche ; sinon, route enregistrée en
        -- plusieurs séances et lue d'un seul tenant : séance de l'étape en cours
        local partie = ""
        local ch = g.chapitre
        if type(ch) == "table" and ch.rang and ch.total then
            local t = PK.TRANCHES[ch.tranche or 0]
            partie = "  ·  " .. LF("chapitre %d/%d", ch.rang, ch.total)
                .. (t and ("  ·  " .. LF("tranche %d-%d", t[1], t[2])) or "")
        elseif step and step.partie and step.parties and step.parties > 1 then
            partie = "  ·  " .. LF("séance %d/%d", step.partie, step.parties)
        end
        frame.counter:SetText(LF("Étape %d / %d", pos, total) .. partie)
        content = fillStep(step, i, compact)
    end
    local reste = w - (frame.classe:IsShown() and 166 or 150)
    frame.title:SetWidth(reste)
    local tw = frame.title.GetUnboundedStringWidth and frame.title:GetUnboundedStringWidth() or frame.title:GetStringWidth()
    frame.title:SetWidth(math.min(reste, tw + 2))
    frame.progress:SetWidth(w - 2)
    frame.progress:SetProgress(frac)

    -- badges
    frame.modeBadge:Set(self:IsHardcore() and "Hardcore" or L("Normal"), self:IsHardcore() and C.danger or C.muted)
    local n = (self.char and self.char.mates and self.char.roles and self.GroupSize) and self:GroupSize() or 1
    if n >= 2 then
        frame.groupBadge:Set(n == 2 and L("Duo") or LF("Groupe %d", n), C.group); frame.groupBadge:Show()
    else
        frame.groupBadge:Hide()
    end

    -- zone de défilement
    -- la barre d'onglets (en haut) décale le contenu de la fenêtre
    local tabsH = self.TabsHeight and self:TabsHeight() or 0
    local top = HEADER_H + 2 + tabsH + (compact and 8 or 24)
    frame.counter:ClearAllPoints()
    frame.counter:SetPoint("TOPLEFT", frame.progress, "BOTTOMLEFT", PAD - 1, -7 - tabsH)
    frame.modeBadge:ClearAllPoints()
    frame.modeBadge:SetPoint("TOPRIGHT", frame.progress, "BOTTOMRIGHT", -PAD + 1, -5 - tabsH)
    frame.counter:SetShown(not compact)
    frame.modeBadge:SetShown(not compact)
    if compact then frame.groupBadge:Hide() end
    frame.scroll:ClearAllPoints()
    frame.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -top)
    frame.scroll:SetWidth(inner())
    frame.scrollChild:SetWidth(inner())
    -- hauteur minimale : l'action seule ne suffit pas (quêtes et objectifs doivent rester visibles)
    local maxH = compact and 400 or math.max(160, self.db.ui.maxHeight or 300)
    local visible = math.min(content, maxH)
    frame.scroll:SetHeight(math.max(visible, 1))
    frame.scrollChild:SetHeight(math.max(content, 1))
    local key = self.lastStepKey
    if key ~= frame.scrollKey then
        frame.scrollKey = key
        frame.scroll:SetVerticalScroll(0)
    else
        local cur = frame.scroll:GetVerticalScroll() or 0
        frame.scroll:SetVerticalScroll(math.max(0, math.min(cur, content - visible)))
    end
    frame.scrollRange = math.max(0, content - visible)
    frame.more:SetShown(frame.scrollRange > 0 and (frame.scroll:GetVerticalScroll() or 0) < frame.scrollRange)
    frame.more:ClearAllPoints()
    frame.more:SetPoint("TOPRIGHT", frame, "TOPLEFT", PAD + inner(), -(top + visible + 3))

    -- pied
    self:UpdateXPText()
    local party = (not compact) and self.GetPartyText and self:GetPartyText() or ""
    local forecast = (not compact) and self.GetForecastText and self:GetForecastText() or nil
    frame.party:SetText(party)
    frame.forecast:SetText(forecast or "")
    local y = top + visible + (frame.scrollRange > 0 and 16 or 10)
    local tip = (not compact) and self.GetTipText and self:GetTipText() or nil
    if tip then
        frame.tip:ClearAllPoints()
        frame.tip:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
        frame.tip:SetWidth(inner())
        frame.tip.text:SetWidth(inner())
        frame.tip.text:SetText(tip)
        local h = frame.tip.text:GetStringHeight()
        frame.tip:SetHeight(h)
        frame.tip:Show()
        y = y + h + 4
    else
        frame.tip:Hide()
    end
    for _, fs in ipairs({ frame.party, frame.forecast }) do
        if (fs:GetText() or "") ~= "" then
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
            fs:SetWidth(inner())
            fs:Show()
            y = y + fs:GetStringHeight() + 3
        else
            fs:Hide()
        end
    end
    frame.xpBar:ClearAllPoints()
    frame.xpBar:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -(y + 2))
    frame.xpBar:SetWidth(inner())
    self:UpdateXPText()
    frame.xp:ClearAllPoints()
    frame.xp:SetPoint("TOPLEFT", frame.xpBar, "BOTTOMLEFT", 0, -4)
    frame.xp:SetWidth(inner())
    frame.xp:SetShown(not compact)
    y = y + 6 + (compact and 4 or (4 + frame.xp:GetStringHeight())) + PAD - 2
    self.uiChrome = y - visible
    if not PK.sizing then frame:SetHeight(y) end -- pendant le redimensionnement, la poignée décide
    if self.UpdateTracker then self:UpdateTracker() end
end

-- Molette sans Ctrl : faire défiler l'étape
function PK:ScrollSteps(delta)
    if not frame or not frame.scrollRange or frame.scrollRange <= 0 then return end
    local cur = frame.scroll:GetVerticalScroll() or 0
    local new = math.max(0, math.min(frame.scrollRange, cur - delta * 30))
    frame.scroll:SetVerticalScroll(new)
    frame.more:SetShown(new < frame.scrollRange)
end

-- Texte affiché (tests, lecteurs) : action + alertes + quêtes
function PK:GetDisplayedText()
    if not frame then return "" end
    return table.concat({ frame.action:GetText() or "", frame.current:GetText() or "", frame.upcoming:GetText() or "" }, "\n")
end

---------------------------------------------------------------------------
-- Titre de chapitre : au début de chaque chapitre du guide de 1 à 60, son nom en grand au milieu de l'écran pendant
-- deux secondes, puis fondu (/tr titres non pour le couper)
---------------------------------------------------------------------------
PK.TRANCHES = { { 1, 20 }, { 20, 30 }, { 30, 40 }, { 40, 50 }, { 50, 60 } }

local titreChapitre
function PK:AnnoncerChapitre(g)
    if not (g and type(g.chapitre) == "table") or (self.db and self.db.titresChapitre == false) then return end
    if not titreChapitre then
        local f = CreateFrame("Frame", "TaverneRoutesTitreChapitre", UIParent)
        f:SetSize(900, 90)
        f:SetPoint("TOP", UIParent, "TOP", 0, -170)
        f:SetFrameStrata("HIGH")
        f:EnableMouse(false)
        f.sur = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.sur:SetPoint("TOP", 0, 0)
        f.sur:SetTextColor(0.91, 0.78, 0.56)
        f.nom = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        f.nom:SetPoint("TOP", f.sur, "BOTTOM", 0, -6)
        f.nom:SetTextColor(1, 0.93, 0.78)
        f.nom:SetShadowOffset(2, -2)
        f:Hide()
        f:SetScript("OnUpdate", function(self, dt)
            self.t = (self.t or 0) + dt
            if self.t < 0.4 then self:SetAlpha(self.t / 0.4)
            elseif self.t < 2.4 then self:SetAlpha(1)
            elseif self.t < 3.4 then self:SetAlpha(1 - (self.t - 2.4))
            else self:Hide() end
        end)
        titreChapitre = f
    end
    local ch = g.chapitre
    local t = self.TRANCHES[ch.tranche or 0]
    titreChapitre.sur:SetText((t and LF("Tranche %d-%d", t[1], t[2]) .. "  ·  " or "") .. LF("Chapitre %d", ch.rang or 1))
    titreChapitre.nom:SetText(L(ch.nom or g.name or ""))
    titreChapitre.t = 0
    titreChapitre:SetAlpha(0)
    titreChapitre:Show()
end
