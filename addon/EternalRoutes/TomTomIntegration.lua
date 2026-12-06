--[[----------------------------------------------------------------------------
    EternalRoutes — TomTomIntegration.lua
    Flèche de direction : TomTom si présent, sinon waypoint natif Blizzard.

    API TomTom (Classic Era) vérifiée sur le terrain (réf. RestedXP-TomTom) :
      TomTom:AddWaypoint(mapId, x, y, opts) -> uid   (x/y normalisés 0..1)
      TomTom:RemoveWaypoint(uid)
      TomTom:SetCrazyArrow(uid, arrivalDist, title)

    Repli (client moderne / Forever sans TomTom) :
      C_Map.SetUserWaypoint({ uiMapID, position })
      C_SuperTrack.SetSuperTrackedUserWaypoint(true)

    Avec Shortest Path Forever (ShortestPath.lua), c'est lui qui guide : TomTom n'est pas sollicité.
    Point visé : celui de l'étape, ou pour une étape « Faire » le secteur de l'objectif le plus proche (Secteurs.lua).
------------------------------------------------------------------------------]]

local ns = EternalRoutes
local Bridge = {}
ns.TomTomBridge = Bridge

local activeUid = nil
local activeMap = nil
local dernier = nil   -- dernier point envoyé : { map, x, y, title, ok }

-- étape visée : celle que l'on consulte (boutons < >, vue du parcours), sinon l'étape en cours
function Bridge.TargetStep()
    local g = ns.Engine and ns.Engine.GetActiveGuide and ns.Engine.GetActiveGuide()
    if g and ns.viewStep and g.steps[ns.viewStep] then return g.steps[ns.viewStep] end
    return ns.Engine and ns.Engine.GetCurrentStep and ns.Engine.GetCurrentStep()
end

--- Point visé pour une étape : carte, x, y (0 à 100), puis le secteur retenu et les secteurs utiles (étape « Faire »).
function Bridge.Point(step)
    if not step then return nil end
    if ns.Secteurs and ns.Secteurs.Cible then
        local ok, s, candidats = pcall(ns.Secteurs.Cible, step)
        if ok and s then return s.map, s.x, s.y, s, candidats end
    end
    local map = step.map or (ns.zoneMaps and step.zone and ns.zoneMaps[step.zone])
    local x, y = step.x, step.y
    if (not x or not y) and map and step.wx and step.wy and C_Map and C_Map.GetMapPosFromWorldPos then
        local ok, pos = pcall(C_Map.GetMapPosFromWorldPos, map, { x = step.wx, y = step.wy })
        if ok and pos then x, y = pos:GetXY(); x, y = x * 100, y * 100 end
    end
    return map, x, y
end

local function GetTomTom()
    local tt = _G.TomTom
    if type(tt) == "table" and type(tt.AddWaypoint) == "function" and type(tt.RemoveWaypoint) == "function" then
        return tt
    end
end

local function ClearActive(garderSPF)
    if not garderSPF and ns.SPF and ns.SPF.Arreter then ns.SPF.Arreter() end
    local tt = GetTomTom()
    if tt and activeUid then
        pcall(tt.RemoveWaypoint, tt, activeUid)
    end
    activeUid = nil
    activeMap = nil
    if C_Map and C_Map.ClearUserWaypoint then
        pcall(C_Map.ClearUserWaypoint)
    end
end

