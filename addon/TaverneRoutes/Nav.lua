-- TaverneRoutes : guidage par les vrais chemins avec Shortest Path Forever (addon séparé, facultatif)
-- Si Shortest Path Forever est installé, la cible de la flèche (étape, objectif ou cible choisie) lui est confiée :
-- il trace le trajet (relief, portes, grottes, ascenseurs, vols, bateaux) sur la carte, la minimap et sa propre flèche.
-- TaverneRoutes garde la main sur les étapes : les arrêts sont « tenus » (hold) et renvoyés quand l'étape change.
-- Sans lui (ou en Classic), rien ne change : la flèche de TaverneRoutes pointe à vol d'oiseau.
local PK = TaverneRoutes
local L = PK.L
local OWNER = "TaverneRoutes"
local RETRY = 10

local sentKey, sentTitle, failedKey, failedAt, refusedKey, refusedStep
local pending, subscribed

local function API()
    local spf = _G.ShortestPathForever
    local api = type(spf) == "table" and spf.API
    if type(api) == "table" and type(api.NavigateRoute) == "function" then return api end
end

function PK:SPFInstalled() return API() ~= nil end

function PK:SPFEnabled()
    return API() ~= nil and not (self.db and self.db.nav and self.db.nav.spf == false)
end

-- Avec Shortest Path Forever, ses repères suffisent : la flèche, l'étoile de la carte et de la minimap, les numéros
-- des étapes suivantes et la balise dans le monde de TaverneRoutes s'effacent (la flèche reste active, invisible,
-- pour valider les étapes « aller à »). « /tr chemin reperes » les garde.
function PK:SPFReplacesMarks()
    return self:SPFEnabled() and not (self.db and self.db.nav and self.db.nav.ownMarks)
end

-- flèche de Shortest Path coupée dans ses réglages (Interface > flèche) : la nôtre reste visible
local function spfArrowOff()
    local db = _G.ShortestPathForeverDB
    return type(db) == "table" and db.arrow == false
end

-- état du trajet chez Shortest Path : "ok" (trajet calculé), "calcul", "aucun"
local function journeyState(api)
    if type(api.Journey) ~= "function" then return "ok" end
    local ok, j = pcall(api.Journey)
    if not ok or type(j) ~= "table" then return (ok and j == nil) and "calcul" or "aucun" end
    if j.guided == false then return "aucun" end
    if type(j.legs) == "table" and #j.legs > 0 then return "ok" end
    return "calcul"
end

-- Shortest Path guide-t-il en ce moment la cible de TaverneRoutes, avec un trajet tracé et sa flèche visible ?
-- Sinon (trajet en calcul, introuvable, flèche coupée, arrivé dans la zone), la flèche de TaverneRoutes reste affichée :
-- on ne se retrouve jamais sans flèche du tout.
function PK:SPFGuiding()
    local api = self:SPFEnabled() and API()
    if not (api and sentKey) or spfArrowOff() then return false end
    local ok, stop = pcall(api.CurrentStop, OWNER)
    if not (ok and stop) then return false end
    local ok2, active = pcall(api.Active)
    if not (ok2 and active) then return false end
    return journeyState(api) == "ok"
end

