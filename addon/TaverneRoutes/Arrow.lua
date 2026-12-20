-- TaverneRoutes - Flèche de navigation vers les coordonnées de l'étape
local _, PK = ...
local L, LF = PK.L, PK.LF

local arrow
local target -- { map, x, y, label, cont, wx, wy }
local tomtomUID
local tomtomKey


-- Styles de flèche : texture pointant vers le haut, taille d'affichage (choix : /tr fleche <style> ou Options)
local MEDIA = "Interface\\AddOns\\TaverneRoutes\\Media\\"
PK.ARROW_STYLES = {
    { id = "classique", name = "Classique", label = function() return L("Classique") end, tex = "Interface\\Minimap\\MinimapArrow", size = 48 },
    { id = "gps", name = "GPS", label = function() return L("GPS") end, tex = MEDIA .. "arrow_gps", size = 44 },
    { id = "chevron", name = "Chevrons", label = function() return L("Chevrons") end, tex = MEDIA .. "arrow_chevron", size = 44 },
    { id = "aiguille", name = "Aiguille", label = function() return L("Aiguille") end, tex = MEDIA .. "arrow_aiguille", size = 48 },
    -- relief : planche de 64 vues (8 x 8), image k = flèche tournée de k × 5,625° vers la gauche
    { id = "3d", name = "3D", label = function() return L("3D") end, tex = MEDIA .. "arrow_3d", size = 60, sheet = 8, frames = 64 },
    { id = "tige", name = "Flèche", label = function() return L("Flèche") end, tex = MEDIA .. "arrow_tige", size = 42 },
}

function PK:GetArrowStyle()
    local want = self.db and self.db.arrow and self.db.arrow.style
    for _, s in ipairs(self.ARROW_STYLES) do if s.id == want then return s end end
    return self.ARROW_STYLES[1]
end

function PK:ApplyArrowStyle()
    local f = arrow or _G.TaverneRoutesArrow
    if not f then return end
    local s = self:GetArrowStyle()
    f.tex:SetTexture(s.tex)
    f.tex:SetSize(s.size, s.size)
    f.style = s
    if s.sheet then
        f.tex:SetRotation(0)
        f.frameIndex = nil
        PK:SetArrowFrame(f, 0)
    else
        f.tex:SetTexCoord(0, 1, 0, 1)
    end
end

-- flèche en relief : choisit la vue la plus proche de l'angle (radians, sens anti-horaire, 0 = devant)
function PK:SetArrowFrame(f, angle)
    local s = f.style
    local n = s.frames
    local k = math.floor(((angle / (2 * math.pi)) * n) + 0.5) % n
    if k == f.frameIndex then return end
    f.frameIndex = k
    local col, row = k % s.sheet, math.floor(k / s.sheet)
    local u = 1 / s.sheet
    f.tex:SetTexCoord(col * u, (col + 1) * u, row * u, (row + 1) * u)
end

