-- TaverneRoutes - Quêtes de donjon dans le guide (option « Quêtes de donjon »).
-- Les étapes d'un donjon portent dungeon = "clé" : prise des quêtes en route, étape récapitulative à l'entrée
-- (block = true), rendus. Option : activée automatiquement en groupe (duo ou plus), réglable pour tout le monde.
local _, PK = ...
local L, LF = PK.L, PK.LF

-- clé = { nom, nom anglais (message de groupe), niveaux conseillés }
PK.DUNGEONS = {
    rfc        = { "Gouffre de Ragefeu", "Ragefire Chasm", "13-18" },
    wc         = { "Cavernes des lamentations", "Wailing Caverns", "17-24" },
    deadmines  = { "Les Mortemines", "Deadmines", "17-26" },
    sfk        = { "Donjon d'Ombrecroc", "Shadowfang Keep", "22-30" },
    bfd        = { "Profondeurs de Brassenoire", "Blackfathom Deeps", "22-30" },
    stockade   = { "La Prison", "Stockade", "23-30" },
    gnomeregan = { "Gnomeregan", "Gnomeregan", "26-34" },
    rfk        = { "Kraal de Tranchebauge", "Razorfen Kraul", "27-35" },
    sm         = { "Monastère écarlate", "Scarlet Monastery", "30-44" },
    uldaman    = { "Uldaman", "Uldaman", "38-46" },
    zf         = { "Zul'Farrak", "Zul'Farrak", "44-50" },
    rfd        = { "Souilles de Tranchebauge", "Razorfen Downs", "35-42" },
    maraudon   = { "Maraudon", "Maraudon", "44-52" },
    st         = { "Le temple d'Atal'Hakkar", "Sunken Temple", "49-56" },
    brd        = { "Profondeurs de Blackrock", "Blackrock Depths", "52-60" },
    lbrs       = { "Pic Blackrock", "Lower Blackrock Spire", "56-60" },
    dm         = { "Hache-tripes", "Dire Maul", "56-60" },
    scholo     = { "Scholomance", "Scholomance", "58-60" },
    strat      = { "Stratholme", "Stratholme", "58-60" },
}

PK:OnInit(function()
    PK.char.dungeonSkipped = PK.char.dungeonSkipped or {}
end)

-- Option : nil = automatique (activée en groupe), true / false = choix du joueur
function PK:DungeonQuestsEnabled()
    local v = self.db.dungeons
    if v == nil then return (self.GroupSize and self:GroupSize() or 1) >= 2 end
    return v and true or false
end

function PK:DungeonName(key)
    local d = self.DUNGEONS[key]
    return d and L(d[1]) or key
end

