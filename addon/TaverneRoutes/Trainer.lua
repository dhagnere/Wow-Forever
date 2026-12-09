-- TaverneRoutes - Rappel d'entraînement : nouveaux sorts aux niveaux pairs, maître le plus proche
local _, PK = ...
local L, LF = PK.L, PK.LF

local TRAINERS = {
    PRIEST = {
        { name = "Prêtresse Josetta", place = "Comté-de-l'Or (auberge)", map = 1429, x = 43.3, y = 65.7 },
        { name = "Grande prêtresse Laurena", place = "Hurlevent (cathédrale)", map = 1453, x = 38.6, y = 26.1 },
        { name = "Prêtresse Anetta", place = "Abbaye de Comté du Nord", map = 1429, x = 49.8, y = 39.5 },
    },
    PALADIN = {
        { name = "Bromos Grummner", place = "Anvilmar (vallée de Froidecrête)", map = 1426, x = 28.8, y = 68.3 },
        { name = "Azar Stronghammer", place = "Kharanos", map = 1426, x = 47.6, y = 52.1 },
        { name = "Brandur Ironhammer", place = "Forgefer (salle des Mystères)", map = 1455, x = 23.1, y = 6.1 },
        { name = "Arthur le Fidèle", place = "Hurlevent (cathédrale)", map = 1453, x = 38.7, y = 32.8 },
        { name = "Frère Wilhelm", place = "Comté-de-l'Or", map = 1429, x = 41.1, y = 66.0 },
    },
    HUNTER = {
        { name = "Thorgas Grimson", place = "Anvilmar (vallée de Froidecrête)", map = 1426, x = 29.2, y = 67.5 },
        { name = "Grif Wildheart", place = "Kharanos", map = 1426, x = 45.8, y = 53.0 },
        { name = "Dargh Trueaim", place = "Pavillon des pérégrins (Loch Modan)", map = 1432, x = 82.4, y = 62.4 },
        { name = "Regnus Thundergranite", place = "Forgefer (hall des Armes)", map = 1455, x = 69.9, y = 82.9 },
        { name = "Einris Brightspear", place = "Hurlevent (quartier des nains)", map = 1453, x = 61.6, y = 15.3 },
    },
    WARRIOR = {
        { name = "Lyria Du Lac", place = "Comté-de-l'Or (auberge)", map = 1429, x = 41.1, y = 65.8 },
        { name = "Ilsa Corbin", place = "Hurlevent (vieille ville)", map = 1453, x = 78.5, y = 45.7 },
        { name = "Llane Beshere", place = "Abbaye de Comté du Nord", map = 1429, x = 50.2, y = 42.3 },
    },
}
PK.TRAINERS = TRAINERS

-- liste des maîtres : données générées depuis la base (toutes classes) sinon la liste ci-dessus
local function trainerList(cls)
    local data = PK.trainerData and PK.trainerData[cls]
    if data then
        local out = {}
        for _, t in ipairs(data) do
            out[#out + 1] = { name = t[1], place = t[2], map = t[3], x = t[4], y = t[5] }
        end
        return out
    end
    return TRAINERS[cls]
end

function PK:NearestTrainer()
    local list = trainerList(select(2, UnitClass("player")))
    if not list then return nil end
    local cont, px, py = self:GetPlayerWorldPos()
    local best, bestDist
    for _, t in ipairs(list) do
        local c, pos = C_Map.GetWorldPosFromMapPos(t.map, CreateVector2D(t.x / 100, t.y / 100))
        if c and pos and cont == c then
            local wx, wy = pos:GetXY()
            local d = math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2)
            if not bestDist or d < bestDist then best, bestDist = t, d end
        end
    end
    return best, bestDist
end

-- Prochaine étape « maître de classe » prévue par le guide
function PK:NextTrainerStep()
    local g = self.currentGuide
    if not g then return nil end
    for i = self.char.stepIndex, #g.steps do
        local s = g.steps[i]
        if s.manual and s.class and self:IsOwnStep(s) and (s.text or ""):find("aître de classe") then
            return i, s
        end
    end
end

-- Prochaine visite au maître de ta classe, dans le guide suivi puis les chapitres qui le suivent (1.6.16) :
-- guide, index, étape ; nil quand aucune n'est prévue dans les quatre prochains guides.
function PK:ProchainMaitre()
    local g = self.currentGuide
    local depuis = self.char and self.char.stepIndex or 1
    for _ = 1, 4 do
        if type(g) ~= "table" then return nil end
        for i = depuis, #(g.steps or {}) do
            local s = g.steps[i]
            if self:IsTrainerStep(s) and s.at and (not self.IsOwnStep or self:IsOwnStep(s)) then return g, i, s end
        end
        g = g.next and self.guides and self.guides[g.next]
        depuis = 1
    end