local function worldPos(mapID, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local cont, pos = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
    if cont and pos then
        local wx, wy = pos:GetXY()
        return cont, wx, wy
    end
end

-- Position monde du joueur. Monde WoW : x vers le nord, y vers l'ouest.
function PK:GetPlayerWorldPos()
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return nil end
    local pos = C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return nil end
    local x, y = pos:GetXY()
    if not x or (x == 0 and y == 0) then return nil end
    return worldPos(map, x, y)
end

-- Écart monde joueur -> cible (yards vers le nord, yards vers l'ouest)
function PK:GetTargetDelta()
    if not target or not target.cont then return nil end
    local cont, px, py = self:GetPlayerWorldPos()
    if not cont then return nil end
    if cont ~= target.cont then return nil, nil, L("autre continent") end
    return target.wx - px, target.wy - py
end

function PK:GetTarget() return target end

---------------------------------------------------------------------------
-- Flèche TomTom : on confie la navigation à TomTom et on garde la nôtre invisible
-- pour valider l'arrivée sur les étapes « aller à ».
---------------------------------------------------------------------------
function PK:TomTomReady()
    local tt = _G.TomTom
    return tt and tt.AddWaypoint and tt.RemoveWaypoint
end

function PK:UseTomTom()
    return self.TomTomReady and self:TomTomReady() and not (self.db and self.db.arrow and (self.db.arrow.tomtom == false or self.db.arrow.shown == false))
end

function PK:SyncTomTom()
    if not self:UseTomTom() then return false end
    local key = target and (tostring(target.map) .. ":" .. tostring(target.x) .. ":" .. tostring(target.y) .. ":" .. tostring(target.label)) or nil
    if key == tomtomKey then return true end
    tomtomKey = key
    local tt = _G.TomTom
    if tomtomUID then
        pcall(tt.RemoveWaypoint, tt, tomtomUID)
        tomtomUID = nil
    end
    if not target or not target.map then return true end
    local title = tostring(target.label or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local ok, uid = pcall(tt.AddWaypoint, tt, target.map, target.x, target.y, {
        title = title,
        from = "TaverneRoutes",
        crazy = true,
        minimap = true,
        world = true,
        persistent = false,
        silent = true,
        arrivaldistance = (self.db and self.db.arrivalRadius) or 8,
    })
    if ok then tomtomUID = uid end
    return true
end

-- Distance (yards) et angle relatif (radians, sens anti-horaire, 0 = devant le joueur)
function PK:GetTargetVector()
    local dNorth, dWest, err = self:GetTargetDelta()
    if not dNorth then return nil, nil, err end
    local dist = math.sqrt(dNorth * dNorth + dWest * dWest)
    local bearing = math.atan2(dWest, dNorth)        -- 0 = nord, positif vers l'ouest
    local facing = GetPlayerFacing and GetPlayerFacing() or nil -- même convention
    if not facing then return dist, nil end
    return dist, bearing - facing
end

local function createArrow()
    local f = CreateFrame("Frame", "TaverneRoutesArrow", UIParent)
    f:SetSize(64, 84)
    f:SetPoint("TOP", UIParent, "TOP", 0, -120)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", function(self) if not PK.db.arrow.locked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        PK.db.arrow.point = { point, relPoint, x, y }
    end)

    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("CENTER", 0, 6)
    arrow = f
    PK:ApplyArrowStyle()

    -- distance dans une pastille sombre sous la flèche
    f.pill = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.pill:SetSize(64, 18)
    f.pill:SetPoint("TOP", f.tex, "BOTTOM", 0, -2)
    PK.S.Skin(f.pill, { 0.01, 0.01, 0.015, 0.8 }, { 1, 1, 1, 0.08 })
    f.dist = PK.S.Text(f.pill, "small", PK.S.C.text)
    f.dist:SetPoint("CENTER", 0, 0)
    f.dist:SetJustifyH("CENTER")
    f.dist:SetWordWrap(false)

    -- clic droit : abandonne la cible choisie (minage, quête du suivi…) et revient à l'étape du guide
    f:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and PK.focus then
            PK:ClearFocus()
            PK:Print(L("Flèche : retour à l'étape du guide."))
        end
    end)
    f:SetScript("OnEnter", function(self)
        if not PK.focus then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L("Clic droit : revenir à l'étape du guide"), 1, 1, 1)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.label = PK.S.Text(f, "small", PK.S.C.text)
    f.label:SetPoint("BOTTOM", f.tex, "TOP", 0, 2)
    f.label:SetWidth(220)
    f.label:SetJustifyH("CENTER")

    local elapsed = 0
    f:SetScript("OnUpdate", function(self, dt)
        elapsed = elapsed + dt
        if elapsed < 0.05 then return end
        elapsed = 0
        local dist, angle, err = PK:GetTargetVector()
        if not dist then
            self.tex:SetAlpha(0.25)
            self.dist:SetText(err or "?")
            self.pill:SetWidth(math.max(44, self.dist:GetStringWidth() + 18))
            return
        end
        self.tex:SetAlpha(1)
        if angle then
            if self.style and self.style.sheet then PK:SetArrowFrame(self, angle) else self.tex:SetRotation(angle) end
        end
        self.dist:SetText(string.format("%d m", math.floor(dist)))
        self.pill:SetWidth(math.max(44, self.dist:GetStringWidth() + 18))
        -- couleur : vert proche, jaune moyen, blanc loin
        if dist < 30 then self.tex:SetVertexColor(0.3, 1, 0.3)
        elseif dist < 150 then self.tex:SetVertexColor(1, 0.85, 0.2)
        else self.tex:SetVertexColor(1, 1, 1) end
        if dist <= (PK.db.arrivalRadius or 8) then
            if target and target.fantome then
                -- arrivé au corps ou à l'ange : l'étape du guide n'est pas atteinte pour autant
            elseif target and target.focus then
                PK:Print(LF("Arrivé : %s. La flèche reprend l'étape en cours.", target.label and L(target.label) or L("destination")))
                PK:ClearFocus()
            else
                PK:OnArrived()
            end
        end
    end)

    local p = PK.db.arrow.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    f:SetScale(PK.db.arrow.scale or 1)
    f:Hide()
    return f
end

PK:OnInit(function() arrow = createArrow() end)

-- Cible choisie à la main depuis le suivi des quêtes (prioritaire jusqu'au changement d'étape)
function PK:SetFocus(map, x, y, label)
    self.focus = { map = map, x = x, y = y, label = label }
    self:UpdateArrowTarget()
end

function PK:ClearFocus()
    self.focus = nil
    self:UpdateArrowTarget()
end

-- Quête à rendre dans cette étape dont les objectifs ne sont pas finis (et dont on connaît la zone)
function PK:PendingObjective(step)
    for _, q in ipairs(step.turnin or {}) do
        local peche = self.QueteSansMetier and self:QueteSansMetier(q) -- quête de métier (pêche, cuisine…) sans le métier
        if self:IsInLog(q) and not self:IsObjectivesDone(q) and not peche then
            local area = self.questArea and self.questArea[q]
            -- sans zone dans le guide : le premier secteur connu de ses objectifs (Questie, base des secteurs)
            if not area and self.Secteurs then
                local c = self.Secteurs.Candidats({ q })
                if c then area = { c[1].map, c[1].x, c[1].y } end
            end
            if area then return q, area end
        end
    end
end

-- Quête prise ou rendue sur un objet du décor (1.6.14, 08/12/2026 : « Bigobox 411 », boîte posée sur la plage de
-- Sombrivage) : quand l'enregistrement a noté à la place le PNJ que l'on avait en cible (Prophète Grisebrume, 2 %
-- plus loin), l'étape vise l'objet, au plus proche de son point d'apparition (Questie), et le nomme. Le point
-- d'origine reste dans atOriginal ; une étape notée « cliquer » est déjà juste. Rend vrai quand l'étape a été corrigée.
PK.DECOR_PORTEE = 10   -- % de la carte : au-delà, l'objet n'est pas celui de l'étape
PK.DECOR_UNIQUE = 3    -- % : apparitions toutes dans ce carré, l'objet n'a qu'un endroit sur la carte
function PK:CorrigerDecor(step)
    if type(step) ~= "table" or step._decor ~= nil then return false end
    local S = self.Secteurs
    if not (type(S) == "table" and S.DecorQuete and S.Questie and S.Questie()) then return false end
    step._decor = false
    if step.action == "cliquer" or not step.at or not (step.turnin or step.accept) then return false end
    local map = step.map or (self.currentGuide and self.currentGuide.map)
    if not map then return false end
    local function liste(x) return type(x) == "table" and x or (x and { x } or {}) end
    local choix, n = nil, 0
    local function examiner(q, fin)
        if choix == false then return end
        n = n + 1
        local ok, objets = pcall(S.DecorQuete, q, fin)
        if not (ok and objets) then choix = false return end
        local meilleur
        for _, o in ipairs(objets) do
            -- objet présent à un seul endroit de la carte (une tortue échouée par quête) : c'est lui, à n'importe
            -- quelle distance du point noté (08/12/2026 : « La tortue de mer échouée » notée 12 % plus au nord, là
            -- où le furbolg ciblé avait été vu)
            local x0, x1, y0, y1
            for _, p in ipairs(o.points) do
                if p.map == map then
                    x0, x1 = math.min(x0 or p.x, p.x), math.max(x1 or p.x, p.x)
                    y0, y1 = math.min(y0 or p.y, p.y), math.max(y1 or p.y, p.y)
                end
            end
            local seul = x0 and (x1 - x0) <= self.DECOR_UNIQUE and (y1 - y0) <= self.DECOR_UNIQUE
            for _, p in ipairs(o.points) do
                if p.map == map then
                    local d = math.sqrt((p.x - step.at[1]) ^ 2 + (p.y - step.at[2]) ^ 2)
                    if (seul or d <= self.DECOR_PORTEE) and (not meilleur or d < meilleur.d) then
                        meilleur = { d = d, x = p.x, y = p.y, nom = o.nom }
                    end
                end
            end
        end
        if not meilleur then choix = false return end
        if not choix or meilleur.d < choix.d then choix = meilleur end
    end
    for _, q in ipairs(liste(step.turnin)) do examiner(q, true) end
    for _, q in ipairs(liste(step.accept)) do examiner(q, false) end
    -- toutes les quêtes de l'étape doivent se faire sur un objet : sinon le PNJ noté reste
    if not choix or n == 0 then return false end
    step.atOriginal = step.atOriginal or { step.at[1], step.at[2] }
    step.npcOriginal = step.npcOriginal or step.npc
    step.at = { math.floor(choix.x * 10 + 0.5) / 10, math.floor(choix.y * 10 + 0.5) / 10 }
    if type(choix.nom) == "string" and choix.nom ~= "" then step.npc = choix.nom end
    step.npcid, step.action, step._decor = nil, "cliquer", true
    return true
end

-- Toutes les étapes du guide suivi, une fois Questie lisible.
function PK:CorrigerDecorGuide(g)
    g = g or self.currentGuide
    if type(g) ~= "table" or g._decorFait then return 0 end
    local S = self.Secteurs
    if not (type(S) == "table" and S.Questie and S.Questie()) then return 0 end
    local n = 0
    for _, step in ipairs(g.steps or {}) do
        if self:CorrigerDecor(step) then n = n + 1 end
    end
    g._decorFait = true
    return n
end

-- Position d'une étape : son point, ou, pour une étape « faire » sans point (quête de classe ajoutée à la copie d'une
-- route, 07/12/2026 : « Surena Caledon » du démoniste), le premier secteur connu de ses objectifs (Questie, base des
-- secteurs). Rend map, x, y (0..100), et vrai quand la position vient d'un secteur.
function PK:PositionEtape(step)
    if not step then return nil end
    if step._decor == nil and self.CorrigerDecor then pcall(self.CorrigerDecor, self, step) end
    -- 5e valeur : nom de l'objet ou de la créature visé, quand un secteur le donne
    local nom
    if step.complete and self.Secteurs and self.Secteurs.Candidats then
        local qs = type(step.complete) == "table" and step.complete or { step.complete }
        local ok, c = pcall(self.Secteurs.Candidats, qs)
        if ok and c and c[1] then
            nom = c[1].nom and self.L and self.L(c[1].nom) or c[1].nom
            if not step.at and c[1].map then return c[1].map, c[1].x, c[1].y, true, nom end
        end
    end
    if step.at then return step.map or (self.currentGuide and self.currentGuide.map), step.at[1], step.at[2], false, nom end
    return nil
