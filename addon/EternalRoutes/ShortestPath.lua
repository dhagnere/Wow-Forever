--[[----------------------------------------------------------------------------
    EternalRoutes — ShortestPath.lua
    Passage de relais à Shortest Path Forever (cjber, GPL-3.0) quand il est installé.

    EternalRoutes dit où aller (le PNJ, le secteur de l'objectif) ; Shortest Path Forever dit comment y aller :
    à pied par les chemins, vol, bateau, zeppelin, ascenseur, tram, portail, avec les attentes. Le relais passe
    par son interface publique (ShortestPathForever.API, versions 1 et 2), jamais par ses fichiers.

    L'étape en cours devient un arrêt « tenu » (hold) : Shortest Path guide jusqu'au point et attend qu'EternalRoutes
    passe à l'étape suivante. Pour une étape « Faire », l'arrêt porte la quête (questIDs), le rayon du secteur visé
    et tous les secteurs utiles (shapes) : arrivé dans l'un d'eux, les indications s'effacent pour laisser chasser.
    Un PNJ à voir porte son nom (npc), une quête à rendre son identifiant (handins).

    Si le joueur efface le trajet ou en choisit un autre, EternalRoutes ne le remet pas avant l'étape suivante.
    Réglage : /er spf (oui | non). Sans Shortest Path Forever, TomTom ou le repère du jeu prennent le relais.
------------------------------------------------------------------------------]]

local ns = EternalRoutes
local SPF = {}
ns.SPF = SPF

local OWNER = "EternalRoutes"
local envoye = nil      -- { cle, etape } du dernier trajet accepté
local enAttente = nil   -- trajet refusé (combat, chargement) à renvoyer

function SPF.API()
    local t = rawget(_G, "ShortestPathForever")
    local api = type(t) == "table" and t.API
    if type(api) ~= "table" then return nil end
    if api.version ~= 1 and api.version ~= 2 then return nil end
    if type(api.NavigateRoute) ~= "function" then return nil end
    return api
end

--- Vrai quand Shortest Path Forever est chargé et que le relais n'est pas coupé (/er spf non).
function SPF.Actif()
    return not (ns.db and ns.db.spf == false) and SPF.API() ~= nil
end

--- Vrai pendant qu'un trajet d'EternalRoutes est guidé par Shortest Path (le tracé d'EternalRoutes s'efface alors).
function SPF.Guide()
    local api = SPF.Actif() and SPF.API()
    if not (api and envoye) then return false end
    if type(api.CurrentStop) == "function" then
        local ok, stop = pcall(api.CurrentStop, OWNER)
        return ok and stop ~= nil
    end
    return true
end

local GENRE_VOYAGE = { bateau = "boat", zeppelin = "zeppelin", vol = "flightmaster", tram = "tram", ascenseur = "lift", portail = "portal" }

local function Ids(step, kind)
    local out = {}
    for _, q in ipairs(step.quests or {}) do
        if q.kind == kind and q.id then out[#out + 1] = q.id end
    end
    return #out > 0 and out or nil
end

--- Arrêt Shortest Path pour une étape : point { map, x, y } en % (0 à 100), cible de Secteurs pour une étape « Faire ».
function SPF.Arret(step, point, titre, cible, candidats)
    local stop = { map = point.map, x = point.x / 100, y = point.y / 100, title = titre, hold = true }
    local q1 = step.quests and step.quests[1]
    local kind = q1 and q1.kind
    if step.turnins or kind == "rendre" then
        stop.kind = "turnin"
        stop.handins = Ids(step, "rendre")
        stop.npc = step.location
    elseif step.accepts or kind == "prendre" then
        stop.kind = "pickup"
        stop.npc = step.location
    elseif kind == "entrainer" then
        stop.kind = "trainer"
        stop.npc = step.location or (q1 and q1.name)
    elseif kind == "voyage" then
        stop.kind = GENRE_VOYAGE[q1.mode or ""]
        if stop.kind == "flightmaster" then stop.npc = step.location end
    elseif kind == "faire" then
        stop.kind = "objective"
        stop.questIDs = Ids(step, "faire")
        if cible then
            stop.radius = math.floor((cible.ry or 40) + 0.5)
            local formes, noms, vus = {}, {}, {}
            for _, s in ipairs(candidats or { cible }) do
                if #formes < 16 then
                    formes[#formes + 1] = { map = s.map, x = s.x / 100, y = s.y / 100, radius = math.floor((s.ry or 40) + 0.5) }
                end
                local nom = (ns.IsEnglish and ns.IsEnglish() and s.nomEn) or s.nom
                if nom and nom ~= "" and not vus[nom] then vus[nom] = true; noms[#noms + 1] = nom end
            end
            stop.shapes = formes
            if #noms > 0 then stop.tooltip = table.concat(noms, "\n") end
        end
    end
    if stop.npc == "" then stop.npc = nil end
    return stop
end

local function Cle(stop)
    local p = { stop.map, ("%.3f"):format(stop.x), ("%.3f"):format(stop.y), tostring(stop.kind), tostring(stop.title) }
    for _, id in ipairs(stop.questIDs or stop.handins or {}) do p[#p + 1] = id end
    for _, f in ipairs(stop.shapes or {}) do p[#p + 1] = ("%d:%.3f:%.3f"):format(f.map, f.x, f.y) end
    return table.concat(p, "|")
end

--- Envoie l'étape à Shortest Path. Rend vrai si Shortest Path guide (ou guidait déjà ce trajet).
function SPF.Guider(step, point, titre, cible, candidats)
    local api = SPF.API()
    if not api then return false end
    local stop = SPF.Arret(step, point, titre, cible, candidats)
    local cle = Cle(stop)
    if envoye and envoye.cle == cle then
        -- même trajet : rien à renvoyer, sauf si le joueur ne l'a pas effacé et qu'il s'est perdu (rechargement)
        if type(api.Ended) == "function" then
            local ok, raison = pcall(api.Ended, OWNER)
            if ok and (raison == "cleared" or raison == "replaced") then return false end
        end
        if SPF.Guide() then return true end
    elseif envoye and envoye.etape == step and type(api.Ended) == "function" then
        -- même étape, autre secteur : on ne reprend pas un trajet que le joueur a effacé ou remplacé
        local ok, raison = pcall(api.Ended, OWNER)
        if ok and (raison == "cleared" or raison == "replaced") then return false end
    end
    local ok, accepte = pcall(api.NavigateRoute, OWNER, { stop }, { stopMarkers = true })
    if ok and accepte then
        envoye, enAttente = { cle = cle, etape = step }, nil
        return true
    end
    -- refusé (combat, chargement, trajets coupés dans Shortest Path) : nouvel essai plus tard
    enAttente = { step = step, point = point, titre = titre, cible = cible, candidats = candidats }
    return false
end

--- Arrête le trajet d'EternalRoutes (flèche coupée, relais coupé, parcours terminé).
function SPF.Arreter()
    local api = SPF.API()
    if api and envoye and type(api.Cancel) == "function" then pcall(api.Cancel, OWNER) end
    envoye, enAttente = nil, nil
end

function SPF.Commande(arg)
    local L = ns.L
    arg = tostring(arg or "")
    if arg == "non" or arg == "off" then
        ns.db.spf = false
        SPF.Arreter()
    elseif arg == "oui" or arg == "on" then
        ns.db.spf = true
    end
    if ns.TomTomBridge and ns.TomTomBridge.Refresh then ns.TomTomBridge.Refresh() end
    ns.lecture = true
    if not SPF.API() then
        ns.Print(L.SPF_ABSENT)
    else
        ns.Print(ns.db.spf == false and L.SPF_OFF or L.SPF_ON)
    end
    ns.lecture = false
end

if CreateFrame then
    local f = CreateFrame("Frame")
    local t = 0
    f:SetScript("OnUpdate", function(_, dt)
        t = t + dt
        if t < 3 then return end
        t = 0
        if enAttente and SPF.Actif() then
            local a = enAttente
            enAttente = nil
            SPF.Guider(a.step, a.point, a.titre, a.cible, a.candidats)
        end
    end)
end
