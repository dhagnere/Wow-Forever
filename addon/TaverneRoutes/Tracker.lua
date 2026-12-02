-- TaverneRoutes - Suivi des quêtes façon Questie
-- Fond transparent (visible au survol), quêtes groupées par zone, [niveau] en couleur de difficulté,
-- objectifs « 4/10 Vermine kobold » colorés du rouge au vert, lignes cliquables avec surbrillance.
local _, PK = ...
local L, LF = PK.L, PK.LF

local WIDTH = 340
local PADDING = 8
local tracker
local rows = {}   -- réserve de lignes réutilisées

local C_TITLE, C_NOW, C_DIM, C_OFF, C_DONE = "|cffffd100", "|cff40ff40", "|cff9a9a9a", "|cffb0b0b0", "|cff40ff40"

---------------------------------------------------------------------------
-- Planification : où le guide fait terminer ou rendre chaque quête
---------------------------------------------------------------------------
local function plannedSteps()
    local plan = {}
    local g = PK.currentGuide
    if not g then return plan end
    for i = PK.char.stepIndex, #g.steps do
        local step = g.steps[i]
        if PK:IsOwnStep(step) then
            for _, key in ipairs({ "complete", "turnin" }) do
                for _, q in ipairs(step[key] or {}) do
                    plan[q] = plan[q] or {}
                    if not plan[q][key] then plan[q][key] = i end
                end
            end
        end
    end
    for q, p in pairs(plan) do
        local entry = PK.questLog[q]
        if entry and entry.complete then p.index = p.turnin or p.complete
        else p.index = p.complete or p.turnin end
    end
    local nextId, depth = g.next, 0
    while nextId and PK.guides[nextId] and depth < 3 do
        local ng = PK.guides[nextId]
        for _, step in ipairs(ng.steps) do
            for _, key in ipairs({ "complete", "turnin" }) do
                for _, q in ipairs(step[key] or {}) do
                    if not plan[q] or not plan[q].index then plan[q] = { guide = ng } end
                end
            end
        end
        nextId, depth = ng.next, depth + 1
    end
    return plan
end

local function whenText(p, currentIndex)
    if not p then return C_OFF .. L("hors guide") .. "|r" end
    if p.guide then return C_DIM .. L("plus tard") .. "|r" end
    if p.index == currentIndex then return C_NOW .. L("maintenant") .. "|r" end
    return C_DIM .. LF("étape %d", (PK:VisibleStepPos(PK.currentGuide, p.index))) .. "|r"
end

-- Étape (de ce guide ou des suivants) où la quête est rendue : PNJ et position
function PK:FindTurnIn(q)
    local g, depth = self.currentGuide, 0
    while g and depth < 4 do
        for _, step in ipairs(g.steps) do
            for _, t in ipairs(step.turnin or {}) do
                if t == q and step.at then
                    return L(step.npc), step.map or g.map, step.at[1], step.at[2]
                end
            end
        end
        g, depth = g.next and self.guides[g.next], depth + 1
    end
end

