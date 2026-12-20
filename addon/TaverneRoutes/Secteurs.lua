-- TaverneRoutes - Secteurs des objectifs : où faire chaque objectif, et le secteur le plus proche du joueur
-- Une étape « faire » ou un objectif pas fini ne vise plus un point unique pour toute la quête : chaque objectif a
-- ses secteurs (un camp de gnolls, une rive de lac). Pour un objet à rapporter, ce sont les endroits où vivent les
-- monstres qui le lâchent et ceux où se trouvent les coffres ou plantes qui le contiennent. Les objectifs finis au
-- journal sont écartés ; la flèche (et Shortest Path Forever) vise le secteur le plus proche, sans sauter de l'un à
-- l'autre, et part de celui où le guide place l'étape.
-- Sources, de la plus exacte à la moins exacte :
--   1. Questie en jeu (QuestieDB, LibQuestieDB) : apparitions de Forever, corrections de Questie comprises ;
--   2. PK.questZones (SecteursData_Forever.lua) : sources et chances de butin des bases libres, cartes de Forever ;
--   3. le point de l'étape (guide, ou position corrigée en jeu).
-- /tr secteurs : sources et secteurs de l'étape en cours.
local _, PK = ...
local L, LF = PK.L, PK.LF
local S = {}
PK.Secteurs = S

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

--- Oublie la lecture de Questie (Questie applique ses corrections après son démarrage).
function S.ResetQuestie()
    questie = nil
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
-- Base intégrée
-- ---------------------------------------------------------------------------

