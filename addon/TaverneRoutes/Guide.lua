-- TaverneRoutes - Moteur de guide : état des quêtes, validation et progression des étapes
local _, PK = ...
local L, LF = PK.L, PK.LF

--[[ Format d'une étape (tous les champs sont optionnels) :
    {
        text    = "Texte libre affiché en premier",
        accept  = { 783, 7 },        -- quêtes à prendre
        complete= { 7 },             -- quêtes dont il faut finir les objectifs
        turnin  = { 783 },           -- quêtes à rendre
        level   = 4,                 -- atteindre ce niveau
        at      = { 48.2, 42.9 },    -- coordonnées (en %) pour la flèche
        map     = 1429,              -- uiMapID (par défaut : guide.map)
        npc     = "Député Willem",   -- PNJ concerné (affichage)
        danger  = "Mob élite",       -- avertissement Hardcore affiché en rouge
        class   = "WARRIOR",         -- étape réservée à une classe (token anglais)
        race    = "Human",           -- étape réservée à une race (token anglais)
        manual  = true,              -- ne se valide qu'avec le bouton "Suivant"
    }
    Une étape sans condition (ni accept/complete/turnin/level) mais avec `at`
    se valide quand on arrive à destination. Sans `at` non plus, elle est manuelle.
]]

local questLog = {}   -- [questID] = { index, complete, title }
local turnedIn = {}   -- quêtes rendues pendant la session (le flag serveur peut arriver en retard)
PK.questLog = questLog

local function isFlaggedCompleted(questID)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(questID)
    elseif IsQuestFlaggedCompleted then
        return IsQuestFlaggedCompleted(questID)
    end
    return false
end

function PK:ScanQuestLog()
    wipe(questLog)
    local zone
    for i = 1, GetNumQuestLogEntries() do
        local title, level, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
        if isHeader then
            zone = title
        elseif questID and questID > 0 then
            questLog[questID] = { index = i, title = title, level = level, zone = zone,
                                  complete = (isComplete == 1 or isComplete == true) }
        end
    end
end

function PK:IsTurnedIn(q) return turnedIn[q] or isFlaggedCompleted(q) or false end
function PK:IsInLog(q) return questLog[q] ~= nil end
function PK:IsAccepted(q) return self:IsInLog(q) or self:IsTurnedIn(q) end
function PK:IsObjectivesDone(q)
    return self:IsTurnedIn(q) or (questLog[q] ~= nil and questLog[q].complete)
end

-- Un objectif précis (rang dans le journal) fini : étapes « tuer » et « récolter » des routes TaverneTrace (champ obj)
function PK:IsObjectiveDone(q, rang)
    if self:IsObjectivesDone(q) then return true end
    local entry = questLog[q]
    if not (entry and rang) then return false end
    local _, _, finished = GetQuestLogLeaderBoard(rang, entry.index)
    return finished and true or false
end

-- Nom de quête, sans jamais afficher « Quête #61 » quand une source le connaît. Dans l'ordre :
--   1. le journal de quêtes (titre localisé), 2. le cache du jeu (C_QuestLog), 3. le guide suivi, puis tous les guides
--   chargés, 4. la base de TaverneRoutes (PK.worldQuests), 5. Questie (LibQuestieDB), 6. les quêtes de classe apprises
--   par TaverneTrace, 7. les noms déjà vus, retenus pour tout le compte (TaverneRoutesDB.nomsQuetes).
-- Un nom encore inconnu est demandé au jeu (RequestLoadQuestByID) ; la fenêtre se rafraîchit quand il arrive.
local nomsVus = {}
local demandes = {}

local function NomValide(n)
    return type(n) == "string" and n ~= "" and not n:find("^Quête #") and not n:find("^Quest #") and not n:find("^Misión #")
end

local function Retenir(q, n)
    nomsVus[q] = n
    if PK.db then
        PK.db.nomsQuetes = PK.db.nomsQuetes or {}
        PK.db.nomsQuetes[q] = n
    end
    return n
end

local function NomQuestie(q)
    local lib = rawget(_G, "LibQuestieDB")
    local Q = type(lib) == "table" and lib.Quest
    if not (type(Q) == "table" and type(Q.Get) == "function") then return nil end
    local ok, n = pcall(Q.Get, q, "name")
    return ok and NomValide(n) and n or nil
end

local function NomDesGuides(self, q)
    for _, g in pairs(self.guides or {}) do
        local n = g.quests and g.quests[q]
        if NomValide(n) then return L(n) end
    end
end

function PK:GetQuestName(q)
    q = tonumber(q) or q
    if questLog[q] and NomValide(questLog[q].title) then return Retenir(q, questLog[q].title) end
    if nomsVus[q] then return nomsVus[q] end
    if C_QuestLog then
        for _, f in ipairs({ C_QuestLog.GetTitleForQuestID, C_QuestLog.GetQuestInfo }) do
            if f then
                local ok, title = pcall(f, q)
                if ok and NomValide(title) then return Retenir(q, title) end
            end
        end
    end
    local g = self.currentGuide
    local n = g and g.quests and g.quests[q]
    if NomValide(n) then return Retenir(q, L(n)) end
    local e = self.worldQuests and self.worldQuests[q]
    if e and NomValide(e[15]) then return Retenir(q, L(e[15])) end
    n = NomDesGuides(self, q) or NomQuestie(q)
    if n then return Retenir(q, n) end
    local appris = rawget(_G, "TaverneTraceDB")
    appris = type(appris) == "table" and appris.quetesClasse and appris.quetesClasse[q]
    if appris and NomValide(appris.titre) then return Retenir(q, appris.titre) end
    if self.db and self.db.nomsQuetes and NomValide(self.db.nomsQuetes[q]) then
        nomsVus[q] = self.db.nomsQuetes[q]
        return nomsVus[q]
    end
    if type(q) == "number" and not demandes[q] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
        demandes[q] = true
        pcall(C_QuestLog.RequestLoadQuestByID, q)
    end
    return LF("Quête #%d", tonumber(q) or 0)
end

-- Nom demandé au jeu arrivé : on l'affiche
-- (cadre à part : sur un client qui ne connaît pas l'événement, l'inscription échoue sans rien casser)
if CreateFrame and C_QuestLog and C_QuestLog.RequestLoadQuestByID then
    local f = CreateFrame("Frame")
    if pcall(f.RegisterEvent, f, "QUEST_DATA_LOAD_RESULT") then
        f:SetScript("OnEvent", function(_, _, q, ok)
            if ok and demandes[q] then
                demandes[q] = nil
                if PK.ScheduleRefresh then PK.ScheduleRefresh() end
            end
        end)
    end
end

