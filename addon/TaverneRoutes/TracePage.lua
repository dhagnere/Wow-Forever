-- TaverneRoutes - Onglet « Enregistrer » : les routes de TaverneTrace, prêtes à suivre ou à exporter.
local _, PK = ...
local L, LF = PK.L, PK.LF
local S = PK.S
local C = S.C

local MAX_ROWS = 12

local function traceAddon()
    return _G.TaverneTrace
end

local function state()
    local tt = traceAddon()
    if not tt then return "absent" end
    if tt.recording then return "recording" end
    if tt.rec and #(tt.rec.steps or {}) > 0 then return "paused" end
    return "idle"
end

function PK:BuildTracePage(p, w)
    p.label = S.Section(p, L("ENREGISTREMENT DES ROUTES"))
    p.label:SetPoint("TOPLEFT", 0, 0)

    p.stateText = S.Text(p, "small", C.muted)
    p.stateText:SetPoint("TOPLEFT", 0, -20)
    p.stateText:SetWidth(w)

    p.toggle = S.Button(p, L("Démarrer"), 120, function()
        local tt = traceAddon()
        if tt then
            tt:Toggle()
            p:Refresh()
        else
            PK:Print(L("TaverneTrace n'est pas installé."))
        end
    end, true)

    p.exportLast = S.Button(p, L("Exporter la dernière"), 150, function()
        local tt = traceAddon()
        if tt then tt:Export() end
    end)

    p.refresh = S.Button(p, L("Actualiser"), 100, function() p:Refresh() end)
    p.toggle:SetPoint("TOPLEFT", 0, -52)
    p.exportLast:SetPoint("LEFT", p.toggle, "RIGHT", 6, 0)
    p.refresh:SetPoint("LEFT", p.exportLast, "RIGHT", 6, 0)

    p.label2 = S.Section(p, L("MES ROUTES"))
    p.label2:SetPoint("TOPLEFT", 0, -90)

    p.empty = S.Text(p, "small", C.faint)
    p.empty:SetPoint("TOPLEFT", 0, -110)
    p.empty:SetWidth(w)
    p.empty:SetText(L("Aucune route enregistrée. Clique sur Démarrer puis joue : chaque quête prise, faite ou rendue devient une étape."))

    p.rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Button", nil, p)
        row:SetHeight(26)
        row:SetPoint("TOPLEFT", 0, -(112 + (i - 1) * 26))
        row:SetWidth(w)
        row.hl = S.Rect(row, C.hover, "BACKGROUND")
        row.hl:SetAllPoints()
        row.hl:Hide()
        row.name = S.Text(row, "small", C.text)
        row.name:SetPoint("LEFT", 8, 0)
        row.name:SetWordWrap(false)
        row.info = S.Text(row, "tiny", C.faint)
        row.info:SetPoint("RIGHT", -8, 0)
        row.info:SetJustifyH("RIGHT")
        row:SetScript("OnEnter", function(self) self.hl:Show() end)
        row:SetScript("OnLeave", function(self) self.hl:Hide() end)
        row:SetScript("OnClick", function(self, mouseButton)
            if not self.routeId then return end
            local tt = traceAddon()
            if not tt then return end
            if mouseButton == "RightButton" then
                tt:Export(self.routeId)
            else
                tt:LoadRoute(self.routeId)
            end
        end)
        p.rows[i] = row
    end

    p.hint = S.Text(p, "tiny", C.faint)
    p.hint:SetPoint("TOPLEFT", 0, -(112 + MAX_ROWS * 26 + 8))
    p.hint:SetWidth(w)
    p.hint:SetText(L("Clic sur une route : la charger dans TaverneRoutes. Clic droit : l'exporter. Les routes s'enregistrent aussi avec /tt."))

    function p:Refresh()
        local tt = traceAddon()
        local st = state()
        if not tt then
            self.stateText:SetText(L("TaverneTrace n'est pas installé : copie son dossier dans Interface/AddOns pour enregistrer des routes."))
            self.toggle:SetLabel(L("Démarrer"))
            self.toggle:Disable()
            self.exportLast:Disable()
        else
            self.toggle:Enable()
            self.exportLast:Enable()
            if st == "recording" then
                self.stateText:SetText(LF("TaverneTrace enregistre (%d étapes). Clique sur Arrêter pour créer la route.", #(tt.rec.steps or {})))
                self.toggle:SetLabel(L("Arrêter"))
            elseif st == "paused" then
                self.stateText:SetText(LF("Enregistrement en pause (%d étapes). Démarrer pour reprendre, /tt stop pour enregistrer.", #(tt.rec.steps or {})))
                self.toggle:SetLabel(L("Reprendre"))
            else
                self.stateText:SetText(L("TaverneTrace est prêt. Démarrer note les quêtes, les PNJ et les positions pendant que tu joues."))
                self.toggle:SetLabel(L("Démarrer"))
            end
        end

        local ids = {}
        if tt and tt.db and tt.db.routes then
            for id in pairs(tt.db.routes) do ids[#ids + 1] = id end
        end
        table.sort(ids)
        self.empty:SetShown(#ids == 0)
        for i, row in ipairs(self.rows) do
            local id = ids[#ids - i + 1]
            local guide = id and tt.db.routes[id]
            if guide then
                row.routeId = id
                row.name:SetText(guide.name or id)
                row.info:SetText(LF("%d étapes", #(guide.steps or {})))
                row:Show()
            else
                row.routeId = nil
                row:Hide()
            end
        end
        self.hint:SetPoint("TOPLEFT", 0, -(112 + math.max(1, math.min(#ids, MAX_ROWS)) * 26 + 8))
    end
end
