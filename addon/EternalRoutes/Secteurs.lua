--[[----------------------------------------------------------------------------
    EternalRoutes — Secteurs.lua
    Où faire un objectif : le secteur précis de chaque objectif, et le plus proche du joueur.

    Une étape « Faire » ne vise plus un centre unique pour toute la quête (souvent entre deux camps, là où il
    n'y a rien). Chaque objectif a ses secteurs : un camp de gnolls, une rive de lac. Pour un objet à rapporter,
    ce sont les endroits où vivent les créatures qui le lâchent et ceux où se trouvent les coffres ou plantes
    qui le contiennent. Les objectifs déjà terminés sont écartés ; la flèche mène au secteur le plus proche.

    Sources, de la plus exacte à la moins exacte :
      1. Questie en jeu (addon QuestieDB, LibQuestieDB) : apparitions de Forever, corrections de Questie
         comprises, lues sur la machine du joueur (rien n'est recopié dans l'addon) ;
      2. la base intégrée (QuestDB.lua, champ zo) : bases libres CMaNGOS converties sur les cartes de Forever,
         relevés en jeu des joueurs de Questie pour les quêtes propres à Forever ;
      3. le repère de quête du client (C_QuestLog.GetQuestsOnMap) ;
      4. le point de l'étape (relevé en jeu ou secteur unique de l'ancienne base).

    Commande : /er secteurs (sources et secteurs de l'étape en cours, dans le chat).
------------------------------------------------------------------------------]]

local ns = EternalRoutes
local S = {}
ns.Secteurs = S

local ECART = 5          -- deux points à moins de 5 % de carte l'un de l'autre : même secteur
local RAYON_MIN = 1.5    -- en % de carte
local RAYON_MAX = 12
local MAX_SECTEURS = 5
local MAX_SOURCES = 25   -- au-delà, l'objet tombe un peu partout : on garde les sources proches de l'étape
local MAX_POINTS = 1500
local CONTRAT_QUESTIE = 2

-- ---------------------------------------------------------------------------
-- Regroupement des points en secteurs (sans dépendre du jeu : testé hors du jeu)
-- ---------------------------------------------------------------------------

local function Arrondi(v) return math.floor(v * 10 + 0.5) / 10 end

--- Regroupe des points { map, x, y, w } (x, y en % de carte) en secteurs { map, x, y, r, w }, du plus fourni au
--- moins fourni ; ceux qui pèsent moins de 15 % du principal sont écartés.
function S.Regrouper(points, ecart)
    ecart = ecart or ECART
    local pts = {}
    for _, p in ipairs(points or {}) do
        if p.map and p.map > 0 and p.x and p.y and p.x >= 0 and p.y >= 0 and (p.w or 1) > 0 then
            pts[#pts + 1] = p
        end
    end
    if #pts > MAX_POINTS then
        local pas, gardes = #pts / MAX_POINTS, {}
        for i = 1, MAX_POINTS do gardes[i] = pts[math.floor((i - 1) * pas) + 1] end
        pts = gardes
    end
    if #pts == 0 then return {} end
    local parent = {}
    local function Racine(i)
        while parent[i] ~= i do parent[i] = parent[parent[i]]; i = parent[i] end
        return i
    end
    local grille, e2 = {}, ecart * ecart
    for i, p in ipairs(pts) do
        parent[i] = i
        local gx, gy = math.floor(p.x / ecart), math.floor(p.y / ecart)
        for dx = -1, 1 do
            for dy = -1, 1 do
                local case = grille[p.map .. ":" .. (gx + dx) .. ":" .. (gy + dy)]
                for _, j in ipairs(case or {}) do
                    local q = pts[j]
                    local ddx, ddy = p.x - q.x, p.y - q.y
                    if ddx * ddx + ddy * ddy <= e2 then
                        local a, b = Racine(i), Racine(j)
                        if a ~= b then parent[a] = b end
                    end
                end
            end
        end
        local cle = p.map .. ":" .. gx .. ":" .. gy
        grille[cle] = grille[cle] or {}
        table.insert(grille[cle], i)
    end
    local groupes, ordre = {}, {}
    for i, p in ipairs(pts) do
        local r = Racine(i)
        if not groupes[r] then groupes[r] = {}; ordre[#ordre + 1] = r end
        table.insert(groupes[r], p)
    end
    local secteurs = {}
    for _, r in ipairs(ordre) do
        local g = groupes[r]
        local poids, sx, sy = 0, 0, 0
        for _, p in ipairs(g) do
            local w = p.w or 1
            poids = poids + w; sx = sx + p.x * w; sy = sy + p.y * w
        end
        local cx, cy = sx / poids, sy / poids
        -- centre hors du secteur (camp en croissant) : ramené sur le point le plus proche
        local proche, dmin = g[1], math.huge
        for _, p in ipairs(g) do
            local d = (p.x - cx) ^ 2 + (p.y - cy) ^ 2
            if d < dmin then proche, dmin = p, d end
        end
        if math.sqrt(dmin) > ecart then cx, cy = proche.x, proche.y end
        local rayon = RAYON_MIN
        for _, p in ipairs(g) do
            local d = math.sqrt((p.x - cx) ^ 2 + (p.y - cy) ^ 2)
            if d > rayon then rayon = d end
        end
        secteurs[#secteurs + 1] = { map = g[1].map, x = Arrondi(cx), y = Arrondi(cy), r = Arrondi(math.min(RAYON_MAX, rayon)),
            w = math.floor(poids * 100 + 0.5) / 100 }
    end
    table.sort(secteurs, function(a, b)
        if a.w ~= b.w then return a.w > b.w end
        if a.map ~= b.map then return a.map < b.map end
        if a.x ~= b.x then return a.x < b.x end
        return a.y < b.y
    end)
    local gardes, fort = {}, secteurs[1].w
    for i, s in ipairs(secteurs) do
        if #gardes >= MAX_SECTEURS then break end
        if i == 1 or s.w >= fort * 0.15 then gardes[#gardes + 1] = s end
    end
    return gardes
end

-- ---------------------------------------------------------------------------
-- Questie en jeu (LibQuestieDB)
-- ---------------------------------------------------------------------------

local questie = nil      -- false : absent ou illisible ; table : { lib, aire, aireBis, parent, parentBis }

local function TableLua(source)
    if type(source) == "table" then return source end
    local charger = loadstring or load
    if type(source) ~= "string" or not charger then return nil end
    local f = charger(source)
    if not f then return nil end
    if setfenv then setfenv(f, {}) end
    local ok, v = pcall(f)
    return ok and type(v) == "table" and v or nil
end

function S.Questie()
    if questie ~= nil then return questie or nil end
    local lib = rawget(_G, "LibQuestieDB")
    if type(lib) ~= "table" or type(lib.RequireContract) ~= "function" then questie = false return nil end
    local ok, bon = pcall(lib.RequireContract, CONTRAT_QUESTIE)
    if not (ok and bon) then questie = false return nil end
    local Q, N, I, O = lib.Quest, lib.Npc, lib.Item, lib.Object
    if not (type(Q) == "table" and type(Q.Get) == "function" and type(N) == "table" and type(N.Get) == "function"
        and type(I) == "table" and type(I.Get) == "function" and type(O) == "table" and type(O.Get) == "function") then
        questie = false return nil
    end
    local zones
    if type(lib.Support) == "table" and type(lib.Support.Get) == "function" then
        local okz, z = pcall(lib.Support.Get, "ZoneDB")
        zones = okz and type(z) == "table" and z.private or nil
    end
    if type(zones) ~= "table" then questie = false return nil end
    local aire = TableLua(zones.areaIdToUiMapId)
    if not aire then questie = false return nil end
    questie = { lib = lib, aire = aire, aireBis = TableLua(zones.areaIdToUiMapIdOverride) or {},
        parent = TableLua(zones.subZoneToParentZone) or {}, parentBis = TableLua(zones.subZoneToParentZoneOverride) or {} }
    return questie
end

--- Oublie la lecture de Questie (pour les tests, ou quand Questie se charge après nous).
function S.Reinitialiser()
    questie = nil
    S.cache = {}
    if S.OublierCibles then S.OublierCibles() end
end

local function Lire(entite, id, champ)
    local ok, v = pcall(entite.Get, id, champ)
    if ok then return v end
    return nil
end

local function CarteDeAire(qz, aire)
    local m = qz.aireBis[aire] or qz.aire[aire]
    if m and m > 0 then return m end
    local p = qz.parentBis[aire] or qz.parent[aire]
    if p then
        m = qz.aireBis[p] or qz.aire[p]
        if m and m > 0 then return m end
    end
    return nil
end

local function PointsApparitions(qz, apparitions, w, points)
    if type(apparitions) ~= "table" then return end
    for aire, liste in pairs(apparitions) do
        local map = type(aire) == "number" and CarteDeAire(qz, aire)
        if map and type(liste) == "table" then
            for _, p in ipairs(liste) do
                if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" and p[1] >= 0 and p[2] >= 0 then
                    points[#points + 1] = { map = map, x = p[1], y = p[2], w = w }
                end
            end
        end
    end
end

-- les sources d'un objet tombé un peu partout : celles qui vivent sur les cartes de l'étape d'abord
local function SourcesUtiles(qz, entite, ids, cartes)
    if type(ids) ~= "table" then return {} end
    if #ids <= MAX_SOURCES then return ids end
    local proches, autres = {}, {}
    for _, id in ipairs(ids) do
        local ap = Lire(entite, id, "spawns")
        local ici = false
        if type(ap) == "table" then
            for aire in pairs(ap) do
                local m = type(aire) == "number" and CarteDeAire(qz, aire)
                if m and cartes[m] then ici = true break end
            end
        end
        if ici then proches[#proches + 1] = id else autres[#autres + 1] = id end
    end
    local out = {}
    for _, id in ipairs(proches) do if #out < MAX_SOURCES then out[#out + 1] = id end end
    for _, id in ipairs(autres) do if #out < MAX_SOURCES then out[#out + 1] = id end end
    return out
end

--- Objectifs d'une quête d'après Questie : { k, nom, secteurs } (k : o objet, t créature, d décor, e lieu).
function S.DepuisQuestie(questID, cartes)
    local qz = S.Questie()
    if not (qz and questID) then return nil end
    local lib = qz.lib
    local obj = Lire(lib.Quest, questID, "objectives")
    if type(obj) ~= "table" then return nil end
    cartes = cartes or {}
    local out = {}
    local function Ajouter(k, nom, points)
        local secteurs = S.Regrouper(points)
        if #secteurs > 0 then out[#out + 1] = { k = k, nom = nom, secteurs = secteurs } end
    end
    for _, o in ipairs(obj[1] or {}) do          -- créatures
        local id = type(o) == "table" and o[1]
        if type(id) == "number" then
            local pts = {}
            PointsApparitions(qz, Lire(lib.Npc, id, "spawns"), 1, pts)
            Ajouter("t", Lire(lib.Npc, id, "name") or (type(o[2]) == "string" and o[2]) or "", pts)
        end
    end
    for _, o in ipairs(obj[2] or {}) do          -- objets du décor
        local id = type(o) == "table" and o[1]
        if type(id) == "number" then
            local pts = {}
            PointsApparitions(qz, Lire(lib.Object, id, "spawns"), 1, pts)
            Ajouter("d", Lire(lib.Object, id, "name") or (type(o[2]) == "string" and o[2]) or "", pts)
        end
    end
    for _, o in ipairs(obj[3] or {}) do          -- objets à rapporter : qui les lâche, où ils se ramassent
        local id = type(o) == "table" and o[1]
        if type(id) == "number" then
            local pts = {}
            for _, npc in ipairs(SourcesUtiles(qz, lib.Npc, Lire(lib.Item, id, "npcDrops"), cartes)) do
                PointsApparitions(qz, Lire(lib.Npc, npc, "spawns"), 1, pts)
            end
            for _, go in ipairs(SourcesUtiles(qz, lib.Object, Lire(lib.Item, id, "objectDrops"), cartes)) do
                PointsApparitions(qz, Lire(lib.Object, go, "spawns"), 1, pts)
            end
            Ajouter("o", Lire(lib.Item, id, "name") or (type(o[2]) == "string" and o[2]) or "", pts)
        end
    end
    for _, o in ipairs(obj[5] or {}) do          -- crédit de mort partagé : { { créatures }, créature racine, texte }
        if type(o) == "table" and type(o[1]) == "table" then
            local pts = {}
            for _, npc in ipairs(o[1]) do PointsApparitions(qz, Lire(lib.Npc, npc, "spawns"), 1, pts) end
            local racine = type(o[2]) == "number" and Lire(lib.Npc, o[2], "name")
            Ajouter("t", (type(o[3]) == "string" and o[3]) or racine or "", pts)
        end
    end
    local fin = Lire(lib.Quest, questID, "triggerEnd")  -- lieu à explorer : { texte, apparitions }
    if type(fin) == "table" and type(fin[2]) == "table" then
        local pts = {}
        PointsApparitions(qz, fin[2], 1, pts)
        Ajouter("e", type(fin[1]) == "string" and fin[1] or "", pts)
    end
    return #out > 0 and out or nil
end

-- ---------------------------------------------------------------------------
-- Base intégrée, repère du client
-- ---------------------------------------------------------------------------

function S.DepuisBase(questID)
    local b = questID and ns.questDB and ns.questDB[questID]
    if not (b and type(b.zo) == "table") then return nil end
    local out = {}
    for _, o in ipairs(b.zo) do
        local secteurs = {}
        for _, s in ipairs(o[4] or {}) do
            secteurs[#secteurs + 1] = { map = s[1], x = s[2], y = s[3], r = s[4] or RAYON_MIN, w = s[5] or 1 }
        end
        if #secteurs > 0 then out[#out + 1] = { k = o[1], nom = o[2], nomEn = o[3], secteurs = secteurs } end
    end
    return #out > 0 and out or nil
end

function S.DepuisClient(questID, cartes)
    if not (questID and C_QuestLog and C_QuestLog.GetQuestsOnMap) then return nil end
    for map in pairs(cartes or {}) do
        local ok, pois = pcall(C_QuestLog.GetQuestsOnMap, map)
        for _, poi in ipairs(ok and pois or {}) do
            if poi.questID == questID and not poi.isQuestStart and poi.x and poi.y then
                return { { k = "q", nom = "", secteurs = { { map = map, x = poi.x * 100, y = poi.y * 100, r = 3, w = 1 } } } }
            end
        end
    end
    return nil
end

S.cache = {}

--- Objectifs d'une quête avec leurs secteurs, et la source retenue (« questie », « base », « jeu »).
function S.Objectifs(questID, cartes)
    if not questID then return nil end
    local c = S.cache[questID]
    if c then return c.objectifs, c.source end
    local objectifs, source = S.DepuisQuestie(questID, cartes), "questie"
    if not objectifs then objectifs, source = S.DepuisBase(questID), "base" end
    if not objectifs then
        objectifs, source = S.DepuisClient(questID, cartes), "jeu"
        if not objectifs then return nil end   -- le repère du client peut venir plus tard : pas gardé
    end
    S.cache[questID] = { objectifs = objectifs, source = source }
    return objectifs, source
end

-- ---------------------------------------------------------------------------
-- Objectifs restants et secteur visé
-- ---------------------------------------------------------------------------

local function Minuscule(s) return tostring(s or ""):lower() end

-- objectifs du journal de quêtes : { texte en minuscules, terminé }
local function ObjectifsJournal(questID)
    if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
    local ok, l = pcall(C_QuestLog.GetQuestObjectives, questID)
    if not ok or type(l) ~= "table" or #l == 0 then return nil end
    local out = {}
    for _, o in ipairs(l) do
        local fini = o.finished
        if fini == nil and o.numRequired then fini = (o.numFulfilled or 0) >= o.numRequired end
        out[#out + 1] = { texte = Minuscule(o.text), fini = fini == true }
    end
    return out
end

--- Vrai si l'objectif est déjà terminé dans le journal (reconnu par son nom dans le texte de l'objectif).
function S.Termine(o, journal)
    if not journal then return false end
    for _, nom in ipairs({ o.nom, o.nomEn }) do
        local n = Minuscule(nom)
        if n ~= "" then
            for _, j in ipairs(journal) do
                if j.texte:find(n, 1, true) then return j.fini end
            end
        end
    end
    return false
end

local function EnCours(id)
    if C_QuestLog and C_QuestLog.IsOnQuest then
        local ok, v = pcall(C_QuestLog.IsOnQuest, id)
        if ok then return v == true end
    end
    return true
end

local function Monde(map, x, y)
    if not (map and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, c, pos = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
    if not ok or not pos then return nil end
    local a, b
    if type(pos.GetXY) == "function" then a, b = pos:GetXY() else a, b = pos.x, pos.y end
    if not (a and b) then return nil end
    return c, a, b
end

-- position du secteur dans le monde et rayon en mètres (calculés une fois)
local function Placer(s)
    if s.place ~= nil then return s.place end
    local c, a, b = Monde(s.map, s.x, s.y)
    if not c then s.place = false return false end
    local _, a2, b2 = Monde(s.map, s.x + s.r, s.y)
    s.c, s.wx, s.wy = c, a, b
    s.ry = a2 and math.sqrt((a2 - a) ^ 2 + (b2 - b) ^ 2) or 40
    s.place = true
    return true
end

local function Joueur()
    if not UnitPosition then return nil end
    local a, b, _, inst = UnitPosition("player")
    if not a then return nil end
    return inst, a, b
end

--- Distance du joueur au bord du secteur (0 dedans), en mètres ; nil sur un autre continent ou sans position.
function S.DistanceBord(s)
    if not Placer(s) then return nil end
    local inst, a, b = Joueur()
    if not a or (inst and s.c and inst ~= s.c) then return nil end
    local d = math.sqrt((s.wx - a) ^ 2 + (s.wy - b) ^ 2)
    return math.max(0, d - s.ry), d
end

local function EtapeFaire(step)
    if not step or step.accepts or step.turnins then return nil end
    local ids = {}
    for _, q in ipairs(step.quests or {}) do
        if q.kind == "faire" and q.id then ids[#ids + 1] = q.id end
    end
    return #ids > 0 and ids or nil
end

local choix = setmetatable({}, { __mode = "k" })   -- [étape] = secteur retenu

--- Secteurs encore utiles pour une étape « Faire » : liste { map, x, y, r, w, nom, k, questID, source }.
function S.Candidats(step)
    local ids = EtapeFaire(step)
    if not ids then return nil end
    local cartes = {}
    if step.map then cartes[step.map] = true end
    local ici = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if ici then cartes[ici] = true end
    local out, sources = {}, {}
    for _, id in ipairs(ids) do
        if EnCours(id) then
            local objectifs, source = S.Objectifs(id, cartes)
            local journal = ObjectifsJournal(id)
            for _, o in ipairs(objectifs or {}) do
                if not S.Termine(o, journal) then
                    for _, s in ipairs(o.secteurs) do
                        s.nom, s.nomEn, s.k, s.questID, s.source = o.nom, o.nomEn, o.k, id, source
                        out[#out + 1] = s
                    end
                end
            end
            if source then sources[#sources + 1] = source end
        end
    end
    return #out > 0 and out or nil, sources
end

--- Secteur visé pour l'étape : le plus proche du joueur (celui où il se trouve, s'il est dans l'un d'eux) ;
--- on ne change de secteur que si un autre est nettement plus proche, pour que la flèche ne saute pas.
--- Rend le secteur et la liste des candidats, ou nil (l'étape garde son propre point).
local memo = setmetatable({}, { __mode = "k" })    -- [étape] = { t, secteur, candidats } : relu au plus deux fois par seconde

function S.Cible(step)
    if not step then return nil end
    local now = GetTime and GetTime() or 0
    local m = memo[step]
    if m and now - m.t < 0.5 then return m.s, m.c end
    local s, c = S.CalculerCible(step)
    memo[step] = { t = now, s = s, c = c }
    return s, c
end

function S.CalculerCible(step)
    local candidats = S.Candidats(step)
    if not candidats then choix[step] = nil return nil end
    local meilleur, dmin = nil, math.huge
    local precedent, dprec
    for _, s in ipairs(candidats) do
        local d = S.DistanceBord(s)
        if d then
            -- un secteur plus fourni vaut un léger détour
            local score = d - math.min(60, 10 * math.log(1 + (s.w or 1)))
            if score < dmin then meilleur, dmin = s, score end
            if s == choix[step] then precedent, dprec = s, score end
        end
    end
    if precedent and meilleur ~= precedent and dprec <= dmin * 1.3 + 40 then meilleur = precedent end
    if not meilleur then
        -- pas de position (instance, autre continent) : le plus fourni, sur la carte de l'étape si possible
        for _, s in ipairs(candidats) do
            if s.map == step.map then meilleur = s break end
        end
        meilleur = meilleur or candidats[1]
    end
    choix[step] = meilleur
    return meilleur, candidats
end

function S.OublierCibles()
    for k in pairs(memo) do memo[k] = nil end
end

--- Description pour /er secteurs.
function S.Decrire(step)
    local L = ns.L
    local ids = EtapeFaire(step)
    if not ids then return L.SECT_NOT_DO end
    local lignes = {}
    local qz = S.Questie()
    lignes[#lignes + 1] = qz and L.SECT_QUESTIE_ON or L.SECT_QUESTIE_OFF
    local cible, candidats = S.Cible(step)
    if not candidats then
        lignes[#lignes + 1] = L.SECT_NONE
        return table.concat(lignes, "\n")
    end
    for i, s in ipairs(candidats) do
        local d = S.DistanceBord(s)
        lignes[#lignes + 1] = L.SECT_LINE:format(s == cible and ">" or " ", i, tostring(s.nom), s.map, s.x, s.y, s.r,
            d and ("%.0f"):format(d) or "?", tostring(s.source))
    end
    return table.concat(lignes, "\n")
end

-- ---------------------------------------------------------------------------
-- Suivi : la cible change quand le joueur se déplace ou qu'un objectif se termine
-- ---------------------------------------------------------------------------

if CreateFrame then
    local f = CreateFrame("Frame")
    local dernier, attente = nil, 0
    f:RegisterEvent("QUEST_LOG_UPDATE")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_LOGIN" then
            -- Questie applique ses corrections après son démarrage : sa première lecture est refaite
            if C_Timer and C_Timer.After then C_Timer.After(20, S.Reinitialiser) end
            return
        end
        S.OublierCibles()
        attente = 2  -- relecture au prochain passage
    end)
    f:SetScript("OnUpdate", function(_, dt)
        attente = attente + dt
        if attente < 2 then return end
        attente = 0
        local B = ns.TomTomBridge
        local step = B and B.TargetStep and B.TargetStep()
        if not step then dernier = nil return end
        local s = S.Cible(step)
        if s ~= dernier then
            dernier = s
            if B.Refresh then B.Refresh() end
        end
    end)
end