--- Objets demandés par une quête et compétence requise, d'après Questie (1.6.12 : quêtes de pêche)
function S.ObjetsQuete(questID)
    local qz = S.Questie()
    if not (qz and questID) then return nil end
    local obj = Lire(qz.lib.Quest, questID, "objectives")
    local ids = {}
    if type(obj) == "table" then
        for _, o in ipairs(obj[3] or {}) do
            if type(o) == "table" and type(o[1]) == "number" then ids[#ids + 1] = o[1] end
        end
    end
    return ids, Lire(qz.lib.Quest, questID, "requiredSkill")
end

--- Quête prise (fin = false) ou rendue (fin = true) seulement sur un objet du décor (boîte, affiche, tonneau, corps),
--- d'après Questie : { { nom, points = { { map, x, y } } } }, ou nil quand un PNJ s'en charge (1.6.14 : Bigobox 411)
function S.DecorQuete(questID, fin)
    local qz = S.Questie()
    if not (qz and questID) then return nil end
    local par = Lire(qz.lib.Quest, questID, fin and "finishedBy" or "startedBy")
    if type(par) ~= "table" then return nil end
    if type(par[1]) == "table" and #par[1] > 0 then return nil end
    if type(par[2]) ~= "table" or #par[2] == 0 then return nil end
    local out = {}
    for _, id in ipairs(par[2]) do
        if type(id) == "number" then
            local pts = {}
            PointsApparitions(qz, Lire(qz.lib.Object, id, "spawns"), 1, pts)
            if #pts > 0 then out[#out + 1] = { nom = Lire(qz.lib.Object, id, "name"), points = pts } end
        end
    end
    return #out > 0 and out or nil
end

function S.DepuisBase(questID)
    local b = questID and PK.questZones and PK.questZones[questID]
    if type(b) ~= "table" then return nil end
    local out = {}
    for _, o in ipairs(b) do
        local secteurs = {}
        for _, s in ipairs(o[4] or {}) do
            secteurs[#secteurs + 1] = { map = s[1], x = s[2], y = s[3], r = s[4] or RAYON_MIN, w = s[5] or 1 }
        end
        if #secteurs > 0 then out[#out + 1] = { k = o[1], nom = o[2], nomEn = o[3], secteurs = secteurs } end
    end
    return #out > 0 and out or nil
end

S.cache = {}

--- Objectifs d'une quête avec leurs secteurs, et la source retenue (« questie » ou « base »).
function S.Objectifs(questID, cartes)
    if not questID then return nil end
    local c = S.cache[questID]
    if c then return c.objectifs, c.source end
    local objectifs, source = S.DepuisQuestie(questID, cartes), "questie"
    if not objectifs then objectifs, source = S.DepuisBase(questID), "base" end
    if not objectifs then return nil end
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
    for _, nom in ipairs({ o.nom, o.nomEn, PK.L(o.nom) }) do
        local n = Minuscule(nom)
        if n ~= "" then
            for _, j in ipairs(journal) do
                if j.texte:find(n, 1, true) then return j.fini end
            end
        end
    end
    return false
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

local function DistanceA(s, cont, wx, wy)
    if not (Placer(s) and cont and wx) or (s.c ~= cont) then return nil end
    local d = math.sqrt((s.wx - wx) ^ 2 + (s.wy - wy) ^ 2)
    return math.max(0, d - s.ry), d
end

--- Distance du joueur au bord du secteur (0 dedans), en mètres ; nil sur un autre continent ou sans position.
function S.DistanceBord(s)
    if not PK.GetPlayerWorldPos then return nil end
    local cont, wx, wy = PK:GetPlayerWorldPos()
    return DistanceA(s, cont, wx, wy)
end

--- Secteurs encore utiles pour ces quêtes (celles du journal) : liste { map, x, y, r, w, nom, k, questID, source }.
function S.Candidats(quetes, carte, filtre)
    local cartes = {}
    if carte then cartes[carte] = true end
    local ici = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if ici then cartes[ici] = true end
    local out = {}
    for _, id in ipairs(quetes or {}) do
        if type(id) == "number" and (not PK.IsInLog or PK:IsInLog(id)) and not (PK.IsObjectivesDone and PK:IsObjectivesDone(id)) then
            local objectifs, source = S.Objectifs(id, cartes)
            local journal = ObjectifsJournal(id)
            for _, o in ipairs(objectifs or {}) do
                local garde = true
                if filtre then
                    -- étape d'un seul objectif : seulement ses secteurs (nom trouvé dans le texte de l'objectif)
                    garde = false
                    for _, nom in ipairs({ o.nom, o.nomEn, PK.L(o.nom) }) do
                        local n = Minuscule(nom)
                        if n ~= "" and filtre:find(n, 1, true) then garde = true break end
                    end
                end
                if garde and not S.Termine(o, journal) then
                    for _, s in ipairs(o.secteurs) do
                        s.nom, s.nomEn, s.k, s.questID, s.source = o.nom, o.nomEn, o.k, id, source
                        out[#out + 1] = s
                    end
                end
            end
        end
    end
    return #out > 0 and out or nil
end

local choix = setmetatable({}, { __mode = "k" })   -- [étape] = secteur retenu
local spots = setmetatable({}, { __mode = "k" })   -- [étape] = secteurs tirés de ses endroits relevés

--- Étape enregistrée avec TaverneTrace (champ spots : corps fouillés, objets ramassés ou cliqués, PNJ) : ces endroits
--- relevés en jeu passent avant Questie et la base.
function S.DepuisSpots(etape)
    if type(etape) ~= "table" or type(etape.spots) ~= "table" or #etape.spots == 0 then return nil end
    local c = spots[etape]
    if c then return c end
    local pts = {}
    for _, p in ipairs(etape.spots) do
        if type(p) == "table" and p[1] and p[2] and p[3] then pts[#pts + 1] = { map = p[1], x = p[2], y = p[3], w = 1 } end
    end
    local secteurs = S.Regrouper(pts, 3)
    local nom = etape.text and PK.L(etape.text) or ""
    for _, sct in ipairs(secteurs) do sct.nom, sct.source = nom, "route" end
    spots[etape] = #secteurs > 0 and secteurs or false
    return spots[etape] or nil
end
local memo = setmetatable({}, { __mode = "k" })    -- [étape] = { t, secteur, candidats }

-- ---------------------------------------------------------------------------
-- Secteurs vidés (1.8.0, idée de la boucle de farm de la fenêtre du guide suivi, réécrite) : resté une minute dans le
-- secteur visé sans que l'objectif avance, le joueur l'a vidé ; la flèche passe au secteur suivant le plus proche, et
-- celui-ci revient dans la liste au bout de cinq minutes, le temps que les monstres et les objets réapparaissent. Tous
-- vidés : le plus proche reste visé, la boucle repart.
-- ---------------------------------------------------------------------------
S.VIDE_DELAI = 60   -- secondes dans le secteur sans progrès
S.VIDE_DUREE = 300  -- secondes avant d'y revenir
S.VIDE_RAYON = 15   -- mètres du bord : dans le secteur ou presque
local vides = setmetatable({}, { __mode = "k" })   -- [étape] = { [clé du secteur] = heure de retour }
S.Vides = vides

function S.CleSecteur(s)
    return (s.map or 0) .. ":" .. math.floor((s.x or 0) + 0.5) .. ":" .. math.floor((s.y or 0) + 0.5)
end

--- Fonction pure. Les secteurs qui ne sont pas vidés (tous, si tous le sont).
function S.SansVides(candidats, v, now)
    if type(candidats) ~= "table" or type(v) ~= "table" then return candidats end
    local out = {}
    for _, sct in ipairs(candidats) do
        local fin = v[S.CleSecteur(sct)]
        if not (fin and fin > now) then out[#out + 1] = sct end
    end
    if #out == 0 then return candidats end
    return out
end

--- Fonction pure. Présence dans le secteur visé : `etat` { cle, depuis, signature } (nil hors du secteur), `dedans`,
--- `signature` (décomptes des objectifs). Rend le nouvel état et la clé du secteur vidé, s'il l'est.
function S.SuivrePresence(etat, cle, dedans, signature, now)
    if not (dedans and cle) then return nil, nil end
    if not etat or etat.cle ~= cle then return { cle = cle, depuis = now, signature = signature }, nil end
    if etat.signature ~= signature then
        etat.signature, etat.depuis = signature, now
        return etat, nil
    end
    if now - etat.depuis >= S.VIDE_DELAI then return nil, cle end
    return etat, nil
end

local presence
local function signatureObjectifs(quetes)
    local t = {}
    for _, q in ipairs(type(quetes) == "table" and quetes or {}) do
        for _, o in ipairs(PK.GetObjectives and PK:GetObjectives(q) or {}) do t[#t + 1] = tostring(o.text) end
    end
    return table.concat(t, "|")
end

function S.SurveillerVides()
    if not PK.db or PK.db.secteurs == false or PK.db.vides == false then presence = nil return end
    local cible = PK.GetTarget and PK:GetTarget()
    local sct, etape = cible and cible.secteur, cible and cible.etape
    if not (sct and etape and type(cible.candidats) == "table" and #cible.candidats > 1) then presence = nil return end
    local now = GetTime and GetTime() or 0
    local d = S.DistanceBord(sct)
    local vide
    presence, vide = S.SuivrePresence(presence, S.CleSecteur(sct), d ~= nil and d <= S.VIDE_RAYON, signatureObjectifs(cible.quetes), now)
    if not vide then return end
    vides[etape] = vides[etape] or {}
    vides[etape][vide] = now + S.VIDE_DUREE
    S.Oublier()
    PK:Print(L("Plus rien ici depuis une minute : la flèche passe au secteur suivant. Celui-ci revient dans 5 min."))
    if PK.UpdateArrowTarget then PK:UpdateArrowTarget() end
end

--- Secteur visé pour une étape : le plus proche du joueur (celui où il se trouve, s'il est dans l'un d'eux). Au
--- départ, le secteur où le guide place l'étape (ancre { map, x, y } en %) ; on n'en change que si un autre est
--- nettement plus proche. Rend le secteur et les candidats, ou nil (l'étape garde son point).
function S.Cible(etape, quetes, ancre, filtre)
    if not etape then return nil end
    if PK.db and PK.db.secteurs == false then return nil end
    local now = GetTime and GetTime() or 0
    local m = memo[etape]
    if m and now - m.t < 0.5 then return m.s, m.c end
    local s, c = S.Calculer(etape, quetes, ancre, filtre)
    memo[etape] = { t = now, s = s, c = c }
    return s, c
end

-- Zones de l'objectif d'après Questie (ou la base) ET endroits relevés en jeu (1.6.17, 09/12/2026) : un objet qui se
-- récolte sur plusieurs monstres, dans plusieurs zones, garde toutes ses zones, et pas seulement l'endroit du dernier
-- monstre fouillé à l'enregistrement. Les endroits relevés pèsent plus lourd (un léger détour vaut d'y aller).
S.POIDS_RELEVE = 6
function S.Reunir(etape, quetes, carte, filtre)
    local zones = S.Candidats(quetes, carte, filtre)
    if not zones and filtre then zones = S.Candidats(quetes, carte) end
    local releves = S.DepuisSpots(etape)
    if not releves then return zones end
    if not zones then return releves end
    local out = {}
    for _, z in ipairs(zones) do out[#out + 1] = z end
    for _, r in ipairs(releves) do
        r.w = math.max(r.w or 1, S.POIDS_RELEVE)
        out[#out + 1] = r
    end
    return out
end

function S.Calculer(etape, quetes, ancre, filtre)
    local candidats = S.Reunir(etape, quetes, ancre and ancre.map, filtre)
    if not candidats then choix[etape] = nil return nil end
    candidats = S.SansVides(candidats, vides[etape], GetTime and GetTime() or 0)
    -- premier choix : le secteur qui contient le point du guide (ou le plus proche de lui)
    if not choix[etape] and ancre and ancre.map then
        local ac, ax, ay = Monde(ancre.map, ancre.x, ancre.y)
        local meilleur, dmin = nil, math.huge
        for _, s in ipairs(candidats) do
            local d = DistanceA(s, ac, ax, ay)
            if d and d < dmin then meilleur, dmin = s, d end
        end
        if meilleur and dmin <= 60 then choix[etape] = meilleur end
    end
    local meilleur, dmin = nil, math.huge
    local precedent, dprec
    for _, s in ipairs(candidats) do
        local d = S.DistanceBord(s)
        if d then
            local score = d - math.min(60, 10 * math.log(1 + (s.w or 1)))  -- un secteur fourni vaut un léger détour
            if score < dmin then meilleur, dmin = s, score end
            if s == choix[etape] then precedent, dprec = s, score end
        end
    end
    if precedent and meilleur ~= precedent and dprec <= dmin * 1.3 + 40 then meilleur = precedent end
    if not meilleur then
        meilleur = choix[etape]
        if not meilleur then
            for _, s in ipairs(candidats) do if ancre and s.map == ancre.map then meilleur = s break end end
        end
        meilleur = meilleur or candidats[1]
    end
    choix[etape] = meilleur
    return meilleur, candidats
end

-- Quêtes du journal que la route fait plus loin (40 étapes) et dont une zone d'objectif pas fini est là, autour du
-- joueur (1.6.17) : ces objets se ramassent au passage. Rend { { q, secteur, distance, k } } trié par distance, et
-- toutes les zones de ces quêtes (pour la carte). Mémorisé une seconde.
S.PORTEE_PASSAGE = 50 -- mètres du bord de la zone
local passage = { t = -10 }
function PK:ObjectifsAuPassage(index, sauf)
    local now = GetTime and GetTime() or 0
    if passage.index == index and now - passage.t < 1 then return passage.l, passage.z end
    local g = self.currentGuide
    local l, z = {}, {}
    if g and g.steps and index and PK.db.secteurs ~= false then
        local exclues, vues = {}, {}
        for _, q in ipairs(sauf or {}) do exclues[q] = true end
        for k = index + 1, math.min(#g.steps, index + 40) do
            local st = g.steps[k]
            for _, champ in ipairs({ "complete", "turnin" }) do
                for _, q in ipairs(type(st[champ]) == "table" and st[champ] or {}) do
                    if not vues[q] and not exclues[q] and (not self.IsOwnStep or self:IsOwnStep(st)) then
                        vues[q] = true
                        local ok, c = pcall(S.Candidats, { q })
                        if ok and c then
                            local meilleur, dmin
                            for _, sct in ipairs(c) do
                                z[#z + 1] = sct
                                local d = S.DistanceBord(sct)
                                if d and (not dmin or d < dmin) then meilleur, dmin = sct, d end
                            end
                            if meilleur and dmin <= S.PORTEE_PASSAGE then l[#l + 1] = { q = q, secteur = meilleur, d = dmin, k = k } end
                        end
                    end
                end
            end
        end
        table.sort(l, function(a, b) return a.d < b.d end)
    end
    passage = { t = now, index = index, l = l, z = z }
    return l, z
end

function S.Oublier()
    for k in pairs(memo) do memo[k] = nil end
end

function S.Reinitialiser()
    S.ResetQuestie()
    S.cache = {}
    S.Oublier()
end

--- Nom affiché d'un secteur (langue de TaverneRoutes).
function S.Nom(s)
    if not s then return nil end
    if PK.locale and PK.locale ~= "frFR" and s.nomEn and s.nomEn ~= "" then return PK.L(s.nomEn) end
    return PK.L(s.nom)
end

-- ---------------------------------------------------------------------------
-- /tr secteurs
-- ---------------------------------------------------------------------------

function PK:SecteursCommand(arg)
    arg = (arg or ""):lower()
    self.db = self.db or {}
    if arg == "off" or arg == "non" then
        self.db.secteurs = false
        self:Print(L("Secteurs : coupés, la flèche vise le point du guide."))
        S.Oublier(); if self.UpdateArrowTarget then self:UpdateArrowTarget() end
        return
    elseif arg:match("^boucle") then
        local v = arg:match("^boucle%s+(%S+)")
        self.db.vides = not (v == "non" or v == "off") and nil or false
        for k in pairs(vides) do vides[k] = nil end
        self:Print(self.db.vides == false and L("Boucle des secteurs : coupée, la flèche garde le secteur le plus proche.")
            or L("Boucle des secteurs : un secteur vidé (une minute sans progrès) cède la place au suivant pendant 5 min."))
        S.Oublier(); if self.UpdateArrowTarget then self:UpdateArrowTarget() end
        return
    elseif arg == "on" or arg == "oui" then
        self.db.secteurs = nil
        self:Print(L("Secteurs : la flèche vise le secteur de l'objectif le plus proche."))
        S.Oublier(); if self.UpdateArrowTarget then self:UpdateArrowTarget() end
        return
    end
    self:Print(S.Questie() and L("Secteurs : Questie en jeu (QuestieDB), puis la base de TaverneRoutes.")
        or L("Secteurs : base de TaverneRoutes (QuestieDB absent ou illisible)."))
    if self.db.secteurs == false then self:Print(L("Secteurs coupés (/tr secteurs on pour les remettre).")) return end
    local t = self.GetTarget and self:GetTarget()
    local c = t and t.candidats
    if not c then self:Print(L("Aucun secteur pour l'étape en cours : la flèche vise le point du guide.")) return end
    for i, s in ipairs(c) do
        local d = S.DistanceBord(s)
        self:Print(LF("%s%d. %s · carte %d · %.1f, %.1f · rayon %.0f m · à %s m · %s", s == t.secteur and "> " or "  ", i,
            S.Nom(s) or "?", s.map, s.x, s.y, s.ry or 0, d and string.format("%.0f", d) or "?", s.source == "questie" and "Questie" or (s.source == "route" and L("route relevée") or L("base"))))
    end
end

-- ---------------------------------------------------------------------------
-- Suivi : la cible change quand le joueur se déplace ou qu'un objectif se termine
-- ---------------------------------------------------------------------------

if CreateFrame and C_Timer and C_Timer.NewTicker then
    local dernier
    C_Timer.NewTicker(2, function()
        if not (PK.db and PK.GetTarget and PK.UpdateArrowTarget) then return end
        local t = PK:GetTarget()
        if not (t and t.candidats) then dernier = nil return end
        S.Oublier()
        local s = S.Cible(t.etape, t.quetes, t.ancre, t.filtre)
        if s ~= dernier then
            dernier = s
            if s ~= t.secteur then PK:UpdateArrowTarget() end
        end
    end)
    local f = CreateFrame("Frame")
    f:RegisterEvent("QUEST_LOG_UPDATE")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_LOGIN" then
            -- Questie applique ses corrections après son démarrage : sa première lecture est refaite
            C_Timer.After(20, function() S.Reinitialiser(); if PK.UpdateArrowTarget and PK.db then PK:UpdateArrowTarget() end end)
            return
        end
        S.Oublier()
    end)
end

if PK.OnInit then
    PK:OnInit(function()
        if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(2, function() pcall(S.SurveillerVides) end) end
    end)
end