-- Shortest Path suit-il un autre guide que TaverneRoutes ? (propriétaire du trajet en cours ; la fenêtre du guide suivi
-- s'y inscrit sous son propre nom). Un trajet manuel n'a pas de propriétaire : ce n'est pas « un autre guide ».
local FENETRE_GUIDE = "RestedXP"
local function proprietaire(api)
    if type(api.Journey) ~= "function" then return nil end
    local ok, j = pcall(api.Journey)
    return ok and type(j) == "table" and j.owner or nil
end
function PK:SPFAutreGuide()
    local api = self:SPFEnabled() and API()
    if not api then return false end
    local o = proprietaire(api)
    return o ~= nil and o ~= OWNER
end

function PK:SPFStatus()
    local api = API()
    if not api then return L("Shortest Path Forever n'est pas chargé (installé ? activé dans la liste des addons ? ForeverCore aussi ?).") end
    if not self:SPFEnabled() then return L("Shortest Path Forever est chargé mais désactivé dans TaverneRoutes (/tr chemin on).") end
    if spfArrowOff() then return L("La flèche de Shortest Path est coupée dans ses réglages (Interface) : TaverneRoutes garde la sienne.") end
    if not sentKey then return L("Aucun trajet envoyé pour l'instant (Shortest Path pas encore prêt, ou en combat) : nouvel essai toutes les 5 s.") end
    local st = journeyState(api)
    if st == "ok" then return L("Shortest Path guide l'étape par les vrais chemins.") end
    if st == "calcul" then return L("Shortest Path calcule encore le trajet : la flèche de TaverneRoutes reste affichée en attendant.") end
    return L("Shortest Path n'a pas de trajet actif : la flèche de TaverneRoutes reste affichée.")
end

local function clean(s)
    if not s then return nil end
    s = tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    s = s:match("^[^\n]*") or s
    s = s:gsub("^%s+", ""):gsub("%s+$", "")
    return s ~= "" and s or nil
end

local function ids(list)
    local out = {}
    for _, q in ipairs(list or {}) do if type(q) == "number" then out[#out + 1] = q end end
    return #out > 0 and out or nil
end

-- l'arrêt à envoyer, d'après la cible de la flèche et l'étape en cours
local function buildStop()
    local t = PK:GetTarget()
    if not (t and t.map and t.x and t.y) or t.x < 0 or t.x > 1 or t.y < 0 or t.y > 1 then return nil end
    local step = PK:GetCurrentStep()
    local title = clean(t.label and L(t.label)) or (step and clean(step.npc and L(step.npc)))
        or (step and PK.GetQuestName and clean(PK:GetQuestName((step.turnin or step.accept or step.complete or {})[1])))
        or "TaverneRoutes"
    local stop = { map = t.map, x = t.x, y = t.y, title = title, hold = true }
    if t.focus or not step then return stop end
    -- une ligne par quête sous la flèche de Shortest Path (les objectifs en cours, eux, viennent du journal)
    local function lines(prefix, list)
        local out = {}
        for _, id in ipairs(list or {}) do
            local name = PK.GetQuestName and clean(PK:GetQuestName(id))
            if name then out[#out + 1] = prefix .. name end
        end
        return #out > 0 and table.concat(out, "\n") or nil
    end
    local q = PK:PendingObjective(step)
    local npc = step.npc and clean(L(step.npc))
    if q then
        stop.kind, stop.questID = "objective", q
        stop.radius = 40
    elseif step.turnin and #step.turnin > 0 then
        stop.kind, stop.handins = "turnin", ids(step.turnin)
        stop.tooltip = lines(L("Rendre : "), step.turnin)
        stop.npc = npc
    elseif step.accept and #step.accept > 0 then
        stop.kind = "pickup"
        stop.tooltip = lines(L("Prendre : "), step.accept)
        stop.npc = npc
    elseif step.complete and #step.complete > 0 then
        stop.kind = "objective"
        local c = ids(step.complete)
        if c then stop.questIDs = c end
        stop.radius = 40
    elseif step.dungeon then
        stop.kind = "dungeon"
    end
    -- secteurs de l'objectif (Secteurs.lua) : rayon du secteur visé et tous les secteurs utiles ; dans l'un d'eux,
    -- Shortest Path efface ses indications pour laisser chasser
    if stop.kind == "objective" and t.secteur then
        stop.radius = math.max(15, math.floor((t.secteur.ry or 40) + 0.5))
        local formes = {}
        for _, s in ipairs(t.candidats or { t.secteur }) do
            if #formes < 16 and s.ry then
                formes[#formes + 1] = { map = s.map, x = s.x / 100, y = s.y / 100, radius = math.max(15, math.floor(s.ry + 0.5)) }
            end
        end
        if #formes > 0 then stop.shapes = formes end
    end
    if not stop.tooltip and not stop.questID and not stop.questIDs and step.text then
        stop.tooltip = clean(L(step.text))
    end
    return stop
end

local function keyOf(s)
    return string.format("%d:%.3f:%.3f:%s", s.map, s.x, s.y, s.kind or "")
end

local function cancel()
    local api = API()
    if api and sentKey then
        local ok, stop = pcall(api.CurrentStop, OWNER)
        if ok and stop then pcall(api.Cancel, OWNER) end
    end
    sentKey, sentTitle = nil, nil
end

local subscribe
local function sync(force)
    pending = false
    local api = API()
    if not api then return end
    subscribe()
    if not PK:SPFEnabled() or PK.finished then cancel(); PK:UpdateArrowVisibility(); return end
    local stop = buildStop()
    if not stop then cancel(); PK:UpdateArrowVisibility(); return end
    local key = keyOf(stop)
    if key == sentKey and not force then
        if stop.title ~= sentTitle and api.RenameStop then
            local ok, cur = pcall(api.CurrentStop, OWNER)
            if ok and cur then pcall(api.RenameStop, OWNER, cur, stop.title); sentTitle = stop.title end
        end
        return
    end
    -- le joueur a remplacé ou effacé notre trajet : on n'insiste pas avant la prochaine étape
    -- (même si la flèche passe à un autre secteur de l'objectif)
    if (key == refusedKey or (refusedStep and refusedStep == PK.lastStepKey)) and not force then return end
    if InCombatLockdown() then return end -- Shortest Path refuse en combat ; repris à la sortie du combat
    if key == failedKey and not force and GetTime() - (failedAt or 0) < RETRY then return end
    local ok, started = pcall(api.NavigateRoute, OWNER, { stop })
    if ok and started then
        sentKey, sentTitle, failedKey, refusedKey = key, stop.title, nil, nil
    else
        failedKey, failedAt = key, GetTime()
    end
    PK:UpdateArrowVisibility()
end

function PK:SyncSPF(force)
    if not API() then return end
    if force then sync(true); return end
    if pending then return end
    pending = true
    C_Timer.After(0, function() sync(false) end)
end

function subscribe()
    local api = API()
    if subscribed or not (api and type(api.Subscribe) == "function") then return end
    subscribed = true
    pcall(api.Subscribe, function()
        if sentKey then
            local ok, reason = pcall(api.Ended, OWNER)
            -- 1.6.20 : remplacé par la fenêtre du guide suivi (elle reprend la main à chacune de ses étapes) : TaverneRoutes
            -- reprend le trajet, ses décomptes étant lus dans le journal ; « /tr chemin fenetre » laisse la main à la fenêtre
            if ok and reason == "replaced" and proprietaire(api) == FENETRE_GUIDE
                and not (PK.db and PK.db.nav and PK.db.nav.fenetre) and PK.currentGuide and not PK.finished then
                sentKey, sentTitle = nil, nil
                C_Timer.After(1, function() if not InCombatLockdown() then sync(true) end end)
                PK:UpdateArrowVisibility()
                return
            end
            if ok and (reason == "replaced" or reason == "cleared") then
                -- le joueur (ou un autre addon) a pris la main : la flèche de TaverneRoutes revient
                refusedKey, sentKey, sentTitle = sentKey, nil, nil
                refusedStep = PK.lastStepKey
            end
        end
        PK:UpdateArrowVisibility()
    end)
end

function PK:NavCommand(arg)
    arg = (arg or ""):lower()
    if not API() then
        self:Print(L("Chemins : installe l'addon Shortest Path Forever pour que la flèche suive les vrais chemins (relief, portes, grottes, ascenseurs, vols)."))
        return
    end
    self.db.nav = self.db.nav or {}
    if arg == "on" then self.db.nav.spf = true
    elseif arg == "off" then self.db.nav.spf = false
    elseif arg == "etat" or arg == "état" or arg == "status" then self:Print(self:SPFStatus()); return
    elseif arg == "reperes" or arg == "repères" or arg == "marks" then
        self.db.nav.ownMarks = not self.db.nav.ownMarks
        self:Print(self.db.nav.ownMarks and L("Repères de TaverneRoutes gardés avec Shortest Path (flèche, étoile de la carte, balise).")
            or L("Repères de TaverneRoutes effacés : seuls ceux de Shortest Path s'affichent."))
        self:UpdateArrowVisibility()
        if self.UpdateMapPins then self:UpdateMapPins() end
        if self.UpdateWorldWaypoint then self:UpdateWorldWaypoint() end
        if self.UpdateOptions then self:UpdateOptions() end
        return
    elseif arg == "fenetre" or arg == "fenêtre" then
        self.db.nav.fenetre = not self.db.nav.fenetre
        self:Print(self.db.nav.fenetre and L("Chemins : la fenêtre du guide suivi garde la main sur Shortest Path ; la flèche de TaverneRoutes s'affiche à côté.")
            or L("Chemins : TaverneRoutes reprend la main sur Shortest Path, même quand la fenêtre du guide suivi change d'étape."))
        if not self.db.nav.fenetre then refusedKey, refusedStep = nil, nil; sync(true) end
        self:UpdateArrowVisibility()
        return
    elseif arg == "go" or arg == "reprendre" then refusedKey, refusedStep = nil, nil; self.db.nav.spf = true
    else self.db.nav.spf = not self:SPFEnabled() end
    if self:SPFEnabled() then
        refusedKey, refusedStep = nil, nil
        sync(true)
        self:Print(L("Chemins : Shortest Path Forever guide vers l'étape par les vrais chemins."))
    else
        cancel()
        self:Print(L("Chemins : flèche de TaverneRoutes à vol d'oiseau."))
    end
    self:UpdateArrowVisibility()
    if self.UpdateMapPins then self:UpdateMapPins() end
    if self.UpdateWorldWaypoint then self:UpdateWorldWaypoint() end
    if self.UpdateOptions then self:UpdateOptions() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:SetScript("OnEvent", function(_, event)
    if not PK.db then return end
    if event == "PLAYER_LOGOUT" then return end
    if event == "PLAYER_ENTERING_WORLD" then
        -- Shortest Path construit ses données après la connexion : on réessaie quelques fois
        local tries = 0
        local ticker
        ticker = C_Timer.NewTicker(3, function()
            tries = tries + 1
            subscribe()
            if API() then PK:SyncSPF() end
            if (subscribed and sentKey) or tries >= 20 then ticker:Cancel() end
        end)
    end
    PK:SyncSPF()
end)

-- filet de sécurité : renvoie la cible si Shortest Path n'était pas prêt (données en construction)
C_Timer.NewTicker(5, function()
    if PK.db and API() and PK:SPFEnabled() then sync(false) end
end)
-- le trajet se calcule après l'envoi : la visibilité des deux flèches suit (toutes les secondes, très léger)
C_Timer.NewTicker(1, function()
    if PK.db and sentKey and PK.UpdateArrowVisibility then PK:UpdateArrowVisibility() end
end)
