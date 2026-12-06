-- TaverneRoutes - Objectifs de l'étape affichés sous la flèche TomTom.
-- Reprend les quêtes de l'étape (à prendre, à faire, à rendre) avec leur avancement.
local ADDON, PK = ...
local L = PK.L
local S = PK.S
local C = S.C

local MAX_ROWS = 5
local panel, rows = nil, {}
local driver
local elapsed = 0

local function ensure()
    if panel then return end
    panel = CreateFrame("Frame", "TaverneRoutesObjectives", UIParent)
    panel:SetSize(280, 30)
    panel:SetFrameStrata("HIGH")
    panel:SetFrameLevel(50)
    panel:EnableMouse(false)
    S.Skin(panel, { 0.008, 0.008, 0.012, 0.88 }, { C.accent[1], C.accent[2], C.accent[3], 0.45 })

    panel.diamond = S.Diamond(panel, 7, C.accent)
    panel.diamond:SetPoint("TOPLEFT", 8, -8)
    panel.head = S.Display(panel, 10, C.gold)
    panel.head:SetPoint("LEFT", panel.diamond, "RIGHT", 5, 0)
    panel.head:SetText("OBJECTIFS")

    for i = 1, MAX_ROWS do
        local r = CreateFrame("Frame", nil, panel)
        r:SetSize(264, 24)
        r.diamond = S.Diamond(r, 7, C.accent)
        r.diamond:SetPoint("TOPLEFT", 8, -4)
        r.name = S.Text(r, "small", C.text)
        r.name:SetPoint("TOPLEFT", 20, 0)
        r.name:SetWidth(172)
        r.name:SetWordWrap(false)
        r.state = S.Text(r, "tiny", C.gold)
        r.state:SetPoint("TOPRIGHT", -8, 1)
        r.state:SetJustifyH("RIGHT")
        r.state:SetWordWrap(false)
        r.sub = S.Text(r, "tiny", C.faint)
        r.sub:SetPoint("TOPLEFT", 20, -17)
        r.sub:SetWidth(210)
        r.sub:SetWordWrap(false)
        r.sub:Hide()
        r.bar = S.Bar(r, 2)
        r.bar:SetPoint("TOPLEFT", 20, -16)
        r.bar:SetWidth(172)
        r.bar:Hide()
        r:Hide()
        rows[i] = r
    end

    panel.more = S.Text(panel, "tiny", C.faint)
    panel.more:SetPoint("BOTTOMLEFT", 20, 4)
    panel:Hide()
    PK.ObjectivesPanel = panel
end

local function currentItems()
    local step, index = PK:GetCurrentStep()
    if not step then return nil end
    local ok, view = pcall(PK.BuildStepView, PK, step, index)
    if not ok or not view then return nil end
    return view.questItems or {}
end

local function statusFor(item)
    if item.kind == "complete" then
        if item.done then return L("Fait"), C.success, nil end
        if item.have and item.need then
            return string.format("%d/%d", item.have, item.need), C.gold, item.have / math.max(1, item.need)
        end
        return item.state or L("À faire"), C.gold, nil
    end
    local col = item.done and C.success or C.gold
    return item.state or "", col, nil
end

local function update()
    ensure()
    local arrow = _G.TomTomCrazyArrow
    local use = PK.UseTomTom and PK:UseTomTom()
    if not (use and arrow and arrow:IsShown()) then
        panel:Hide()
        return
    end

    local items = currentItems()
    if not items or #items == 0 then
        panel:Hide()
        return
    end

    local anchor = arrow.tta or arrow
    panel:ClearAllPoints()
    panel:SetPoint("TOP", anchor, "BOTTOM", 0, -4)
    panel:Show()

    local y = 22
    for i = 1, MAX_ROWS do
        local row, item = rows[i], items[i]
        if item then
            local status, col, frac = statusFor(item)
            row.name:SetText(item.name or "")
            if item.done then
                row.name:SetTextColor(C.faint[1], C.faint[2], C.faint[3])
            else
                row.name:SetTextColor(C.text[1], C.text[2], C.text[3])
            end
            row.state:SetText(status)
            row.state:SetTextColor(col[1], col[2], col[3])
            local dc = item.done and C.success or C.gold
            row.diamond:SetVertexColor(dc[1], dc[2], dc[3], 0.95)
            local sub
            if item.kind == "complete" and not item.done and item.objs and #item.objs > 1 then
                local parts = {}
                for j, obj in ipairs(item.objs) do
                    if j > 3 then parts[#parts + 1] = "…" break end
                    local label = obj.text and obj.text:sub(1, 18) or ""
                    local count = obj.have and obj.need and string.format("%d/%d", obj.have, obj.need) or ""
                    parts[#parts + 1] = count ~= "" and (count .. (label ~= "" and (" " .. label) or "")) or label
                end
                sub = table.concat(parts, "  ·  ")
            end
            if sub and sub ~= "" then
                row.sub:SetText(sub)
                row.sub:Show()
                row.bar:Hide()
            else
                row.sub:Hide()
                if frac then
                    row.bar:SetProgress(frac, col)
                    row.bar:Show()
                else
                    row.bar:Hide()
                end
            end
            local rh = (sub and sub ~= "") and 34 or 24
            row:SetHeight(rh)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y)
            row:Show()
            y = y + rh
        else
            row:Hide()
        end
    end

    local extra = #items - MAX_ROWS
    if extra > 0 then
        panel.more:SetText(string.format("+%d autre%s", extra, extra > 1 and "s" or ""))
        panel.more:Show()
        y = y + 12
    else
        panel.more:Hide()
    end
    panel:SetHeight(y + 4)
end

function PK:UpdateObjectives() update() end

driver = CreateFrame("Frame")
for _, event in ipairs({
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA",
    "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "QUEST_WATCH_UPDATE",
}) do
    pcall(driver.RegisterEvent, driver, event)
end
driver:SetScript("OnEvent", function() update() end)
driver:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < 0.5 then return end
    elapsed = 0
    update()
end)

-- suit les changements d'étape / de cap
PK:OnInit(function()
    local base = PK.UpdateUI
    if base then
        PK.UpdateUI = function(self, ...)
            base(self, ...)
            update()
        end
    end
end)
