-- TaverneTrace - une route enregistrée par un personnage, suivie par les autres classes et les autres races.
--
-- Races servies : une route qui commence dans une zone de départ sert toutes les races qui y démarrent (nain et gnome à
-- Dun Morogh, orc et troll à Durotar) ; une route jouée hors des zones de départ sert toute la faction (Skyborne compris).
-- La route enregistrée n'est jamais modifiée : TaverneRoutes reçoit une copie faite pour la classe et la race du
-- personnage, refaite à chaque connexion, et nommée « <nom de la route> · <classe jouée> ».
--   1. Les quêtes réservées à une autre classe ou à une autre race sortent des étapes (une étape vidée de ses quêtes
--      disparaît).
--   2. Les quêtes que le personnage peut faire et que le personnage enregistré ne pouvait pas faire (classe ou race) sont
--      ajoutées : prendre, faire, rendre, au premier endroit de la route où le niveau requis est atteint sur la carte du
--      donneur ; une suite de quête vient après celle qui la débloque. Une quête ouverte aux deux et laissée de côté pendant
--      l'enregistrement n'est pas rajoutée : c'est un choix de la route.
--   3. Chaque visite au maître de classe mène au maître de la classe jouée le plus proche, sur la même carte.
-- Données lues dans TaverneRoutes : PK.worldQuests (race, classe, niveaux, prérequis, donneur, receveur) et
-- PK.trainerData (maîtres de chaque classe). Une route enregistrée avec la classe elle-même passe toujours devant.
local ADDON, TT = ...

local A = {}
TT.Adaptation = A

A.BITS_CLASSES = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
A.BITS_RACES = { Human = 1, Orc = 2, Dwarf = 4, NightElf = 8, Scourge = 16, Tauren = 32, Gnome = 64, Troll = 128 }
local CLASSIC_RACES = A.BITS_RACES

A.FACTIONS = {
    Alliance = { "Human", "Dwarf", "NightElf", "Gnome" },
    Horde = { "Orc", "Scourge", "Tauren", "Troll" },
}
A.FACTION_RACE = { Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance",
    Orc = "Horde", Scourge = "Horde", Tauren = "Horde", Troll = "Horde" }

-- Zones de départ (carte UiMap) et races qui y démarrent
A.ZONES_DEPART = {
    [1429] = { "Human" },            -- Forêt d'Elwynn
    [1426] = { "Dwarf", "Gnome" },   -- Dun Morogh
    [1438] = { "NightElf" },         -- Teldrassil
    [1411] = { "Orc", "Troll" },     -- Durotar
    [1412] = { "Tauren" },           -- Mulgore
    [1420] = { "Scourge" },          -- Clairières de Tirisfal
}
A.NIVEAU_DEPART = 12 -- au-delà, une route qui commence dans une zone de départ est une route de faction

