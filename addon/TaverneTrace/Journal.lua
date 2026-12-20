-- TaverneTrace - journal complet de la partie
-- Pendant l'enregistrement, tout ce qui se passe est noté, avec l'heure, la position et les numéros du jeu :
-- quêtes prises et rendues (numéro de quête, numéro du PNJ, récompense choisie, expérience, argent), chaque objectif
-- qui avance (monstre tué, objet ramassé, objet du décor utilisé, avec la source), chaque objet ramassé (numéro,
-- quantité, qualité, objet de quête, créature ou coffre d'où il vient), monstres ciblés et vaincus (numéro, niveau,
-- élite ou rare), discussions, marchands (achats), maîtres, banque, courrier, maîtres de vol (trajets connus),
-- vols (nœuds de départ et d'arrivée, prix, durée prévue et réelle), nouveaux trajets découverts, morts, zones,
-- réputation, objets utilisés.
--
-- Chaque objectif terminé devient aussi une étape de la route : « Tuer 10 × Vermine kobold » ou « Récolter
-- 6 × Patte de loup » (champ obj = rang de l'objectif dans le journal de quêtes, kill = numéros des monstres,
-- loot = numéro de l'objet, from = d'où il vient), placée au centre du secteur où il a avancé.
--
-- L'addon de guide RXPGuides, s'il est chargé, est lu en jeu, sans rien recopier dans l'addon :
-- durée prévue des vols entre deux nœuds (FPDB), objets à utiliser pour faire, prendre ou rendre une quête.
--
-- Pas de journal de combat : sur WoW Forever, s'y inscrire bloque l'addon (réservé à l'interface de Blizzard).
-- Les victoires se lisent sur la cible morte et dans les gains d'expérience.
--
-- /trace journal : texte du journal (format TTJ1) à copier pour le site ; /trace journal off | on.

local ADDON, TT = ...

local MAX_ENTREES = 30000

-- ---------------------------------------------------------------------------
-- Outils
-- ---------------------------------------------------------------------------

local function now() return GetTime and GetTime() or 0 end

-- « Creature-0-1-2-3-12118-000… » → genre, numéro (« Creature », 12118) ; GameObject, Player, Item…
local function Guid(guid)
    if type(guid) ~= "string" then return nil end
    local genre, _, _, _, _, id = strsplit("-", guid)
    return genre, tonumber(id)
end

-- clé de source : numéro de créature, ou « g » + numéro d'objet du décor
local function CleSource(guid)
    local genre, id = Guid(guid)
    if not id then return nil end
    if genre == "Creature" or genre == "Vehicle" then return id end
    if genre == "GameObject" then return "g" .. id end
    return nil
end

local function NumeroObjet(lien)
    return lien and tonumber(tostring(lien):match("item:(%d+)")) or nil
end

local function Position()
    if TT.Position then return TT.Position("player") end
end

-- noms des unités croisées : GUID → { nom, niveau, classement }
local vus, nbVus = {}, 0
local function Retenir(unite)
    if not (UnitExists and UnitExists(unite)) or (UnitIsPlayer and UnitIsPlayer(unite)) then return nil end
    local guid = UnitGUID(unite)
    if not guid then return nil end
    local u = vus[guid]
    if not u then
        nbVus = nbVus + 1
        if nbVus > 2000 then vus, nbVus = {}, 1 end
        u = {}
        vus[guid] = u
    end
    u.nom = UnitName(unite) or u.nom
    u.niveau = UnitLevel and UnitLevel(unite) or u.niveau
    u.classe = UnitClassification and UnitClassification(unite) or u.classe
    return guid, u
end

-- objectif sans son compteur : « Vermine kobold tuée : 4/10 » → « Vermine kobold tuée »
local function SansCompteur(texte)
    local t = tostring(texte or "")
    t = t:gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", ""):gsub("^%s*%d+%s*/%s*%d+%s*", "")
    return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Addon de guide en jeu (table exposée par RXPGuides)
local function RXP()
    local r = rawget(_G, "RXP")
    if type(r) == "table" and r.game then return r end
end

local function Actif()
    return TT.recording and TT.rec and TT.db and TT.db.journal ~= false
end

-- ---------------------------------------------------------------------------
-- Entrées du journal
-- ---------------------------------------------------------------------------

--- Ajoute une entrée : genre, champs. Heure (secondes depuis le début de la route), carte et position en plus.
function TT:Noter(genre, champs)
    if not Actif() then return end
    local rec = self.rec
    rec.journal = rec.journal or {}
    if #rec.journal >= MAX_ENTREES then return end
    local e = champs or {}
    e.e = genre
    e.t = (time and time() or 0) - (rec.startedAt or 0)
    if genre == "prendre" and e.q then
        rec.prises = rec.prises or {}
        rec.prises[e.q] = time and time() or 0
    end
    if e.m == nil then
        local map, x, y = Position()
        if map then e.m, e.x, e.y = map, x, y end
    end
    rec.journal[#rec.journal + 1] = e
    rec.updated = time and time() or rec.updated
    TT.db.current = rec
    return e
end

-- ce qui vient de se passer, pour savoir ce qui a fait avancer un objectif
local recent = { butin = nil, victoire = nil, interaction = nil, objetUtilise = nil, discussion = nil }

-- ---------------------------------------------------------------------------
-- Lieux : où se trouvent les PNJ et les objets de quête (pour placer la flèche au bon endroit)
-- ---------------------------------------------------------------------------
-- Le jeu ne donne pas la position d'un PNJ ni d'un objet du décor. On prend celle du joueur au moment où il est à
-- portée : en parlant au PNJ (quête, discussion, marchand, maître…), en fouillant un corps (là où le monstre est
-- tombé), en ouvrant un coffre ou en cueillant une plante. Quelques mètres d'écart au plus. Les relevés d'un même
-- PNJ ou objet proches l'un de l'autre se fondent (moyenne), les endroits distincts restent séparés.
-- Gardé entre les routes : TaverneTraceDB.lieux.p[numéro de PNJ], .o[numéro d'objet du décor].

local FUSION = 1.5   -- % de carte : deux relevés plus proches sont le même endroit
local MAX_LIEUX = 16

function TT:NoterLieu(genre, id, nom, poids)
    if not (id and self.db) then return end
    local map, x, y = Position()
    if not map then return end
    self.db.lieux = self.db.lieux or { p = {}, o = {} }
    local l = self.db.lieux[genre]
    if not l then l = {}; self.db.lieux[genre] = l end
    local e = l[id]
    if not e then e = { pts = {} }; l[id] = e end
    e.nom = nom or e.nom
    poids = poids or 1
    for _, p in ipairs(e.pts) do
        if p[1] == map and math.abs(p[2] - x) <= FUSION and math.abs(p[3] - y) <= FUSION then
            local n = p[4] + poids
            p[2] = math.floor((p[2] * p[4] + x * poids) / n * 10 + 0.5) / 10
            p[3] = math.floor((p[3] * p[4] + y * poids) / n * 10 + 0.5) / 10
            p[4] = n
            return p
        end
    end
    if #e.pts >= MAX_LIEUX then
        table.sort(e.pts, function(a, b) return a[4] > b[4] end)
        table.remove(e.pts)
    end
    local p = { map, x, y, poids }
    e.pts[#e.pts + 1] = p
    return p
end

--- Endroit le plus sûr d'un PNJ (genre « p ») ou d'un objet du décor (« o ») : carte, x, y ; sur la carte donnée
--- de préférence.
function TT:LieuDe(genre, id, carte)
    local e = id and self.db and self.db.lieux and self.db.lieux[genre] and self.db.lieux[genre][id]
    if not e then return nil end
    local best
    for _, p in ipairs(e.pts) do
        if (not carte or p[1] == carte) and (not best or p[4] > best[4]) then best = p end
    end
    best = best or e.pts[1]
    if best then return best[1], best[2], best[3] end
end

-- ---------------------------------------------------------------------------
-- Butin : chaque emplacement pris est noté, avec sa source
-- ---------------------------------------------------------------------------

local fenetre = {}   -- [emplacement] = objet vu à l'ouverture

local function OuvrirButin()
    fenetre = {}
    local n = GetNumLootItems and GetNumLootItems() or 0
    local lot = { t = now(), objets = {} }
    -- le joueur est penché sur le corps ou le coffre : c'est l'endroit exact du monstre tombé ou de l'objet
    if Actif() and GetLootSourceInfo then
        local faits = {}
        for slot = 1, n do
            local brut = { GetLootSourceInfo(slot) }
            for i = 1, #brut, 2 do
                local guid = brut[i]
                if type(guid) == "string" and not faits[guid] then
                    faits[guid] = true
                    local genre, id = Guid(guid)
                    if genre == "GameObject" then
                        TT:NoterLieu("o", id, recent.interaction and now() - recent.interaction.t < 5 and recent.interaction.nom or nil, 2)
                    elseif genre == "Creature" or genre == "Vehicle" then
                        TT:NoterLieu("p", id, vus[guid] and vus[guid].nom, 2)
                    end
                end
            end
        end
    end
    for slot = 1, n do
        local lien = GetLootSlotLink and GetLootSlotLink(slot)
        local _, nom, quantite, _, qualite, _, deQuete, quete = GetLootSlotInfo(slot)
        local sources = {}
        if GetLootSourceInfo then
            local brut = { GetLootSourceInfo(slot) }
            for i = 1, #brut, 2 do
                local guid = brut[i]
                local cle = type(guid) == "string" and CleSource(guid)
                if cle then sources[#sources + 1] = { cle = cle, nom = vus[guid] and vus[guid].nom, n = brut[i + 1] } end
            end
        end
        local o = { id = NumeroObjet(lien), nom = nom, n = tonumber(quantite) or 1, q = tonumber(qualite),
            quete = deQuete and true or nil, qid = tonumber(quete), sources = sources }
        fenetre[slot] = o
        lot.objets[#lot.objets + 1] = o
    end
    recent.butin = lot
end

local function PrendreButin(slot)
    local o = fenetre[slot]
    if not o then return end
    fenetre[slot] = nil
    local src = o.sources[1]
    if o.id then
        TT:Noter("butin", { id = o.id, nom = o.nom, n = o.n, q = o.q, quete = o.quete, qid = o.qid,
            src = src and src.cle, srcnom = src and src.nom, nsrc = #o.sources > 1 and #o.sources or nil })
    elseif o.nom then
        TT:Noter("argent", { nom = o.nom, src = src and src.cle })
    end
    recent.butin = recent.butin or { t = now(), objets = {} }
    recent.butin.t = now()
end

-- ---------------------------------------------------------------------------
-- Cibles et victoires (sans journal de combat)
-- ---------------------------------------------------------------------------

local cibles, victoires = {}, {}

local function Cibler()
    local guid, u = Retenir("target")
    if not guid then return end
    local genre, id = Guid(guid)
    if genre ~= "Creature" and genre ~= "Vehicle" then return end
    if not cibles[guid] then
        cibles[guid] = true
        TT:Noter("cible", { pnj = id, nom = u.nom, niv = u.niveau, cl = u.classe ~= "normal" and u.classe or nil,
            hostile = UnitCanAttack and UnitCanAttack("player", "target") or nil })
    end
end

local function Victoire(guid, u, via)
    if not guid or victoires[guid] then return end
    victoires[guid] = true
    local _, id = Guid(guid)
    recent.victoire = { t = now(), pnj = id, nom = u and u.nom, guid = guid }
    TT:NoterLieu("p", id, u and u.nom, 1)
    TT:Noter("victoire", { pnj = id, nom = u and u.nom, niv = u and u.niveau, cl = u and u.classe ~= "normal" and u.classe or nil, via = via })
end

local function SanteCible()
    if not (UnitExists("target") and UnitIsDead and UnitIsDead("target")) then return end
    if UnitIsPlayer("target") then return end
    -- monstre pris par un autre joueur : pas une victoire du joueur
    if UnitIsTapDenied and UnitIsTapDenied("target") then return end
    local guid, u = Retenir("target")
    if guid then Victoire(guid, u, "cible") end
end

-- « Vermine kobold meurt, vous gagnez 45 points d'expérience. » : victoire confirmée, même sans la cible
local function GainXP(message)
    local xp = tonumber(tostring(message or ""):match("(%d+)"))
    local nom
    for guid, u in pairs(vus) do
        if u.nom and tostring(message):find(u.nom, 1, true) then
            nom = u.nom
            if not victoires[guid] then Victoire(guid, u, "xp") end
            break
        end
    end
    TT:Noter("xp", { n = xp, nom = nom, texte = message })
end

-- ---------------------------------------------------------------------------
-- Objectifs : ce qui les a fait avancer, et une étape quand ils sont finis
-- ---------------------------------------------------------------------------

local function ObjetDuButin(nom, qid)
    local lot = recent.butin
    if not lot or now() - lot.t > 6 then return nil end
    local n = tostring(nom or ""):lower()
    for _, o in ipairs(lot.objets) do
        if o.id and ((o.qid and o.qid == qid) or (o.nom and n ~= "" and n:find(tostring(o.nom):lower(), 1, true))) then return o end
    end
    for _, o in ipairs(lot.objets) do if o.id and o.quete then return o end end
end

local function Ajouter(t, cle, n)
    if cle == nil then return end
    t[cle] = (t[cle] or 0) + (n or 1)
end

local function Tries(t)
    local l = {}
    for k in pairs(t or {}) do l[#l + 1] = k end
    table.sort(l, function(a, b) return (t[a] or 0) > (t[b] or 0) end)
    return #l > 0 and l or nil
end

local function SecteurDe(points)
    if not points or #points == 0 then return nil end
    local parCarte = {}
    for _, p in ipairs(points) do parCarte[p[1]] = (parCarte[p[1]] or 0) + 1 end
    local carte, nb = nil, 0
    for m, k in pairs(parCarte) do if k > nb then carte, nb = m, k end end
    local sx, sy, k = 0, 0, 0
    for _, p in ipairs(points) do if p[1] == carte then sx, sy, k = sx + p[2], sy + p[3], k + 1 end end
    return carte, math.floor(sx / k * 10 + 0.5) / 10, math.floor(sy / k * 10 + 0.5) / 10
end

--- Un objectif a avancé (appelé par le suivi du journal de quêtes) : qid, rang, objectif actuel, objectif avant.
function TT:ObjectifAvance(qid, rang, o, avant)
    if not Actif() then return end
    local rec = self.rec
    rec.objectifs = rec.objectifs or {}
    rec.objectifs[qid] = rec.objectifs[qid] or {}
    local suivi = rec.objectifs[qid][rang]
    if not suivi then
        suivi = { genre = o.type, nom = SansCompteur(o.text), cibles = {}, objets = {}, sources = {}, points = {} }
        rec.objectifs[qid][rang] = suivi
    end
    local delta = math.max(1, (o.numFulfilled or 0) - (avant and avant.numFulfilled or 0))
    local champs = { q = qid, o = rang, genre = o.type, nom = suivi.nom, n = o.numFulfilled, sur = o.numRequired }
    if o.type == "monster" then
        local v = recent.victoire
        if v and now() - v.t <= 6 then
            Ajouter(suivi.cibles, v.pnj, delta)
            champs.pnj, champs.pnjnom = v.pnj, v.nom
            suivi.nomsCibles = suivi.nomsCibles or {}
            Ajouter(suivi.nomsCibles, v.nom, delta)
            local l = Tries(suivi.nomsCibles)
            suivi.nomCible = l and l[1]
        end
    elseif o.type == "item" then
        local obj = ObjetDuButin(suivi.nom, qid)
        if obj then
            Ajouter(suivi.objets, obj.id, delta)
            local src = obj.sources[1]
            if src then Ajouter(suivi.sources, src.cle, delta); champs.src, champs.srcnom = src.cle, src.nom end
            champs.objet, champs.objetnom = obj.id, obj.nom
        end
    elseif o.type == "object" then
        local i = recent.interaction
        if i and now() - i.t <= 8 then
            Ajouter(suivi.sources, i.cle or i.nom, delta)
            champs.src, champs.srcnom = i.cle, i.nom
        end
    end
    local u = recent.objetUtilise
    if u and now() - u.t <= 8 then champs.utilise = u.id; suivi.utilise = u.id end
    -- ce que le joueur a fait : tuer, tuer et ramasser, ramasser, cliquer, parler, utiliser un objet, explorer
    local d = recent.discussion
    local parle = d and now() - d.t <= 10
    local action
    if o.type == "monster" then
        action = "tuer"
    elseif o.type == "item" then
        if type(champs.src) == "number" then action = "tuer-ramasser"
        elseif champs.src then action = "ramasser"
        elseif parle then action = "parler"
        elseif champs.utilise then action = "utiliser"
        else action = "ramasser" end
    elseif o.type == "object" then
        action = "cliquer"
    elseif parle then
        action = "parler"
    elseif champs.utilise then
        action = "utiliser"
    else
        action = "explorer"
    end
    if action == "parler" then
        champs.pnj, champs.pnjnom = d.pnj, d.nom
        suivi.parle = { pnj = d.pnj, nom = d.nom }
    end
    champs.action = action
    suivi.actions = suivi.actions or {}
    Ajouter(suivi.actions, action, delta)
    if action == "tuer-ramasser" and champs.srcnom then
        suivi.nomsSources = suivi.nomsSources or {}
        Ajouter(suivi.nomsSources, champs.srcnom, delta)
    end
    -- arrivée sur l'objectif : première avancée, et temps depuis la prise de la quête
    if not suivi.debut then
        suivi.debut = true
        suivi.debutT = time and time() or nil -- heure absolue : sert à repérer un objectif fait en fond (TT.FondDepuis)
        local prise = rec.prises and rec.prises[qid]
        self:Noter("debut-objectif", { q = qid, o = rang, action = action, nom = suivi.nom,
            depuis = prise and ((time and time() or 0) - prise) or nil })
    end
    local map, x, y = Position()
    if map then
        suivi.points[#suivi.points + 1] = { map, x, y }
        if #suivi.points > 60 then table.remove(suivi.points, 1) end
    end
    self:Noter("objectif", champs)
    if o.finished and not (avant and avant.finished) then self:EtapeObjectif(qid, rang) end
end

--- Regroupe des positions { carte, x, y } en endroits distincts (moins de 3 % de carte : même endroit), du plus
--- fréquenté au moins fréquenté, 8 au plus : { { carte, x, y }, … }.
function TT.Endroits(points)
    local groupes = {}
    for _, p in ipairs(points or {}) do
        local g
        for _, q in ipairs(groupes) do
            if q.map == p[1] and math.abs(q.x - p[2]) <= 3 and math.abs(q.y - p[3]) <= 3 then g = q break end
        end
        if g then
            g.x = (g.x * g.n + p[2]) / (g.n + 1); g.y = (g.y * g.n + p[3]) / (g.n + 1); g.n = g.n + 1
        else
            groupes[#groupes + 1] = { map = p[1], x = p[2], y = p[3], n = 1 }
        end
    end
    table.sort(groupes, function(a, b) return a.n > b.n end)
    local out = {}
    for i = 1, math.min(8, #groupes) do
        local g = groupes[i]
        out[i] = { g.map, math.floor(g.x * 10 + 0.5) / 10, math.floor(g.y * 10 + 0.5) / 10 }
    end
    return #out > 0 and out or nil
end

local VERBE = { monster = "Tuer", item = "Récolter", object = "Utiliser", event = "Faire" }
local VERBE_ACTION = { ["tuer"] = "Tuer", ["tuer-ramasser"] = "Tuer et ramasser", ["ramasser"] = "Ramasser",
    ["cliquer"] = "Cliquer sur", ["parler"] = "Parler à", ["utiliser"] = "Utiliser", ["explorer"] = "Explorer" }

--- Étape de la route pour un objectif terminé (tuer la cible ou récolter l'objet de quête).
function TT:EtapeObjectif(qid, rang)
    local s = self.rec.objectifs and self.rec.objectifs[qid] and self.rec.objectifs[qid][rang]
    if not s then return end
    local o = (C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(qid) or {})[rang] or {}
    local map, x, y = SecteurDe(s.points)
    if not map then map, x, y = Position() end
    local verbe = VERBE[s.genre] or "Faire"
    local nom = s.nom
    if s.genre == "monster" then
        -- « Vermine kobold tuée » → « Vermine kobold » (ou le nom du monstre le plus souvent vaincu)
        nom = s.nomCible or nom:gsub("%s+[Tt]u[ée]+e?s?$", ""):gsub("%s+slain$", ""):gsub("%s+killed$", "")
    end
    s.nom = nom
    local actions = Tries(s.actions)
    local action = actions and actions[1]
    verbe = action and VERBE_ACTION[action] or verbe
    local nombre = (o.numRequired or 0) > 1 and o.numRequired or nil
    local texte
    if action == "parler" and s.parle and s.parle.nom then
        texte = ("Parler à %s (%s)"):format(s.parle.nom, s.nom)
    elseif action == "utiliser" then
        local objet = s.utilise and GetItemInfo and GetItemInfo(s.utilise)
        texte = ("Utiliser %s : %s"):format(objet or "l'objet de quête", s.nom)
    elseif nombre then
        texte = ("%s %d × %s"):format(verbe, nombre, s.nom)
    else
        texte = verbe .. " : " .. s.nom
    end
    if action == "tuer-ramasser" then
        local sur = Tries(s.nomsSources)
        if sur then texte = texte .. " (sur " .. sur[1] .. ")" end
    end
    local step = { complete = { qid }, obj = rang, action = action, map = map, at = map and { x, y } or nil, text = texte }
    -- endroits exacts (corps fouillés, objets ramassés ou cliqués, monstres tombés) : la flèche de TaverneRoutes
    -- mène au plus proche
    step.spots = TT.Endroits(s.points)
    if action == "parler" and s.parle then step.talk = s.parle.pnj end
    if s.genre == "monster" then step.kill = Tries(s.cibles) end
    if s.genre == "item" then
        local objets = Tries(s.objets)
        step.loot = objets and objets[1]
    end
    step.from = Tries(s.sources)
    local rxp = RXP()
    step.use = s.utilise or (rxp and rxp.questCompleteItems and rxp.questCompleteItems[qid]) or nil
    local name = TT.QuestName and TT.QuestName(qid)
    if name then self.rec.quests[qid] = name end
    self.rec.objSteps = self.rec.objSteps or {}
    self.rec.objSteps[qid] = true
    -- objectif commencé il y a plusieurs étapes, pendant que la route faisait d'autres quêtes : étape de fond (1.11.0)
    step.fondDepuis = TT.FondDepuis(self.rec.steps, qid, s.debutT, time and time() or nil)
    if TT.AddStep then TT.AddStep(step) end
end

-- ---------------------------------------------------------------------------
-- Étapes de fond (1.11.0) : un objectif qui a avancé pendant que la route faisait d'autres quêtes (ramasser des
-- plumes en tuant les harpies d'une autre quête, finir le décompte en passant). TaverneRoutes l'affiche « En fond »
-- dès que l'étape en cours a été jouée après son début, la flèche restant sur l'étape en cours.
-- ---------------------------------------------------------------------------

TT.FOND_MIN_ETAPES = 2          -- étapes d'autres quêtes faites entre le début et la fin de l'objectif
TT.FOND_FENETRE = 4 * 3600      -- début cherché dans les 4 heures avant la fin (séance de jeu)

-- quêtes faites ou rendues à une étape (prendre une quête au même village ne compte pas : ce n'est pas « autre chose »)
local function QuetesDe(st)
    local qs = {}
    for _, champ in ipairs({ "complete", "turnin" }) do
        local v = st[champ]
        if type(v) == "table" then for _, q in ipairs(v) do qs[#qs + 1] = q end
        elseif v then qs[#qs + 1] = v end
    end
    return qs
end

--- Fonction pure. `F` (heure absolue du début de l'objectif) si au moins TT.FOND_MIN_ETAPES étapes faites ou rendues
--- d'autres quêtes, vues par TaverneTrace (pas la fenêtre du guide suivi), ont été faites strictement entre `F` et `T` ; sinon nil.
function TT.FondDepuis(steps, q, F, T)
    if type(F) ~= "number" or type(T) ~= "number" or T <= F then return nil end
    local n = 0
    for _, st in ipairs(steps or {}) do
        local t = st.t
        if type(t) == "number" and t > F and t < T and st.source ~= "rxp" then
            local qs, autre = QuetesDe(st), false
            for _, x in ipairs(qs) do
                if x == q then autre = false break end
                autre = true
            end
            if autre then
                n = n + 1
                if n >= TT.FOND_MIN_ETAPES then return F end
            end
        end
    end
    return nil
end

--- Fonction pure. Débuts des objectifs dans des journaux { { debut = heure, entrees = { … } }, … } : pour chaque
--- quête et chaque objectif, la première avancée de chaque journal, en heure absolue, triées.
function TT.DebutsObjectifs(journaux)
    local idx = {}
    for _, j in ipairs(journaux or {}) do
        local debut = tonumber(j.debut)
        if debut then
            local vus = {}
            for _, e in ipairs(j.entrees or {}) do
                if (e.e == "debut-objectif" or e.e == "objectif") and e.q and e.o and tonumber(e.t) then
                    local cle = e.q .. ":" .. e.o
                    if not vus[cle] then
                        vus[cle] = true
                        idx[e.q] = idx[e.q] or {}
                        idx[e.q][e.o] = idx[e.q][e.o] or {}
                        table.insert(idx[e.q][e.o], debut + e.t)
                    end
                end
            end
        end
    end
    for _, parQ in pairs(idx) do for _, l in pairs(parQ) do table.sort(l) end end
    return idx
end

--- Fonction pure. Marque `fondDepuis` sur les étapes d'objectif d'une route déjà enregistrée, d'après les débuts relevés
--- (TT.DebutsObjectifs) : le dernier début de l'objectif dans les 4 heures avant l'étape. Rend le nombre d'étapes marquées.
function TT.MarquerFond(steps, idx)
    local n = 0
    for _, st in ipairs(steps or {}) do
        local q = type(st.complete) == "table" and st.complete[1] or st.complete
        if q and st.obj and type(st.t) == "number" and not st.fondDepuis and st.source ~= "rxp" then
            local l = idx[q] and idx[q][st.obj]
            local F
            for _, d in ipairs(l or {}) do
                if d <= st.t and d >= st.t - TT.FOND_FENETRE then F = d end
            end
            st.fondDepuis = TT.FondDepuis(steps, q, F, st.t)
            if st.fondDepuis then n = n + 1 end
        end
    end
    return n
end

--- Journaux d'une séance (pas ceux des routes rassemblées, dont les heures viennent de séances différentes), route
--- sauvegardée, archive ou séance en cours.
function TT:JournauxSeances()
    local out = {}
    local function ajouter(id, j)
        if type(j) == "table" and type(j.entrees) == "table" and not tostring(id):find("%-r%d+$") then out[#out + 1] = j end
    end
    for id, j in pairs(self.db.journaux or {}) do ajouter(id, j) end
    for _, a in pairs(self.db.archives or {}) do
        for id, j in pairs(type(a) == "table" and a.journaux or {}) do ajouter(id, j) end
    end
    local rec = self.db.current
    if rec and rec.journal then out[#out + 1] = { debut = rec.startedAt, entrees = rec.journal, race = rec.race, classe = rec.classe } end
    return out
end

-- ---------------------------------------------------------------------------
-- Niveau précis et paliers d'expérience (1.11.0)
-- Chaque étape garde le niveau du personnage à ce moment, avec la part de la barre d'expérience (`nv` : 12.53 pour le
-- niveau 12 à 53 %) : TaverneRoutes compare au joueur et dit son avance ou son retard. Une suite de monstres tués sans
-- rapport avec une quête, au même endroit, devient une étape d'expérience (`xp` : niveau à atteindre ici).
-- ---------------------------------------------------------------------------

-- Expérience de chaque niveau : table de Classic, retrouvée dans les relevés de Forever (décembre 2026, niveaux 2 à 18)
TT.XP_NIVEAU = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000,
    17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, 50800, 54500, 58600,
    62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500, 123200, 129100, 135100,
    141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800 }

TT.FARM_MIN_MONSTRES = 8      -- monstres tués à la suite, hors quête
TT.FARM_MIN_PART = 0.2        -- part de la barre du niveau gagnée ainsi
TT.FARM_MIN_DUREE = 90        -- secondes
TT.FARM_RAYON = 8             -- % de la carte autour du premier monstre
TT.FARM_PAUSE = 150           -- secondes sans monstre : la suite s'arrête
TT.FARM_LIEN = 20             -- secondes : un monstre qui fait avancer une quête dans ce délai n'est pas du farm

local function Arrondi2(v) return math.floor(v * 100 + 0.5) / 100 end

--- Niveau du personnage avec la part de la barre d'expérience : 12.53.
function TT.NiveauPrecis()
    local n = UnitLevel and UnitLevel("player") or 1
    local xp = UnitXP and UnitXP("player")
    local max = UnitXPMax and UnitXPMax("player")
    if type(xp) == "number" and type(max) == "number" and max > 0 then
        return math.floor((n + math.min(0.99, xp / max)) * 100) / 100
    end
    return n
end

--- Fonction pure. Niveaux d'un journal de séance { debut, entrees } : liste triée { { heure, nv } }, d'après les
--- passages de niveau et l'expérience gagnée ; nil sans passage de niveau (niveau de départ inconnu).
function TT.NiveauxJournal(j)
    local debut, entrees = tonumber(j and j.debut), j and j.entrees
    if not (debut and type(entrees) == "table") then return nil end
    local i0
    for i, e in ipairs(entrees) do if e.e == "niveau" and tonumber(e.n) then i0 = i break end end
    if not i0 then return nil end
    local lvl = entrees[i0].n - 1
    local avant = 0
    for i = 1, i0 - 1 do local e = entrees[i] if e.e == "xp" and tonumber(e.n) then avant = avant + e.n end end
    local acc = math.max(0, (TT.XP_NIVEAU[lvl] or 0) - avant)
    local out = {}
    local function nv() local m = TT.XP_NIVEAU[lvl] return m and (lvl + math.min(0.99, acc / m)) or lvl end
    for _, e in ipairs(entrees) do
        if tonumber(e.t) then
            if e.e == "xp" and tonumber(e.n) then
                acc = acc + e.n
                out[#out + 1] = { debut + e.t, Arrondi2(nv()) }
            elseif e.e == "niveau" and tonumber(e.n) then
                acc = math.max(0, acc - (TT.XP_NIVEAU[e.n - 1] or acc))
                lvl = e.n
                out[#out + 1] = { debut + e.t, Arrondi2(nv()) }
            end
        end
    end
    return out
end

--- Niveau précis à une heure, d'après une liste { { heure, nv } } (le dernier point avant l'heure).
function TT.NiveauA(points, t)
    local v
    for _, p in ipairs(points or {}) do
        if p[1] <= t then v = p[2] else break end
    end
    return v
end

local QUETE = { prendre = true, rendre = true, ["quete-rendre"] = true, objectif = true, vol = true, mort = true }

--- Fonction pure. Suites de monstres tués hors quête dans un journal de séance (voir les seuils TT.FARM_…) :
--- { { debut, t (heure de fin), xp, monstres, map, x, y, noms = { … }, nv } }, en heures absolues. `niveaux` : liste de
--- TT.NiveauxJournal (facultative : sans elle, la part de barre est estimée sur le niveau `niveau`).
function TT.Farms(j, niveaux, niveau)
    local debut, entrees = tonumber(j and j.debut), j and j.entrees
    if not (debut and type(entrees) == "table") then return {} end
    -- monstres qui ont fait avancer une quête (objectif ou butin de quête) peu après leur mort
    local lies = {}
    for i, e in ipairs(entrees) do
        if e.e == "xp" and e.nom and tonumber(e.t) then
            for k = i + 1, #entrees do
                local f = entrees[k]
                if not tonumber(f.t) or f.t - e.t > TT.FARM_LIEN then break end
                if (f.e == "objectif" and (f.pnjnom == e.nom or f.srcnom == e.nom))
                    or (f.e == "butin" and f.quete and f.srcnom == e.nom) then lies[i] = true break end
            end
        end
    end
    local farms, run = {}, nil
    local function fermer()
        if run and run.monstres >= TT.FARM_MIN_MONSTRES and run.fin - run.debut >= TT.FARM_MIN_DUREE then
            local lvl = niveaux and TT.NiveauA(niveaux, debut + run.debut)
            lvl = math.floor(lvl or niveau or 1)
            local max = TT.XP_NIVEAU[lvl]
            if max and run.xp >= TT.FARM_MIN_PART * max then
                local noms = {}
                for nom, n in pairs(run.noms) do noms[#noms + 1] = { nom, n } end
                table.sort(noms, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
                local liste = {}
                for i = 1, math.min(3, #noms) do liste[i] = noms[i][1] end
                local nv = niveaux and TT.NiveauA(niveaux, debut + run.fin)
                farms[#farms + 1] = { debut = debut + run.debut, t = debut + run.fin, xp = run.xp, monstres = run.monstres,
                    map = run.map, x = Arrondi2(run.sx / run.monstres), y = Arrondi2(run.sy / run.monstres), noms = liste, nv = nv }
            end
        end
        run = nil
    end
    for i, e in ipairs(entrees) do
        local t = tonumber(e.t)
        if t then
            if run and t - run.fin > TT.FARM_PAUSE then fermer() end
            if QUETE[e.e] then
                fermer()
            elseif e.e == "xp" and e.nom and not lies[i] and tonumber(e.n) and e.m and e.x then
                if run and (e.m ~= run.map or math.abs(e.x - run.x0) > TT.FARM_RAYON or math.abs(e.y - run.y0) > TT.FARM_RAYON) then
                    fermer()
                end
                if not run then run = { debut = t, fin = t, xp = 0, monstres = 0, map = e.m, x0 = e.x, y0 = e.y, sx = 0, sy = 0, noms = {} } end
                run.fin, run.xp, run.monstres = t, run.xp + e.n, run.monstres + 1
                run.sx, run.sy = run.sx + e.x, run.sy + e.y
                run.noms[e.nom] = (run.noms[e.nom] or 0) + 1
            end
        end
    end
    fermer()
    return farms
end

--- Étape d'expérience tirée d'une suite de monstres (TT.Farms) : niveau à atteindre ici, arrondi au dixième en dessous.
function TT.EtapeFarm(f, niveau)
    local nv = f.nv or niveau or 1
    local cible = math.floor(nv * 10) / 10
    local txt = (cible == math.floor(cible)) and tostring(math.floor(cible)) or (("%.1f"):format(cible):gsub("%.", ","))
    local qui = (f.noms and #f.noms > 0) and (" en tuant : " .. table.concat(f.noms, ", ")) or ""
    return { xp = cible, nv = Arrondi2(nv), map = f.map, at = { f.x, f.y }, t = f.t,
        farm = { monstres = f.monstres, gain = f.xp, noms = f.noms },
        text = ("Monte au niveau %s ici%s (%d monstres)"):format(txt, qui, f.monstres) }
end

--- Pendant l'enregistrement : une suite de monstres finie depuis la dernière étape devient une étape d'expérience, placée
--- avant l'étape qui arrive (appelé par addStep, et à l'arrêt).
function TT:FarmAvant()
    local rec = self.rec
    if not (rec and rec.journal and rec.startedAt) then return end
    local depuis = rec.farmVu or rec.startedAt
    for i = #rec.steps, 1, -1 do
        local st = rec.steps[i]
        if st.source ~= "rxp" and type(st.t) == "number" then depuis = math.max(depuis, st.t) break end
    end
    local tail = {}
    for k = #rec.journal, 1, -1 do
        local e = rec.journal[k]
        if not tonumber(e.t) or rec.startedAt + e.t < depuis then break end
        table.insert(tail, 1, e)
    end
    if #tail == 0 then return end
    local niveau = UnitLevel and UnitLevel("player") or 1
    for _, f in ipairs(TT.Farms({ debut = rec.startedAt, entrees = tail }, nil, niveau)) do
        f.nv = f.nv or TT.NiveauPrecis()
        local st = TT.EtapeFarm(f, niveau)
        rec.steps[#rec.steps + 1] = st
        rec.farmVu = f.t
        if self.db.messages ~= false then self:Print(("%d. %s"):format(#rec.steps, st.text)) end
    end
end

--- Fonction pure. Niveau précis des étapes d'une route d'après des journaux de séance (TT.NiveauxJournal), et étapes
--- d'expérience insérées à leur heure pour les suites de monstres (`farms`, déjà calculées). Rend nv, insérées.
function TT.CompleterRoute(steps, seances, farms)
    local nNv, nFarm = 0, 0
    for _, st in ipairs(steps) do
        if st.nv == nil and type(st.t) == "number" then
            for _, se in ipairs(seances) do
                if st.t >= se.debut and st.t <= se.fin + 60 then
                    st.nv = TT.NiveauA(se.points, st.t)
                    if st.nv then nNv = nNv + 1 end
                    break
                end
            end
        end
    end
    local tmin, tmax
    for _, st in ipairs(steps) do
        if type(st.t) == "number" and st.source ~= "rxp" then
            tmin = math.min(tmin or st.t, st.t); tmax = math.max(tmax or st.t, st.t)
        end
        if st.xp then return nNv, 0 end -- déjà complétée
    end
    if not tmin then return nNv, 0 end
    for _, f in ipairs(farms or {}) do
        if f.t >= tmin and f.t <= tmax then
            local pos = #steps + 1
            for i, st in ipairs(steps) do
                if type(st.t) == "number" and st.source ~= "rxp" and st.t > f.t then pos = i break end
            end
            table.insert(steps, pos, TT.EtapeFarm(f))
            nFarm = nFarm + 1
        end
    end
    return nNv, nFarm
end

--- Une fois : niveau précis et étapes d'expérience des routes déjà enregistrées (routes, archives).
function TT:CompleterRoutes()
    local parPerso = {}
    for _, j in ipairs(self:JournauxSeances()) do
        local pts = TT.NiveauxJournal(j)
        local cle = tostring(j.race) .. "|" .. tostring(j.classe)
        parPerso[cle] = parPerso[cle] or { seances = {}, farms = {} }
        local e = j.entrees
        local fin = (j.debut or 0) + ((e[#e] and tonumber(e[#e].t)) or 0)
        if pts then
            table.insert(parPerso[cle].seances, { debut = j.debut, fin = fin, points = pts })
            for _, f in ipairs(TT.Farms(j, pts)) do table.insert(parPerso[cle].farms, f) end
        end
    end
    local nNv, nFarm = 0, 0
    local function marcher(t, prof)
        if type(t) ~= "table" or prof > 3 then return end
        if type(t.steps) == "table" then
            local p = parPerso[tostring(t.race) .. "|" .. tostring(t.classe)]
            if p then
                local a, b = TT.CompleterRoute(t.steps, p.seances, p.farms)
                nNv, nFarm = nNv + a, nFarm + b
            end
            return
        end
        for _, v in pairs(t) do marcher(v, prof + 1) end
    end
    marcher(self.db.routes, 0); marcher(self.db.archives, 0)
    return nNv, nFarm
end

--- Une fois : étapes de fond des routes déjà enregistrées (routes, archives, séance en cours).
function TT:MarquerFondRoutes()
    local idx = TT.DebutsObjectifs(self:JournauxSeances())
    local n = 0
    local function marcher(t, prof)
        if type(t) ~= "table" or prof > 3 then return end
        if type(t.steps) == "table" then n = n + TT.MarquerFond(t.steps, idx) return end
        for _, v in pairs(t) do marcher(v, prof + 1) end
    end
    marcher(self.db.routes, 0); marcher(self.db.archives, 0); marcher(self.db.current, 0)
    return n
end

-- ---------------------------------------------------------------------------
-- PNJ : quêtes, discussions, marchands, maîtres, banque, courrier
-- ---------------------------------------------------------------------------

-- Nom affiché en haut de la fenêtre de quête (PNJ ou objet du décor : « Bigobox 411 »)
local function NomCadreQuete()
    for _, nom in ipairs({ "QuestFrameNpcNameText", "GossipFrameNpcNameText" }) do
        local fs = rawget(_G, nom)
        local cadre = fs and fs.GetParent and fs:GetParent()
        if fs and fs.GetText and (not cadre or not cadre.IsShown or cadre:IsShown()) then
            local ok, t = pcall(fs.GetText, fs)
            if ok and type(t) == "string" and t ~= "" then return t end
        end
    end
end
TT.NomCadreQuete = NomCadreQuete

-- La cible n'est l'interlocuteur que si la fenêtre de quête porte son nom, ou, sans nom lisible, si elle est à portée
-- (08/12/2026 : Bigobox 411, boîte cliquée sur la plage, notée au nom du Prophète Grisebrume, ciblé à côté)
local function CibleEnFace()
    local cadre = NomCadreQuete()
    if cadre then return cadre == UnitName("target") end
    if CheckInteractDistance then
        local ok, pres = pcall(CheckInteractDistance, "target", 3)
        if ok then return pres and true or false end
    end
    return true
end

local function Pnj()
    for _, unite in ipairs({ "npc", "questnpc", "target" }) do
        if UnitExists and UnitExists(unite) and (unite ~= "target" or CibleEnFace()) then
            local guid = UnitGUID(unite)
            local genre, id = Guid(guid)
            if id then return id, UnitName(unite), genre, unite end
        end
    end
end

--- Numéro et genre du PNJ (ou de l'objet) en face du joueur : pour les étapes prendre et rendre.
function TT.PnjEnFace()
    local id, nom, genre = Pnj()
    return id, nom, genre
end

--- Comment une quête est prise ou rendue : « parler » (PNJ), « cliquer » (objet du décor : affiche, coffre…),
--- « objet » (objet des sacs qui commence la quête), ou nil (prise automatique). Rend aussi le numéro et le nom.
function TT.ActionPnj()
    local id, nom, genre, unite = Pnj()
    if id and unite ~= "target" then TT:NoterLieu(genre == "GameObject" and "o" or "p", id, nom, 3) end
    if id and genre == "GameObject" then return "cliquer", id, nom end
    if id then return "parler", id, nom end
    local u = recent.objetUtilise
    if u and now() - u.t <= 10 then
        return "objet", u.id, GetItemInfo and GetItemInfo(u.id) or nil
    end
    -- objet du décor sans unité « npc » : la fenêtre de quête donne au moins son nom (position : celle du joueur)
    local cadre = NomCadreQuete()
    if cadre and not (UnitExists and UnitExists("target") and UnitName("target") == cadre) then
        return "cliquer", nil, cadre
    end
end

local function NoterPnj(genre, champs)
    local id, nom, g, unite = Pnj()
    champs = champs or {}
    champs.pnj, champs.pnjnom = id, nom
    if g == "GameObject" then champs.decor = true end
    -- position seulement pour le PNJ avec qui on parle (la cible peut être loin)
    if id and unite ~= "target" then TT:NoterLieu(g == "GameObject" and "o" or "p", id, nom, 3) end
    TT:Noter(genre, champs)
end

-- récompense choisie au rendu (le jeu appelle GetQuestReward avec le choix)
local function AvantRecompense(choix)
    local qid = GetQuestID and GetQuestID()
    local lien = choix and choix > 0 and GetQuestItemLink and GetQuestItemLink("choice", choix)
    TT:Noter("recompense", { q = qid, objet = NumeroObjet(lien), choix = choix,
        xp = GetRewardXP and GetRewardXP() or nil, argent = GetRewardMoney and GetRewardMoney() or nil })
end
if hooksecurefunc and GetQuestReward then hooksecurefunc("GetQuestReward", AvantRecompense) end

-- achats chez un marchand
if hooksecurefunc and BuyMerchantItem then
    hooksecurefunc("BuyMerchantItem", function(index, quantite)
        local lien = GetMerchantItemLink and GetMerchantItemLink(index)
        local _, _, prix = GetMerchantItemInfo and GetMerchantItemInfo(index)
        TT:Noter("achat", { objet = NumeroObjet(lien), n = quantite or 1, prix = prix })
    end)
end

-- objets utilisés depuis les sacs
local function ObjetUtilise(sac, emplacement)
    local lien
    if C_Container and C_Container.GetContainerItemLink then lien = C_Container.GetContainerItemLink(sac, emplacement)
    elseif GetContainerItemLink then lien = GetContainerItemLink(sac, emplacement) end
    local id = NumeroObjet(lien)
    if not id then return end
    recent.objetUtilise = { t = now(), id = id }
    local marchand = MerchantFrame and MerchantFrame.IsShown and MerchantFrame:IsShown()
    TT:Noter(marchand and "vente" or "utilise", { objet = id })
end
if hooksecurefunc then
    if C_Container and C_Container.UseContainerItem then hooksecurefunc(C_Container, "UseContainerItem", ObjetUtilise)
    elseif UseContainerItem then hooksecurefunc("UseContainerItem", ObjetUtilise) end
end

-- ---------------------------------------------------------------------------
-- Vols : maître de vol, trajet, arrivée (durée prévue d'après l'addon de guide)
-- ---------------------------------------------------------------------------

local vol = { noeuds = {}, actuel = nil, enCours = nil }

local function NoeudsConnus()
    vol.noeuds = {}
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not (map and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes) then return 0 end
    local ok, liste = pcall(C_TaxiMap.GetAllTaxiNodes, map)
    local n = 0
    for _, v in ipairs(ok and liste or {}) do
        if v.slotIndex then vol.noeuds[v.slotIndex] = { id = v.nodeID, nom = v.name } end
        if Enum and Enum.FlightPathState and v.state == Enum.FlightPathState.Current then vol.actuel = { id = v.nodeID, nom = v.name } end
        if not (Enum and Enum.FlightPathState and v.state == Enum.FlightPathState.Unreachable) then n = n + 1 end
    end
    return n
end

--- Nœud de vol de départ et d'arrivée pour un emplacement de la carte des vols (pour l'étape de vol).
function TT.InfosVol(slot)
    local dest = vol.noeuds[slot]
    local dep = vol.actuel
    local duree
    local rxp = RXP()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local fp = rxp and rxp.FPDB and faction and rxp.FPDB[faction]
    if fp and dep and dest then
        duree = (fp[dep.id] and fp[dep.id][dest.id]) or (fp[dest.id] and fp[dest.id][dep.id])
    end
    return dep, dest, duree
end

local function Envol(slot)
    local dep, dest, duree = TT.InfosVol(slot)
    vol.enCours = { t = now(), dep = dep, dest = dest, duree = duree }
    TT:Noter("vol", { depart = dep and dep.id, departnom = dep and dep.nom, arrivee = dest and dest.id,
        arriveenom = dest and dest.nom or (TaxiNodeName and TaxiNodeName(slot)), prix = TaxiNodeCost and TaxiNodeCost(slot) or nil,
        prevu = duree })
end
if hooksecurefunc and TakeTaxiNode then hooksecurefunc("TakeTaxiNode", Envol) end

-- ---------------------------------------------------------------------------
-- Événements
-- ---------------------------------------------------------------------------

local f = CreateFrame("Frame")
TT.journalFrame = f
for _, e in ipairs({ "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
    "UNIT_HEALTH", "CHAT_MSG_COMBAT_XP_GAIN", "GOSSIP_SHOW", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "QUEST_GREETING", "MERCHANT_SHOW", "TRAINER_SHOW", "BANKFRAME_OPENED", "MAIL_SHOW", "TAXIMAP_OPENED",
    "PLAYER_CONTROL_GAINED", "UI_INFO_MESSAGE", "CHAT_MSG_SYSTEM", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "ZONE_CHANGED_NEW_AREA", "CHAT_MSG_COMBAT_FACTION_CHANGE", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED",
    "QUEST_LOOT_RECEIVED", "CHAT_MSG_LOOT", "PLAYER_LEVEL_UP", "CONFIRM_BINDER" }) do
    pcall(f.RegisterEvent, f, e)
end

local sorts = {}   -- [castGUID] = nom de la cible (objet du décor, monstre)

f:SetScript("OnEvent", TT.Protege("Journal", function(_, event, a1, a2, a3, a4)
    if event == "UPDATE_MOUSEOVER_UNIT" then Retenir("mouseover") return end
    if event == "PLAYER_TARGET_CHANGED" then Retenir("target"); if Actif() then Cibler() end return end
    if event == "UNIT_HEALTH" then if a1 == "target" and Actif() then SanteCible() end return end
    if not Actif() then
        if event == "LOOT_OPENED" then OuvrirButin() end
        return
    end
    if event == "LOOT_OPENED" then OuvrirButin()
    elseif event == "LOOT_SLOT_CLEARED" then PrendreButin(tonumber(a1))
    elseif event == "LOOT_CLOSED" then fenetre = {}
    elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then GainXP(a1)
    elseif event == "GOSSIP_SHOW" then
        local id, nom = Pnj()
        recent.discussion = { t = now(), pnj = id, nom = nom }
        NoterPnj("discussion")
    elseif event == "QUEST_DETAIL" then NoterPnj("quete-offerte", { q = GetQuestID and GetQuestID() or nil })
    elseif event == "QUEST_PROGRESS" then NoterPnj("quete-progres", { q = GetQuestID and GetQuestID() or nil })
    elseif event == "QUEST_COMPLETE" then NoterPnj("quete-rendre", { q = GetQuestID and GetQuestID() or nil,
        choix = GetNumQuestChoices and GetNumQuestChoices() or nil })
    elseif event == "QUEST_GREETING" then NoterPnj("quetes-pnj")
    elseif event == "MERCHANT_SHOW" then NoterPnj("marchand")
    elseif event == "TRAINER_SHOW" then
        -- 1.10.15 : apprentissage du familier du chasseur, jamais noté
        if not (TT.DressageEnCours and TT.DressageEnCours()) then
            NoterPnj("maitre", { metier = IsTradeskillTrainer and IsTradeskillTrainer() or nil })
        end
    elseif event == "BANKFRAME_OPENED" then NoterPnj("banque")
    elseif event == "MAIL_SHOW" then TT:Noter("courrier")
    elseif event == "CONFIRM_BINDER" then NoterPnj("aubergiste", { lieu = a1 })
    elseif event == "TAXIMAP_OPENED" then
        local n = NoeudsConnus()
        NoterPnj("maitre-vol", { noeud = vol.actuel and vol.actuel.id, noeudnom = vol.actuel and vol.actuel.nom, connus = n })
    elseif event == "PLAYER_CONTROL_GAINED" then
        local v = vol.enCours
        if v then
            vol.enCours = nil
            TT:Noter("atterrissage", { arrivee = v.dest and v.dest.id, duree = math.floor(now() - v.t + 0.5), prevu = v.duree })
        end
    elseif event == "UI_INFO_MESSAGE" or event == "CHAT_MSG_SYSTEM" then
        local msg = event == "UI_INFO_MESSAGE" and a2 or a1
        if type(msg) ~= "string" then return end
        if ERR_NEWTAXIPATH and msg == ERR_NEWTAXIPATH then
            TT:Noter("nouveau-vol")
        elseif event == "UI_INFO_MESSAGE" then
            TT:Noter("info", { texte = msg })
        end
    elseif event == "PLAYER_DEAD" then TT:Noter("mort")
    elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        if not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then TT:Noter("vie") end
    elseif event == "ZONE_CHANGED_NEW_AREA" then
        TT:Noter("zone", { nom = GetRealZoneText and GetRealZoneText() or nil })
    elseif event == "CHAT_MSG_COMBAT_FACTION_CHANGE" then TT:Noter("reputation", { texte = a1 })
    elseif event == "QUEST_LOOT_RECEIVED" then
        TT:Noter("objet-quete", { q = tonumber(a1), objet = NumeroObjet(a2), n = tonumber(a3) })
    elseif event == "CHAT_MSG_LOOT" then
        -- objets reçus hors fenêtre de butin (récompense, création, achat) : seulement s'ils ne viennent pas d'un corps
        if not (recent.butin and now() - recent.butin.t < 2) then
            local id = NumeroObjet(a1)
            if id then TT:Noter("recu", { objet = id, n = tonumber(tostring(a1):match("x(%d+)")) or 1 }) end
        end
    elseif event == "UNIT_SPELLCAST_SENT" then
        -- (unité, cible, castGUID, sort) : le nom de l'objet du décor qu'on ouvre ou récolte
        if a1 == "player" and type(a3) == "string" and a2 and a2 ~= "" then sorts[a3] = a2 end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if a1 ~= "player" then return end
        local cible = sorts[a2]
        sorts[a2] = nil
        local sort = tonumber(a3)
        if cible then
            recent.interaction = { t = now(), nom = cible }
            TT:Noter("interaction", { sort = sort, cible = cible })
        end
    elseif event == "PLAYER_LEVEL_UP" then
        TT:Noter("niveau", { n = tonumber(a1) })
    end
end))

-- une source GameObject dans la fenêtre de butin : interaction avec l'objet du décor
local f2 = CreateFrame("Frame")
pcall(f2.RegisterEvent, f2, "LOOT_OPENED")
f2:SetScript("OnEvent", function()
    if not (Actif() and GetLootSourceInfo and GetNumLootItems) then return end
    for slot = 1, GetNumLootItems() do
        local guid = GetLootSourceInfo(slot)
        local genre, id = Guid(guid)
        if genre == "GameObject" and id then
            local nom = recent.interaction and now() - recent.interaction.t < 5 and recent.interaction.nom or nil
            recent.interaction = { t = now(), cle = "g" .. id, nom = nom }
            return
        end
    end
end)

-- ---------------------------------------------------------------------------
-- Export (TTJ1) : une ligne par entrée « genre|t|carte|x|y|clé=valeur;… »
-- ---------------------------------------------------------------------------

local function propre(v)
    return (tostring(v):gsub("[|;=\r\n]", "/"))
end

function TT:TexteJournal(rec)
    local j = rec and rec.journal
    if not j or #j == 0 then return nil, 0 end
    local lignes = { "TTJ1", "v|" .. propre(self.version), table.concat({ "r", propre(rec.id or "?"), propre(rec.race or ""),
        propre(rec.classe or ""), propre(rec.faction or ""), tostring(rec.startedAt or 0), propre(rec.build or "") }, "|") }
    for _, e in ipairs(j) do
        local cles = {}
        for k in pairs(e) do if k ~= "e" and k ~= "t" and k ~= "m" and k ~= "x" and k ~= "y" then cles[#cles + 1] = k end end
        table.sort(cles)
        local kv = {}
        for _, k in ipairs(cles) do kv[#kv + 1] = k .. "=" .. propre(e[k]) end
        lignes[#lignes + 1] = table.concat({ e.e, e.t or 0, e.m or "", e.x or "", e.y or "", table.concat(kv, ";") }, "|")
    end
    -- lieux relevés des PNJ (p) et objets du décor (o) : l|genre|numéro|carte|x|y|relevés|nom
    for _, genre in ipairs({ "p", "o" }) do
        local l = self.db.lieux and self.db.lieux[genre] or {}
        local ids = {}
        for id in pairs(l) do ids[#ids + 1] = id end
        table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
        for _, id in ipairs(ids) do
            for _, p in ipairs(l[id].pts) do
                lignes[#lignes + 1] = table.concat({ "l", genre, id, p[1], p[2], p[3], p[4], propre(l[id].nom or "") }, "|")
            end
        end
    end
    lignes[#lignes + 1] = "fin|" .. #j
    return table.concat(lignes, "\n"), #j
end

function TT:Journal(arg)
    arg = (arg or ""):lower()
    if arg == "off" or arg == "arret" or arg == "arrêt" then
        self.db.journal = false
        self:Print("Journal complet : arrêté (les étapes de la route sont toujours notées).")
        return
    elseif arg == "on" or arg == "marche" then
        self.db.journal = true
        self:Print("Journal complet : en marche pendant l'enregistrement.")
        return
    end
    local rec = self.rec
    if not (rec and rec.journal and #rec.journal > 0) then
        local id = arg ~= "" and arg or self.db.lastId
        local j = id and self.db.journaux and self.db.journaux[id]
        rec = j and { id = id, journal = j.entrees, race = j.race, classe = j.classe, faction = j.faction, startedAt = j.debut, build = j.build }
    end
    local texte, n = self:TexteJournal(rec)
    if not texte then
        self:Print("Journal vide : démarre un enregistrement (/trace start) et joue.")
        return
    end
    self:ShowTextWindow(("Journal — %d entrées"):format(n), texte,
        "Copie tout (Ctrl+A, Ctrl+C) pour le site. Chaque ligne : genre|secondes|carte|x|y|détails.")
end

--- Range le journal de la route enregistrée (appelé à l'arrêt).
function TT:GarderJournal(rec, id)
    if not (rec and rec.journal and #rec.journal > 0) then return end
    self.db.journaux = self.db.journaux or {}
    self.db.journaux[id] = { entrees = rec.journal, race = rec.race, classe = rec.classe, faction = rec.faction,
        debut = rec.startedAt, build = rec.build, rxp = rec.rxpSuivi }
end