function Bridge.Refresh()
    local spf = ns.SPF and ns.SPF.Actif and ns.SPF.Actif()
    ClearActive(spf)
    dernier = nil

    if not ns.db.arrowEnabled then if spf then ns.SPF.Arreter() end return end
    if not ns.Engine then return end

    local step = Bridge.TargetStep()
    if not step then if spf then ns.SPF.Arreter() end return end

    local map, x, y, cible, candidats = Bridge.Point(step)
    if not map and C_Map and C_Map.GetBestMapForUnit then
        map = C_Map.GetBestMapForUnit("player")
    end
    if not map then return end
    if not (x and y) then return end

    -- TomTom attend des coordonnées normalisées 0..1
    x = x / 100
    y = y / 100
    if x < 0 or x > 1 or y < 0 or y > 1 then return end

    -- Intitulé sous la flèche : action + PNJ
    local pending = ns.Engine and ns.Engine.GetPendingQuest and ns.Engine.GetPendingQuest(step)
    local title
    if pending then
        local verb = (ns.L and ns.L["ACT_" .. tostring(pending.kind)]) or tostring(pending.kind)
        local qname = (ns.Engine and ns.Engine.QuestName) and ns.Engine.QuestName(pending) or pending.name
        local lieu = ns.Engine and ns.Engine.NomLieu and ns.Engine.NomLieu(step) or step.location
        title = verb .. ((ns.IsEnglish and ns.IsEnglish()) and ": " or " : ") .. qname
        if lieu and lieu ~= "" and lieu ~= qname then
            title = title .. " @ " .. lieu
        end
    else
        local lieu = ns.Engine and ns.Engine.NomLieu and ns.Engine.NomLieu(step) or step.location
        title = tostring(lieu or (ns.Engine and ns.Engine.NomZone and ns.Engine.NomZone(step)) or step.zone or "EternalRoutes")
    end
    if cible and cible.nom and cible.nom ~= "" then
        local nom = (ns.IsEnglish and ns.IsEnglish() and cible.nomEn) or cible.nom
        if not title:find(nom, 1, true) then title = title .. " · " .. nom end
    end
    if #title > 60 then title = title:sub(1, 57) .. "..." end

    -- Shortest Path Forever : il calcule le trajet (chemins, vols, bateaux) jusqu'au point
    if spf then
        local guide = ns.SPF.Guider(step, { map = map, x = x * 100, y = y * 100 }, title, cible, candidats)
        activeMap = map
        dernier = { map = map, x = x * 100, y = y * 100, title = title, ok = guide, spf = true, rayon = cible and cible.ry }
        return
    end

    local tt = GetTomTom()
    if tt then
        local arrival = (tt.profile and tt.profile.arrow and tt.profile.arrow.arrival) or 0

        local uid = tt:AddWaypoint(map, x, y, {
            title      = title,
            source     = "EternalRoutes",
            crazy      = true,
            minimap    = true,
            world      = true,
            persistent = false,
            silent     = true,
        })

        if uid and type(tt.SetCrazyArrow) == "function" then
            pcall(tt.SetCrazyArrow, tt, uid, arrival, title)
        end

        activeUid = uid
        activeMap = map
        dernier = { map = map, x = x * 100, y = y * 100, title = title, ok = uid ~= nil, tomtom = true, rayon = cible and cible.ry }
        return
    end

    -- Repli : waypoint natif Blizzard (client moderne, sans TomTom)
    if C_Map and C_Map.SetUserWaypoint then
        local ok = pcall(C_Map.SetUserWaypoint, { uiMapID = map, position = { x = x, y = y } })
        if ok then
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
            activeMap = map
        end
        dernier = { map = map, x = x * 100, y = y * 100, title = title, ok = ok, tomtom = false, rayon = cible and cible.ry }
    end
end

-- état de la flèche, en clair (/er fleche ou clic sur la boussole de la fenêtre)
function Bridge.Status()
    local L = ns.L
    if ns.db and ns.db.arrowEnabled == false then return L.ARROW_DISABLED end
    local step = Bridge.TargetStep()
    if not step then
        if ns.Engine and ns.Engine.IsFinished and ns.Engine.IsFinished() then return L.ALREADY_DONE end
        return L.ARROW_NO_STEP
    end
    local pm, px, py = Bridge.Point(step)
    if not (px and py) then return L.ARROW_NO_COORDS end
    if dernier and dernier.spf then
        local d = Bridge.GetDistance()
        return (dernier.ok and L.ARROW_SPF or L.ARROW_SPF_WAIT):format(tostring(dernier.title), tostring(dernier.map), dernier.x, dernier.y,
            d and (" · " .. ("%.0f"):format(d) .. " " .. (L.UNIT or "m")) or "")
    end
    if not GetTomTom() then return L.ARROW_NO_TOMTOM end
    if not (dernier and dernier.ok) then
        return L.ARROW_FAILED:format(tostring(dernier and dernier.map or pm), px, py)
    end
    local d = Bridge.GetDistance()
    return L.ARROW_OK:format(tostring(dernier.title), tostring(dernier.map), dernier.x, dernier.y,
        d and (" · " .. ("%.0f"):format(d) .. " " .. (L.UNIT or "m")) or "")
end

function Bridge.OnTomTomLoaded()
    Bridge.Refresh()
end

-- distance du joueur au point envoyé, calculée sur place (Shortest Path, repère du jeu, TomTom sans réponse)
local function DistancePoint(p)
    if not (p and p.map and p.x and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D and UnitPosition) then return nil end
    local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, p.map, CreateVector2D(p.x / 100, p.y / 100))
    if not ok or not pos then return nil end
    local a, b
    if type(pos.GetXY) == "function" then a, b = pos:GetXY() else a, b = pos.x, pos.y end
    local ja, jb, _, inst = UnitPosition("player")
    if not (a and ja) or (continent and inst and continent ~= inst) then return nil end
    return math.sqrt((a - ja) ^ 2 + (b - jb) ^ 2)
end

function Bridge.GetDistance()
    local tt = GetTomTom()
    if tt and activeUid and type(tt.GetDistanceToWaypoint) == "function" then
        local ok, dist = pcall(tt.GetDistanceToWaypoint, tt, activeUid)
        if ok and type(dist) == "number" then return dist end
    end
    return DistancePoint(dernier)
end

--- Rayon du secteur visé (mètres), pour une étape « Faire » ; nil sinon.
function Bridge.Rayon()
    return dernier and dernier.rayon
end

function Bridge.IsOnWaypointMap()
    if not activeMap then return false end
    if C_Map and C_Map.GetBestMapForUnit then
        return C_Map.GetBestMapForUnit("player") == activeMap
    end
    return false
end