-- Quêtes d'un donjon dans le guide courant (prises par une étape marquée de ce donjon, et visibles pour ce personnage)
function PK:DungeonQuests(key, g)
    local out, seen = {}, {}
    local guides = {}
    if g then guides = { g } else
        -- route du personnage (les quêtes d'un donjon peuvent se prendre dans le guide précédent)
        for _, id in ipairs(self.GetRaceChain and self:GetRaceChain() or {}) do guides[#guides + 1] = self.guides[id] end
        if #guides == 0 and self.currentGuide then guides = { self.currentGuide } end
    end
    local cls, race = select(2, UnitClass("player")), self.PlayerRace and self.PlayerRace()
    for _, gd in ipairs(guides) do for _, st in ipairs(gd.steps) do
        if st.dungeon == key and st.accept then
            local okc = not st.class or st.class == cls
            local okr = true
            if st.race then okr = false; for _, r in ipairs(st.race) do if r == race then okr = true end end end
            if okc and okr then
                for _, q in ipairs(st.accept) do if not seen[q] then seen[q] = true; out[#out + 1] = q end end
            end
        end
    end end
    return out
end

-- Étape de donjon visible ? (option active et donjon pas passé ; un rendu reste si la quête est finie dans le journal)
local function readyTurnin(self, step)
    for _, q in ipairs(step.turnin or {}) do
        if self:IsInLog(q) and self:IsObjectivesDone(q) then return true end
    end
    return false
end
function PK:DungeonStepAllowed(step)
    -- guide de donjon choisi par le joueur : toutes ses étapes s'affichent
    if self.currentGuide and self.currentGuide.kind == "dungeon" then return true end
    if not self:DungeonQuestsEnabled() then return readyTurnin(self, step) end
    if self.char.dungeonSkipped and self.char.dungeonSkipped[step.dungeon] then return readyTurnin(self, step) end
    return true
end

-- Lignes de l'étape récapitulative : quêtes du donjon pas encore prises
function PK:DungeonBlockLines(step, add)
    -- quêtes à faire dans le donjon (celles de l'étape) que ce personnage peut avoir sur sa route
    local mine = {}
    for _, q in ipairs(self:DungeonQuests(step.dungeon)) do mine[q] = true end
    local missing = {}
    for _, q in ipairs(step.complete or {}) do
        if mine[q] and not self:IsInLog(q) and not self:IsTurnedIn(q) then missing[#missing + 1] = q end
    end
    for _, q in ipairs(missing) do add(LF("Pas prise : %s", self:GetQuestName(q)), false, true) end
    add(L("Groupe : |cffffff00/tr lfg|r prépare le message ; |cffffff00/tr donjon passer|r si tu ne le fais pas."), nil, true)
end

-- Donjon de l'étape en cours (ou du prochain bloc du guide)
function PK:CurrentDungeon()
    local step, i = self:GetCurrentStep()
    if step and step.dungeon then return step.dungeon end
    local g = self.currentGuide
    if not g or not i then return nil end
    for j = i, #g.steps do
        local st = g.steps[j]
        if st.block and self:IsOwnStep(st) then return st.dungeon end
    end
    return nil
end

-- Message de recherche de groupe, ouvert dans la barre de discussion (à envoyer sur le canal de son choix)
function PK:DungeonLFGMessage(key)
    key = key or self:CurrentDungeon()
    if not key then return nil end
    local d = self.DUNGEONS[key]
    local names = {}
    for _, q in ipairs(self:DungeonQuests(key)) do
        if self:IsInLog(q) then names[#names + 1] = self:GetQuestName(q) end
    end
    local msg = LF("LFM %s", d and d[2] or key)
    if #names > 0 then msg = msg .. " - " .. LF("quêtes : %s", table.concat(names, ", ")) end
    local role = self.GetMyRole and self:GetMyRole()
    if role == "TANK" then msg = msg .. " - " .. L("tank ici, il manque un soigneur et des DPS")
    elseif role == "HEAL" then msg = msg .. " - " .. L("soigneur ici, il manque un tank et des DPS")
    else msg = msg .. " - " .. L("il manque un tank et un soigneur") end
    return msg
end

function PK:DungeonLFG()
    local msg = self:DungeonLFGMessage()
    if not msg then self:Print(L("Aucun donjon dans la suite de ton guide.")); return end
    if ChatFrame_OpenChat then
        ChatFrame_OpenChat(msg)
        self:Print(L("Message prêt dans la barre de discussion : choisis le canal (Recherche de groupe, Général…) puis Entrée."))
    else
        self:Print(msg)
    end
end

function PK:DungeonCommand(arg)
    arg = (arg or ""):lower()
    local key = self:CurrentDungeon()
    if arg == "passer" or arg == "skip" then
        if not key then self:Print(L("Aucun donjon dans la suite de ton guide.")); return end
        self.char.dungeonSkipped[key] = true
        self:Print(LF("%s : étapes masquées (les rendus restent pour les quêtes déjà finies).", self:DungeonName(key)))
        self:Refresh(true)
    elseif arg == "reprendre" or arg == "resume" then
        wipe(self.char.dungeonSkipped)
        self:Print(L("Donjons passés : tous réaffichés."))
        self:Refresh(true)
    elseif arg == "on" or arg == "off" or arg == "auto" then
        if arg == "auto" then self.db.dungeons = nil else self.db.dungeons = (arg == "on") end
        self:PrintDungeonOption()
        self:Refresh(true)
    else
        self.db.dungeons = not self:DungeonQuestsEnabled()
        self:PrintDungeonOption()
        self:Refresh(true)
    end
end

function PK:PrintDungeonOption()
    if self.db.dungeons == nil then
        self:Print(L("Quêtes de donjon : automatique (affichées quand tu es en groupe)."))
    elseif self.db.dungeons then
        self:Print(L("Quêtes de donjon : activées."))
    else
        self:Print(L("Quêtes de donjon : désactivées."))
    end
end

---------------------------------------------------------------------------
-- Donjons à ton niveau : proposés une fois, avec le nombre de quêtes à préparer (idée de Hr Pn)
---------------------------------------------------------------------------
function PK:DungeonGuidesForMe()
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    local out = {}
    for id, g in pairs(self.guides or {}) do
        if g.kind == "dungeon" and (not g.faction or g.faction == fac) then out[#out + 1] = g end
    end
    table.sort(out, function(a, b) return (a.minLevel or 0) < (b.minLevel or 0) end)
    return out
end

function PK:DungeonPrepCount(g)
    local n, seen = 0, {}
    for _, s in ipairs(g.steps or {}) do
        for _, q in ipairs(s.accept or {}) do
            if not seen[q] and not self:IsTurnedIn(q) then
                seen[q] = true
                if self:IsInLog(q) or not self.QuestAvailable or self:QuestAvailable(q) then n = n + 1 end
            end
        end
    end
    return n
end

function PK:SuggestDungeons(force)
    if not (self.db and self.char) then return end
    if self.db.dungeonSuggest == false and not force then return end
    self.char.dungeonSuggested = self.char.dungeonSuggested or {}
    local lvl = UnitLevel and UnitLevel("player") or 1
    for _, g in ipairs(self:DungeonGuidesForMe()) do
        local key = g.dungeonKey or g.id
        local min = g.minLevel or 0
        if lvl >= min and lvl <= min + 3 and (force or not self.char.dungeonSuggested[key]) then
            local n = self:DungeonPrepCount(g)
            if n > 0 then
                self.char.dungeonSuggested[key] = true
                self:Notify(LF("Donjon à ton niveau : %s — %d quête(s) à préparer avant d'y aller. « /tr dj %s » ou « Choisir un donjon » (onglet Guide) charge son guide ; « Détecter mon guide » te ramène ensuite sur ta route.",
                    L(g.name), n, key))
            end
        end
    end
end

function PK:LoadDungeonGuide(key)
    key = (key or ""):lower()
    for _, g in ipairs(self:DungeonGuidesForMe()) do
        if (g.dungeonKey or ""):lower() == key then
            self:LoadGuide(g.id, 1)
            self:Print(LF("Guide de donjon chargé : %s.", L(g.name)))
            return true
        end
    end
    local keys = {}
    for _, g in ipairs(self:DungeonGuidesForMe()) do keys[#keys + 1] = g.dungeonKey end
    self:Print(LF("Donjons : %s.", table.concat(keys, ", ")))
end

PK:On("PLAYER_LEVEL_UP", function() if C_Timer then C_Timer.After(2, function() PK:SuggestDungeons() end) end end)
PK:On("PLAYER_ENTERING_WORLD", function() if C_Timer then C_Timer.After(8, function() PK:SuggestDungeons() end) end end)
