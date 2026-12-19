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
    if TT.AddStep then TT.AddStep(step) end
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