end

-- Sorts à apprendre sans maître de ta classe sur ce continent (08/12/2026 : démoniste à Sombrivage, aucun maître
-- démoniste de l'Alliance en Kalimdor) : où le guide t'emmène. nil quand il n'y a rien à dire.
function PK:ConseilMaitre()
    local lvl = UnitLevel and UnitLevel("player") or 1
    local reste = self:TrainerSpellsToLearn(lvl)
    if not reste or #reste == 0 then return nil end
    if self:NearestTrainer() then return nil end
    local g, i, s = self:ProchainMaitre()
    if g and s then
        local ou = s.npc and L(s.npc) or L("ton maître de classe")
        if g == self.currentGuide then
            return LF("%d sort(s) à apprendre, mais aucun maître de ta classe sur ce continent : le guide t'emmène chez %s à l'étape %d.", #reste, ou, i)
        end
        return LF("%d sort(s) à apprendre, mais aucun maître de ta classe sur ce continent : le guide t'emmène chez %s dans « %s » (étape %d).", #reste, ou, L(g.name or g.id or "?"), i)
    end
    return LF("%d sort(s) à apprendre, mais aucun maître de ta classe sur ce continent : ils t'attendent à ton retour en ville.", #reste)
end

PK:On("PLAYER_LEVEL_UP", function(_, level)
    level = tonumber(level) or UnitLevel("player")
    if level < 4 or level % 2 ~= 0 then return end
    PK.rappelMaitre = GetTime and GetTime() or 0
    local msg = LF("Niveau %d : nouveaux sorts disponibles chez ton maître de classe.", level)
    local i = PK:NextTrainerStep()
    local loin = not PK:NearestTrainer() and PK:ProchainMaitre()
    if loin then
        local g, j, s = PK:ProchainMaitre()
        msg = msg .. " " .. (g == PK.currentGuide and LF("Aucun sur ce continent : le guide t'emmène chez %s à l'étape %d.", L(s.npc or "?"), j)
            or LF("Aucun sur ce continent : le guide t'emmène chez %s dans « %s ».", L(s.npc or "?"), L(g.name or g.id or "?")))
    elseif i then
        msg = msg .. " " .. LF("Le guide t'y emmène à l'étape %d.", i)
    else
        local t, d = PK:NearestTrainer()
        if t then msg = msg .. " " .. LF("Le plus proche : %s, %s (%d m).", L(t.name), L(t.place), d) end
    end
    PK:Notify("|cffffd100" .. msg .. "|r", "trainer")
end)

-- Chasseur : rappel quand les munitions baissent (emplacement des munitions = 0)
local lastAmmoWarn = -1000
local function checkAmmo()
    if select(2, UnitClass("player")) ~= "HUNTER" or not GetInventoryItemCount then return end
    local count = GetInventoryItemCount("player", 0) or 0
    local id = GetInventoryItemID and GetInventoryItemID("player", 0)
    if not id then return end -- pas encore de munitions équipées
    if count < 200 and GetTime() - lastAmmoWarn > 300 then
        lastAmmoWarn = GetTime()
        local i = PK.ProchainAchat and PK:ProchainAchat(PK.char and PK.char.stepIndex or 1, 60)
        if i then
            PK:Alert(LF("Munitions : plus que %d ! Le guide passe chez ton marchand à l'étape %d.", count, i))
        else
            PK:Alert(LF("Munitions : plus que %d ! Rachète flèches ou balles au prochain marchand.", count))
        end
    end
end
PK:On("BAG_UPDATE", function() C_Timer.After(1, checkAmmo) end)
PK.CheckAmmo = checkAmmo

---------------------------------------------------------------------------
-- Achats propres à la classe (1.6.5) : étapes `achat` notées par TaverneTrace (munitions du chasseur, composants
-- de sorts, fioles du voleur). Une étape d'achat est passée d'office quand les sacs en ont assez ; sinon elle dit
-- combien il en reste, et les étapes qui la précèdent préviennent que le marchand est sur la route.
---------------------------------------------------------------------------
PK.SEUILS_ACHAT = { munitions = 400, composants = 3, poisons = 5 }

-- Réserve dans les sacs pour une étape d'achat : quantité (la plus basse des objets achetés), seuil, nom de l'objet
function PK:ReserveAchat(step)
    if not (step and step.achat) or step.achat == "hv" then return nil end
    local seuil = self.SEUILS_ACHAT[step.achat] or 3
    local compter = GetItemCount or function() return 0 end
    if step.achat == "munitions" then
        local n
        if GetInventoryItemID and GetInventoryItemID("player", 0) and GetInventoryItemCount then
            n = GetInventoryItemCount("player", 0) or 0 -- munitions équipées : toutes celles du même type dans les sacs
        end
        if not n then
            n = 0
            for _, id in ipairs(step.objets or {}) do n = n + (compter(id) or 0) end
        end
        local quoi = type(step.text) == "string" and step.text:find("balles") and L("balles") or L("flèches")
        return n, seuil, quoi
    end
    local min, nom
    for _, id in ipairs(step.objets or {}) do
        local c = compter(id) or 0
        if not min or c < min then min, nom = c, (GetItemInfo and GetItemInfo(id)) end
    end
    if not min then return nil end
    if not nom and #(step.objets or {}) == 1 and type(step.text) == "string" then
        nom = step.text:match(": achète (.-) chez ") -- objet pas encore dans le cache du jeu
    end
    return min, seuil, nom or L("composants")
end

-- Assez en réserve : l'étape d'achat n'a plus lieu d'être
function PK:AchatInutile(step)
    local n, seuil = self:ReserveAchat(step)
    return n ~= nil and n >= seuil
end

-- Achats à l'hôtel des ventes (1.6.18) : étape `achat = "hv"` de TaverneTrace 1.10.10, facultative. Une ligne par
-- objet : quantité dans les sacs sur quantité voulue, et la quête qu'il sert ; une ligne est faite quand les sacs en ont
-- assez ou que sa quête est déjà rendue. L'étape est faite quand toutes ses lignes le sont, ou quand on referme
-- l'hôtel des ventes à cette étape (on a acheté ce qu'on voulait), ou passée à la main.
function PK:LignesAchatHV(step)
    local out, compter = {}, GetItemCount or function() return 0 end
    for i, id in ipairs(step.objets or {}) do
        local n = (step.quantites and tonumber(step.quantites[i])) or 1
        local q = step.pourQuete and step.pourQuete[i] or nil
        if q == false then q = nil end
        local a = compter(id) or 0
        local rendue = q and self.IsTurnedIn and self:IsTurnedIn(q) or false
        local nom = GetItemInfo and GetItemInfo(id)
        if not nom and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
        out[#out + 1] = { id = id, nom = nom or LF("objet %d", id), a = math.min(a, n), n = n, q = q, fait = a >= n or rendue, rendue = rendue }
    end
    return out
end

function PK:AchatHVFait(step)
    local l = self:LignesAchatHV(step)
    if #l == 0 then return true end
    for _, x in ipairs(l) do if not x.fait then return false end end
    return true
end

PK:On("AUCTION_HOUSE_CLOSED", function()
    local s, i = PK:GetCurrentStep()
    if s and i and s.achat == "hv" and PK.char and PK.char.skipped then
        PK.char.skipped[i] = true
        PK.hold = false
        if PK.Refresh then PK:Refresh(true) end
    end
end)

-- Prochaine étape d'achat de la route où la réserve est basse (dans les `portee` étapes suivantes)
function PK:ProchainAchat(depuis, portee)
    local g = self.currentGuide
    if not (g and g.steps and depuis) then return nil end
    for i = depuis, math.min(#g.steps, depuis + (portee or 25)) do
        local s = g.steps[i]
        if s.achat and not (self.char and self.char.skipped and self.char.skipped[i]) and self:IsOwnStep(s) then
            local n, seuil, nom = self:ReserveAchat(s)
            if n and n < seuil then return i, s, n, nom end
        end
    end
end

---------------------------------------------------------------------------
-- Étapes « Maître de classe » : passées toutes seules quand il n'y a plus rien à apprendre
---------------------------------------------------------------------------
function PK:IsTrainerStep(step)
    return step and step.manual and type(step.text) == "string" and step.text:find("^Maître de classe") ~= nil
end

-- niveau visé par l'étape (« sorts du niveau 4 », « (niveau 36-38) ») ; sinon ton niveau
local function stepLevel(step)
    local n = step.text:match("niveau[x]? (%d+)") or step.text:match("^Maître de classe %((%d+)")
    return tonumber(n) or (UnitLevel and UnitLevel("player")) or 1
end

local function known(id)
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    if IsSpellKnown and IsSpellKnown(id) then return true end
    return false
end

-- sorts de ta classe (et de ta race) que tu n'as pas encore, jusqu'au niveau donné (données du jeu, WoW Forever)
-- { { name, rank, level, id } } triés par niveau ; nil si les données manquent (Classic)
function PK:TrainerSpellsToLearn(maxLevel)
    local cls = select(2, UnitClass("player"))
    local list = self.classSpells and self.classSpells[cls]
    if not list then return nil end
    local _, _, rid = UnitRace("player")
    maxLevel = maxLevel or (UnitLevel and UnitLevel("player")) or 1
    local best, rows, resolved = {}, {}, 0
    for _, r in ipairs(list) do
        local lvl, id, mask, rank, need = r[1], r[2], r[3], r[4], r[5]
        if (not PK.RaceMaskOK or PK.RaceMaskOK(mask, rid)) and (need == 0 or known(need)) then
            local name = GetSpellInfo and GetSpellInfo(id)
            if name then
                resolved = resolved + 1
                if known(id) then
                    if rank >= (best[name] or 0) then best[name] = math.max(rank, 1) end
                elseif lvl <= maxLevel then
                    rows[#rows + 1] = { name = name, rank = rank, level = lvl, id = id }
                end
            end
        end
    end
    if resolved == 0 or not (IsPlayerSpell or IsSpellKnown) then return nil end -- le jeu ne répond pas : on ne devine rien
    local out, seen = {}, {}
    for _, r in ipairs(rows) do
        -- rang plus haut déjà connu : celui-ci ne s'apprend plus
        if not (best[r.name] and r.rank > 0 and r.rank <= best[r.name]) and not seen[r.name .. r.rank] then
            seen[r.name .. r.rank] = true
            out[#out + 1] = r
        end
    end
    table.sort(out, function(a, b) if a.level ~= b.level then return a.level < b.level end return a.name < b.name end)
    return out
end

function PK:TrainerSpellsText(maxLevel)
    local list = self:TrainerSpellsToLearn(maxLevel)
    if not list then return nil end
    if #list == 0 then return L("Rien de nouveau à apprendre pour l'instant : tu as déjà tous tes sorts.") end
    local parts = {}
    for i, r in ipairs(list) do
        if i > 12 then parts[#parts + 1] = LF("et %d autre(s)", #list - 12); break end
        parts[#parts + 1] = r.rank > 0 and LF("%s (rang %d)", r.name, r.rank) or r.name
    end
    return LF("À apprendre : %s.", table.concat(parts, ", "))
end

function PK:TrainerStepDone(step)
    if not self:IsTrainerStep(step) then return false end
    if step.class and select(2, UnitClass("player")) ~= step.class then return false end
    local t = self.char and self.char.trainedLevel
    if t ~= nil and t >= stepLevel(step) then return true end
    -- d'après tes sorts : plus rien à apprendre jusqu'au niveau de l'étape (ou le tien s'il est plus bas)
    local lvl = math.min(stepLevel(step), (UnitLevel and UnitLevel("player")) or 1)
    local left = self:TrainerSpellsToLearn(lvl)
    return left ~= nil and #left == 0
end

-- sorts encore à apprendre (et payables) chez le maître ouvert ; nil si ce n'est pas un maître de classe
function PK:TrainerLeft()
    if not (GetNumTrainerServices and GetTrainerServiceInfo) then return nil end
    if IsTradeskillTrainer and IsTradeskillTrainer() then return nil end
    local left, poor = 0, 0
    for i = 1, GetNumTrainerServices() or 0 do
        local _, _, kind = GetTrainerServiceInfo(i)
        if kind == "available" then
            local c = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0
            if GetMoney and GetMoney() < c then poor = poor + 1 else left = left + 1 end
        end
    end
    return left, poor
end

local function checkTrainer()
    if not (PK.char and PK.TrainerLeft) then return end
    local left, poor = PK:TrainerLeft()
    if left == nil or left > 0 then return end
    local lvl = UnitLevel and UnitLevel("player") or 1
    local was = PK.char.trainedLevel
    PK.char.trainedLevel = math.max(was or 0, lvl)
    local step = PK:GetCurrentStep()
    if PK:IsTrainerStep(step) and PK:TrainerStepDone(step) and was ~= PK.char.trainedLevel then
        if poor > 0 then PK:Print(LF("Maître de classe : %d sort(s) trop cher(s) pour l'instant, étape passée quand même.", poor)) end
        if PK.ScheduleRefresh then PK.ScheduleRefresh() elseif PK.Refresh then PK:Refresh() end
    end
end
PK:On("TRAINER_SHOW", function() if C_Timer then C_Timer.After(0.3, checkTrainer) else checkTrainer() end end)
PK:On("TRAINER_UPDATE", function() if C_Timer then C_Timer.After(0.2, checkTrainer) else checkTrainer() end end)
PK:On("TRAINER_CLOSED", checkTrainer)
