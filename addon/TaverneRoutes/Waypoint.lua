-- TaverneRoutes - Repère dans le monde (option « Repère 3D ») : un losange lumineux et un faisceau posés sur la
-- destination de l'étape, visibles dans le décor, avec la distance. Utilise la navigation du jeu (point de carte
-- personnel suivi : C_Map / C_SuperTrack / C_Navigation). Si le client ne la propose pas, l'option reste inactive.
local _, PK = ...
local L, LF = PK.L, PK.LF

local frame          -- notre repère, recalé chaque image sur la position écran donnée par le jeu
local placed         -- point posé par TaverneRoutes (pour ne pas effacer celui du joueur)

-- API de navigation du jeu manquantes (vide = repère disponible)
function PK:WorldWaypointMissing()
    local miss = {}
    if not (C_Map and C_Map.SetUserWaypoint and C_Map.ClearUserWaypoint) then miss[#miss + 1] = "C_Map.SetUserWaypoint" end
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint) then miss[#miss + 1] = "C_SuperTrack" end
    if not (C_Navigation and C_Navigation.GetFrame) then miss[#miss + 1] = "C_Navigation" end
    return miss
end
function PK:WorldWaypointSupported() return #self:WorldWaypointMissing() == 0 end

-- point de carte : UiMapPoint si le client le fournit, sinon la même structure construite à la main
local function mapPoint(map, x, y)
    if UiMapPoint and UiMapPoint.CreateFromCoordinates then return UiMapPoint.CreateFromCoordinates(map, x, y) end
    return { uiMapID = map, position = CreateVector2D(x, y), z = 0 }
end

function PK:WorldWaypointEnabled()
    return self.db.waypoint ~= false and self:WorldWaypointSupported()
end

local function create()
    local S, C = PK.S, PK.S.C
    frame = CreateFrame("Frame", "TaverneRoutesWorldWaypoint", UIParent)
    frame:SetSize(64, 200)
    frame:SetFrameStrata("BACKGROUND")
    frame:EnableMouse(false)
    -- faisceau vertical (dégradé vers le haut)
    frame.beam = frame:CreateTexture(nil, "BACKGROUND")
    frame.beam:SetColorTexture(1, 1, 1, 1)
    frame.beam:SetSize(4, 150)
    frame.beam:SetPoint("BOTTOM", frame, "CENTER", 0, 12)
    if frame.beam.SetGradient and CreateColor then
        pcall(frame.beam.SetGradient, frame.beam, "VERTICAL", CreateColor(C.accent[1], C.accent[2], C.accent[3], 0.8), CreateColor(C.accent[1], C.accent[2], C.accent[3], 0))
    else
        frame.beam:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.5)
    end
    -- losange : un carré tourné de 45°, entouré d'un second plus grand
    frame.outer = frame:CreateTexture(nil, "ARTWORK")
    frame.outer:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.9)
    frame.outer:SetSize(22, 22)
    frame.outer:SetPoint("CENTER")
    frame.inner = frame:CreateTexture(nil, "OVERLAY")
    frame.inner:SetColorTexture(1, 1, 1, 1)
    frame.inner:SetSize(12, 12)
    frame.inner:SetPoint("CENTER")
    for _, t in ipairs({ frame.outer, frame.inner }) do if t.SetRotation then t:SetRotation(math.rad(45)) end end
    frame.label = S.Text(frame, "small", C.text)
    frame.label:SetPoint("TOP", frame, "CENTER", 0, -18)
    frame.dist = S.Text(frame, "tiny", C.gold)
    frame.dist:SetPoint("TOP", frame.label, "BOTTOM", 0, -2)
    frame:Hide()
    frame:SetScript("OnUpdate", function(self)
        local nav = C_Navigation.GetFrame()
        if not nav or not nav:IsVisible() then self:SetAlpha(0); return end
        local x, y = nav:GetCenter()
        if not x then self:SetAlpha(0); return end
        local s = nav:GetEffectiveScale() / UIParent:GetEffectiveScale()
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * s, y * s)
        self:SetAlpha(1)
        local d = C_Navigation.GetDistance and C_Navigation.GetDistance()
        self.dist:SetText(d and d > 0 and string.format("%d m", math.floor(d)) or "")
        -- le repère du jeu reste discret : on le cache au profit du nôtre
        nav:SetAlpha(0)
    end)
end

-- Pose (ou retire) le point suivi sur la destination de l'étape
function PK:UpdateWorldWaypoint()
    if not self:WorldWaypointEnabled() or (self.SPFReplacesMarks and self:SPFReplacesMarks()) then
        if frame then frame:Hide() end
        if placed and C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint); placed = nil end
        return
    end
    local t = self.GetTarget and self:GetTarget()
    if not t or not t.map or not t.x then
        if frame then frame:Hide() end
        if placed then pcall(C_Map.ClearUserWaypoint); placed = nil end
        return
    end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(t.map) then
        if frame then frame:Hide() end
        return
    end
    local key = string.format("%d:%.4f:%.4f", t.map, t.x, t.y)
    if key ~= placed then
        local ok = pcall(function()
            C_Map.SetUserWaypoint(mapPoint(t.map, t.x, t.y))
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end)
        if not ok then if frame then frame:Hide() end; return end
        placed = key
    end
    if not frame then create() end
    frame.label:SetText((t.label and tostring(t.label) or "") .. (t.objectif and ("\n" .. tostring(t.objectif)) or ""))
    frame:Show()
end

PK:OnInit(function()
    if PK.db.waypoint == nil then PK.db.waypoint = true end
end)

function PK:WaypointCommand()
    if not self:WorldWaypointSupported() then
        self:Print(L("Repère dans le monde : non disponible sur cette version du jeu (navigation du jeu absente).")
            .. " (" .. table.concat(self:WorldWaypointMissing(), ", ") .. ")")
        return
    end
    self.db.waypoint = not (self.db.waypoint ~= false)
    self:Print(self.db.waypoint and L("Repère dans le monde : activé.") or L("Repère dans le monde : désactivé."))
    self:UpdateWorldWaypoint()
end
