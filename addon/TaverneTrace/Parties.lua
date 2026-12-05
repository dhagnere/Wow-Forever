-- TaverneTrace - plan du guide de 1 à 60 en six parties par faction.
--
-- Tranches tirées de la base de quêtes de Forever (moitié centrale des niveaux de quêtes de chaque zone) :
--   1. Départ (1-12), propre à la zone de départ : nain et gnome à Dun Morogh, orc et troll à Durotar, Zéphras pour les
--      Skyborne ;
--   2. Liaison (12-22), propre à la race : Marche de l'Ouest (humain), Loch Modan (nain, gnome), Sombrivage (elfe de la
--      nuit), les Tarides (orc, troll, tauren), Forêt des Pins argentés (mort-vivant) ;
--   3 à 6. Parties communes à la faction, de dix niveaux (20-30, 30-40, 40-50, 50-60).
-- Chaque partie finit dans une capitale, au niveau d'un jalon de classe (12, 22, 30, 40, 50) : les détours de classe se
-- font à la jointure. Une route enregistrée reçoit sa partie (`A.PartieDe`), qui la nomme (« Partie 3 · … ») ; dans
-- TaverneRoutes, chaque route proposée mène à la partie suivante qui convient au personnage (`TT:Enchainer`), même jouée
-- par un autre personnage.

local _, TT = ...
local A = TT.Adaptation

local P = {}
TT.Parties = P

P.BORNES = { 12, 21, 30, 40, 50, 60 } -- niveau maximal de chaque partie (une route qui le dépasse déborde sur la suivante)

P.PLAN = {
    Alliance = {
        { nom = "Départ", min = 1, max = 12, cartes = { 1429, 1426, 1438, 2521 }, capitale = "Hurlevent, Forgefer ou Darnassus" },
        { nom = "Liaison", min = 12, max = 22, cartes = { 1436, 1432, 1439 }, capitale = "Hurlevent ou Forgefer" },
        { nom = "Commune 20-30", min = 20, max = 30, cartes = { 1433, 1442, 1431, 1440, 1437 }, capitale = "Hurlevent" },
        { nom = "Commune 30-40", min = 30, max = 40, cartes = { 1424, 1443, 1417, 1445, 1418, 1441 }, capitale = "Hurlevent ou Forgefer" },
        { nom = "Commune 40-50", min = 40, max = 50, cartes = { 2548, 2652, 1434, 1444, 1425, 1435, 1427 }, capitale = "Forgefer" },
        { nom = "Commune 50-60", min = 50, max = 60, cartes = { 1449, 1446, 1419, 1447, 1448, 1422, 1428, 2482, 1452, 1451, 1423, 1450 } },
    },
    Horde = {
        { nom = "Départ", min = 1, max = 12, cartes = { 1411, 1412, 1420, 2521 }, capitale = "Orgrimmar, Les Pitons-du-Tonnerre ou Fossoyeuse" },
        { nom = "Liaison", min = 12, max = 22, cartes = { 1413, 1421 }, capitale = "Orgrimmar ou Fossoyeuse" },
        { nom = "Commune 20-30", min = 20, max = 30, cartes = { 1442, 1440, 1424, 1431 }, capitale = "Orgrimmar" },
        { nom = "Commune 30-40", min = 30, max = 40, cartes = { 1441, 1443, 1417, 1445, 1418 }, capitale = "Orgrimmar ou Fossoyeuse" },
        { nom = "Commune 40-50", min = 40, max = 50, cartes = { 2548, 2652, 1434, 1444, 1425, 1435, 1427 }, capitale = "Orgrimmar" },
        { nom = "Commune 50-60", min = 50, max = 60, cartes = { 1449, 1446, 1419, 1447, 1448, 1422, 1428, 2482, 1452, 1451, 1423, 1450 } },
    },
}

-- Zone de liaison de chaque race (partie 2) : celle qui prolonge sa zone de départ
P.LIAISON = { Human = 1436, Dwarf = 1432, Gnome = 1432, NightElf = 1439, Orc = 1413, Troll = 1413, Tauren = 1413, Scourge = 1421 }

local function Faction(g)
    return (g and (g.faction or (A and A.FACTION_RACE[g.race or ""]))) or nil
end

local function Dans(liste, x)
    for _, v in ipairs(liste or {}) do if v == x then return true end end
    return false
end

--- Rang de la partie d'après le niveau seul
function P.RangNiveau(niveau)
    for k, borne in ipairs(P.BORNES) do if (niveau or 1) <= borne then return k end end
    return #P.BORNES
end