--- Quêtes des guides chargés dont aucune source ne connaît le nom (/tr quetes)
function PK:QuetesSansNom()
    local manque, vu = {}, {}
    for _, g in pairs(self.guides or {}) do
        for _, st in ipairs(g.steps or {}) do
            for _, k in ipairs({ "accept", "complete", "turnin" }) do
                for _, q in ipairs(st[k] or {}) do
                    if not vu[q] then
                        vu[q] = true
                        if not NomValide(self:GetQuestName(q)) then manque[#manque + 1] = q end
                    end
                end
            end
        end
    end
    table.sort(manque, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end)
    return manque
end

-- Objectifs d'une quête du journal : liste de { text, done }
function PK:GetObjectives(q)
    local entry = questLog[q]
    if not entry then return nil end
    local out = {}
    for j = 1, GetNumQuestLeaderBoards(entry.index) or 0 do
        local text, kind, finished = GetQuestLogLeaderBoard(j, entry.index)
        if text then out[#out + 1] = { text = text, done = finished and true or false, kind = kind } end
    end
    return out
end

---------------------------------------------------------------------------
-- Étapes
---------------------------------------------------------------------------
local function playerClass() return select(2, UnitClass("player")) end
-- Races de Classic ; toute autre race (Forever : Skyborne, quel que soit son nom interne exact) est traitée comme
-- « Skyborne » (nom des guides de leur zone de départ, l'Île de Zéphras).
local CLASSIC_RACES = { Human = true, Orc = true, Dwarf = true, NightElf = true, Scourge = true, Tauren = true, Gnome = true, Troll = true }
local function playerRace()
    local token = select(2, UnitRace("player"))
    if token and CLASSIC_RACES[token] then return token end
    if PK.flavor then return "Skyborne" end
    return token
end
PK.PlayerRace = playerRace

local function matches(value, actual)
    if value == nil then return true end
    if type(value) == "table" then
        for _, v in ipairs(value) do if v == actual then return true end end
        return false
    end
    return value == actual
end

-- quête connue : rendue (serveur ou session) ou présente dans le journal
local function known(q)
    return questLog[q] ~= nil or turnedIn[q] or isFlaggedCompleted(q)
end

local function anyKnown(list)
    for _, q in ipairs(list) do if known(q) then return true end end
    return false
end

-- needs : étape affichée seulement si une de ces quêtes est faite ou en cours (suite d'une autre route)
-- unless : étape masquée si une de ces quêtes est déjà faite ou en cours (fait par une autre route)
-- Étape pour toi (classe, race, prérequis d'autres routes)
function PK:IsOwnStep(step)
    if not (matches(step.class, playerClass()) and matches(step.race, playerRace())) then return false end
    if step.needs and not anyKnown(step.needs) then return false end
    if step.unless and anyKnown(step.unless) then return false end
    if self.GroupAllows and not self:GroupAllows(step) then return false end
    if step.normal and self:IsHardcore() then return false end -- quête retirée en Hardcore (risque)
    if step.dungeon and not (self.DungeonStepAllowed and self:DungeonStepAllowed(step)) then return false end
    if step.deathskip and not (self.DeathSkipStepWorth and self:DeathSkipStepWorth(step)) then return false end
    if self.EtapeMetierManquant and self:EtapeMetierManquant(step) then return false end -- quête de métier (pêche, cuisine…) non appris
    return true
end

---------------------------------------------------------------------------
-- Quêtes de métier (1.6.12 pour la pêche, 1.6.13 pour tout métier secondaire) : une étape dont toutes les quêtes
-- demandent un métier que le personnage n'a pas n'est pas proposée (08/12/2026 : « La famille à la canne à pêche »
-- et « Brouet de trotteur », quête de cuisine donnée par la maîtresse des chasseurs d'Auberdine, proposées à un
-- démoniste sans Pêche ni Cuisine). Métier demandé : liste ci-dessous, compétence requise par Questie, ou, pour la
-- pêche, objets demandés tous des poissons (liste ci-dessous, complétée par ce que l'on pêche :
-- `TaverneRoutesDB.poissons`).
---------------------------------------------------------------------------
PK.SKILL_PECHE, PK.SKILL_CUISINE, PK.SKILL_SECOURISME = 356, 185, 129
PK.QUETES_METIER = {
    [1141] = 356, -- La famille à la canne à pêche (Sombrivage)
    [2178] = 185, -- Brouet de trotteur (Sombrivage, Alanndarian Nightsong)
    [90] = 185,   -- Kébab de loup assaisonné (Bois de la Pénombre)
}
PK.QUETES_PECHE = PK.QUETES_METIER -- ancien nom (1.6.12)
PK.POISSONS = { [12238] = true }    -- Mérou de Sombrivage
local NOMS_METIER = {
    [356] = { ["Pêche"] = true, ["Fishing"] = true, ["Angeln"] = true, ["Pesca"] = true },
    [185] = { ["Cuisine"] = true, ["Cooking"] = true, ["Kochkunst"] = true, ["Cocina"] = true },
    [129] = { ["Secourisme"] = true, ["First Aid"] = true, ["Erste Hilfe"] = true, ["Primeros auxilios"] = true },
}
local metiersConnus, cacheMetier = nil, {}
function PK:AMetier(skill)
    if not NOMS_METIER[skill] then return true end -- métier inconnu de l'addon : on ne retire rien
    if not metiersConnus then
        metiersConnus = {}
        if GetNumSkillLines and GetSkillLineInfo then
            for i = 1, GetNumSkillLines() do
                local nom = GetSkillLineInfo(i) or ""
                for id, noms in pairs(NOMS_METIER) do if noms[nom] then metiersConnus[id] = true end end
            end
        end
    end
    return metiersConnus[skill] == true
end
function PK:APeche() return self:AMetier(self.SKILL_PECHE) end
function PK:OublierPeche() metiersConnus, cacheMetier = nil, {} end
PK.OublierMetiers = PK.OublierPeche
-- Métier demandé par une quête (identifiant de compétence), ou false
function PK:MetierQuete(q)
    if cacheMetier[q] ~= nil then return cacheMetier[q] end
    local m = self.QUETES_METIER[q] or (self.db and self.db.quetesPeche and self.db.quetesPeche[q] and self.SKILL_PECHE) or false
    local S = self.Secteurs
    if not m and type(S) == "table" and S.ObjetsQuete then
        local ok, ids, comp = pcall(S.ObjetsQuete, q)
        if ok then
            if type(comp) == "table" and NOMS_METIER[comp[1]] then
                m = comp[1]
            elseif type(ids) == "table" and #ids > 0 then
                local appris = self.db and self.db.poissons or {}
                local tous = true
                for _, id in ipairs(ids) do
                    if not (self.POISSONS[id] or appris[id]) then tous = false break end
                end
                if tous then m = self.SKILL_PECHE end
            end
        end
    end
    cacheMetier[q] = m or false
    return cacheMetier[q]
end
function PK:EstQuetePeche(q) return self:MetierQuete(q) == self.SKILL_PECHE end
-- Quête que le personnage ne peut pas faire faute du métier
function PK:QueteSansMetier(q)
    local m = self:MetierQuete(q)
    return m and not self:AMetier(m) or false
end
function PK:EtapeMetierManquant(step)
    if not (step.accept or step.complete or step.turnin) then return false end
    local vu = false
    for _, champ in ipairs({ "accept", "complete", "turnin" }) do
        local x = step[champ]
        for _, q in ipairs(type(x) == "table" and x or (x and { x } or {})) do
            if not self:QueteSansMetier(q) then return false end
            vu = true
        end
    end
    return vu
end
PK.EtapePecheSansMetier = PK.EtapeMetierManquant
PK:On("SKILL_LINES_CHANGED", function() PK:OublierPeche() end)
-- poissons appris en pêchant
PK:On("LOOT_OPENED", function()
    if not (IsFishingLoot and IsFishingLoot() and PK.db) then return end
    PK.db.poissons = PK.db.poissons or {}
    for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do
        local lien = GetLootSlotLink and GetLootSlotLink(i)
        local id = lien and tonumber(lien:match("item:(%d+)"))
        if id and not PK.db.poissons[id] then PK.db.poissons[id] = true; cacheMetier = {} end
    end
end)
-- fin des quêtes de pêche

-- Étape de classe d'un coéquipier (à accompagner) : renvoie le membre concerné
function PK:IsCompanionStep(step)
    if self:IsOwnStep(step) or not self.CompanionFor then return nil end
    -- seulement les vraies quêtes (pas les visites au maître de classe ni les rappels)
    if not (step.accept or step.complete or step.turnin) then return nil end
    if self.GroupAllows and not self:GroupAllows(step) then return nil end
    return self:CompanionFor(step)
end

-- Étape affichée : la tienne, ou celle d'un coéquipier à accompagner
function PK:IsStepApplicable(step)
    return self:IsOwnStep(step) or self:IsCompanionStep(step) ~= nil
end

local function hasConditions(step)
    return step.accept or step.complete or step.turnin or step.level or step.bind
end

-- Pierre de foyer : liée ici si l'événement a été vu pendant l'étape, ou si le lieu de lien correspond
PK.boundSteps = {}
function PK:IsBound(step)
    if self.boundSteps[step] then return true end
    local where = GetBindLocation and GetBindLocation()
    if not where then return false end
    for _, name in ipairs(step.bind or {}) do
        if where == name then return true end
        for _, alias in ipairs((PK.BIND_ALIASES or {})[name] or {}) do
            if where == alias then return true end -- client allemand, espagnol…
        end
    end
    return false
end

-- Temps de recharge de la pierre de foyer (secondes restantes, 0 si prête)
function PK:GetHearthCooldown()
    local getCD = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if not getCD then return 0 end
    local start, duration = getCD(6948)
    if not start or start == 0 or not duration then return 0 end
    return math.max(0, start + duration - GetTime())
end

---------------------------------------------------------------------------
-- Passage d'un chapitre au suivant (1.6.6, demande de Jobwow du 07/12/2026) : quand le chapitre suivant commence
-- dans une autre région, la dernière étape dit comment y aller : la pierre de foyer si elle est liée dans la région
-- d'arrivée (et dans combien de temps elle revient), sinon ou en attendant, le trajet (tram, zeppelin, bateau).
---------------------------------------------------------------------------
local function regions(liste)
    local t = {}
    for region, cartes in pairs(liste) do for _, c in ipairs(cartes) do t[c] = region end end
    return t
end
PK.REGIONS_VOYAGE = regions({
    khaz = { 1426, 1455, 1432, 1437, 1418, 1427 },                                -- Dun Morogh, Forgefer, Loch Modan, Paluns, Terres ingrates, Gorge des Vents brûlants
    elwynn = { 1429, 1453, 1436, 1433, 1431, 1430, 1435, 1419, 1428, 1434 },      -- Elwynn, Hurlevent, Marche de l'Ouest, Carmines, Bois de la Pénombre…
    lordaeron = { 1420, 1458, 1421, 1424, 1416, 1417 },                           -- Tirisfal, Fossoyeuse, Forêt des Pins-Argentés, Contreforts…
    kalimdor = { 1411, 1454, 1413, 1412, 1456, 1441 },                            -- Durotar, Orgrimmar, Tarides, Mulgore, Pitons-du-Tonnerre, Mille pointes
    teldrassil = { 1438, 1457 },                                                  -- Teldrassil, Darnassus
    sombrivage = { 1439, 1440 },                                                  -- Sombrivage, Orneval
})
-- Lieux de lien de la pierre de foyer reconnus par leur nom (avant que le lien suivant ne note sa carte)
PK.FOYERS_VOYAGE = {
    ["Hurlevent"] = "elwynn", ["Stormwind"] = "elwynn", ["Comté-de-l'Or"] = "elwynn", ["Goldshire"] = "elwynn",
    ["Colline des sentinelles"] = "elwynn", ["Sentinel Hill"] = "elwynn",
    ["Forgefer"] = "khaz", ["Ironforge"] = "khaz", ["Kharanos"] = "khaz", ["Thelsamar"] = "khaz",
    ["Orgrimmar"] = "kalimdor", ["La Croisée"] = "kalimdor", ["The Crossroads"] = "kalimdor",
    ["Fossoyeuse"] = "lordaeron", ["Undercity"] = "lordaeron", ["Brill"] = "lordaeron",
    ["Darnassus"] = "teldrassil", ["Dolanaar"] = "teldrassil", ["Auberdine"] = "sombrivage",
    ["Auberge de la Fortebière"] = "khaz", ["Thunderbrew Distillery"] = "khaz",
    ["Quartier commerçant"] = "elwynn", ["Trade District"] = "elwynn",
}
PK.TRAJETS_VOYAGE = {
    Alliance = {
        ["khaz>elwynn"] = "va à Forgefer et prends le tram des profondeurs pour Hurlevent",
        ["elwynn>khaz"] = "prends le tram des profondeurs à Hurlevent (quartier des Nains) pour Forgefer",
        ["khaz>sombrivage"] = "va au port de Menethil (Les Paluns) et prends le bateau pour Auberdine",
        ["sombrivage>khaz"] = "prends le bateau pour le port de Menethil à Auberdine",
        ["teldrassil>sombrivage"] = "prends le bateau pour Auberdine à Rut'theran, au pied de Teldrassil",
        ["sombrivage>teldrassil"] = "prends le bateau pour Rut'theran à Auberdine",
    },
    Horde = {
        ["kalimdor>lordaeron"] = "prends le zeppelin pour Fossoyeuse à la tour des zeppelins devant Orgrimmar",
        ["lordaeron>kalimdor"] = "prends le zeppelin pour Orgrimmar à la tour des zeppelins de Tirisfal, près de Fossoyeuse",
        ["kalimdor>elwynn"] = "prends le zeppelin pour Grom'gol à la tour des zeppelins devant Orgrimmar",
        ["lordaeron>elwynn"] = "prends le zeppelin pour Grom'gol à la tour des zeppelins de Tirisfal",
        ["elwynn>kalimdor"] = "prends le zeppelin pour Orgrimmar à Grom'gol",
        ["elwynn>lordaeron"] = "prends le zeppelin pour Fossoyeuse à Grom'gol",
    },
}

-- Vols (1.6.11, demande de Jobwow du 07/12/2026) : quand le personnage connaît un point de vol de la région
-- d'arrivée (Thelsamar, Forgefer…) et un de la région où il est (Hurlevent, Colline des sentinelles…), le vol passe
-- avant le tram, le bateau ou le zeppelin. Points de vol connus appris à l'ouverture de la carte des vols
-- (`volsConnus` de la sauvegarde du personnage), position des maîtres de vol notée là où l'on parle au maître
-- (`TaverneRoutesDB.maitresVol`), sinon la position ci-dessous.
PK.VOLS_DESTINATION = {
    [1432] = { "Thelsamar", "Forgefer", "Ironforge" },
    [1426] = { "Forgefer", "Ironforge" }, [1455] = { "Forgefer", "Ironforge" },
    [1437] = { "Port de Menethil", "Menethil Harbor", "Forgefer", "Ironforge" },
    [1453] = { "Hurlevent", "Stormwind" }, [1429] = { "Hurlevent", "Stormwind" },
    [1436] = { "Colline des sentinelles", "Sentinel Hill", "Hurlevent", "Stormwind" },
}
PK.VOLS_DEPART = {
    elwynn = { "Hurlevent", "Stormwind", "Colline des sentinelles", "Sentinel Hill" },
    khaz = { "Forgefer", "Ironforge", "Thelsamar", "Port de Menethil", "Menethil Harbor" },
}
PK.MAITRES_VOL = {
    ["Hurlevent"] = { 1453, 66.3, 62.1 }, ["Stormwind"] = { 1453, 66.3, 62.1 },
    ["Forgefer"] = { 1455, 55.5, 47.7 }, ["Ironforge"] = { 1455, 55.5, 47.7 },
    ["Thelsamar"] = { 1432, 33.9, 50.9 },
    ["Colline des sentinelles"] = { 1436, 56.6, 52.6 }, ["Sentinel Hill"] = { 1436, 56.6, 52.6 },
}
local function nomCourt(n) return type(n) == "string" and (n:match("^([^,]+)") or n) or nil end
PK.NomPointDeVol = nomCourt

-- Vol connu de la région `depuis` (celle du joueur par défaut) vers `versCarte` : { de, vers, map, x, y }
function PK:VolVers(versCarte, depuis, carteDepart)
    local REG = self.REGIONS_VOYAGE
    -- carteDepart : carte où l'on partira (false : inconnue, sans préférence ; nil : celle du joueur)
    local ici = carteDepart
    if ici == nil then ici = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") end
    if ici == false then ici = nil end
    depuis = depuis or (ici and REG[ici])
    local arrivee = versCarte and REG[versCarte]
    if not (depuis and arrivee) or depuis == arrivee then return nil end
    local connus = self.char and self.char.volsConnus or {}
    local vers
    for _, n in ipairs(self.VOLS_DESTINATION[versCarte] or {}) do
        if connus[n] then vers = n break end
    end
    if not vers then return nil end
    local appris = self.db and self.db.maitresVol or {}
    local choix
    for _, n in ipairs(self.VOLS_DEPART[depuis] or {}) do
        local p = connus[n] and (appris[n] or self.MAITRES_VOL[n])
        if p and (not choix or (p[1] == ici and choix.map ~= ici)) then
            choix = { de = n, vers = vers, map = p[1], x = p[2], y = p[3] }
        end
    end
    return choix
end

-- Texte du vol, à la place du trajet
function PK:TexteVol(vol)
    return LF("prends le vol pour %s chez le maître de vol de %s", vol.vers, vol.de)
end

-- Points de vol connus et position du maître : notés à l'ouverture de la carte des vols
PK:On("TAXIMAP_OPENED", function()
    if not PK.char then return end
    PK.char.volsConnus = PK.char.volsConnus or {}
    local actuel
    local carteVols = GetTaxiMapID and GetTaxiMapID()
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and carteVols then
        for _, n in ipairs(C_TaxiMap.GetAllTaxiNodes(carteVols) or {}) do
            local c = nomCourt(n.name)
            if c then PK.char.volsConnus[c] = true; if n.state == 0 then actuel = c end end
        end
    elseif NumTaxiNodes and TaxiNodeName then
        for i = 1, NumTaxiNodes() do
            local c = nomCourt(TaxiNodeName(i))
            if c then
                PK.char.volsConnus[c] = true
                if TaxiNodeGetType and TaxiNodeGetType(i) == "CURRENT" then actuel = c end
            end
        end
    end
    local ici = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = ici and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(ici, "player")
    if actuel and pos and pos.x and PK.db then
        PK.db.maitresVol = PK.db.maitresVol or {}
        PK.db.maitresVol[actuel] = { ici, math.floor(pos.x * 1000 + 0.5) / 10, math.floor(pos.y * 1000 + 0.5) / 10 }
    end
end)

-- Portes des trajets à pied (1.6.7) : la flèche y mène tant qu'on n'est pas dans la région de l'étape. Positions
-- relevées en jeu (Forgefer : entrée du tram notée par TaverneTrace à deux reprises ; Hurlevent : quartier des Nains),
-- puis remplacées par celles que l'addon note lui-même en entrant dans le tram (`TaverneRoutesDB.portesTram`).
PK.CARTE_TRAM = 369
PK.PORTES_VOYAGE = {
    Alliance = {
        ["khaz>elwynn"] = { map = 1455, x = 67.9, y = 42.8, nom = "Tram des profondeurs (Forgefer)" },
        ["elwynn>khaz"] = { map = 1453, x = 69.0, y = 31.0, nom = "Tram des profondeurs (Hurlevent)" },
    },
}

-- Porte vers laquelle diriger la flèche pour rejoindre `versCarte` depuis l'endroit où l'on est ; nil si inutile
function PK:PorteDeVoyage(versCarte)
    local REG = self.REGIONS_VOYAGE
    local ici = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local depart, arrivee = ici and REG[ici], versCarte and REG[versCarte]
    if not (depart and arrivee) or depart == arrivee then return nil end
    local vol = self:VolVers(versCarte)
    if vol then return { map = vol.map, x = vol.x, y = vol.y, nom = LF("Maître de vol de %s (vol pour %s)", vol.de, vol.vers), vol = true } end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local porte = (self.PORTES_VOYAGE[faction or ""] or {})[depart .. ">" .. arrivee]
    if not porte then return nil end
    local apprise = self.db and self.db.portesTram and self.db.portesTram[porte.map]
    if apprise then return { map = porte.map, x = apprise[1], y = apprise[2], nom = porte.nom } end
    return porte
end

-- Carte où mène l'étape : la sienne, ou pour la dernière étape d'un chapitre, la première du chapitre suivant
function PK:CarteDeDestination(step, index)
    local map = step and step.map
    if not map and step and self.PositionEtape then map = self:PositionEtape(step) end
    if map then return map end
    local g = self.currentGuide
    if not (g and g.chapitre and g.next and g.steps and index) then return nil end
    for k = index + 1, #g.steps do
        if self:IsStepApplicable(g.steps[k]) then return nil end
    end
    local suite = self.guides and self.guides[g.next]
    for _, s in ipairs(suite and suite.steps or {}) do
        if s.map and self:IsStepApplicable(s) then return s.map end
    end
end

-- Entrée du tram apprise en jeu : la dernière position notée en ville avant d'entrer dans le tram
local derniereVille
function PK:NoterPorteTram()
    local ici = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if ici == 1453 or ici == 1455 then
        local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(ici, "player")
        if pos and pos.x and pos.x > 0 then derniereVille = { ici, pos.x * 100, pos.y * 100 } end
    elseif ici == self.CARTE_TRAM and derniereVille and self.db then
        self.db.portesTram = self.db.portesTram or {}
        self.db.portesTram[derniereVille[1]] = { math.floor(derniereVille[2] * 10 + 0.5) / 10, math.floor(derniereVille[3] * 10 + 0.5) / 10 }
        derniereVille = nil
    end
end
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(1, function() pcall(PK.NoterPorteTram, PK) end)
end
PK:On("ZONE_CHANGED_NEW_AREA", function()
    pcall(PK.NoterPorteTram, PK)
    if PK.UpdateArrowTarget then pcall(PK.UpdateArrowTarget, PK) end
end)

-- Étape « Utiliser la pierre de foyer » d'une route jouée par un autre personnage (1.6.10, 07/12/2026 : route d'un
-- démoniste nain liée à l'Auberge de la Fortebière, suivie par un humain lié à Hurlevent) : la pierre du joueur ne va
-- pas forcément au même endroit. Rend le texte de l'étape avec le lieu du joueur et, quand ce lieu n'est pas dans la
-- région de l'étape suivante, le trajet à faire en arrivant (tram, zeppelin, bateau), sinon qu'il vaut mieux s'en passer.
function PK:CarteSuivante(index)
    local g = self.currentGuide
    if not (g and g.steps and index) then return nil end
    for k = index + 1, #g.steps do
        local s = g.steps[k]
        if s.map and self:IsStepApplicable(s) then return s.map end
    end
    local suite = g.next and self.guides and self.guides[g.next]
    for _, s in ipairs(suite and suite.steps or {}) do
        if s.map and self:IsStepApplicable(s) then return s.map end
    end
end
-- Trajet (tram, zeppelin, bateau) depuis la région où l'on est jusqu'à `versCarte` ; nil si même région ou inconnu
function PK:TrajetVers(versCarte)
    local REG = self.REGIONS_VOYAGE
    local ici = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local depart, arrivee = ici and REG[ici], versCarte and REG[versCarte]
    if not (depart and arrivee) or depart == arrivee then return nil end
    local vol = self:VolVers(versCarte, depart, ici)
    if vol then return self:TexteVol(vol) end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local t = (self.TRAJETS_VOYAGE[faction or ""] or {})[depart .. ">" .. arrivee]
    return t and L(t)
end
-- 1.6.21 (12/12/2026, druide : « Téléportation : Reflet-de-Lune » proposée alors qu'il n'y avait aucun sort à
-- apprendre) : un aller par téléportation qui ne sert qu'à voir le maître de classe. La visite suit la téléportation
-- (au plus deux étapes plus loin, rien d'autre entre les deux) ; vide de sorts, l'aller est inutile, et le retour
-- qui suit la visite (pierre de foyer, vol) aussi tant que l'on n'est pas sur la carte du maître.
function PK:VisiteApresSaut(index)
    local g = self.currentGuide
    local steps = g and g.steps
    if not (steps and steps[index] and steps[index].teleport) then return nil end
    for j = index + 1, math.min(index + 2, #steps) do
        local s = steps[j]
        if self.IsTrainerStep and self:IsTrainerStep(s) then return j, s end
        if s.accept or s.turnin or s.complete or s.teleport or s.hearth then return nil end
    end
end

function PK:SautInutile(index)
    local j, visite = self:VisiteApresSaut(index)
    if not j then return false end
    if self:TeleportFaite(self.currentGuide.steps[index]) then return false end -- déjà parti : l'étape se valide d'elle-même
    return self.TrainerStepDone and self:TrainerStepDone(visite) or false
end

function PK:RetourInutile(step, index)
    if not (step.hearth or (type(step.text) == "string" and step.text:find("^Prendre le vol pour"))) then return false end
    local g = self.currentGuide
    local steps = g and g.steps
    local visite = steps and steps[index - 1]
    if not (visite and self.IsTrainerStep and self:IsTrainerStep(visite)) then return false end
    local saut = steps[index - 2]
    if not (saut and saut.teleport) then return false end
    if not (self.TrainerStepDone and self:TrainerStepDone(visite)) then return false end
    local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local carteMaitre = visite.map or saut.destMap
    return carteMaitre ~= nil and m ~= nil and m ~= carteMaitre
end

function PK:TeleportFaite(step)
    local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if step.destMap and m == step.destMap then return true end
    local z = GetZoneText and GetZoneText()
    if step.destNom and z and (z == step.destNom or z == L(step.destNom)) then return true end
    return false
end

function PK:ConseilFoyer(step, index)
    local lieuJoueur = GetBindLocation and GetBindLocation()
    local lieuRoute = type(step.text) == "string" and step.text:match("^Pierre de foyer vers (.+)$")
    local r = { texte = lieuJoueur and LF("Pierre de foyer vers %s", lieuJoueur) or (step.text and L(step.text)) }
    if not lieuJoueur or (lieuRoute and lieuRoute == lieuJoueur) then return r end
    local vers = self:CarteSuivante(index)
    local arrivee = vers and self.REGIONS_VOYAGE[vers]
    local foyer = self:RegionFoyer()
    if not (arrivee and foyer) or foyer == arrivee then return r end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local trajet = (self.TRAJETS_VOYAGE[faction or ""] or {})[foyer .. ">" .. arrivee]
    local vol = self:VolVers(vers, foyer, (self.char and self.char.foyerCarte) or false)
    if vol then trajet = self:TexteVol(vol) end
    if trajet then
        r.conseil = lieuRoute and LF("Ta pierre te ramène à %s, pas à %s : utilise-la, puis %s.", lieuJoueur, lieuRoute, L(trajet))
            or LF("Ta pierre te ramène à %s : utilise-la, puis %s.", lieuJoueur, L(trajet))
    else
        r.conseil = LF("Ta pierre te ramène à %s, loin de l'étape suivante : rejoins-la sans elle.", lieuJoueur)
        r.inutile = true
    end
    return r
end

-- Lieu de lien appris en utilisant la pierre : la carte d'arrivée, quelques secondes après le sort
PK:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unite, _, sort)
    if unite ~= "player" or not sort then return end
    local nom = GetSpellInfo and GetSpellInfo(sort)
    if sort ~= 8690 and nom ~= "Pierre de foyer" and nom ~= "Hearthstone" then return end
    if C_Timer and C_Timer.After then
        C_Timer.After(4, function()
            local carte = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
            if PK.char and carte and PK.REGIONS_VOYAGE[carte] then
                PK.char.foyerCarte, PK.char.foyerNom = carte, GetBindLocation and GetBindLocation()
            end
        end)
    end
end)

-- Région où la pierre de foyer ramène, et son nom de lieu
function PK:RegionFoyer()
    local nom = GetBindLocation and GetBindLocation()
    local c = self.char and self.char.foyerCarte
    if c and nom and self.char.foyerNom == nom and self.REGIONS_VOYAGE[c] then return self.REGIONS_VOYAGE[c], nom end
    return nom and self.FOYERS_VOYAGE[nom], nom
end

-- Comment rejoindre le chapitre `suite` depuis l'étape en cours ; nil si on y va à pied (même région, région inconnue)
function PK:ConseilVoyage(suite, step)
    local versCarte
    for _, s in ipairs(suite and suite.steps or {}) do
        if s.map and (not self.IsStepApplicable or self:IsStepApplicable(s)) then versCarte = s.map break end
    end
    if not versCarte then return nil end
    local REG = self.REGIONS_VOYAGE
    local ici = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local depart = (ici and REG[ici]) or (step and step.map and REG[step.map])
    local arrivee = REG[versCarte]
    if not (depart and arrivee) or depart == arrivee then return nil end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local trajet = (self.TRAJETS_VOYAGE[faction or ""] or {})[depart .. ">" .. arrivee]
    trajet = trajet and L(trajet)
    local foyer, lieu = self:RegionFoyer()
    -- vol connu depuis l'endroit où l'on sera (là où la pierre ramène si elle sert, sinon ici)
    local vol = self:VolVers(versCarte, depart, ici)
    if vol then trajet = self:TexteVol(vol) end
    local nom = L((suite.chapitre and suite.chapitre.nom) or suite.name or suite.id or "?")
    if foyer == arrivee then
        local cd = self:GetHearthCooldown()
        if cd <= 0 then
            if trajet then return LF("Pour « %s » : pierre de foyer prête (%s), utilise-la. Sinon : %s.", nom, lieu, trajet) end
            return LF("Pour « %s » : pierre de foyer prête (%s), utilise-la.", nom, lieu)
        end
        local min = math.ceil(cd / 60)
        if trajet then return LF("Pour « %s » : ta pierre de foyer (%s) n'est pas prête (%d min). Sans attendre : %s.", nom, lieu, min, trajet) end
        return LF("Pour « %s » : ta pierre de foyer (%s) sera prête dans %d min.", nom, lieu, min)
    end
    if trajet then return LF("Pour « %s » : %s.", nom, trajet) end
end

-- Niveau du joueur avec la part de sa barre d'expérience : 12.53 (1.7.0, comparé au `nv` des étapes de TaverneTrace)
function PK:NiveauJoueur()
    local n = UnitLevel and UnitLevel("player") or 1
    local xp = UnitXP and UnitXP("player")
    local max = UnitXPMax and UnitXPMax("player")
    if type(xp) == "number" and type(max) == "number" and max > 0 then return n + math.min(0.99, xp / max) end
    return n
end

-- Niveau écrit à la française : 12 ; 12,5
function PK.NiveauTexte(v)
    if type(v) ~= "number" then return "?" end
    local d = math.floor(v * 10 + 0.0001) / 10
    if d == math.floor(d) then return tostring(math.floor(d)) end
    return (string.format("%.1f", d):gsub("%.", ","))
end

-- Niveau gris (Classic) : une quête de ce niveau ou en dessous ne rapporte presque plus rien au joueur
function PK.NiveauGris(lvl)
    if lvl <= 5 then return 0 end
    if lvl <= 39 then return lvl - 5 - math.floor(lvl / 10) end
    return lvl - 1 - math.floor(lvl / 5)
end

---------------------------------------------------------------------------
-- Moteur « une ligne, une vérification » (1.9.0, idée tirée du fonctionnement de la fenêtre du guide suivi, réécrite) :
-- une étape est faite d'éléments (prendre, faire, rendre, niveau, achat, voyage…). Chaque élément sait s'il est dans
-- l'étape, s'il est fait et, s'il s'affiche, quelles lignes il donne. Ajouter un type d'étape = déclarer un élément,
-- sans toucher à IsStepDone ni à GetStepLines. Rôle de chaque élément, dans l'ordre de la liste :
--   « decide »    : présent, il décide seul de l'étape (expérience, téléportation, maître de classe…) ;
--   « court »     : présent et fait, l'étape est faite d'office (retour inutile, achat inutile) ;
--   « condition » : toutes les conditions présentes doivent être faites (prendre, faire, rendre, niveau, pierre) ;
--   « repli »     : décide quand l'étape n'a aucune condition (aller à un point, raccourci par la mort).
-- Migration progressive : les éléments sont encore déclarés ici ; ils passeront dans les fichiers de leur sujet.
---------------------------------------------------------------------------
PK.Elements = {}
PK.ElementsParCle = {}

--- Déclare un élément : { cle, role, present(step), fait(self, step, index), lignes(self, step, add) }.
--- `avant` : clé de l'élément avant lequel l'insérer (sinon à la fin).
function PK:Element(def, avant)
    assert(def.cle and def.role and def.present and def.fait, "TaverneRoutes : élément incomplet")
    if self.ElementsParCle[def.cle] then
        for i, e in ipairs(self.Elements) do if e.cle == def.cle then table.remove(self.Elements, i) break end end
    end
    local pos = #self.Elements + 1
    if avant then for i, e in ipairs(self.Elements) do if e.cle == avant then pos = i break end end end
    table.insert(self.Elements, pos, def)
    self.ElementsParCle[def.cle] = def
end

--- Fonction pure sur la liste : état d'une étape. Rend fait (booléen) et la clé de l'élément qui a tranché.
function PK.EtatEtape(elements, ctx, step, index)
    local conditions = false
    for _, e in ipairs(elements) do
        if e.role ~= "repli" and e.present(step, ctx) then
            if e.role == "decide" then return e.fait(ctx, step, index) and true or false, e.cle end
            if e.role == "court" then
                if e.fait(ctx, step, index) then return true, e.cle end
            elseif e.role == "condition" then
                conditions = true
                if not e.fait(ctx, step, index) then return false, e.cle end
            end
        end
    end
    if conditions then return true, "conditions" end
    for _, e in ipairs(elements) do
        if e.role == "repli" and e.present(step, ctx) then return e.fait(ctx, step, index) and true or false, e.cle end
    end
    return false, "aucun"
end

local function liste(x) return type(x) == "table" and x or (x and { x } or {}) end
-- étape optionnelle : une quête jamais prise (ou abandonnée) ne bloque pas
local function passable(self, step, q) return step.optional and not self:IsInLog(q) and not self:IsTurnedIn(q) end

PK:Element({ cle = "xp", role = "decide",
    -- étape d'expérience (TaverneTrace 1.11.0) : faite quand le joueur a atteint le niveau visé
    present = function(step) return step.xp and true or false end,
    fait = function(self, step) return self:NiveauJoueur() >= step.xp end,
    lignes = function(self, step, add) add(LF("Atteindre le niveau %s", PK.NiveauTexte(step.xp)), self:NiveauJoueur() >= step.xp) end })
PK:Element({ cle = "accompagnement", role = "decide",
    -- étape d'un coéquipier : finie quand il l'a passée (addon), sinon avec >
    present = function(step, self) return (not self:IsOwnStep(step) and self:IsCompanionStep(step)) and true or false end,
    fait = function(self, step, index) return self:CompanionPassed(step, index) end })
PK:Element({ cle = "teleport", role = "decide",
    -- téléportation de classe (1.6.19) : faite à l'arrivée ; 1.6.21 : inutile quand elle ne mène qu'à un maître sans rien à apprendre
    present = function(step) return step.teleport and true or false end,
    fait = function(self, step, index)
        if self.SautInutile and self:SautInutile(index) then return true end
        return self.TeleportFaite and self:TeleportFaite(step) or false
    end })
PK:Element({ cle = "retour-inutile", role = "court",
    -- retour d'un aller chez le maître qui n'a pas eu lieu (pierre de foyer ou vol juste après la visite)
    present = function() return PK.RetourInutile ~= nil end,
    fait = function(self, step, index) return self:RetourInutile(step, index) end })
PK:Element({ cle = "achat-hv", role = "decide",
    -- achat à l'hôtel des ventes : objets achetés ou quêtes servies rendues ; sinon fermer l'hôtel des ventes ou passer
    present = function(step) return step.achat == "hv" end,
    fait = function(self, step) return self.AchatHVFait and self:AchatHVFait(step) or false end })
PK:Element({ cle = "achat", role = "court",
    -- achat propre à la classe : assez dans les sacs, rien à acheter (Trainer.lua)
    present = function(step) return (step.achat and PK.AchatInutile) and true or false end,
    fait = function(self, step) return self:AchatInutile(step) end })
PK:Element({ cle = "maitre", role = "decide",
    -- maître de classe : déjà vu au niveau demandé sans rien de nouveau à apprendre
    present = function(step) return step.manual and true or false end,
    fait = function(self, step) return self.TrainerStepDone and self:TrainerStepDone(step) or false end })
PK:Element({ cle = "accept", role = "condition",
    present = function(step) return step.accept and true or false end,
    fait = function(self, step)
        for _, q in ipairs(liste(step.accept)) do if not self:IsAccepted(q) then return false end end
        return true
    end,
    lignes = function(self, step, add)
        for _, q in ipairs(liste(step.accept)) do add(LF("Prendre : %s", self:GetQuestName(q)), self:IsAccepted(q)) end
    end })
PK:Element({ cle = "complete", role = "condition",
    present = function(step) return step.complete and true or false end,
    fait = function(self, step)
        for _, q in ipairs(liste(step.complete)) do
            local fait = step.obj and self:IsObjectiveDone(q, step.obj) or self:IsObjectivesDone(q)
            if not fait and not passable(self, step, q) then return false end
        end
        return true
    end,
    lignes = function(self, step, add)
        for _, q in ipairs(liste(step.complete)) do
            if step.obj then
                -- étape d'un seul objectif (tuer la cible, récolter l'objet) : sa ligne du journal
                local done = self:IsObjectiveDone(q, step.obj)
                add(LF("Terminer : %s", self:GetQuestName(q)), done)
                local obj = (self:GetObjectives(q) or {})[step.obj]
                if obj then add("    " .. obj.text, obj.done or done)
                elseif step.text then add("    " .. L(step.text), done) end
            else
                local done = self:IsObjectivesDone(q)
                add(LF("Terminer : %s", self:GetQuestName(q)), done)
                if not done then
                    for _, obj in ipairs(self:GetObjectives(q) or {}) do add("    " .. obj.text, obj.done) end
                end
            end
        end
    end })
PK:Element({ cle = "turnin", role = "condition",
    present = function(step) return step.turnin and true or false end,
    fait = function(self, step)
        for _, q in ipairs(liste(step.turnin)) do
            if not self:IsTurnedIn(q) and not passable(self, step, q) then return false end
        end
        return true
    end,
    lignes = function(self, step, add)
        for _, q in ipairs(liste(step.turnin)) do add(LF("Rendre : %s", self:GetQuestName(q)), self:IsTurnedIn(q)) end
    end })
PK:Element({ cle = "level", role = "condition",
    present = function(step) return step.level and true or false end,
    fait = function(_, step) return (UnitLevel("player") or 1) >= step.level end,
    lignes = function(_, step, add) add(LF("Atteindre le niveau %d", step.level), (UnitLevel("player") or 1) >= step.level) end })
PK:Element({ cle = "bind", role = "condition",
    present = function(step) return step.bind and true or false end,
    fait = function(self, step) return self:IsBound(step) end,
    lignes = function(self, step, add) add(L("Lier la pierre de foyer ici (parle à l'aubergiste)"), self:IsBound(step)) end })
PK:Element({ cle = "raccourci-mort", role = "repli",
    -- raccourci par la mort devenu inutile d'où l'on est (autre zone, autre cimetière plus près)
    present = function(step) return (step.deathskip and PK.DeathSkipStepObsolete) and true or false end,
    fait = function(self, step, index)
        if self:DeathSkipStepObsolete(step) then return true end
        return (step.at and self.char.reached[index] == true) and true or false
    end })
PK:Element({ cle = "aller", role = "repli",
    -- aller à un point : fait à l'arrivée (flèche)
    present = function(step) return step.at and true or false end,
    fait = function(self, _, index) return self.char.reached[index] == true end })

-- Ordre des lignes à l'affichage (indépendant de l'ordre des vérifications)
PK.ORDRE_LIGNES = { "accept", "complete", "turnin", "bind", "level", "xp" }

-- Renvoie true si toutes les conditions de l'étape sont remplies
function PK:IsStepDone(step, index)
    if self.char.skipped[index] then return true end
    return (PK.EtatEtape(self.Elements, self, step, index))
end

-- Pour l'affichage : chaque condition avec son état
function PK:GetStepLines(step)
    local lines = {}
    local function add(text, done) lines[#lines + 1] = { text = text, done = done } end
    local vus = {}
    for _, cle in ipairs(PK.ORDRE_LIGNES) do
        local e = self.ElementsParCle[cle]
        vus[cle] = true
        if e and e.lignes and e.present(step, self) then e.lignes(self, step, add) end
    end
    -- éléments déclarés ailleurs, avec des lignes : après les autres
    for _, e in ipairs(self.Elements) do
        if not vus[e.cle] and e.lignes and e.present(step, self) then e.lignes(self, step, add) end
    end
    return lines
end

--- /tr etape : chaque élément de l'étape en cours, son rôle et son état (ce qui retient l'étape)
function PK:DireElements()
    local step, index = self:GetCurrentStep()
    if not step then self:Print(L("Aucune étape en cours.")) return end
    local fait, qui = PK.EtatEtape(self.Elements, self, step, index)
    self:Print(LF("Étape %d : %s (tranché par « %s »)%s", index, fait and L("faite") or L("pas faite"), qui,
        self.char.skipped[index] and (" · " .. L("passée à la main")) or ""))
    for _, e in ipairs(self.Elements) do
        local ok, present = pcall(e.present, step, self)
        if ok and present then
            local ok2, f = pcall(e.fait, self, step, index)
            self:Print(LF("  %s %s (%s)", ok2 and (f and "|cff5bed73oui|r" or "|cffff8060non|r") or "|cffff5555erreur|r", e.cle, e.role))
        end
    end
end

---------------------------------------------------------------------------
-- Chargement et progression
---------------------------------------------------------------------------
-- Routes jouées seulement (1.6.1, par défaut) : la détection automatique ne propose que les routes enregistrées en jeu
-- avec TaverneTrace (identifiants « trace-… », chapitres compris, copies adaptées à la classe et à la race) ; les guides
-- intégrés, ceux rebâtis depuis la fenêtre du guide suivi (« classe-… ») et les autres restent au choix du joueur.
-- /tr routes toutes rend l'ancienne détection.
function PK:RoutesJoueesSeules() return not (self.db and self.db.routesJouees == false) end
function PK:EstRouteJouee(g)
    return g and type(g.id) == "string" and g.id:find("^trace%-") ~= nil and g.id ~= "trace-proposition" or false
end

-- écart entre le niveau du joueur et la tranche d'une route (0 dans la tranche)
local function ecartNiveau(g, lvl)
    if g.minLevel and lvl < g.minLevel then return g.minLevel - lvl end
    if g.maxLevel and lvl > g.maxLevel then return lvl - g.maxLevel end
    return 0
end
PK.EcartNiveau = ecartNiveau

-- Une route jouée convient-elle à ce personnage ? Race stricte (un chapitre réservé à d'autres races n'est jamais
-- choisi d'office, même s'il est dans la chaîne), faction, niveau à un près en dessous et deux près au-dessus.
function PK:RouteJoueeConvient(g)
    if not self:EstRouteJouee(g) or g.kind then return false end
    local faction = UnitFactionGroup("player")
    if g.faction and g.faction ~= faction then return false end
    if g.races and not matches(g.races, playerRace()) then return false end
    local lvl = UnitLevel("player") or 1
    if g.minLevel and lvl < g.minLevel - 1 then return false end
    if g.maxLevel and lvl > g.maxLevel + 2 then return false end
    return true
end

local function guideFits(g)
    if PK:RoutesJoueesSeules() then return PK:RouteJoueeConvient(g) end
    if g.kind then return false end -- guides de donjon et de campement : seulement au choix du joueur
    local faction = UnitFactionGroup("player")
    if g.faction and g.faction ~= faction then return false end
    if g.races and not matches(g.races, playerRace()) and not PK:InRouteChain(g.id) then return false end
    local lvl = UnitLevel("player")
    if g.minLevel and lvl < g.minLevel then return false end
    if g.maxLevel and lvl > g.maxLevel then return false end
    return true
end

-- Reprise intelligente : trouve où le joueur en est réellement dans un guide.
-- Score = étapes de quête faites - étapes de quête non faites avant la position.
-- La meilleure position est juste après le bloc d'étapes déjà fait ; une quête
-- isolée oubliée en route est donc ignorée, mais une quête faite très en avance
-- ne fait pas sauter tout ce qui reste à faire avant.
function PK:FindResumeIndex(g)
    local saved = self.char.skipped
    self.char.skipped = {}
    local score, best, bestIndex, done, total = 0, 0, 1, 0, 0
    for i, step in ipairs(g.steps) do
        -- les étapes facultatives (quête jamais prise) ne prouvent rien : on ne les compte pas
        if self:IsOwnStep(step) and hasConditions(step) and not step.level and not step.optional then
            total = total + 1
            if self:IsStepDone(step, i) then
                score = score + 1
                done = done + 1
                if score > best then best, bestIndex = score, i + 1 end
            else
                score = score - 1
            end
        end
    end
    self.char.skipped = saved
    return bestIndex, done, total
end

-- Route complète de la race du joueur : son guide de départ, puis les guides suivants
function PK:GetRaceChain()
    local chain, faction, race = {}, UnitFactionGroup("player"), playerRace()
    if self:RoutesJoueesSeules() then
        -- chaîne des routes jouées : du chapitre le plus bas ouvert à sa race, de suite en suite
        local start
        for _, id in ipairs(self.guideOrder) do
            local g = self.guides[id]
            if self:EstRouteJouee(g) and not g.kind and (not g.faction or g.faction == faction) and (not g.races or matches(g.races, race))
                and (not start or (g.minLevel or 1) < (self.guides[start].minLevel or 1)) then start = id end
        end
        local id, seen = start, {}
        while id and self.guides[id] and not seen[id] do
            local g = self.guides[id]
            if g.races and not matches(g.races, race) then break end
            chain[#chain + 1] = id; seen[id] = true
            id = g.next
        end
        return chain
    end
    local start
    -- route commune choisie pour le groupe
    local chosen = self.char and self.char.groupRoute and self.guides[self.char.groupRoute]
    if chosen and (not chosen.faction or chosen.faction == faction) then start = chosen.id end
    for _, id in ipairs(self.guideOrder) do
        local g = self.guides[id]
        if not (chosen and start) and g.races and matches(g.races, race) and (not g.faction or g.faction == faction) then
            if not start or (g.minLevel or 1) < (self.guides[start].minLevel or 1) then start = id end
        end
    end
    local id, seen = start, {}
    while id and self.guides[id] and not seen[id] do
        chain[#chain + 1] = id; seen[id] = true
        id = self.guides[id].next
    end
    return chain
end

-- Le guide fait-il partie de la route de ce personnage (race et faction) ?
function PK:GuideMatchesCharacter(g)
    if not g then return false end
    if self:RoutesJoueesSeules() then return self:RouteJoueeConvient(g) end
    if g.faction and g.faction ~= UnitFactionGroup("player") then return false end
    if self:InRouteChain(g.id) then return true end -- route de ta race, ou route commune choisie
    if g.races and not matches(g.races, playerRace()) then return false end
    return g.races ~= nil -- guide de ta race hors chaîne principale : accepté
end

-- Détection automatique : race, classe et niveau -> bon guide, à la bonne étape
-- Routes jouées : la meilleure pour ce personnage. Celle dont la tranche contient son niveau (sinon la plus proche), à
-- égalité celle jouée par sa race et sa classe (ordre de TaverneTrace), et jamais une route qu'il a déjà finie quand une
-- suite existe.
function PK:MeilleureRouteJouee()
    local lvl = UnitLevel("player") or 1
    local meilleur, meilleurEcart
    for _, id in ipairs(self.guideOrder) do
        local g = self.guides[id]
        if self:RouteJoueeConvient(g) then
            local index = self:FindResumeIndex(g)
            if index <= #g.steps or not g.next then
                local e = ecartNiveau(g, lvl)
                if not meilleur or e < meilleurEcart then meilleur, meilleurEcart = id, e end
            end
        end
    end
    return meilleur
end

function PK:AutoSelectGuide(silent)
    if self:RoutesJoueesSeules() then
        local id = self:MeilleureRouteJouee()
        if id then
            local g = self.guides[id]
            self.char.manualGuide = nil
            self:LoadGuide(id, "auto")
            if not silent then
                self:Print(LF("Personnage détecté : %s %s, niveau %d. Route jouée « %s » chargée.",
                    UnitRace("player") or playerRace(), UnitClass("player") or playerClass(), UnitLevel("player"), L(g.name or g.id)))
            end
            return true
        end
        self.currentGuide, self.char.guideId = nil, nil
        self:Print(L("Aucune route jouée pour ce personnage (race, faction et niveau). Enregistre-la avec /trace, ou /tr routes toutes pour les guides intégrés."))
        self:UpdateUI()
        return false
    end
    local order, seen = {}, {}
    for _, id in ipairs(self:GetRaceChain()) do order[#order + 1] = id; seen[id] = true end
    for _, id in ipairs(self.guideOrder) do if not seen[id] then order[#order + 1] = id end end
    for _, id in ipairs(order) do
        local g = self.guides[id]
        if guideFits(g) then
            local index = self:FindResumeIndex(g)
            if index <= #g.steps or not g.next then
                self.char.manualGuide = nil
                self:LoadGuide(id, "auto")
                if not silent then
                    local race = UnitRace("player") or playerRace()
                    local cls = UnitClass("player") or playerClass()
                    self:Print(LF("Personnage détecté : %s %s, niveau %d%s. Guide « %s » chargé (étapes de %s incluses).",
                        race, cls, UnitLevel("player"), PK.flavor and (" (" .. PK.flavor .. ")") or "", L(g.name or g.id), string.lower(cls)))
                end
                return true
            end
            -- guide déjà terminé : on regarde le suivant
        end
    end
    if PK.flavor and #self:GetRaceChain() == 0 then
        self:Print(LF("Pas encore de route pour ta race dans cette version (zone de départ ajoutée par %s). Choisis une route de ta faction avec |cffffff00/tr route|r, ou |cffffff00/tr guides|r pour la liste.", PK.flavor))
    else
        self:Print(L("Aucun guide adapté à ce personnage. /tr guides pour la liste."))
    end
    self:UpdateUI()
    return false
end

function PK:InRouteChain(id)
    for _, x in ipairs(self:GetRaceChain()) do if x == id then return true end end
    return false
end

-- Après que TaverneTrace a reproposé ses routes (connexion) : le guide suivi est-il toujours une route jouée qui
-- convient (race, niveau) ? Sinon, détection automatique. Un guide choisi à la main n'est jamais remplacé.
function PK:VerifierGuideSuivi()
    if not self:RoutesJoueesSeules() or self.char.manualGuide then return end
    local g = self.currentGuide or (self.char.guideId and self.guides[self.char.guideId])
    if g and self:RouteJoueeConvient(g) then return end
    if g then self:Print(LF("« %s » ne convient pas à ce personnage : recherche de sa route jouée.", L(g.name or g.id))) end
    self:AutoSelectGuide()
end

function PK:SelectGuideOnLogin()
    self:ScanQuestLog()
    local saved = self.char.guideId
    local g = saved and self.guides[saved]
    -- un guide chargé à la main (/tr load) est respecté ; sinon il doit correspondre à la race du personnage
    if g and not self.char.manualGuide and not self:GuideMatchesCharacter(g) then
        self:Print(L("Le guide enregistré ne correspond pas à ce personnage : détection automatique."))
        g = nil
    end
    if g then
        if g.rev and self.char.guideRev ~= g.rev then
            -- le guide a changé (mise à jour de l'addon) : l'ancien numéro d'étape ne veut plus rien dire
            self:Print(L("Guide mis à jour : recherche de ta position dans la nouvelle version."))
            self:LoadGuide(saved, "auto")
        else
            self:LoadGuide(saved, self.char.stepIndex)
        end
        return
    end
    -- Premier lancement, guide disparu ou guide d'une autre race
    self:AutoSelectGuide()
end

-- stepIndex : un numéro d'étape, ou "auto" pour la reprise intelligente
-- hold : reste sur cette étape même si elle est déjà faite (navigation manuelle)
function PK:LoadGuide(id, stepIndex, hold)
    local g = self.guides[id]
    if not g then return end
    local changed = self.char.guideId ~= id or stepIndex == 1 or stepIndex == "auto"
    if self.char.guideId ~= id and self.currentGuide then pcall(self.BilanChrono, self, self.currentGuide) end
    self.currentGuide = g
    self.char.guideId = id
    self.char.guideRev = g.rev
    if changed then
        self.char.skipped, self.char.reached = {}, {}
    end
    if stepIndex == "auto" then
        self:ScanQuestLog()
        local index, done = self:FindResumeIndex(g)
        stepIndex = index
        if index > 1 then
            self:Print(LF("%s : %d étape(s) déjà faite(s), reprise à l'étape %d. Utilise < pour revenir en arrière.",
                L(g.name or g.id), done, math.min(index, #g.steps)))
        end
    end
    local i = math.max(1, math.min(stepIndex or 1, #g.steps))
    while i < #g.steps and not self:IsStepApplicable(g.steps[i]) do i = i + 1 end
    self.char.stepIndex = i
    self.hold = hold and true or false
    self.finished = false
    self:BuildGuideQuestSet()
    self:Refresh(true)
    -- nouveau chapitre du guide de 1 à 60 : son titre à l'écran
    if changed and g.chapitre and self.AnnoncerChapitre then pcall(self.AnnoncerChapitre, self, g) end
end

---------------------------------------------------------------------------
-- Course contre son fantôme (1.8.0) : le temps du joueur sur un chapitre, comparé à celui de l'enregistrement aux mêmes
-- étapes (heures notées par TaverneTrace). Une étape compte au plus 10 minutes des deux côtés : une pause, une nuit entre
-- deux séances ou un détour ne faussent pas la course. Le chrono ne tourne que connecté et pas absent.
---------------------------------------------------------------------------
PK.CHRONO_MAX_ETAPE = 600

--- Fonction pure. Temps qu'a pris la route pour faire les étapes `de` à `a` (écart entre l'heure de chacune et celle de
--- l'étape d'avant, plafonné).
function PK.TempsRoute(steps, de, a, plafond)
    plafond = plafond or PK.CHRONO_MAX_ETAPE
    local total, prec = 0, nil
    for k = 1, math.min(a or 0, #(steps or {})) do
        local t = steps[k] and steps[k].t
        if type(t) == "number" then
            if prec and k >= (de or 1) then total = total + math.max(0, math.min(plafond, t - prec)) end
            prec = t
        end
    end
    return total
end

--- Fonction pure. Durée lisible : « 2 min 10 », « 45 s », « 1 h 05 ».
function PK.DureeTexte(s)
    s = math.floor(math.abs(s or 0) + 0.5)
    if s < 60 then return string.format("%d s", s) end
    if s < 3600 then
        local m, r = math.floor(s / 60), s % 60
        return r > 0 and string.format("%d min %02d", m, r) or string.format("%d min", m)
    end
    return string.format("%d h %02d", math.floor(s / 3600), math.floor((s % 3600) / 60))
end

--- Fonction pure. Texte de la course : écart entre le joueur et l'enregistrement, ou nil tant que la route n'a pas
--- une minute d'avance à comparer.
function PK.TexteFantome(joueur, route)
    if type(joueur) ~= "number" or type(route) ~= "number" or route < 60 then return nil end
    local e = joueur - route
    if math.abs(e) < 15 then return LF("Contre ton fantôme : à égalité (%s)", PK.DureeTexte(joueur)) end
    if e < 0 then return LF("Contre ton fantôme : %s d'avance", PK.DureeTexte(e)) end
    return LF("Contre ton fantôme : %s de retard", PK.DureeTexte(e))
end

function PK:Chrono(g)
    g = g or self.currentGuide
    if not (g and self.char) then return nil end
    self.char.chrono = self.char.chrono or {}
    local c = self.char.chrono[g.id]
    if not c then
        c = { total = 0, debut = self.char.stepIndex or 1, etape = self.char.stepIndex or 1, surEtape = 0 }
        self.char.chrono[g.id] = c
    end
    return c
end

function PK:TexteChrono()
    if self.db and self.db.fantomeChrono == false then return nil end
    local g = self.currentGuide
    local c = g and self.char and self.char.chrono and self.char.chrono[g.id]
    if not c then return nil end
    local i = math.min(self.char.stepIndex or 1, #g.steps)
    return PK.TexteFantome(c.total, PK.TempsRoute(g.steps, c.debut, i - 1))
end

-- Bilan d'un chapitre fini, à la sortie du chapitre
function PK:BilanChrono(g)
    local c = g and self.char and self.char.chrono and self.char.chrono[g.id]
    if not (c and not c.bilan and (self.char.stepIndex or 0) >= #g.steps and c.total > 0) then return end
    c.bilan = true
    local route = PK.TempsRoute(g.steps, c.debut, #g.steps)
    if route < 60 then return end
    self:Print(LF("« %s » fini en %s ; ton fantôme l'avait fait en %s.", L((g.chapitre and g.chapitre.nom) or g.name or g.id),
        PK.DureeTexte(c.total), PK.DureeTexte(route)))
end

if C_Timer and C_Timer.NewTicker and PK.OnInit then
    PK:OnInit(function()
        C_Timer.NewTicker(1, function()
            if not (PK.currentGuide and PK.char) or PK.finished then return end
            if PK.db and PK.db.fantomeChrono == false then return end
            if UnitIsAFK and UnitIsAFK("player") then return end
            local c = PK:Chrono()
            if not c then return end
            local i = PK.char.stepIndex or 1
            if c.etape ~= i then c.etape, c.surEtape = i, 0 end
            if c.surEtape < PK.CHRONO_MAX_ETAPE then
                c.total, c.surEtape = c.total + 1, c.surEtape + 1
            end
        end)
    end)
end

-- Ensemble des quêtes du guide (sert au filtre de l'auto-accept)
function PK:BuildGuideQuestSet()
    local set = {}
    for _, step in ipairs(self.currentGuide.steps) do
        for _, key in ipairs({ "accept", "complete", "turnin" }) do
            for _, q in ipairs(step[key] or {}) do set[q] = true end
        end
    end
    self.guideQuests = set
end

function PK:GetCurrentStep()
    local g = self.currentGuide
    if not g then return nil end
    local i = self.char.stepIndex
    return g.steps[i], i
end

-- Avance tant que l'étape courante est terminée ou ne concerne pas ce personnage
function PK:Refresh(autoAdvance)
    local g = self.currentGuide
    if g then
        if autoAdvance and not self.hold then
            local i = self.char.stepIndex
            while i <= #g.steps do
                local step = g.steps[i]
                if self:IsStepApplicable(step) and not self:IsStepDone(step, i) then break end
                i = i + 1
            end
            if i > #g.steps then
                self.char.stepIndex = #g.steps
                self:OnGuideFinished()
                return
            end
            self.char.stepIndex = i
        end
        self.finished = false
    end
    self:NotifyStepChange()
    self:UpdateUI()
    self:UpdateArrowTarget()
    if self.BroadcastStep then self:BroadcastStep() end
end

-- Prévient les modules (chrono) quand l'étape affichée change
function PK:NotifyStepChange()
    local g = self.currentGuide
    local key = g and (g.id .. ":" .. (self.finished and "fin" or self.char.stepIndex)) or nil
    if key ~= self.lastStepKey then
        local old = self.lastStepKey
        self.lastStepKey = key
        self.focus = nil
        if self.OnStepChanged then self:OnStepChanged(old, key) end
    end
end

function PK:OnGuideFinished()
    local g = self.currentGuide
    if g.next and self.guides[g.next] then
        self:Print(LF("Guide « %s » terminé. Suite : %s", L(g.name or g.id), L(self.guides[g.next].name or g.next)))
        self:LoadGuide(g.next, "auto")
        return
    end
    if not self.finished then
        self:Print(LF("Guide « %s » terminé !", L(g.name or g.id)))
    end
    self.finished = true
    self:NotifyStepChange()
    self:UpdateUI()
    self:UpdateArrowTarget()
    if self.BroadcastStep then self:BroadcastStep() end
end

function PK:SkipStep()
    local _, i = self:GetCurrentStep()
    if not i then return end
    self.char.skipped[i] = true
    self.hold = false
    self:Refresh(true)
end

-- Guide qui mène à celui-ci (champ next), s'il existe
function PK:GetPreviousGuide(g)
    local fallback
    for _, id in ipairs(self.guideOrder) do
        local prev = self.guides[id]
        if prev.next == g.id then
            -- plusieurs guides peuvent mener ici (route humaine, route naine) : on garde celui de la race du joueur
            if not prev.races or matches(prev.races, playerRace()) then return prev end
            fallback = fallback or prev
        end
    end
    return fallback
end

function PK:PreviousStep()
    local g = self.currentGuide
    if not g then return end
    local i = self.char.stepIndex - 1
    while i >= 1 and not self:IsStepApplicable(g.steps[i]) do i = i - 1 end
    if i < 1 then
        -- début du guide : on revient au guide précédent, là où il reste des choses à faire
        local prev = self:GetPreviousGuide(g)
        if not prev then return end
        self:ScanQuestLog()
        local index = self:FindResumeIndex(prev)
        if index > #prev.steps then index = #prev.steps end
        self:LoadGuide(prev.id, index, true)
        self:Print(LF("Retour au guide « %s », étape %d.", L(prev.name or prev.id), self.char.stepIndex))
        return
    end
    self.char.skipped[i] = nil
    self.char.reached[i] = nil
    self.char.stepIndex = i
    self.finished = false
    -- On reste sur cette étape jusqu'à une vraie progression (quête prise/rendue) ou "Suivant"
    self.hold = true
    self:Refresh(false)
end

-- Appelé par la flèche quand on arrive à destination
function PK:OnArrived()
    local step, i = self:GetCurrentStep()
    if step and not hasConditions(step) and not step.manual and not self.char.reached[i] then
        self.char.reached[i] = true
        self.hold = false
        self:Refresh(true)
    end
end

---------------------------------------------------------------------------
-- Événements de quête (regroupés pour éviter les rafraîchissements en rafale)
---------------------------------------------------------------------------
local pending = false
local function scheduleRefresh()
    if pending or not PK.currentGuide then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = false
        PK:ScanQuestLog()
        PK:Refresh(true)
    end)
end
PK.ScheduleRefresh = scheduleRefresh

PK:On("QUEST_LOG_UPDATE", scheduleRefresh)
PK:On("UNIT_QUEST_LOG_CHANGED", function(_, unit) if unit == "player" then scheduleRefresh() end end)
PK:On("QUEST_ACCEPTED", function() PK.hold = false; scheduleRefresh() end)
PK:On("QUEST_TURNED_IN", function(_, questID)
    if questID then turnedIn[questID] = true end
    PK.hold = false
    scheduleRefresh()
end)
PK:On("PLAYER_LEVEL_UP", scheduleRefresh)
-- étape d'expérience (1.7.0) : faite dès le niveau visé atteint
PK:On("PLAYER_XP_UPDATE", function(_, unit)
    if unit ~= "player" then return end
    local step = PK.GetCurrentStep and PK:GetCurrentStep()
    if step and step.xp then scheduleRefresh() end
end)
PK:On("HEARTHSTONE_BOUND", function()
    -- carte du lien : sert à savoir où la pierre ramène (ConseilVoyage)
    local carte = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    C_Timer.After(0.5, function()
        if PK.char then PK.char.foyerCarte, PK.char.foyerNom = carte, GetBindLocation and GetBindLocation() end
    end)
    local step = PK:GetCurrentStep()
    if step and step.bind then
        PK.boundSteps[step] = true
        PK.hold = false
    end
    scheduleRefresh()
end)

-- Position d'une étape parmi celles qui concernent le joueur (compteur « Étape x / y ») : renvoie pos, total
function PK:VisibleStepPos(g, index)
    local pos, total = 0, 0
    for k, s in ipairs(g and g.steps or {}) do
        if self:IsStepApplicable(s) then
            total = total + 1
            if k <= (index or 0) then pos = total end
        end
    end
    return math.max(pos, 1), total
end