---------------------------------------------------------------------------
-- Couleurs et format
---------------------------------------------------------------------------
local function hex(r, g, b)
    return string.format("|cff%02x%02x%02x", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
end

-- couleur de difficulté (rouge, orange, jaune, vert, gris), comme dans le journal de quêtes
local function difficultyColor(level)
    if not level or level <= 0 then return "|cffffffff" end
    if GetQuestDifficultyColor then
        local c = GetQuestDifficultyColor(level)
        if c and c.r then return hex(c.r, c.g, c.b) end
    end
    local diff = level - UnitLevel("player")
    if diff >= 5 then return "|cffff1a1a" end
    if diff >= 3 then return "|cffff8040" end
    if diff >= -2 then return "|cffffff00" end
    if diff >= -7 then return "|cff40c040" end
    return "|cff808080"
end

-- avancement : rouge -> jaune -> vert
local function progressColor(a, b, done)
    if done then return "|cff40c040" end
    if not a or not b or b == 0 then return "|cffffffff" end
    local r = a / b
    if r < 0.5 then return hex(1, 0.25 + r * 1.5, 0.25) end
    return hex(1 - (r - 0.5) * 1.6, 1, 0.25)
end

-- « Vermine kobold tuée : 4/10 » -> « 4/10 Vermine kobold tuée » (format Questie)
local function formatObjective(text, done)
    local label, a, b = text:match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
    a, b = tonumber(a), tonumber(b)
    local color = progressColor(a, b, done)
    if label and a then
        return color .. a .. "/" .. b .. "|r " .. (done and "|cff808080" or "|cffd0d0d0") .. label .. "|r"
    end
    return color .. text .. "|r"
end

---------------------------------------------------------------------------
-- Contenu : liste de lignes { kind, text, q, zone }
---------------------------------------------------------------------------
function PK:BuildTrackerRows()
    local db = self.db.tracker
    db.collapsedZones = db.collapsedZones or {}
    db.collapsedQuests = db.collapsedQuests or {}
    local plan = plannedSteps()
    local current = self.char and self.char.stepIndex or 1

    local zones, order = {}, {}
    for q, entry in pairs(self.questLog) do
        local z = entry.zone or L("Autres")
        if not zones[z] then zones[z] = {}; order[#order + 1] = z end
        local p = plan[q]
        zones[z][#zones[z] + 1] = { q = q, entry = entry, plan = p,
            order = (p and p.index) or (p and p.guide and 10000) or 20000 }
    end
    local here = GetRealZoneText and GetRealZoneText() or nil
    table.sort(order, function(a, b)
        if a == here then return true end
        if b == here then return false end
        return a < b
    end)

    local out = {}
    for _, z in ipairs(order) do
        local list = zones[z]
        table.sort(list, function(a, b)
            if a.order ~= b.order then return a.order < b.order end
            return a.q < b.q
        end)
        local folded = db.collapsedZones[z]
        out[#out + 1] = { kind = "zone", zone = z,
            text = C_TITLE .. (folded and "+ " or "– ") .. z .. "|r " .. C_DIM .. "(" .. #list .. ")|r" }
        if not folded then
            for _, e in ipairs(list) do
                local entry, q = e.entry, e.q
                local lvl = (entry.level and entry.level > 0) and ("[" .. entry.level .. "] ") or ""
                local name = difficultyColor(entry.level) .. lvl .. (entry.title or self:GetQuestName(q)) .. "|r"
                local tags = { whenText(e.plan, current) }
                if self.PartnerMissing and self:PartnerMissing(q) then tags[#tags + 1] = L("|cffff8040duo : manquante|r") end
                if self.focus and self.focus.q == q then tags[#tags + 1] = L("|cff7fd4ff> fléchée|r") end
                local folded_q = db.collapsedQuests[q]
                out[#out + 1] = { kind = "quest", q = q,
                    text = name .. (folded_q and C_DIM .. " (…)|r" or ""),
                    tag = table.concat(tags, C_DIM .. " · |r") }
                if not folded_q then
                    if entry.complete then
                        local npc = self:FindTurnIn(q)
                        out[#out + 1] = { kind = "info", q = q,
                            text = C_DONE .. L("Terminée") .. "|r " .. C_DIM .. (npc and LF("— à rendre à %s", npc) or L("— à rendre")) .. "|r" }
                    else
                        for _, obj in ipairs(self:GetObjectives(q) or {}) do
                            out[#out + 1] = { kind = "objective", q = q, text = formatObjective(obj.text, obj.done) }
                        end
                    end
                end
            end
        end
    end
    return out
end

-- version texte (tests)
function PK:GetTrackerLines()
    local lines, count = {}, 0
    for _, r in ipairs(self:BuildTrackerRows()) do
        lines[#lines + 1] = r.text .. (r.tag and ("  " .. r.tag) or "")
        if r.kind == "quest" then count = count + 1 end
    end
    return lines, count
end

---------------------------------------------------------------------------
-- Actions sur une quête
---------------------------------------------------------------------------
function PK:FocusQuest(q)
    local entry = self.questLog[q]
    if not entry then return end
    if self.focus and self.focus.q == q then
        self:ClearFocus()
        self:Print(L("Flèche : retour à l'étape en cours."))
        self:UpdateTracker()
        return
    end
    local label, map, x, y
    if entry.complete then
        label, map, x, y = self:FindTurnIn(q)
        label = label and LF("Rendre à %s", label) or nil
    end
    if not map and self.questArea and self.questArea[q] then
        local a = self.questArea[q]
        map, x, y = a[1], a[2], a[3]
        label = entry.title
    end
    if not map then
        self:Print(LF("Pas de position connue pour « %s ».", entry.title or q))
        return
    end
    self:SetFocus(map, x, y, label or entry.title)
    self.focus.q = q
    self:Print(LF("Flèche vers : %s. Reclique sur la quête pour revenir à l'étape.", label or entry.title))
    self:UpdateTracker()
end

local function linkQuest(entry)
    if not (ChatEdit_InsertLink and GetQuestLink) then return end
    local ok, link = pcall(GetQuestLink, entry.index)
    if ok and link then ChatEdit_InsertLink(link) end
end

local function openLog(entry)
    if SelectQuestLogEntry then SelectQuestLogEntry(entry.index) end
    if QuestLog_SetSelection then pcall(QuestLog_SetSelection, entry.index) end
    if QuestLogFrame and ShowUIPanel then ShowUIPanel(QuestLogFrame) end
    if QuestLog_Update then pcall(QuestLog_Update) end
end

local function onRowClick(row, button)
    local r = row.data
    if not r then return end
    local db = PK.db.tracker
    if r.kind == "zone" then
        db.collapsedZones[r.zone] = not db.collapsedZones[r.zone] or nil
    elseif r.q then
        local entry = PK.questLog[r.q]
        if not entry then return end
        if button == "RightButton" then
            db.collapsedQuests[r.q] = not db.collapsedQuests[r.q] or nil
        elseif IsShiftKeyDown() then
            linkQuest(entry); return
        elseif IsControlKeyDown() then
            openLog(entry); return
        else
            PK:FocusQuest(r.q); return
        end
    end
    PK:UpdateTracker()
end

local function showBackdrop(on)
    if not tracker then return end
    local S = PK.S
    local solid = PK.db.tracker.background
    local vis = (solid or on) and not tracker.pkDocked
    local t, a = S.BgTheme(), S.BgAlpha()
    S.TintWindow(tracker, t.bg, vis and 0.9 * a or 0, vis and 0.08 * math.min(1, a * 2) or 0)
    if tracker.headBg then
        tracker.headBg:SetColorTexture(t.head[1], t.head[2], t.head[3], 1)
        tracker.headBg:SetAlpha(vis and a or 0)
    end
end
function PK:RefreshTrackerBackground() showBackdrop(false) end

local function onRowEnter(row)
    showBackdrop(true)
    row.hl:Show()
    local r = row.data
    if not r or not r.q or not GameTooltip then return end
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    local entry = PK.questLog[r.q]
    GameTooltip:SetText(entry and entry.title or PK:GetQuestName(r.q), 1, 0.82, 0)
    local goal = PK.questGoal and PK.questGoal[r.q]
    if goal then GameTooltip:AddLine(L(goal), 1, 1, 1, true) end
    for _, how in ipairs(PK:HowLines(r.q)) do GameTooltip:AddLine("» " .. how, 0.78, 0.78, 1, true) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L("Clic : flèche vers l'objectif (ou le rendu)"), 0.6, 0.6, 0.6)
    GameTooltip:AddLine(L("Clic droit : replier · Maj+clic : lien · Ctrl+clic : journal"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function onRowLeave(row)
    row.hl:Hide()
    if GameTooltip then GameTooltip:Hide() end
    if tracker and not tracker:IsMouseOver() then showBackdrop(false) end
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local FONTS = { zone = "small", quest = "body", objective = "small", info = "small" }

local function getRow(i)
    if rows[i] then return rows[i] end
    local b = CreateFrame("Button", nil, tracker.content)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.hl = b:CreateTexture(nil, "BACKGROUND")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    b.hl:Hide()
    b.text = PK.S.Text(b, "body")
    b.text:SetPoint("TOPLEFT")
    b.tag = PK.S.Text(b, "tiny", PK.S.C.muted)
    b.tag:SetPoint("TOPRIGHT", 0, -1)
    b.tag:SetJustifyH("RIGHT")
    b.tag:SetWordWrap(false)
    b:SetScript("OnClick", onRowClick)
    b:SetScript("OnEnter", onRowEnter)
    b:SetScript("OnLeave", onRowLeave)
    rows[i] = b
    return b
end

local function createTracker()
    local S = PK.S
    local f = S.Panel("TaverneRoutesTracker", UIParent, WIDTH, 60)
    f:SetClampedToScreen(true)

    -- en-tête : titre, nombre de quêtes, bouton réduire
    f.headBg = S.Rect(f, S.C.head, "BACKGROUND")
    f.headBg:SetPoint("TOPLEFT", 1, -1); f.headBg:SetPoint("TOPRIGHT", -1, -1); f.headBg:SetHeight(24)
    f.title = S.Text(f, "small", S.C.text)
    f.title:SetPoint("TOPLEFT", PADDING + 2, -6)
    f.title:SetWordWrap(false)

    f.toggle = S.IconButton(f, "–", L("Réduire / déplier le suivi"), function()
        PK.db.tracker.minimized = not PK.db.tracker.minimized
        PK:UpdateTracker()
    end, 20)
    f.toggle:SetPoint("TOPRIGHT", -3, -3)

    f.content = CreateFrame("Frame", nil, f)
    f.content:SetPoint("TOPLEFT", f, "TOPLEFT", PADDING, -32)
    f.content:SetSize(WIDTH - 2 * PADDING, 10)
    f.body = f.content -- nom utilisé par la mise en page
    f.pkBodyTop = 32
    f.pkChrome = { f.headBg, f.title, f.toggle }

    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if PK.db.tracker.detached and not PK.db.ui.locked then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        PK.db.tracker.point = { point, relPoint, x, y }
    end)
    f:SetScript("OnEnter", function() showBackdrop(true) end)
    f:SetScript("OnLeave", function(self) if not self:IsMouseOver() then showBackdrop(false) end end)
    return f
end

-- Position : collé sous le guide, ou libre à l'endroit choisi
function PK:AnchorTracker()
    if not tracker or tracker.pkDocked then return end
    local db = self.db.tracker
    tracker:ClearAllPoints()
    if db.detached and db.point then
        tracker:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
    elseif db.detached and self.frame then
        tracker:SetPoint("TOPLEFT", self.frame, "BOTTOMLEFT", 0, -4)
        local left, top = tracker:GetLeft(), tracker:GetTop()
        if left and top then
            tracker:ClearAllPoints()
            tracker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            db.point = { "TOPLEFT", "BOTTOMLEFT", left, top }
        end
    elseif self.frame then
        tracker:SetPoint("TOPLEFT", self.frame, "BOTTOMLEFT", 0, -4)
    else
        tracker:SetPoint("RIGHT", UIParent, "RIGHT", -40, -40)
    end
end

function PK:ToggleTrackerAttach()
    local db = self.db.tracker
    db.detached = not db.detached
    if db.detached then db.point = nil end
    self:AnchorTracker()
    if self.ApplyLayout then self:ApplyLayout() end
    self:Print(db.detached and L("Suivi des quêtes détaché : déplace-le où tu veux (clic gauche maintenu).")
        or L("Suivi des quêtes recollé sous la fenêtre du guide."))
end

function PK:ToggleTrackerBackground()
    self.db.tracker.background = not self.db.tracker.background
    showBackdrop(false)
    self:Print(self.db.tracker.background and L("Suivi : fond toujours visible.") or L("Suivi : fond visible seulement au survol."))
end

PK:OnInit(function()
    if PK.db.tracker == nil then PK.db.tracker = { shown = true } end
    if PK.db.tracker.detached == nil then PK.db.tracker.detached = true end
    -- v0.7 : masqué par défaut (les étapes montrent déjà objectifs et « sur le chemin ») ; /tr tracker l'affiche
    if not PK.db.tracker.v7 then PK.db.tracker.v7 = true; PK.db.tracker.shown = false end
    tracker = createTracker()
    PK.tracker = tracker
    PK:AnchorTracker()
    showBackdrop(false)
end)

function PK:UpdateTracker()
    if not tracker then return end
    local db = self.db.tracker
    local docked = self.IsDocked and self:IsDocked("quests")
    if docked then
        if not self:TabShown("quests") then tracker:Hide(); return end
    elseif not db.shown or not self.db.ui.shown then tracker:Hide(); return end
    local data = self:BuildTrackerRows()
    local count = 0
    for _, r in ipairs(data) do if r.kind == "quest" then count = count + 1 end end
    if count == 0 and not docked then tracker:Hide(); return end
    if count == 0 then data = { { kind = "info", text = "|cff9a9a9a" .. L("Aucune quête dans ton journal.") .. "|r" } } end
    local minimized = db.minimized and not docked
    tracker:Show()
    tracker.title:SetText(L("Quêtes en cours") .. "  " .. PK.S.Color(PK.S.C.faint, count .. "/20"))
    tracker.toggle.label:SetText(db.minimized and "+" or "–")

    local width = tracker.content:GetWidth()
    local y, shown = 0, 0
    if not minimized then
        for i, r in ipairs(data) do
            local row = getRow(i)
            row.data = r
            row.text:SetFontObject(PK.S.Fonts[FONTS[r.kind] or "small"])
            row.text:SetJustifyH("LEFT")
            local indent = (r.kind == "zone" and 0) or (r.kind == "quest" and 6) or 18
            row.tag:SetText(r.tag or "")
            local tagW = r.tag and (row.tag:GetStringWidth() + 8) or 0
            row.text:SetWidth(math.max(60, width - indent - tagW))
            row.text:SetText(r.text)
            local h = math.max(row.text:GetStringHeight(), r.tag and row.tag:GetStringHeight() or 0) + 2
            if r.kind == "zone" and i > 1 then y = y + 6 end
            if r.kind == "quest" and data[i - 1] and data[i - 1].kind ~= "zone" then y = y + 3 end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", tracker.content, "TOPLEFT", indent, -y)
            row:SetSize(width - indent, h)
            row:Show()
            y = y + h
            shown = i
        end
    end
    for i = shown + 1, #rows do rows[i]:Hide(); rows[i].data = nil end
    tracker.content:SetHeight(math.max(1, y))
    tracker:SetHeight(minimized and 26 or (32 + y + PADDING))
    if docked then self:RefreshDock() end
end

-- Message quand une quête devient prête à rendre
local wasComplete = {}
PK:On("QUEST_LOG_UPDATE", function()
    C_Timer.After(0.2, function()
        for q, entry in pairs(PK.questLog) do
            if entry.complete and wasComplete[q] == false then
                local npc = PK:FindTurnIn(q)
                local title = entry.title or PK:GetQuestName(q)
                PK:Notify(npc and LF("|cff40ff40Objectifs terminés|r : %s » à rendre à %s", title, npc)
                    or LF("|cff40ff40Objectifs terminés|r : %s", title), "done" .. q)
            end
            wasComplete[q] = entry.complete
        end
        PK:UpdateTracker()
    end)
end)
PK:On("ZONE_CHANGED_NEW_AREA", function() PK:UpdateTracker() end)