--- Partie où l'on est : carte et niveau du personnage (pour l'annonce au démarrage)
function P.PartiePour(faction, carte, niveau)
    local plan = P.PLAN[faction or ""]
    if not plan then return nil end
    local parNiveau = P.RangNiveau(niveau)
    -- une carte de départ ne vaut qu'à un niveau de départ ; ailleurs, la carte tranche entre deux parties voisines
    for k = math.max(1, parNiveau - 1), math.min(#plan, parNiveau + 1) do
        if Dans(plan[k].cartes, carte) and (k > 1 or (niveau or 1) <= A.NIVEAU_DEPART) then return k, plan[k] end
    end
    return parNiveau, plan[parNiveau]
end

--- Parties couvertes par une route : rang de début et rang de fin (nil hors faction connue)
function P.PartieDe(g)
    local faction = Faction(g)
    local plan = P.PLAN[faction or ""]
    if not (plan and g) then return nil end
    local debut
    local premiere
    for _, st in ipairs(g.steps or {}) do if st.map then premiere = st.map break end end
    if Dans(plan[1].cartes, premiere) and (g.minLevel or 1) <= A.NIVEAU_DEPART then
        debut = 1 -- zone de départ ou île de Zéphras, à un niveau de départ
    else
        -- les premières étapes situées décident, sinon le niveau de début
        local votes, vus = {}, 0
        for _, st in ipairs(g.steps or {}) do
            if st.map then
                for k, part in ipairs(plan) do
                    if k > 1 and Dans(part.cartes, st.map) then votes[k] = (votes[k] or 0) + 1 end
                end
                vus = vus + 1
                if vus >= 12 then break end
            end
        end
        local parNiveau, meilleur, n = P.RangNiveau(g.minLevel), nil, 0
        for k, v in pairs(votes) do
            -- une carte partagée par deux parties (Hautebrande) se range près du niveau de la route
            if math.abs(k - parNiveau) <= 1 and (v > n or (v == n and k == parNiveau)) then meilleur, n = k, v end
        end
        debut = meilleur or math.max(2, parNiveau)
    end
    local fin = math.max(debut, P.RangNiveau(g.maxLevel or g.minLevel))
    if debut == 1 and fin == 1 and (g.maxLevel or 1) > P.BORNES[1] then fin = 2 end
    return debut, fin, plan[debut], plan[fin]
end

--- Préfixe du nom : « Partie 3 · » ou « Parties 1-2 · »
function P.Prefixe(g)
    local debut, fin = P.PartieDe(g)
    if not debut then return "" end
    if fin and fin > debut then return ("Parties %d-%d · "):format(debut, fin) end
    return ("Partie %d · "):format(debut)
end

local function RacesDe(g)
    return g.races or (A and A.Races and A.Races(g)) or {}
end

--- Dans TaverneRoutes : chaque route TaverneTrace mène à la partie suivante qui convient au personnage connecté.
--- Une route qui a déjà sa suite (chaîne de séances) la garde. La suite choisie : la partie juste après la fin de la
--- route, ouverte à la race du personnage ; pour la liaison, celle de sa race d'abord ; puis l'ordre de TaverneRoutes
--- (même race et même classe d'abord, voir TT:Ordonner). Sans partie suivante enregistrée, la route reste la dernière.
function TT:Enchainer()
    local PK = _G.TaverneRoutes
    if not (PK and PK.guides and PK.guideOrder) then return end
    local race = UnitRace and select(2, UnitRace("player"))
    local candidates = {}
    for _, id in ipairs(PK.guideOrder) do
        local g = PK.guides[id]
        if type(id) == "string" and id:find("^trace%-") and g and g.kind ~= "partie" then
            local debut, fin = P.PartieDe(g)
            if debut then candidates[#candidates + 1] = { id = id, g = g, debut = debut, fin = fin } end
        end
    end
    local function suite(c)
        for rang = c.fin + 1, #P.BORNES do
            local choix, repli
            for _, d in ipairs(candidates) do
                if d.id ~= c.id and d.debut == rang and (not race or Dans(RacesDe(d.g), race) or #RacesDe(d.g) == 0) then
                    local premiere
                    for _, st in ipairs(d.g.steps or {}) do if st.map then premiere = st.map break end end
                    if rang ~= 2 or not race or premiere == P.LIAISON[race] then choix = choix or d.id end
                    repli = repli or d.id
                end
            end
            if choix or repli then return choix or repli end
        end
    end
    for _, c in ipairs(candidates) do
        local g = c.g
        if g.nextAuto or not (g.next and PK.guides[g.next]) then
            local s = suite(c)
            g.next, g.nextAuto = s, s and true or nil
        end
    end
end

--- À l'arrêt d'un enregistrement et au démarrage : quelle partie
function TT:AnnoncerPartie(g)
    local debut, fin, p1, p2 = P.PartieDe(g)
    if not debut then return end
    local texte = fin > debut and ("parties %d-%d (%s → %s)"):format(debut, fin, p1.nom, p2.nom) or ("partie %d (%s)"):format(debut, p1.nom)
    self:Print(("Route rangée en %s du guide %s, sur 6."):format(texte, Faction(g)))
end

function TT:AnnoncerPartieEnCours()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local carte = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local k, part = P.PartiePour(faction, carte, UnitLevel and UnitLevel("player"))
    if not k then return end
    local fin = part.capitale and (", jusqu'à " .. part.capitale) or ""
    self:Print(("Tu enregistres la partie %d du guide %s : %s, niveaux %d à %d%s."):format(k, faction, part.nom, part.min, part.max, fin))
end

--- Couverture partie par partie : quelles parties ont au moins une route (et, pour départ et liaison, quelles races)
function P.Couverture(routes, faction)
    local plan = P.PLAN[faction or ""]
    if not plan then return nil end
    local faites = {}
    for _, g in pairs(routes or {}) do
        if Faction(g) == faction then
            local debut, fin = P.PartieDe(g)
            if debut then for k = debut, fin do faites[k] = true end end
        end
    end
    local n = 0
    for k = 1, #plan do if faites[k] then n = n + 1 end end
    return { faites = faites, n = n, total = #plan }
end

---------------------------------------------------------------------------
-- Feuille de route : une ligne par partie, avec la meilleure route enregistrée pour le personnage connecté
---------------------------------------------------------------------------

local NOMS_ZONES_DEPART_RACE = {
    Human = "Forêt d'Elwynn", Dwarf = "Dun Morogh", Gnome = "Dun Morogh", NightElf = "Teldrassil",
    Orc = "Durotar", Troll = "Durotar", Tauren = "Mulgore", Scourge = "Clairières de Tirisfal", Skyborne = "Île de Zéphras",
}
local NOMS_LIAISON = { [1436] = "Marche de l'Ouest", [1432] = "Loch Modan", [1439] = "Sombrivage", [1413] = "Les Tarides", [1421] = "Forêt des Pins argentés" }

--- Conseil pour une partie sans route
function P.Conseil(k, race)
    if k == 1 then return "à enregistrer : départ de " .. (NOMS_ZONES_DEPART_RACE[race or ""] or "ta zone de départ") end
    if k == 2 then
        local l = NOMS_LIAISON[P.LIAISON[race or ""] or 0]
        return "à enregistrer : liaison " .. (l and ("par " .. l) or "de ta race")
    end
    return "à enregistrer, de préférence avec un chasseur (route la plus simple à adapter)"
end

--- Lignes de la feuille de route : { rang, partie, route, etat = "toi" | "adaptee" | nil, conseil }
function P.FeuilleDeRoute(routes, faction, race, classe)
    local plan = P.PLAN[faction or ""]
    if not plan then return {} end
    local lignes = {}
    for k, part in ipairs(plan) do
        local meilleur, note
        for _, g in pairs(routes or {}) do
            local debut, fin = P.PartieDe(g)
            if debut and Faction(g) == faction and debut <= k and k <= fin then
                local races = RacesDe(g)
                if not race or #races == 0 or Dans(races, race) then
                    local premiere
                    for _, st in ipairs(g.steps or {}) do if st.map then premiere = st.map break end end
                    local n = (g.race == race and g.classe == classe) and 0 or (g.classe == classe) and 1 or (g.race == race) and 2 or 3
                    if k == 2 and race and premiere ~= P.LIAISON[race] then n = n + 4 end -- la liaison de sa race d'abord
                    local t = TT.DateRoute and TT.DateRoute(g) or 0
                    if not meilleur or n < note or (n == note and t > (TT.DateRoute and TT.DateRoute(meilleur) or 0)) then
                        meilleur, note = g, n
                    end
                end
            end
        end
        lignes[#lignes + 1] = {
            rang = k, partie = part, route = meilleur,
            etat = meilleur and ((meilleur.race == race and meilleur.classe == classe) and "toi" or "adaptee") or nil,
            conseil = not meilleur and P.Conseil(k, race) or nil,
        }
    end
    return lignes
end

--- Charger la route d'une partie dans TaverneRoutes
function TT:ChargerPartie(k)
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local race = UnitRace and select(2, UnitRace("player"))
    local classe = UnitClass and select(2, UnitClass("player"))
    local l = P.FeuilleDeRoute(self.db.routes, faction, race, classe)[tonumber(k) or 0]
    if not l then self:Print("Partie inconnue : de 1 à 6.") return end
    if not l.route then self:Print(("Partie %d : %s."):format(l.rang, l.conseil)) return end
    self:LoadRoute(l.route.id)
end

--- /trace feuille : la feuille de route dans le chat (la fenêtre s'ouvre depuis « Mes routes »)
function TT:FeuilleDansLeChat()
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local race = UnitRace and select(2, UnitRace("player"))
    local classe = UnitClass and select(2, UnitClass("player"))
    self:Print("Feuille de route " .. tostring(faction) .. " (/trace partie <n> pour charger) :")
    for _, l in ipairs(P.FeuilleDeRoute(self.db.routes, faction, race, classe)) do
        local p = l.partie
        local t = l.route and ((l.route.name or l.route.id) .. (l.etat == "toi" and " — jouée par toi" or (" — jouée par " .. (TT.Personnage and TT.Personnage(l.route) or "un autre personnage"))))
            or l.conseil
        self:Print(("  %d. %s (%d-%d) : %s"):format(l.rang, p.nom, p.min, p.max, t))
    end
end