-- Classes de chaque race (Azeroth d'origine), pour le bilan de /trace classes ; une race propre à Forever n'y figure
-- pas : ses classes ne sont pas devinées. L'adaptation, elle, marche pour toute classe.
A.CLASSES_RACE = {
    Human = { "WARRIOR", "PALADIN", "ROGUE", "PRIEST", "MAGE", "WARLOCK" },
    Dwarf = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST" },
    NightElf = { "WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DRUID" },
    Gnome = { "WARRIOR", "ROGUE", "MAGE", "WARLOCK" },
    Orc = { "WARRIOR", "HUNTER", "ROGUE", "SHAMAN", "WARLOCK" },
    Scourge = { "WARRIOR", "ROGUE", "PRIEST", "MAGE", "WARLOCK" },
    Tauren = { "WARRIOR", "HUNTER", "SHAMAN", "DRUID" },
    Troll = { "WARRIOR", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE" },
}

-- Ce qui ne passe pas d'une classe à l'autre et vaut une route à part
A.A_PART = { HUNTER = "familier à apprivoiser et à nourrir", WARLOCK = "démons à invoquer (quêtes de classe ajoutées)" }

local function band(a, b)
    if bit and bit.band then return bit.band(a, b) end
    local r, p = 0, 1
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then r = r + p end
        a, b, p = math.floor(a / 2), math.floor(b / 2), p * 2
    end
    return r
end

local function copie(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = copie(v) end
    return c
end

--- La quête est-elle ouverte à cette classe et à cette race ? (race inconnue des bits, Skyborne : pas de contrôle)
local function Jouable(e, bitClasse, bitRace)
    local races, classes = e[3] or 0, e[4] or 0
    if classes ~= 0 and bitClasse and band(classes, bitClasse) == 0 then return false end
    if races ~= 0 and bitRace and band(races, bitRace) == 0 then return false end
    return true
end
A.Jouable = Jouable

--- Quête réservée à d'autres classes ou à d'autres races que celles du personnage ?
local function Interdite(W, q, bitClasse, bitRace)
    local e = W and W[q]
    if not e then return false end
    return not Jouable(e, bitClasse, bitRace)
end

local function Filtrer(liste, W, bitClasse, bitRace)
    if not liste then return nil end
    local out = {}
    for _, q in ipairs(liste) do if not Interdite(W, q, bitClasse, bitRace) then out[#out + 1] = q end end
    return #out > 0 and out or nil
end

--- Maître de la classe le plus proche sur la carte donnée (ou du point donné) ; nil s'il n'y en a aucun sur la carte.
function A.MaitreProche(trainers, map, x, y)
    local best, bd
    for _, t in ipairs(trainers or {}) do
        if t[3] == map then
            local d = (x and y) and ((t[4] - x) ^ 2 + (t[5] - y) ^ 2) or 0
            if not bd or d < bd then best, bd = t, d end
        end
    end
    return best
end

-- ---------------------------------------------------------------------------
-- Base de quêtes : celle de TaverneRoutes, complétée par les quêtes de classe de Forever apprises en jeu
-- ---------------------------------------------------------------------------

local function Masque(classes)
    local m = 0
    for c in pairs(classes or {}) do m = m + (A.BITS_CLASSES[c] or 0) end
    return m
end

--- Quête apprise → même forme qu'une entrée de PK.worldQuests.
function A.Entree(e)
    local d, r = e.donneur or {}, e.receveur or e.donneur or {}
    return { e.niveau or e.requis or 1, e.requis or e.niveau or 1, 0, Masque(e.classes), {}, e.prealable and { e.prealable } or {},
        d.map, d.x, d.y, d.nom, r.map or d.map, r.x or d.x, r.y or d.y, r.nom or d.nom, e.titre }
end

local cache = {}
--- Base fusionnée, gardée tant que rien de neuf n'a été appris.
function A.Base(PK, appris)
    local W = PK and PK.worldQuests or {}
    appris = appris or (TT.db and TT.db.quetesClasse) or {}
    local n = 0
    for _, e in pairs(appris) do n = n + 1 + (e.receveur and 1 or 0) + (e.prealable and 1 or 0) end
    local site = TT.QUETES_CLASSE_SITE or {}
    if cache.W == W and cache.appris == appris and cache.n == n and cache.site == site then return cache.base end
    local base = {}
    for q, e in pairs(W) do base[q] = e end
    -- quêtes de classe de la base du site (QuetesClasse_Forever.lua) : celles qui manquent à TaverneRoutes (commencées
    -- par un objet, comme Le Tome de la bravoure), et la quête préalable ou la classe quand TaverneRoutes ne les donne
    -- pas ; une entrée de TaverneRoutes n'est jamais modifiée sur place (copie)
    -- quête de classe de l'Azeroth d'origine que TaverneRoutes connaît mais que les fichiers de Forever n'ont plus
    -- (absente de la base du site, filtrée sur ces fichiers) : jamais proposée ; les quêtes propres à Forever
    -- (numéros 90000 et plus) et celles vues en jeu restent
    if next(site) then
        for q, e in pairs(W) do
            if (e[4] or 0) ~= 0 and q < 90000 and not site[q] and not appris[q] then base[q] = nil end
        end
    end
    for q, e in pairs(site) do
        local b = base[q]
        if not b then
            base[q] = e
        else
            local sansPre = #(b[5] or {}) == 0 and #(b[6] or {}) == 0 and #(e[6] or {}) > 0
            local sansClasse = (b[4] or 0) == 0 and (e[4] or 0) ~= 0
            if sansPre or sansClasse or (e.objet and not b.objet) then
                local c = {}
                for k, v in pairs(b) do c[k] = v end
                if sansPre then c[6] = e[6] end
                if sansClasse then c[4] = e[4] end
                c.objet = c.objet or e.objet
                base[q] = c
            end
        end
    end
    for q, e in pairs(appris) do
        if not W[q] and e.donneur and e.donneur.map then base[q] = A.Entree(e) end
    end
    cache.W, cache.appris, cache.n, cache.site, cache.base = W, appris, n, site, base
    return base
end

--- Première carte de la route
local function PremiereCarte(g)
    for _, st in ipairs(g.steps or {}) do if st.map then return st.map end end
end

--- La route commence-t-elle dans une zone de départ, à un niveau de départ ?
function A.EstDepart(g)
    return A.ZONES_DEPART[PremiereCarte(g) or 0] ~= nil and (g.minLevel or 1) <= A.NIVEAU_DEPART
end

-- Cartes « de chez soi » d'une race : zone de départ et capitale. Une quête de classe en plusieurs versions (une par
-- capitale) garde, hors du chemin, celle de la race jouée.
A.CHEZ_SOI = {
    Human = { 1429, 1453 }, Dwarf = { 1426, 1455 }, Gnome = { 1426, 1455 }, NightElf = { 1438, 1457 },
    Orc = { 1411, 1454 }, Troll = { 1411, 1454 }, Tauren = { 1412, 1456 }, Scourge = { 1420, 1458 },
}

--- Copie de la route pour `classe` (jeton anglais du jeu : PALADIN…) et `race` (jeton du jeu : Gnome…, la race
--- enregistrée par défaut), d'après les données de TaverneRoutes. Rend la copie et le bilan { retirees, ajoutees, maitres }.
function A.Adapter(g, classe, PK, appris, race)
    local W = A.Base(PK, appris)
    classe = classe or g.classe
    race = race or g.race
    local bitClasse = A.BITS_CLASSES[classe or ""]
    local bitRace = A.BITS_RACES[race or ""]
    local bitClasseOrigine, bitRaceOrigine = A.BITS_CLASSES[g.classe or ""], A.BITS_RACES[g.race or ""]
    local copieG = copie(g)
    copieG.steps = {}
    local bilan = { retirees = {}, ajoutees = {}, maitres = 0 }
    if not bitClasse then copieG.steps = copie(g.steps) return copieG, bilan end

    -- 1 et 3 : étapes filtrées, maîtres de classe remplacés ; on note niveau et carte à chaque étape
    local niveau, carte = g.minLevel or 1, nil
    local reperes = {} -- [index dans la copie] = { niveau, carte }
    local dansRoute = {}
    for _, s in ipairs(g.steps or {}) do
        for _, k in ipairs({ "accept", "complete", "turnin" }) do
            for _, q in ipairs(s[k] or {}) do dansRoute[q] = true end
        end
    end
    for _, s in ipairs(g.steps or {}) do
        local n = copie(s)
        local avaitQuete = n.accept or n.complete or n.turnin
        for _, k in ipairs({ "accept", "complete", "turnin" }) do
            local avant = n[k]
            n[k] = Filtrer(n[k], W, bitClasse, bitRace)
            if avant and #avant > #(n[k] or {}) then
                for _, q in ipairs(avant) do
                    if Interdite(W, q, bitClasse, bitRace) and k == "accept" then bilan.retirees[#bilan.retirees + 1] = q end
                end
            end
        end
        local garder = true
        if avaitQuete and not (n.accept or n.complete or n.turnin) then garder = false end
        if n.manual and n.class and n.class ~= classe then
            -- visite au maître de la classe enregistrée → maître de la classe jouée
            local t = A.MaitreProche(PK and PK.trainerData and PK.trainerData[classe], n.map, n.at and n.at[1], n.at and n.at[2])
            local niv = (n.text or ""):match("niveau (%d+)") or niveau
            n.class, n.npc = classe, t and t[1] or nil
            n.at = t and { t[4], t[5] } or nil
            n.maitreAbsent = not t or nil -- aucun maître de la classe jouée sur cette carte : déplacée plus bas (4)
            n.text = ("Maître de classe (niveau %s) : %s"):format(tostring(niv), t and ("va voir " .. t[1] .. " pour tes nouveaux sorts.") or "apprends tes nouveaux sorts.")
            bilan.maitres = bilan.maitres + 1
        elseif n.class and n.class ~= classe then
            garder = false -- autre étape propre à la classe enregistrée (familier, grimoire…)
        end
        if s.level and not avaitQuete then niveau = s.level end
        if s.map then carte = s.map end
        if garder then
            copieG.steps[#copieG.steps + 1] = n
            reperes[#copieG.steps] = { niveau = niveau, carte = n.map or carte }
        end
    end

    -- 2 : quêtes que le personnage peut faire et que le personnage enregistré ne pouvait pas faire (classe ou race),
    -- dans la tranche de niveaux de la route et sur une carte qu'elle traverse
    local cartes = {}
    for _, r in pairs(reperes) do if r.carte then cartes[r.carte] = true end end
    local maxL = g.maxLevel or niveau
    local candidates = {}
    -- en zone de départ, les quêtes de classe se donnent sur place : pas de détour (celles des autres zones de départ
    -- resteraient sinon proposées)
    -- (à partir du niveau 10, les quêtes de classe se donnent en capitale : détours permis, même en zone de départ)
    local detours = not A.EstDepart(g) or (g.minLevel or 1) >= 10
    for q, e in pairs(W) do
        local requis = e[2] or e[1] or 1
        -- une quête de classe se donne souvent hors du chemin (capitale, maître de classe) : elle entre quand même, en
        -- détour, au premier endroit où son niveau est atteint ; une quête de race seule reste liée aux cartes de la route
        local classeSeule = (e[4] or 0) ~= 0
        if Jouable(e, bitClasse, bitRace) and not Jouable(e, bitClasseOrigine, bitRaceOrigine)
            and requis >= (g.requisMin or g.minLevel or 1) and (requis < maxL or (requis == maxL and not (g.chapitre and not g.chapitre.dernier)))
            and (cartes[e[7]] or (classeSeule and detours)) and not dansRoute[q] then
            candidates[q] = e
        end
    end
    -- suite d'une chaîne de classe : une quête qui se prend auprès du PNJ à qui l'on rend une quête retenue (même carte),
    -- ou dont la quête préalable est retenue, entre aussi, même hors des cartes de la route (Convocation de Gakin mène
    -- à Gakin le Tisse-noir, à Hurlevent : Surena Caledon puis Le lien, le marcheur du Vide)
    local ajout = true
    while ajout do
        ajout = false
        local receveurs = {}
        for _, e in pairs(candidates) do if e[14] and e[11] then receveurs[e[11] .. "|" .. e[14]] = true end end
        for q, e in pairs(W) do
            if not candidates[q] and not dansRoute[q] and (e[4] or 0) ~= 0 then
                local requis = e[2] or e[1] or 1
                local suite = e[10] and e[7] and receveurs[e[7] .. "|" .. e[10]]
                for _, liste in ipairs({ e[5] or {}, e[6] or {} }) do
                    for _, p in ipairs(liste) do if candidates[p] then suite = true end end
                end
                if suite and Jouable(e, bitClasse, bitRace) and not Jouable(e, bitClasseOrigine, bitRaceOrigine)
                    and requis >= (g.requisMin or g.minLevel or 1)
                    and (requis < maxL or (requis == maxL and not (g.chapitre and not g.chapitre.dernier))) then
                    candidates[q] = e
                    ajout = true
                end
            end
        end
    end
    -- une même quête de classe en plusieurs versions (un message « va voir ton maître » par capitale) : une quête isolée
    -- dont le titre revient ailleurs n'est gardée que sur le chemin, sinon chez soi (zone de départ ou capitale de la race
    -- jouée) ; les chaînes de plusieurs quêtes restent entières, même réparties entre plusieurs cartes
    local chez = {}
    for _, m in ipairs(A.CHEZ_SOI[race or ""] or {}) do chez[m] = true end
    local lien = {}
    local function pere(q) while lien[q] and lien[q] ~= q do q = lien[q] end return q end
    for q in pairs(candidates) do lien[q] = lien[q] or q end
    for q, e in pairs(candidates) do
        for _, liste in ipairs({ e[5] or {}, e[6] or {} }) do
            for _, p in ipairs(liste) do if candidates[p] then lien[pere(p)] = pere(q) end end
        end
    end
    local taille, parTitre = {}, {}
    for q in pairs(candidates) do local r = pere(q); taille[r] = (taille[r] or 0) + 1 end
    for q, e in pairs(candidates) do
        if e[15] then parTitre[e[15]] = parTitre[e[15]] or {}; table.insert(parTitre[e[15]], q) end
    end
    local function note(q)
        local m = candidates[q][7]
        return cartes[m] and 0 or chez[m] and 1 or 2
    end
    for _, liste in pairs(parTitre) do
        if #liste > 1 then
            local isolees, meilleure = {}, 3
            for _, q in ipairs(liste) do
                if taille[pere(q)] == 1 then
                    isolees[#isolees + 1] = q
                    if note(q) < meilleure then meilleure = note(q) end
                end
            end
            for _, q in ipairs(isolees) do
                -- une version en chaîne existe (Le Tome de divinité de Hurlevent) : les versions isolées du même titre partent
                if note(q) > meilleure or #isolees < #liste then candidates[q] = nil end
            end
        end
    end

    -- ordre : les prérequis qui sont aussi des candidates d'abord, puis le niveau requis, puis le numéro
    local places, ordre = {}, {}
    local function prerequis(e)
        local p = {}
        for _, x in ipairs(e[5] or {}) do p[#p + 1] = x end
        for _, x in ipairs(e[6] or {}) do p[#p + 1] = x end
        return p
    end
    local restantes = {}
    for q in pairs(candidates) do restantes[#restantes + 1] = q end
    table.sort(restantes, function(a, b)
        local ea, eb = candidates[a], candidates[b]
        if (ea[2] or 0) ~= (eb[2] or 0) then return (ea[2] or 0) < (eb[2] or 0) end
        return a < b
    end)
    local progres = true
    while #restantes > 0 and progres do
        progres = false
        local suite = {}
        for _, q in ipairs(restantes) do
            local pret = true
            for _, p in ipairs(prerequis(candidates[q])) do
                if candidates[p] and not places[p] then pret = false end
            end
            if pret then places[q] = true; ordre[#ordre + 1] = q; progres = true else suite[#suite + 1] = q end
        end
        restantes = suite
    end

    -- insertion : ancre = première étape où le niveau est atteint sur la carte du donneur, après la quête qui débloque
    local ancres, finDe, dehorsDe = {}, {}, {}
    local rendu = {} -- [quête de la route] = étape de la copie où elle est rendue
    for i, s in ipairs(copieG.steps) do for _, q in ipairs(s.turnin or {}) do rendu[q] = rendu[q] or i end end
    local function fin(p) return finDe[p] or rendu[p] end
    for _, q in ipairs(ordre) do
        local e = candidates[q]
        -- après toutes les quêtes demandées (« toutes ») et la première rendue des quêtes « une parmi »
        local apres = 0
        for _, p in ipairs(e[5] or {}) do if fin(p) and fin(p) > apres then apres = fin(p) end end
        local une
        for _, p in ipairs(e[6] or {}) do if fin(p) and (not une or fin(p) < une) then une = fin(p) end end
        if une and une > apres then apres = une end
        local ancre, repli
        for i = math.max(apres, 1), #copieG.steps do
            local r = reperes[i]
            if r and r.niveau >= (e[2] or 1) then
                repli = repli or i
                if r.carte == e[7] then ancre = i break end
            end
        end
        ancre = ancre or (apres > 0 and apres) or repli
        if ancre then
            ancres[ancre] = ancres[ancre] or {}
            table.insert(ancres[ancre], q)
            finDe[q] = ancre
            -- les quêtes hors de la route qu'elle demande : l'étape ne s'affiche que si l'une d'elles est connue
            local dehors = {}
            for _, p in ipairs(prerequis(e)) do if not candidates[p] and not dansRoute[p] then dehors[#dehors + 1] = p end end
            dehorsDe[q] = #dehors > 0 and dehors or nil -- jamais écrit dans la base de TaverneRoutes, partagée
        end
    end
    if next(ancres) then
        local etapes = {}
        for i, s in ipairs(copieG.steps) do
            etapes[#etapes + 1] = s
            for _, q in ipairs(ancres[i] or {}) do
                local e = candidates[q]
                local detour = not cartes[e[7]] or nil
                local commun = { class = (e[4] or 0) ~= 0 and classe or nil, needs = dehorsDe[q], detour = detour }
                local function etape(t) for k, v in pairs(commun) do t[k] = v end return t end
                local texte = e[15]
                if detour and texte then texte = "Quête de classe, hors du chemin : " .. texte end
                -- quête commencée par un objet (Tome de valeur) : l'ouvrir depuis les sacs, près du PNJ qui la reçoit
                if e.objet and texte then texte = ("%s — ouvre « %s » dans tes sacs"):format(texte, tostring(e[10])) end
                etapes[#etapes + 1] = etape({ accept = { q }, map = e[7], at = { e[8], e[9] }, npc = not e.objet and e[10] or nil,
                    use = e.objet, text = texte })
                etapes[#etapes + 1] = etape({ complete = { q }, map = e[7] })
                etapes[#etapes + 1] = etape({ turnin = { q }, map = e[11], at = { e[12], e[13] }, npc = e[14] })
                copieG.quests = copieG.quests or {}
                copieG.quests[q] = copieG.quests[q] or e[15]
                bilan.ajoutees[#bilan.ajoutees + 1] = q
                if detour then bilan.detours = (bilan.detours or 0) + 1 end
            end
        end
        copieG.steps = etapes
    end
    -- 4 : visite au maître sur une carte qui n'a pas de maître de la classe jouée (08/12/2026 : maître chaman de Forgefer,
    -- aucun maître démoniste à Forgefer) : elle passe à la première carte suivante de la route qui en a un (Hurlevent,
    -- juste après le tram) ; sans carte qui convienne plus loin, elle reste sans maître ni flèche
    local T = PK and PK.trainerData and PK.trainerData[classe]
    if T then
        local i = 1
        while i <= #copieG.steps do
            local s = copieG.steps[i]
            local cible
            if s.maitreAbsent then
                for j = i + 1, #copieG.steps do
                    local m = copieG.steps[j].map
                    if m and A.MaitreProche(T, m) then cible = j break end
                end
            end
            if cible then
                local o = copieG.steps[cible]
                local t = A.MaitreProche(T, o.map, o.at and o.at[1], o.at and o.at[2])
                table.remove(copieG.steps, i)
                local niv = (s.text or ""):match("niveau (%d+)") or "?"
                s.map, s.at, s.npc, s.maitreAbsent = t[3], { t[4], t[5] }, t[1], nil
                s.text = ("Maître de classe (niveau %s) : va voir %s pour tes nouveaux sorts."):format(niv, t[1])
                s.deplace = true
                table.insert(copieG.steps, cible, s) -- juste après la première étape de la carte du maître
                bilan.maitresDeplaces = (bilan.maitresDeplaces or 0) + 1
            else
                i = i + 1
            end
        end
    end
    if classe ~= g.classe then copieG.adaptee = classe end
    if race ~= g.race then copieG.adapteeRace = race end
    copieG.classeOrigine, copieG.raceOrigine = g.classe, g.race
    return copieG, bilan
end

--- Races acceptées par TaverneRoutes pour la route : celles de sa zone de départ si elle y commence (niveau bas), sinon
--- toute sa faction, Skyborne compris. Une race propre à Forever (Skyborne, île de Zéphras) garde sa route à elle.
function A.Races(g)
    if type(g.racesFixees) == "table" then return g.racesFixees end -- chapitre : races décidées par Parties.lua
    if not g.race then return nil end
    if not CLASSIC_RACES[g.race] then return { "Skyborne", g.race } end
    local depart = A.ZONES_DEPART[PremiereCarte(g) or 0]
    if depart and (g.minLevel or 1) <= A.NIVEAU_DEPART then
        local out, vu = {}, {}
        for _, r in ipairs(depart) do
            if A.FACTION_RACE[r] == A.FACTION_RACE[g.race] then out[#out + 1] = r; vu[r] = true end
        end
        if not vu[g.race] then out[#out + 1] = g.race end
        return out
    end
    local out = {}
    for _, r in ipairs(A.FACTIONS[A.FACTION_RACE[g.race]] or { g.race }) do out[#out + 1] = r end
    out[#out + 1] = "Skyborne"
    return out
end

local function NomClasseJeu(c) return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c] or c end

--- Nom proposé dans TaverneRoutes : le nom de la route (zone et niveaux), puis la classe du personnage connecté,
--- reconnue à la connexion : « Dun Morogh · 1-11 · Chaman », « Dun Morogh · 1-11 · Mage ». La classe n'est pas répétée
--- si le nom la porte déjà ; « · 3 parties » d'une route groupée reste à la fin.
function A.NomPour(g, classe)
    local base, suffixe = g.nomBase or g.name or g.id, g.nomSuffixe or ""
    local nom = classe and NomClasseJeu(classe)
    if not nom or nom == "" or tostring(base):lower():find(nom:lower(), 1, true) then return base .. suffixe end
    return base .. " · " .. nom .. suffixe
end

local function contient(liste, x)
    for _, v in ipairs(liste or {}) do if v == x then return true end end
    return false
end

--- Ce que TaverneRoutes reçoit pour le personnage connecté : la route (avec ses races), ou sa copie adaptée à sa classe
--- et à sa race ; dans les deux cas nommée avec sa classe.
function A.PourPersonnage(g, PK)
    if not (g and g.classe and type(g.id) == "string" and g.id:find("^trace%-")) then return g end
    local classe = UnitClass and select(2, UnitClass("player"))
    local race = UnitRace and select(2, UnitRace("player"))
    local races = A.Races(g)
    -- une race servie par la route reçoit sa copie ; une autre (route chargée à la main) garde les quêtes enregistrées
    if not (race and CLASSIC_RACES[race] and contient(races, race)) then race = g.race end
    if not A.BITS_CLASSES[classe or ""] then classe = g.classe end
    local out
    if classe ~= g.classe or race ~= g.race then
        local ok, c = pcall(A.Adapter, g, classe, PK, nil, race)
        out = ok and c or nil
    end
    out = out or copie(g)
    out.name = A.NomPour(g, classe)
    out.races = races
    return out
end

--- Bilan pour chaque autre classe de la race : quêtes de classe ajoutées, retirées, maîtres changés.
function A.Bilan(g, PK)
    local lignes = {}
    for _, classe in ipairs(A.CLASSES_RACE[g.race or ""] or {}) do
        if classe ~= g.classe then
            local ok, _, b = pcall(A.Adapter, g, classe, PK)
            if ok and b then
                lignes[#lignes + 1] = { classe = classe, ajoutees = #b.ajoutees, retirees = #b.retirees, maitres = b.maitres, apart = A.A_PART[classe],
                    detours = b.detours or 0 }
            end
        end
    end
    return lignes
end

--- Bilan pour chaque autre race servie : quêtes de race ajoutées et retirées (même classe que la route).
function A.BilanRaces(g, PK)
    local lignes = {}
    for _, race in ipairs(A.Races(g) or {}) do
        if race ~= g.race and CLASSIC_RACES[race] then
            local ok, _, b = pcall(A.Adapter, g, g.classe, PK, nil, race)
            if ok and b then lignes[#lignes + 1] = { race = race, ajoutees = #b.ajoutees, retirees = #b.retirees } end
        end
    end
    return lignes
end

local NOMS_RACES = { Human = "Humain", Dwarf = "Nain", NightElf = "Elfe de la nuit", Gnome = "Gnome", Orc = "Orc",
    Scourge = "Mort-vivant", Tauren = "Tauren", Troll = "Troll", Skyborne = "Skyborne" }
A.NOMS_RACES = NOMS_RACES

local NomClasse = NomClasseJeu

--- /trace classes [n°] : ce que la route donnerait aux autres classes de sa race, et les races qui peuvent la suivre.
function TT:BilanClasses(ref, discret)
    local g = self:TrouverRoute(ref)
    if not g then if not discret then self:Print("Route introuvable. /trace liste pour les numéros.") end return end
    local PK = _G.TaverneRoutes
    if not (PK and PK.worldQuests) then if not discret then self:Print("TaverneRoutes n'est pas chargé : bilan impossible.") end return end
    local l = A.Bilan(g, PK)
    local morceaux = {}
    for _, x in ipairs(l) do
        local t = ("%s +%d / −%d"):format(NomClasse(x.classe), x.ajoutees, x.retirees)
        if (x.detours or 0) > 0 then t = t .. (" (dont %d hors du chemin)"):format(x.detours) end
        if x.apart then t = t .. " (à enregistrer à part : " .. x.apart .. ")" end
        morceaux[#morceaux + 1] = t
    end
    if #morceaux > 0 then
        self:Print("Pour les autres classes (quêtes de classe ajoutées / retirées) : " .. table.concat(morceaux, " · "))
    elseif not discret then
        self:Print("Aucune autre classe connue pour cette race.")
    end
    local races = {}
    for _, r in ipairs(A.Races(g) or {}) do races[#races + 1] = NOMS_RACES[r] or r end
    local lr = {}
    for _, x in ipairs(A.BilanRaces(g, PK)) do lr[#lr + 1] = ("%s +%d / −%d"):format(NOMS_RACES[x.race] or x.race, x.ajoutees, x.retirees) end
    self:Print("Races qui peuvent suivre la route : " .. table.concat(races, ", ")
        .. (#lr > 0 and (" (quêtes de race ajoutées / retirées : " .. table.concat(lr, " · ") .. ")") or ""))
end

-- ---------------------------------------------------------------------------
-- Couverture d'une faction : quelles races et quelles classes ont une route jouée, lesquelles ne sont servies que par
-- adaptation, et ce qui manque (zone de départ, tranche de niveaux, classe à enregistrer à part).
-- ---------------------------------------------------------------------------

A.NOMS_ZONES_DEPART = { [1429] = "Forêt d'Elwynn", [1426] = "Dun Morogh", [1438] = "Teldrassil", [1411] = "Durotar",
    [1412] = "Mulgore", [1420] = "Clairières de Tirisfal" }

local function ZoneDepartDe(race)
    for map, races in pairs(A.ZONES_DEPART) do
        for _, r in ipairs(races) do if r == race then return map end end
    end
end

--- Tranches de niveaux couvertes (fusionnées) et trous jusqu'au niveau 60, à partir de `debut`
local function Tranches(intervalles, debut)
    table.sort(intervalles, function(a, b) return a[1] < b[1] end)
    local faites = {}
    for _, t in ipairs(intervalles) do
        local d = faites[#faites]
        if d and t[1] <= d[2] + 1 then
            if t[2] > d[2] then d[2] = t[2] end
        else
            faites[#faites + 1] = { t[1], t[2] }
        end
    end
    local trous, n = {}, debut
    for _, t in ipairs(faites) do
        if t[1] > n then trous[#trous + 1] = { n, t[1] - 1 } end
        if t[2] + 1 > n then n = t[2] + 1 end
    end
    if n <= 60 then trous[#trous + 1] = { n, 60 } end
    return faites, trous
end

--- Couverture de `faction` (« Alliance » ou « Horde ») par les routes données.
function A.Couverture(routes, faction)
    local out = { faction = faction, races = {}, communes = {}, trous = {}, jouees = {}, adaptees = {}, aPart = {} }
    local intervalles, finDepart = {}, A.NIVEAU_DEPART
    local races = A.FACTIONS[faction] or {}
    local depart = {}
    for _, g in pairs(routes or {}) do
        local f = g.faction or A.FACTION_RACE[g.race or ""]
        if f == faction and CLASSIC_RACES[g.race or ""] then
            if g.classe then out.jouees[g.classe] = true end
            if A.EstDepart(g) then
                for _, r in ipairs(A.Races(g) or {}) do
                    depart[r] = depart[r] or {}
                    table.insert(depart[r], g)
                end
            elseif g.minLevel and g.maxLevel then
                intervalles[#intervalles + 1] = { g.minLevel, g.maxLevel }
            end
        end
    end
    for _, r in ipairs(races) do
        local l, joue, haut = depart[r] or {}, false, 0
        for _, g in ipairs(l) do
            if g.race == r then joue = true end
            if (g.maxLevel or 0) > haut then haut = g.maxLevel end
        end
        out.races[#out.races + 1] = { race = r, zone = A.NOMS_ZONES_DEPART[ZoneDepartDe(r) or 0],
            etat = #l == 0 and "manque" or joue and "jouee" or "adaptee", jusqua = haut }
    end
    out.communes, out.trous = Tranches(intervalles, finDepart)
    local toutes = {}
    for _, r in ipairs(races) do for _, c in ipairs(A.CLASSES_RACE[r] or {}) do toutes[c] = true end end
    for c in pairs(toutes) do
        if not out.jouees[c] then
            if A.A_PART[c] then out.aPart[#out.aPart + 1] = c else out.adaptees[#out.adaptees + 1] = c end
        end
    end
    table.sort(out.adaptees); table.sort(out.aPart)
    return out
end

--- Ce qu'une nouvelle route apporte à la couverture : comparaison avant / après (A.Couverture), en phrases courtes.
function A.Apport(avant, apres)
    local out = {}
    local RANG = { manque = 0, adaptee = 1, jouee = 2 }
    local idx = {}
    for _, x in ipairs(avant.races or {}) do idx[x.race] = x end
    for _, x in ipairs(apres.races or {}) do
        local a = idx[x.race] or { etat = "manque", jusqua = 0 }
        local nom = NOMS_RACES[x.race] or x.race
        if RANG[x.etat] > RANG[a.etat] then
            out[#out + 1] = ("%s : départ %s"):format(nom, x.etat == "jouee" and "joué" or "servi par adaptation")
        elseif x.etat ~= "manque" and x.jusqua > a.jusqua then
            out[#out + 1] = ("%s : départ prolongé jusqu'au niveau %d"):format(nom, x.jusqua)
        end
    end
    local function niveaux(c)
        local n = {}
        for _, t in ipairs(c.communes or {}) do for l = t[1], t[2] do n[l] = true end end
        return n
    end
    local na, nb = niveaux(avant), niveaux(apres)
    local tranches, debut = {}, nil
    for l = 1, 61 do
        local neuf = nb[l] and not na[l]
        if neuf and not debut then debut = l end
        if not neuf and debut then
            tranches[#tranches + 1] = debut == l - 1 and tostring(debut) or (debut .. "-" .. (l - 1))
            debut = nil
        end
    end
    if #tranches > 0 then out[#out + 1] = "routes communes : " .. table.concat(tranches, ", ") .. " en plus" end
    local nouvelles = {}
    for c in pairs(apres.jouees or {}) do
        if not (avant.jouees or {})[c] then nouvelles[#nouvelles + 1] = NomClasse(c) end
    end
    table.sort(nouvelles)
    if #nouvelles > 0 then out[#out + 1] = "première route jouée en " .. table.concat(nouvelles, ", ") end
    return out
end

--- Faction d'une route (ou du personnage)
function A.FactionDe(g)
    return (g and (g.faction or A.FACTION_RACE[g.race or ""])) or (UnitFactionGroup and UnitFactionGroup("player")) or "Alliance"
end

--- À l'arrêt d'un enregistrement : ce que la route ajoute, dans le chat (rien si elle n'ajoute rien)
function TT:AnnoncerApport(avant, g)
    if not (avant and g) then return end
    local apres = A.Couverture(self.db.routes, avant.faction)
    local l = A.Apport(avant, apres)
    if #l > 0 then
        self:Print("Couverture " .. avant.faction .. " : " .. table.concat(l, " · ") .. ". /trace couverture pour le détail.")
    end
end

--- /trace couverture [alliance|horde] : ce que les routes enregistrées couvrent, et quoi enregistrer ensuite.
function TT:Couverture(arg)
    local faction = (arg or ""):lower():find("^h") and "Horde" or (arg or ""):lower():find("^a") and "Alliance"
        or (UnitFactionGroup and UnitFactionGroup("player")) or "Alliance"
    local c = A.Couverture(self.db.routes, faction)
    local ETATS = { jouee = "route jouée", adaptee = "servie par adaptation", manque = "à enregistrer" }
    self:Print(("Couverture %s :"):format(faction))
    local P = TT.Parties
    local cp = P and P.Couverture and P.Couverture(self.db.routes, faction)
    if cp then
        local l = {}
        for k, part in ipairs(P.PLAN[faction]) do
            l[#l + 1] = ("%s%d %s|r"):format(cp.faites[k] and "|cff66dd66" or "|cff999999", k, part.nom)
        end
        self:Print(("  Tranches du guide : %d sur %d — %s"):format(cp.n, cp.total, table.concat(l, " · ")))
    end
    for _, x in ipairs(c.races) do
        local t = ETATS[x.etat]
        if x.etat ~= "manque" and x.jusqua > 0 then t = t .. " jusqu'au niveau " .. x.jusqua end
        self:Print(("  %s — départ (%s) : %s"):format(NOMS_RACES[x.race] or x.race, x.zone or "?", t))
    end
    local faites, trous = {}, {}
    for _, t in ipairs(c.communes) do faites[#faites + 1] = t[1] .. "-" .. t[2] end
    for _, t in ipairs(c.trous) do trous[#trous + 1] = t[1] .. "-" .. t[2] end
    self:Print("  Routes communes (toutes les races) : " .. (#faites > 0 and table.concat(faites, ", ") or "aucune")
        .. (#trous > 0 and (" · à enregistrer : " .. table.concat(trous, ", ")) or ""))
    local jouees = {}
    for cl in pairs(c.jouees) do jouees[#jouees + 1] = NomClasse(cl) end
    table.sort(jouees)
    local adaptees, apart = {}, {}
    for _, cl in ipairs(c.adaptees) do adaptees[#adaptees + 1] = NomClasse(cl) end
    for _, cl in ipairs(c.aPart) do apart[#apart + 1] = NomClasse(cl) .. " (" .. A.A_PART[cl] .. ")" end
    self:Print("  Classes jouées : " .. (#jouees > 0 and table.concat(jouees, ", ") or "aucune")
        .. (#adaptees > 0 and (" · par adaptation : " .. table.concat(adaptees, ", ")) or ""))
    if #apart > 0 then self:Print("  À enregistrer à part : " .. table.concat(apart, " · ")) end
end

-- ---------------------------------------------------------------------------
-- Quêtes de classe apprises en jeu
-- Une quête prise qui se range, dans le journal de quêtes, sous le nom de la classe du personnage est une quête de
-- classe. Si TaverneRoutes ne la connaît pas (souvent une quête ajoutée par Forever), TaverneTrace la note pour tout le
-- compte : titre, niveau, classe et race, donneur et receveur (position du joueur quand il leur parle), et la quête
-- rendue au même PNJ juste avant (sa quête préalable probable). Les routes adaptées la proposent ensuite aux autres
-- personnages de cette classe ; une quête de Forever d'une autre classe sort aussi de leurs copies.
-- ---------------------------------------------------------------------------

local offre, rendre, dernierRendu -- moments utiles : fenêtre de quête offerte, fenêtre de récompense, dernier rendu

local function Maintenant() return (GetTime and GetTime()) or 0 end

local function NomPnj()
    for _, u in ipairs({ "questnpc", "npc", "target" }) do
        local n = UnitExists and UnitExists(u) and UnitName(u)
        if n then return n end
    end
end

local function Ici()
    if TT.Position then
        local map, x, y = TT.Position("player")
        if map then return map, x, y end
    end
end

--- Nom de l'en-tête du journal sous lequel la quête est rangée (zone, ou classe pour une quête de classe).
function A.EnTete(qid)
    local idx = GetQuestLogIndexByID and GetQuestLogIndexByID(qid)
    if (not idx or idx == 0) and C_QuestLog and C_QuestLog.GetLogIndexForQuestID then idx = C_QuestLog.GetLogIndexForQuestID(qid) end
    if not idx or idx == 0 or not GetQuestLogTitle then return nil end
    local titre, niveau = GetQuestLogTitle(idx)
    for i = idx - 1, 1, -1 do
        local t, _, _, enTete = GetQuestLogTitle(i)
        if enTete then return t, titre, niveau end
    end
    return nil, titre, niveau
end

local function EstNomDeClasse(texte, classe)
    if not texte then return false end
    texte = texte:lower()
    for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE, LOCALIZED_CLASS_NAMES_FEMALE }) do
        if t and t[classe] and t[classe]:lower() == texte then return true end
    end
    return false
end

local function Reproposer()
    if TT.ReproposerTout then pcall(TT.ReproposerTout, TT) return end
    for _, g in pairs(TT.db and TT.db.routes or {}) do pcall(TT.RegisterGuide, TT, g) end
end

function A.QueteAcceptee(qid)
    local PK = _G.TaverneRoutes
    if not qid or (PK and PK.worldQuests and PK.worldQuests[qid]) then return end
    local classe = UnitClass and select(2, UnitClass("player"))
    local enTete, titre, niveau = A.EnTete(qid)
    if not (classe and EstNomDeClasse(enTete, classe)) then return end
    TT.db.quetesClasse = TT.db.quetesClasse or {}
    local e = TT.db.quetesClasse[qid]
    local neuve = not e
    e = e or { classes = {}, races = {} }
    e.titre = titre or e.titre or (TT.QuestName and TT.QuestName(qid))
    e.niveau = tonumber(niveau) or e.niveau
    local lvl = UnitLevel and UnitLevel("player")
    if lvl and (not e.requis or lvl < e.requis) then e.requis = lvl end
    e.classes[classe] = true
    local race = UnitRace and select(2, UnitRace("player"))
    if race then e.races[race] = true end
    local t = Maintenant()
    if not e.donneur then
        if offre and t - offre.t < 120 and (not offre.q or offre.q == qid) then
            e.donneur = { nom = offre.nom, map = offre.map, x = offre.x, y = offre.y }
        else
            local map, x, y = Ici()
            if map then e.donneur = { nom = NomPnj(), map = map, x = x, y = y } end
        end
    end
    if not e.prealable and dernierRendu and t - dernierRendu.t < 180 and e.donneur and dernierRendu.nom and dernierRendu.nom == e.donneur.nom then
        e.prealable = dernierRendu.id
    end
    e.vu = time and time() or nil
    TT.db.quetesClasse[qid] = e
    if neuve then
        local nom = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classe] or classe
        TT:Print(("Quête de classe notée : « %s » (%s). Les routes adaptées la proposeront aux autres personnages de cette classe."):format(e.titre or qid, nom))
        Reproposer()
    end
end

function A.QueteRendue(qid)
    local t = Maintenant()
    local r = (rendre and t - rendre.t < 120 and (not rendre.q or rendre.q == qid)) and rendre or nil
    dernierRendu = { id = qid, nom = r and r.nom or NomPnj(), t = t }
    local e = TT.db and TT.db.quetesClasse and TT.db.quetesClasse[qid]
    if e and not e.receveur then
        if r then e.receveur = { nom = r.nom, map = r.map, x = r.x, y = r.y }
        else
            local map, x, y = Ici()
            if map then e.receveur = { nom = NomPnj(), map = map, x = x, y = y } end
        end
        Reproposer()
    end
end

local veille = CreateFrame and CreateFrame("Frame")
if veille then
    for _, ev in ipairs({ "QUEST_DETAIL", "QUEST_COMPLETE", "QUEST_ACCEPTED", "QUEST_TURNED_IN" }) do pcall(veille.RegisterEvent, veille, ev) end
    veille:SetScript("OnEvent", function(_, event, a1, a2)
        if not TT.db then return end
        local ok, err = pcall(function()
            if event == "QUEST_DETAIL" or event == "QUEST_COMPLETE" then
                local map, x, y = Ici()
                local m = { nom = NomPnj(), map = map, x = x, y = y, q = GetQuestID and GetQuestID() or nil, t = Maintenant() }
                if event == "QUEST_DETAIL" then offre = m else rendre = m end
            elseif event == "QUEST_ACCEPTED" then
                A.QueteAcceptee(TT.QuestIdFrom and TT.QuestIdFrom(a1, a2) or tonumber(a2) or tonumber(a1))
            elseif event == "QUEST_TURNED_IN" then
                A.QueteRendue(tonumber(a1))
            end
        end)
        if not ok and TT.NoterErreur then TT:NoterErreur("QuetesClasse", err) end
    end)
end

--- /trace quetes : les quêtes de classe apprises en jeu.
function TT:ListerQuetesClasse()
    local l = {}
    for q, e in pairs(self.db.quetesClasse or {}) do l[#l + 1] = { q = q, e = e } end
    table.sort(l, function(a, b) return (a.e.requis or 0) < (b.e.requis or 0) end)
    if #l == 0 then self:Print("Aucune quête de classe apprise pour l'instant : elles se notent seules quand tu en prends une que TaverneRoutes ne connaît pas.") return end
    self:Print(("%d quête(s) de classe apprise(s) en jeu :"):format(#l))
    for _, x in ipairs(l) do
        local cl = {}
        for c in pairs(x.e.classes or {}) do cl[#cl + 1] = NomClasse(c) end
        local ou = x.e.donneur and x.e.donneur.nom or "?"
        DEFAULT_CHAT_FRAME:AddMessage(("  %d · %s (niv. %s, %s) · donneur : %s%s"):format(x.q, x.e.titre or "?", tostring(x.e.requis or "?"),
            table.concat(cl, "/"), ou, x.e.receveur and "" or " · pas encore rendue"))
    end
end
