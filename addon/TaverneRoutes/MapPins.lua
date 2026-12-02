-- TaverneRoutes - Repères de l'étape en cours sur la carte du monde et la minimap
local _, PK = ...
local L, LF = PK.L, PK.LF

local worldPin, miniPin

-- Diamètre visible de la minimap en yards selon le zoom (valeurs utilisées par les addons de carte)
local MINIMAP_YARDS = {
    outdoor = { 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
    indoor = { 300, 240, 180, 120, 80, 50 },
}

local function makePin(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f:SetFrameStrata("HIGH")
    f.tex = f:CreateTexture(nil, "OVERLAY")
    f.tex:SetAllPoints()
    f.tex:SetTexture("Interface\\AddOns\\TaverneRoutes\\Media\\etape.tga")
    f:Hide()
    return f
end

---------------------------------------------------------------------------
-- Carte du monde
---------------------------------------------------------------------------
function PK:UpdateWorldPin()
    if not worldPin or not WorldMapFrame then return end
    local target = self:GetTarget()
    local canvas = WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
    local mapID = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    if not (self.db.pins and self.db.pins.world) or not target or not canvas or mapID ~= target.map
        or (self.SPFReplacesMarks and self:SPFReplacesMarks()) then
        worldPin:Hide()
        return
    end
    if worldPin:GetParent() ~= canvas then worldPin:SetParent(canvas) end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    local size = math.max(16, w * 0.022)
    worldPin:SetSize(size, size)
    worldPin:ClearAllPoints()
    worldPin:SetPoint("CENTER", canvas, "TOPLEFT", target.x * w, -target.y * h)
    worldPin:Show()
end

-- Étapes suivantes (repères numérotés) et zone d'objectif de l'étape en cours
local ahead, areaRing = {}, nil
local function aheadPin(canvas, i)
    local f = ahead[i]
    if not f then
        f = CreateFrame("Frame", nil, canvas)
        f:SetFrameStrata("HIGH")
        f.bg = f:CreateTexture(nil, "ARTWORK")
        f.bg:SetAllPoints()
        f.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        f.bg:SetVertexColor(0.1, 0.08, 0.04, 0.9)
        f.ring = f:CreateTexture(nil, "OVERLAY")
        f.ring:SetPoint("TOPLEFT", -2, 2); f.ring:SetPoint("BOTTOMRIGHT", 2, -2)
        f.ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        f.ring:SetTexCoord(0, 0.6, 0, 0.6)
        f.num = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f.num:SetPoint("CENTER", 0, 0)
        ahead[i] = f
    end
    if f:GetParent() ~= canvas then f:SetParent(canvas) end
    return f
end

function PK:UpdateAheadPins()
    local canvas = WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()
    local mapID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    for _, f in ipairs(ahead) do f:Hide() end
    if areaRing then areaRing:Hide() end
    if not canvas or not (self.db.pins and self.db.pins.world) or self.db.pins.ahead == false then return end
    if self.SPFReplacesMarks and self:SPFReplacesMarks() then return end
    local g = self.currentGuide
    local _, idx = self:GetCurrentStep()
    if not (g and idx) then return end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    local size = math.max(14, w * 0.016)
    local n, j = 0, idx + 1
    while n < 6 and j <= #g.steps and j <= idx + 30 do
        local s = g.steps[j]
        local m = s.map or g.map
        if s.at and m == mapID and (not self.IsStepApplicable or self:IsStepApplicable(s)) then
            n = n + 1
            local f = aheadPin(canvas, n)
            f:SetSize(size, size)
            f:ClearAllPoints()
            f:SetPoint("CENTER", canvas, "TOPLEFT", s.at[1] / 100 * w, -s.at[2] / 100 * h)
            f.num:SetText(n)
            f:SetAlpha(1 - (n - 1) * 0.1)
            f:Show()
        end
        j = j + 1
    end
    -- zone d'objectif de l'étape en cours
    local step = g.steps[idx]
    local q = step and ((step.complete and step.complete[1]) or (self.PendingObjective and self:PendingObjective(step)))
    local a = q and self.questArea and self.questArea[q]
    -- secteur d'objectif visé par la flèche (Secteurs.lua) : l'anneau se pose dessus, à sa taille
    local t = self:GetTarget()
    local sec = t and t.secteur
    if sec then a = { sec.map, sec.x, sec.y } end
    if a and a[1] == mapID then
        if not areaRing then
            areaRing = canvas:CreateTexture(nil, "ARTWORK")
            areaRing:SetTexture("Interface\\AddOns\\TaverneRoutes\\Media\\objectif.tga")
            areaRing:SetBlendMode("ADD")
            areaRing:SetVertexColor(1, 0.85, 0.55, 0.8)
        end
        local r = sec and math.max(w * 0.03, w * sec.r / 50) or w * 0.085
        areaRing:SetSize(r, r)
        areaRing:ClearAllPoints()
        areaRing:SetPoint("CENTER", canvas, "TOPLEFT", a[2] / 100 * w, -a[3] / 100 * h)
        areaRing:Show()
    end
end

---------------------------------------------------------------------------
-- Minimap
---------------------------------------------------------------------------
local function minimapRadiusYards()
    local zoom = (Minimap.GetZoom and Minimap:GetZoom() or 0) + 1
    local indoor = IsIndoors and IsIndoors()
    local list = indoor and MINIMAP_YARDS.indoor or MINIMAP_YARDS.outdoor
    return (list[zoom] or list[1]) / 2
end

local function updateMini()
    if not miniPin then return end
    if not (PK.db.pins and PK.db.pins.minimap) or (PK.SPFReplacesMarks and PK:SPFReplacesMarks()) then miniPin:Hide(); return end
    local dNorth, dWest = PK:GetTargetDelta()
    if not dNorth then miniPin:Hide(); return end
    -- yards -> axes écran (x vers l'est, y vers le nord)
    local x, y = -dWest, dNorth
    if GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing then
        local f = -(GetPlayerFacing() or 0)
        x, y = x * math.cos(f) - y * math.sin(f), x * math.sin(f) + y * math.cos(f)
    end
    local radius = minimapRadiusYards()
    local dist = math.sqrt(x * x + y * y)
    local edge = dist > radius * 0.95
    if edge then x, y = x / dist * radius * 0.95, y / dist * radius * 0.95 end
    local scale = (Minimap:GetWidth() / 2) / radius
    miniPin:ClearAllPoints()
    miniPin:SetPoint("CENTER", Minimap, "CENTER", x * scale, y * scale)
    miniPin:SetAlpha(edge and 0.6 or 1)
    miniPin:Show()
end

function PK:UpdateMapPins()
    self:UpdateWorldPin()
    if self.UpdateAheadPins then self:UpdateAheadPins() end
    updateMini()
end

PK:OnInit(function()
    PK.db.pins = PK.db.pins or { world = true, minimap = true }
    if WorldMapFrame then
        worldPin = makePin(WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas() or WorldMapFrame, 20)
        if WorldMapFrame.OnMapChanged then
            hooksecurefunc(WorldMapFrame, "OnMapChanged", function() PK:UpdateWorldPin(); PK:UpdateAheadPins() end)
        end
        WorldMapFrame:HookScript("OnShow", function() PK:UpdateWorldPin(); PK:UpdateAheadPins() end)
    end
    if Minimap then
        miniPin = makePin(Minimap, 14)
        local elapsed = 0
        miniPin.ticker = CreateFrame("Frame")
        miniPin.ticker:SetScript("OnUpdate", function(_, dt)
            elapsed = elapsed + dt
            if elapsed < 0.1 then return end
            elapsed = 0
            updateMini()
        end)
    end
end)
PK.UpdateMinimapPin = updateMini -- pour les tests