end

-- secteur d'objectif visé (Secteurs.lua) : rend la cible { map, x, y en 0..1 } et le secteur, ou le point d'origine
local function secteurPour(step, quetes, map, x, y)
    if not (PK.Secteurs and map and quetes) then return nil end
    local ancre = { map = map, x = x * 100, y = y * 100 }
    -- étape d'un seul objectif (routes TaverneTrace) : ses secteurs seulement
    local filtre
    if step.obj and quetes[1] and PK.GetObjectives then
        local o = (PK:GetObjectives(quetes[1]) or {})[step.obj]
        filtre = o and o.text and o.text:lower() or (step.text and step.text:lower())
    end
    local s, c = PK.Secteurs.Cible(step, quetes, ancre, filtre)
    if not s then return nil end
    return { secteur = s, candidats = c, etape = step, quetes = quetes, ancre = ancre, filtre = filtre }
end

-- deuxième ligne de l'intitulé : l'objectif visé
local function ligneSecteur(t)
    local nom = t and t.secteur and PK.Secteurs.Nom(t.secteur)
    return nom and nom ~= "" and ("\n|cff9a9a9a" .. nom .. "|r") or ""
end

-- 1.6.20 (12/12/2026, « Hache détériorée : 1/10 » sous la flèche alors que le journal disait autre chose) : l'objectif
-- visé avec son décompte lu dans le journal à chaque mise à jour, jamais un texte gardé. Fonction pure sur la liste des
-- objectifs ({ text, done }) : l'objectif de l'étape (obj), sinon celui que nomme le filtre, sinon le premier pas fini.
function PK.ObjectifVise(objectifs, obj, filtre)
    if type(objectifs) ~= "table" or #objectifs == 0 then return nil end
    if obj and objectifs[obj] then return objectifs[obj] end
    if type(filtre) == "string" and filtre ~= "" then
        local f = filtre:lower():gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")
        for _, o in ipairs(objectifs) do
            local t = type(o.text) == "string" and o.text:lower() or ""
            if f ~= "" and (t:find(f, 1, true) or f:find((t:gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")), 1, true)) then return o end
        end
    end
    for _, o in ipairs(objectifs) do if not o.done then return o end end
    return objectifs[1]
end

local function ligneObjectif(step, quetes, filtre)
    if not (PK.GetObjectives and type(quetes) == "table") then return nil end
    for _, q in ipairs(quetes) do
        local o = PK.ObjectifVise(PK:GetObjectives(q), step and step.obj, filtre)
        if o and o.text and o.text ~= "" then
            return o.text, o.done
        end
    end
end

local function deuxiemeLigne(t, step, quetes)
    local texte, fait = ligneObjectif(step, quetes, t and t.filtre)
    if texte then
        t.objectif = texte
        return "\n" .. (fait and "|cff40d040" or "|cffffd100") .. texte .. "|r"
    end
    return ligneSecteur(t)
end

function PK:UpdateArrowTarget()
    local step = self:GetCurrentStep()
    target = nil
    local fo = self.focus
    local fantome = self.CibleDuFantome and select(2, pcall(self.CibleDuFantome, self))
    if type(fantome) ~= "table" then fantome = nil end
    if fantome then
        -- mort (1.7.0) : au corps, ou à l'ange après un raccourci par la mort
        local x, y = fantome.x / 100, fantome.y / 100
        local cont, wx, wy = worldPos(fantome.map, x, y)
        target = { map = fantome.map, x = x, y = y, cont = cont, wx = wx, wy = wy, label = fantome.label, fantome = fantome.fantome }
        if arrow then arrow.label:SetText("|cffc0c0ff" .. fantome.label .. "|r") end
    elseif fo then
        local cont, wx, wy = worldPos(fo.map, fo.x / 100, fo.y / 100)
        target = { map = fo.map, x = fo.x / 100, y = fo.y / 100, cont = cont, wx = wx, wy = wy, label = fo.label, focus = true }
        if arrow then arrow.label:SetText("|cff7fd4ff" .. (fo.label and L(fo.label) or "") .. "|r\n|cff9a9a9a" .. L("(clic droit : retour au guide)") .. "|r") end
    elseif step and not self.finished and self:PendingObjective(step) then
        -- étape de rendu, mais objectifs pas finis : la flèche va d'abord à la zone de l'objectif
        local q, area = self:PendingObjective(step)
        local map, x, y = area[1], area[2] / 100, area[3] / 100
        local sec = secteurPour(step, { q }, map, x, y)
        if sec then map, x, y = sec.secteur.map, sec.secteur.x / 100, sec.secteur.y / 100 end
        local cont, wx, wy = worldPos(map, x, y)
        local label = LF("Objectif : %s", self:GetQuestName(q))
        target = { map = map, x = x, y = y, cont = cont, wx = wx, wy = wy, label = label }
        if sec then for k, v in pairs(sec) do target[k] = v end end
        if arrow then arrow.label:SetText("|cffffd100" .. label .. "|r" .. deuxiemeLigne(target, step, { q })) end
    elseif step and not self.finished and self.PorteDeVoyage and self.CarteDeDestination
        and self:PorteDeVoyage(self:CarteDeDestination(step, self.char and self.char.stepIndex)) then
        -- autre région : la flèche va d'abord à la porte du trajet (entrée du tram), Guide.lua
        local porte = self:PorteDeVoyage(self:CarteDeDestination(step, self.char and self.char.stepIndex))
        local x, y = porte.x / 100, porte.y / 100
        local cont, wx, wy = worldPos(porte.map, x, y)
        local label = L(porte.nom)
        target = { map = porte.map, x = x, y = y, cont = cont, wx = wx, wy = wy, label = label }
        -- vraie destination (l'étape) : le conseil de vol chez le maître vise l'étape, pas la porte
        local dm, dx, dy = self:PositionEtape(step)
        local vers = self:CarteDeDestination(step, self.char and self.char.stepIndex)
        if dm ~= vers then dm, dx, dy = vers, 50, 50 end
        if dm then target.destCont, target.destWx, target.destWy = worldPos(dm, dx / 100, dy / 100) end
        if arrow then arrow.label:SetText("|cffffd100" .. label .. "|r") end
    elseif step and not self.finished and self:PositionEtape(step) then
        local map, px, py = self:PositionEtape(step)
        local x, y = px / 100, py / 100
        -- étape « faire » : le secteur de l'objectif restant le plus proche, au lieu du point unique du guide
        local sec
        if step.complete and not step.accept and not step.turnin then
            local qs = type(step.complete) == "table" and step.complete or { step.complete }
            sec = secteurPour(step, qs, map, x, y)
            if sec then map, x, y = sec.secteur.map, sec.secteur.x / 100, sec.secteur.y / 100 end
        end
        local cont, wx, wy
        if map then cont, wx, wy = worldPos(map, x, y) end
        local title = step.npc and L(step.npc) or string.format("%.1f, %.1f", px, py)
        if self.BuildStepView and self.char then
            local ok, view = pcall(self.BuildStepView, self, step, self.char.stepIndex)
            if ok and view and (view.actionText or view.action) then title = view.actionText or view.action end
        end
        target = { map = map, x = x, y = y, cont = cont, wx = wx, wy = wy, label = title }
        if sec then for k, v in pairs(sec) do target[k] = v end end
        local qs = step.complete and (type(step.complete) == "table" and step.complete or { step.complete }) or nil
        if arrow then arrow.label:SetText(title .. (qs and deuxiemeLigne(target, step, qs) or ligneSecteur(target))) end
    end
    self:UpdateArrowVisibility()
    if self.SyncTomTom then self:SyncTomTom() end
    if self.UpdateMapPins then self:UpdateMapPins() end
    -- repère dans le monde (Waypoint.lua) : suit la même cible que la flèche
    if self.UpdateWorldWaypoint then self:UpdateWorldWaypoint() end
    -- Shortest Path Forever (Nav.lua) seulement si TomTom ne guide pas
    if self.SyncSPF and not self:UseTomTom() then self:SyncSPF() end
    if self.UpdateActions then self:UpdateActions() end
end

function PK:UpdateArrowVisibility()
    if not arrow then return end
    if target and self.db.arrow.shown then arrow:Show() else arrow:Hide() end
    -- quand Shortest Path guide la cible, sa flèche remplace la nôtre ; la nôtre reste active
    -- (invisible, sans clic) pour valider l'arrivée sur les étapes « aller à »
    local tomtom = self:UseTomTom() and target ~= nil
    -- 1.6.20 : quand Shortest Path suit un autre guide (la fenêtre du guide suivi), sa flèche ne montre pas la cible de
    -- TaverneRoutes ni ses décomptes : la nôtre revient
    local autre = self.SPFAutreGuide and self:SPFAutreGuide()
    local spf = (not tomtom) and ((self.SPFGuiding and self:SPFGuiding())
        or (not autre and self.SPFReplacesMarks and self:SPFReplacesMarks()))
    arrow:SetAlpha((tomtom or spf) and 0 or 1)
    arrow:EnableMouse(not (tomtom or spf))
end

-- 1.6.20 : le décompte sous la flèche suit le journal (rafraîchi au plus toutes les 0,3 s)
if CreateFrame and C_Timer then
    local prevu = false
    local fj = CreateFrame("Frame")
    fj:RegisterEvent("QUEST_LOG_UPDATE")
    fj:RegisterEvent("UNIT_QUEST_LOG_CHANGED")
    fj:SetScript("OnEvent", function()
        if prevu or not PK.db then return end
        prevu = true
        C_Timer.After(0.3, function()
            prevu = false
            if PK.UpdateArrowTarget and PK.char then pcall(PK.UpdateArrowTarget, PK) end
        end)
    end)
end
