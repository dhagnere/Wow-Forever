-- TaverneRoutes - Raccourci par la mort (« death skip »), mode normal uniquement.
-- Quand la destination de l'étape est loin et qu'un cimetière en est bien plus proche que toi, le guide propose de
-- mourir, de libérer ton esprit et de ressusciter auprès de l'ange : tu réapparais près de la destination.
-- Jamais en Hardcore (la mort y est définitive). Désactivé par défaut : /tr mort ou panneau Réglages.
local _, PK = ...
local L, LF = PK.L, PK.LF

local MIN_DIRECT = 600   -- yards : en dessous, le trajet à pied est court, pas de raccourci
local MIN_GAIN = 800     -- yards économisés au minimum (mourir, se libérer et ressusciter prend 1 à 2 min)
local MIN_RATIO = 0.5    -- et au moins la moitié du trajet

local function worldPos(mapID, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local cont, pos = C_Map.GetWorldPosFromMapPos(mapID, CreateVector2D(x, y))
    if cont and pos then
        local wx, wy = pos:GetXY()
        return cont, wx, wy
    end
end

local function dist(ax, ay, bx, by)
    local dx, dy = ax - bx, ay - by
    return math.sqrt(dx * dx + dy * dy)
end

-- Mal de résurrection en Classic : aucun jusqu'au niveau 10, puis 1 min par niveau au-delà, 10 min dès le niveau 20
function PK:ResSicknessMinutes(level)
    level = level or (UnitLevel and UnitLevel("player")) or 1
    if level <= 10 then return 0 end
    return math.min(10, level - 10)
end

function PK:DeathSkipEnabled()
    return self.db and self.db.deathSkip and not self:IsHardcore()
end

-- Conseil de raccourci pour la cible actuelle de la flèche : renvoie le texte et les détails, ou nil
function PK:DeathSkipAdvice()
    if not self:DeathSkipEnabled() then return nil end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return nil end
    if IsInInstance and IsInInstance() then return nil end
    local t = self.GetTarget and self:GetTarget()
    if not (t and t.cont and t.wx) then return nil end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local gys = map and self.graveyards and self.graveyards[map]
    if not gys then return nil end
    local cont, px, py = self:GetPlayerWorldPos()
    if not cont or cont ~= t.cont then return nil end
    local direct = dist(px, py, t.wx, t.wy)
    if direct < MIN_DIRECT then return nil end
    -- on réapparaît au cimetière le plus proche de l'endroit où l'on meurt (dans la zone)
    local best, bestD
    for _, g in ipairs(gys) do
        local c, gx, gy = worldPos(map, g[1], g[2])
        if c == cont then
            local d = dist(px, py, gx, gy)
            if not bestD or d < bestD then best, bestD = { gx, gy, g }, d end
        end
    end
    if not best then return nil end
    local after = dist(best[1], best[2], t.wx, t.wy)
    local gain = direct - after
    if gain < math.max(MIN_GAIN, direct * MIN_RATIO) then return nil end
    local mins = self:ResSicknessMinutes()
    local cost = mins == 0 and L("pas de Mal de la résurrection à ton niveau")
        or LF("Mal de la résurrection %d min et -25 %% de durabilité : rends tes quêtes pendant ce temps", mins)
    local text = LF("Raccourci par la mort : le cimetière est à %d m de la destination (contre %d m d'ici). Meurs (chute, monstres plus forts), libère ton esprit et ressuscite auprès du gardien des âmes (%s).",
        math.floor(after + 0.5), math.floor(direct + 0.5), cost)
    return text, { direct = direct, after = after, gain = gain, sickness = mins, graveyard = best[3] }
end

-- La position change sans événement : on revérifie toutes les 3 s et on rafraîchit le guide si le conseil change
local last
local function tick()
    if not (PK.db and PK.db.deathSkip) then
        if last then last = nil; if PK.UpdateUI then PK:UpdateUI() end end
        return
    end
    local text = PK:DeathSkipAdvice()
    if text then PK.conseilMortVu = GetTime and GetTime() or 0 end -- une mort qui suit ce conseil est un raccourci
    local key = text and text:gsub("%d+", "#") or nil -- les distances bougent : on compare la forme du conseil
    if key ~= last then
        last = key
        if PK.UpdateUI then PK:UpdateUI() end
    end
end

PK:OnInit(function()
    if PK.db.deathSkip == nil then PK.db.deathSkip = false end
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(3, tick) end
end)

-- Étapes « Meurs ici » des routes : gain minimum selon le Mal de la résurrection
function PK:DeathSkipStepWorth(step)
    if not self:DeathSkipEnabled() then return false end
    local level = UnitLevel and UnitLevel("player") or 1
    local gain = tonumber(step.deathskip) or 0
    if level <= 10 then return true end
    if level < 20 then return gain >= 1200 end
    return gain >= 1500
end

-- L'étape ne sert plus si, d'où tu es, tu ne réapparaîtrais pas à ce cimetière (autre zone, autre cimetière plus près)
function PK:DeathSkipStepObsolete(step)
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return false end -- en route vers le cimetière
    local guideMap = self.currentGuide and self.currentGuide.map
    local map = step.map or guideMap
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not here then return false end
    if here ~= map then return true end
    local gys = self.graveyards and self.graveyards[map]
    local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not (gys and pos) then return false end
    local _, px, py = worldPos(map, pos:GetXY())
    if not px then return false end
    local best, bestD
    for _, g in ipairs(gys) do
        local _, gx, gy = worldPos(map, g[1], g[2])
        if gx then
            local d = dist(px, py, gx, gy)
            if not bestD or d < bestD then best, bestD = g, d end
        end
    end
    if not best then return false end
    return math.abs(best[1] * 100 - step.at[1]) > 0.6 or math.abs(best[2] * 100 - step.at[2]) > 0.6
end

function PK:DeathSkipCommand(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "oui" then self.db.deathSkip = true
    elseif arg == "off" or arg == "non" then self.db.deathSkip = false
    else self.db.deathSkip = not self.db.deathSkip end
    if self.db.deathSkip and self:IsHardcore() then
        self:Print(L("Raccourci par la mort : activé, mais jamais proposé en mode Hardcore."))
    else
        self:Print(self.db.deathSkip and L("Raccourci par la mort : activé (mode normal)") or L("Raccourci par la mort : désactivé"))
    end
    if self.UpdateUI then self:UpdateUI() end
    if self.UpdateOptions then self:UpdateOptions() end
end

---------------------------------------------------------------------------
-- Flèche du fantôme (1.7.0) : mort, la flèche mène au corps ; après un raccourci par la mort (étape « Meurs ici » ou
-- conseil affiché juste avant), à l'ange, le gardien des âmes du cimetière le plus proche, pour ressusciter là.
---------------------------------------------------------------------------
PK.RACCOURCI_DELAI = 20 -- secondes : une mort dans ce délai après le conseil de raccourci est ce raccourci

-- Fonction pure. Cible du fantôme : `corps` { map, x, y } (0-100), `anges` { { map, x, y } } (0-100), `joueur`
-- { map, x, y } (0-100), `raccourci` : la mort était voulue. Rend { map, x, y, label, fantome = "corps"|"ange" } ou nil.
function PK.CibleFantome(raccourci, corps, anges, joueur)
    if raccourci and joueur and type(anges) == "table" then
        local best, bd
        for _, a in ipairs(anges) do
            if a.map == joueur.map then
                local d = (a.x - joueur.x) ^ 2 + (a.y - joueur.y) ^ 2
                if not bd or d < bd then best, bd = a, d end
            end
        end
        if best then return { map = best.map, x = best.x, y = best.y, fantome = "ange",
            label = L("Raccourci par la mort : parle au gardien des âmes pour ressusciter ici") } end
    end
    if corps and corps.map and corps.x then
        return { map = corps.map, x = corps.x, y = corps.y, fantome = "corps", label = L("Retourne à ton corps") }
    end
end

-- Position du corps : sur la carte du joueur, sinon sur ses cartes parentes (zone, continent)
function PK:PositionCorps()
    if not (C_DeathInfo and C_DeathInfo.GetCorpseMapPosition and C_Map and C_Map.GetBestMapForUnit) then return nil end
    local map = C_Map.GetBestMapForUnit("player")
    local vus = {}
    while map and not vus[map] do
        vus[map] = true
        local ok, pos = pcall(C_DeathInfo.GetCorpseMapPosition, map)
        if ok and pos and pos.GetXY then
            local x, y = pos:GetXY()
            if x and (x > 0 or y > 0) then return { map = map, x = x * 100, y = y * 100 } end
        end
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(map)
        map = info and info.parentMapID
    end
end

function PK:CibleDuFantome()
    if not (UnitIsGhost and UnitIsGhost("player")) then return nil end
    if IsInInstance and IsInInstance() then return nil end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local joueur
    if map and C_Map.GetPlayerMapPosition then
        local p = C_Map.GetPlayerMapPosition(map, "player")
        if p then
            local x, y = p:GetXY()
            if x then joueur = { map = map, x = x * 100, y = y * 100 } end
        end
    end
    local anges = {}
    for _, g in ipairs(map and self.graveyards and self.graveyards[map] or {}) do
        anges[#anges + 1] = { map = map, x = g[1] * 100, y = g[2] * 100 }
    end
    return PK.CibleFantome(self.mortRaccourci, self:PositionCorps(), anges, joueur)
end

PK:On("PLAYER_DEAD", function()
    local step = PK.GetCurrentStep and PK:GetCurrentStep()
    local recent = PK.conseilMortVu and GetTime and (GetTime() - PK.conseilMortVu) <= PK.RACCOURCI_DELAI
    PK.mortRaccourci = (step and step.deathskip) and true or recent or false
end)
local function vivant()
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
    PK.mortRaccourci = nil
    if PK.UpdateArrowTarget then PK:UpdateArrowTarget() end
end
PK:On("PLAYER_ALIVE", vivant)
PK:On("PLAYER_UNGHOST", vivant)
-- libérer son esprit déclenche aussi PLAYER_ALIVE : la flèche passe alors au corps ou à l'ange
PK:On("PLAYER_ALIVE", function() if PK.UpdateArrowTarget then PK:UpdateArrowTarget() end end)
