-- TaverneTrace - le guide de 1 à 60 en tranches et en chapitres.
--
-- Cinq tranches par faction (1-20, 20-30, 30-40, 40-50, 50-60), et dans chacune de courts chapitres, coupés dans les
-- routes jouées là où la zone principale change pour de bon : « 14-15 Marche de l'Ouest », « 27-29 Les Paluns/Contreforts
-- de Hautebrande », « 34-35 Vallée de Strangleronce I ». Un aller-retour de quelques étapes ne coupe pas ; une étape en
-- capitale reste avec la zone qu'elle termine. Rien n'est recopié d'un autre guide : les chapitres sont ceux de la route.
--
-- Races servies, chapitre par chapitre : une route qui commence dans une zone de départ donne aux races qui y démarrent
-- les chapitres joués avant le niveau 14 dans une zone de départ (« 11-12 Forêt d'Elwynn (Nain/Gnome) ») ; tous les autres servent toute la
-- faction, Skyborne compris. Un humain fait donc ses chapitres d'Elwynn, puis rejoint la route d'un nain à « 14-15 Marche
-- de l'Ouest ».
--
-- Dans TaverneRoutes, chaque chapitre est une route (copie adaptée à la classe et à la race du personnage), enchaînée au
-- chapitre suivant de la même route, puis au chapitre d'une autre route qui commence là où elle finit (`TT:Enchainer`).

local _, TT = ...
local A = TT.Adaptation

local P = {}
TT.Parties = P

P.TRANCHES = { { 1, 20 }, { 20, 30 }, { 30, 40 }, { 40, 50 }, { 50, 60 } }
P.FIN_RACE = 14       -- chapitres propres à la race : commencés avant ce niveau, dans une zone de départ, sur une route partie d'une zone de départ
P.MIN_ETAPES = 4      -- une zone traversée en moins d'étapes situées ne fait pas un chapitre
P.CAPITALES = { [1453] = true, [1455] = true, [1457] = true, [1454] = true, [1456] = true, [1458] = true }
local ZEPHRAS = 2521

-- Vallées de départ : sur la même carte que leur zone, le jeu ne les distingue que par la sous-zone. Une route enregistrée
-- depuis la 1.9.2 note la sous-zone de chaque étape (`sz`) ; pour les plus anciennes, la vallée se reconnaît à
-- l'emplacement des étapes (rectangle approximatif sur la carte, en coordonnées 0-100). Le nom affiché est celui de la
-- sous-zone relevée en jeu quand elle existe.
P.VALLEES = {
    [1426] = { nom = "Vallée des Frigères", x1 = 18, x2 = 35, y1 = 60, y2 = 84 },       -- Dun Morogh
    [1429] = { nom = "Vallée de Comté-du-Nord", x1 = 40, x2 = 58, y1 = 22, y2 = 46 },   -- Forêt d'Elwynn
    [1438] = { nom = "Sombrevallon", x1 = 50, x2 = 66, y1 = 28, y2 = 50 },              -- Teldrassil
    [1411] = { nom = "Vallée des Épreuves", x1 = 38, x2 = 53, y1 = 58, y2 = 80 },       -- Durotar
    [1412] = { nom = "Camp Narache", x1 = 34, x2 = 58, y1 = 70, y2 = 96 },              -- Mulgore
    [1420] = { nom = "Le Glas", x1 = 26, x2 = 40, y1 = 56, y2 = 76 },                   -- Clairières de Tirisfal
}
P.ECART_VALLEE = 4    -- un chapitre de plus de 4 niveaux dans une zone de départ est coupé à la sortie de sa vallée

local NOMS_RACES = A and A.NOMS_RACES or {}

local function Dans(liste, x)
    for _, v in ipairs(liste or {}) do if v == x then return true end end
    return false
end

local function Faction(g)
    return (g and (g.faction or (A and A.FACTION_RACE[g.race or ""]))) or nil
end

local function NomCarte(m)
    return (TT.NomCarte and TT.NomCarte(m)) or (m and ("carte " .. m)) or "?"
end

--- Tranche d'un niveau de début (1 à 5)
function P.Tranche(niveau)
    for k, t in ipairs(P.TRANCHES) do if (niveau or 1) < t[2] then return k end end
    return #P.TRANCHES
end

local function PremiereCarte(g)
    for _, st in ipairs(g.steps or {}) do if st.map then return st.map end end
end

--- La route part-elle d'une zone de départ (ou de Zéphras), à un niveau de départ ?
local function PartDeDepart(g)
    local m = PremiereCarte(g)
    return ((A and A.ZONES_DEPART[m or 0]) or m == ZEPHRAS) and (g.minLevel or 1) <= (A and A.NIVEAU_DEPART or 12)
end

local function RacesDepart(g)
    local m = PremiereCarte(g)
    if m == ZEPHRAS or not (A and A.BITS_RACES[g.race or ""]) then return { "Skyborne", g.race } end
    local out, vu = {}, {}
    for _, r in ipairs(A.ZONES_DEPART[m] or {}) do
        if A.FACTION_RACE[r] == A.FACTION_RACE[g.race] then out[#out + 1] = r; vu[r] = true end
    end
    if not vu[g.race] then out[#out + 1] = g.race end
    return out
end

local function RacesFaction(g)
    local out = {}
    for _, r in ipairs((A and A.FACTIONS[Faction(g) or ""]) or { g.race }) do out[#out + 1] = r end
    out[#out + 1] = "Skyborne"
    return out
end

--- Chapitres d'une route : { i, j (rangs des étapes), debut, fin (niveaux), cartes = { [carte] = étapes }, principale,
--- nom, races, propreRace, tranche }
function P.Chapitres(g)
    local steps = g.steps or {}
    if #steps == 0 then return {} end
    -- niveau atteint avant chaque étape (les étapes « niveau » le font monter)
    local niv, cur = {}, g.minLevel or 1
    for i, st in ipairs(steps) do
        niv[i] = cur
        if st.level and st.level > cur then cur = st.level end
    end
    local niveauFinal = math.max(cur, g.maxLevel or cur)
    -- 1. suites d'étapes sur la même carte (capitale et étape sans carte restent avec la suite en cours)
    local suites, courante = {}, nil
    for i, st in ipairs(steps) do
        local m = st.map
        if m and not P.CAPITALES[m] then
            if courante and courante.carte == m then
                courante.j, courante.cartes[m] = i, courante.cartes[m] + 1
            else
                courante = { carte = m, i = courante and courante.j + 1 or 1, j = i, cartes = { [m] = 1 } }
                suites[#suites + 1] = courante
            end
        elseif courante then
            courante.j = i
        end
    end
    if #suites == 0 then suites[1] = { carte = PremiereCarte(g), i = 1, j = #steps, cartes = {} } end
    suites[1].i, suites[#suites].j = 1, #steps
    local function poids(c) local n = 0 for _, v in pairs(c.cartes) do n = n + v end return n end
    local function principale(c)
        local best, n = c.carte, -1
        for m, v in pairs(c.cartes) do if v > n or (v == n and m == c.carte) then best, n = m, v end end
        return best
    end
    local function fondre(a, b) -- b dans a
        a.i, a.j = math.min(a.i, b.i), math.max(a.j, b.j)
        for m, v in pairs(b.cartes) do a.cartes[m] = (a.cartes[m] or 0) + v end
        a.carte = principale(a)
    end
    -- 2. une zone à peine traversée rejoint la précédente (ou la suivante au tout début) ; deux voisines de même zone
    -- principale ne font qu'un chapitre
    local change = true
    while change and #suites > 1 do
        change = false
        for k, c in ipairs(suites) do
            if poids(c) < P.MIN_ETAPES then
                if k > 1 then fondre(suites[k - 1], c) else fondre(suites[2], c) end
                table.remove(suites, k)
                change = true
                break
            end
        end
        if not change then
            for k = 2, #suites do
                if suites[k].carte == suites[k - 1].carte then
                    fondre(suites[k - 1], suites[k]); table.remove(suites, k); change = true
                    break
                end
            end
        end
    end
    -- 3. vallée de départ : un chapitre de plus de P.ECART_VALLEE niveaux dans une zone de départ est coupé là où l'on
    -- quitte la vallée pour de bon (le point qui laisse le plus d'étapes dans la vallée avant et hors de la vallée après)
    local function finNiveau(k) return (k < #suites) and niv[suites[k + 1].i] or niveauFinal end
    local k = 1
    while k <= #suites do
        local c = suites[k]
        local v = P.VALLEES[c.carte]
        if v and finNiveau(k) - niv[c.i] > P.ECART_VALLEE then
            local situees = {}
            for i = c.i, c.j do
                local st = steps[i]
                if st.map == c.carte and (st.sz or (type(st.at) == "table" and st.at[1])) then situees[#situees + 1] = i end
            end
            local function dansRectangle(st)
                local at = st.at
                return type(at) == "table" and at[1] and at[2] and at[1] >= v.x1 and at[1] <= v.x2 and at[2] >= v.y1 and at[2] <= v.y2
            end
            -- sous-zone de la vallée : la plus fréquente parmi les étapes situées dans le rectangle
            local compte = {}
            for _, i in ipairs(situees) do
                local st = steps[i]
                if st.sz and dansRectangle(st) then compte[st.sz] = (compte[st.sz] or 0) + 1 end
            end
            local vsz, n = nil, 0
            for nom, x in pairs(compte) do if x > n then vsz, n = nom, x end end
            -- une étape est dans la vallée par sa sous-zone relevée, sinon par son emplacement
            local function dedans(i)
                local st = steps[i]
                if st.sz and vsz then return st.sz == vsz end
                return dansRectangle(st) and true or false
            end
            local avant, apres, total = {}, {}, #situees
            local inside = 0
            for p, i in ipairs(situees) do
                if dedans(i) then inside = inside + 1 end
                avant[p] = inside
            end
            local coupe, score = nil, -1
            for p = P.MIN_ETAPES, total - P.MIN_ETAPES do
                local hors = (total - p) - (inside - avant[p])
                local sc = avant[p] + hors
                if avant[p] >= P.MIN_ETAPES and sc > score then coupe, score = p, sc end
            end
            if coupe and score >= total * 0.8 then
                local iCoupe = situees[coupe + 1]
                local a = { carte = c.carte, i = c.i, j = iCoupe - 1, cartes = { [c.carte] = coupe }, vallee = vsz or v.nom }
                local b = { carte = c.carte, i = iCoupe, j = c.j, cartes = {} }
                for m, x in pairs(c.cartes) do b.cartes[m] = x end
                b.cartes[c.carte] = math.max(1, (b.cartes[c.carte] or 0) - coupe)
                suites[k] = a
                table.insert(suites, k + 1, b)
                k = k + 1
            end
        end
        k = k + 1
    end
    -- 4. niveaux, races, noms
    local depart = PartDeDepart(g)
    local racesDepart, racesFaction = RacesDepart(g), RacesFaction(g)
    local premiere = PremiereCarte(g)
    local chapitres = {}
    for k, c in ipairs(suites) do
        local debut = niv[c.i]
        local fin = (k < #suites) and niv[suites[k + 1].i] or niveauFinal
        if fin < debut then fin = debut end
        -- réservé aux races de la route : chapitre commencé avant P.FIN_RACE et joué dans une zone de départ (la sienne,
        -- ou celle d'une autre race, qui a la sienne) ; ailleurs (Loch Modan, Marche de l'Ouest, Les Carmines…), les
        -- quêtes sont ouvertes à toute la faction et le chapitre aussi
        local zoneDepart = (A and A.ZONES_DEPART[c.carte]) or c.carte == ZEPHRAS
        local propre = depart and debut < P.FIN_RACE and zoneDepart and true or false
        -- zones du nom : la principale, et la seconde si elle pèse au moins un quart
        local triees = {}
        for m, v in pairs(c.cartes) do triees[#triees + 1] = { m = m, v = v } end
        table.sort(triees, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.m < b.m end)
        local zones = { c.vallee or NomCarte(c.carte) }
        if not c.vallee and triees[2] and triees[2].v * 4 >= (triees[1] and triees[1].v or 0) then
            local second = triees[1].m == c.carte and triees[2].m or triees[1].m
            zones[2] = NomCarte(second)
        end
        chapitres[#chapitres + 1] = {
            i = c.i, j = c.j, debut = debut, fin = fin, cartes = c.cartes, principale = c.carte,
            zone = table.concat(zones, "/"), propreRace = propre or nil,
            races = propre and racesDepart or racesFaction, tranche = P.Tranche(debut),
            horsDepart = (propre and c.carte ~= premiere) or nil,
        }
    end
    -- une zone qui revient dans la même tranche : I, II, III
    local vus = {}
    for _, c in ipairs(chapitres) do
        local cle = c.tranche .. "|" .. c.zone
        vus[cle] = (vus[cle] or 0) + 1
        c.rangZone = vus[cle]
    end
    local ROMAINS = { "I", "II", "III", "IV", "V", "VI" }
    for _, c in ipairs(chapitres) do
        local niveaux = (c.debut == c.fin) and tostring(c.debut) or (c.debut .. "-" .. c.fin)
        local nom = niveaux .. " " .. c.zone
        if vus[c.tranche .. "|" .. c.zone] > 1 then nom = nom .. " " .. (ROMAINS[c.rangZone] or c.rangZone) end
        if c.horsDepart then
            local r = {}
            for _, x in ipairs(c.races) do if x ~= "Skyborne" then r[#r + 1] = NOMS_RACES[x] or x end end
            if #r > 0 then nom = nom .. " (" .. table.concat(r, "/") .. ")" end
        end
        c.nom = nom
    end
    return chapitres
end

---------------------------------------------------------------------------
-- Nettoyage des étapes (la route enregistrée n'est jamais modifiée : tout se fait sur des copies)
---------------------------------------------------------------------------

local function Liste(v)
    if type(v) == "table" then return v end
    if v then return { v } end
    return {}
end

local AUTRES = { "manual", "level", "fly", "vol", "hearth", "bind", "use", "note", "detour", "kind" }
local function AutreContenu(st)
    for _, k in ipairs(AUTRES) do if st[k] then return true end end
    return false
end

local function CopieEtape(st)
    local c = {}
    for k, v in pairs(st) do c[k] = v end
    return c
end

--- Étapes notées depuis la fenêtre du guide suivi (`source = "rxp"`) : on ne garde que ce que TaverneTrace a vu se
--- produire ailleurs dans la route (quête prise, objectif, quête rendue) ; une quête prise deux fois, un objectif d'une
--- quête absente du journal ou une quête déjà rendue sont retirés ; une étape de la fenêtre sans quête confirmée
--- (achat, entraînement, lieu d'un autre continent) disparaît. Chaque copie garde son rang d'origine (`_orig`).
function P.Nettoyer(g)
    local vuPris, vuRendu = {}, {}
    for _, st in ipairs(g.steps or {}) do
        if st.source ~= "rxp" then
            for _, q in ipairs(Liste(st.accept)) do vuPris[q] = true end
            for _, q in ipairs(Liste(st.turnin)) do vuRendu[q] = true end
        end
    end
    local pris, rendus, steps, retirees = {}, {}, {}, 0
    local noteEnAttente
    for i, st in ipairs(g.steps or {}) do
        local rxp = st.source == "rxp"
        local avait = st.accept or st.turnin or st.complete
        local t, a, c = {}, {}, {}
        for _, q in ipairs(Liste(st.turnin)) do
            if (not rxp or vuRendu[q]) and not rendus[q] then t[#t + 1] = q; rendus[q] = true; pris[q] = nil end
        end
        for _, q in ipairs(Liste(st.accept)) do
            -- une prise vue seulement dans la fenêtre reste si TaverneTrace a vu la quête prise ou rendue
            if (not rxp or vuPris[q] or vuRendu[q]) and not pris[q] and not rendus[q] then a[#a + 1] = q; pris[q] = true end
        end
        for _, q in ipairs(Liste(st.complete)) do
            if pris[q] or (not rxp and not rendus[q] and not vuPris[q]) then c[#c + 1] = q end
        end
        local garde
        if avait then garde = (#t + #a + #c > 0) or (not rxp and AutreContenu(st))
        else garde = not rxp end
        -- étape retirée par TT.CorrigerVoyages (faux « Embarquer », noté là où l'on attendait chez un marchand)
        if st.retire and not avait then garde = false end
        if garde then
            local cp = CopieEtape(st)
            cp.turnin = (#t > 0) and t or nil
            cp.accept = (#a > 0) and a or nil
            cp.complete = (#c > 0) and c or nil
            if not cp.complete then cp.obj = nil end
            cp._orig = i
            -- remarque écrite à une étape retirée : reportée sur la suivante gardée
            if noteEnAttente and not cp.note then cp.note = noteEnAttente end
            noteEnAttente = nil
            steps[#steps + 1] = cp
        else
            retirees = retirees + 1
            if st.retire and st.note then noteEnAttente = st.note end
        end
    end
    local n = {}
    for k, v in pairs(g) do n[k] = v end
    n.steps, n.nettoyage = steps, retirees
    return n
end

--- Quêtes commencées dans un chapitre réservé à d'autres races (ou que le chemin du personnage saute, `joue`) puis
--- poursuivies dans un chapitre qu'il joue :
--- reprises dans le chapitre ouvert (prise et objectifs, juste avant leur premier usage) quand c'est la même zone,
--- sinon retirées de ses chapitres, avec les quêtes qui en dépendent. Même chose pour une quête préalable rendue
--- dans un chapitre réservé (Des gnolls encombrants avant L'appréciation du danger).
function P.ReprendreOrphelines(guides, race, W, joue)
    if not race then return 0, 0 end
    local function ouvert(cg)
        if joue then return joue(cg) end
        local r = cg.racesFixees
        return not r or Dans(r, race)
    end
    -- ce qui se fait dans les chapitres fermés
    local ferme = {}
    for _, cg in ipairs(guides) do
        if not ouvert(cg) then
            for _, st in ipairs(cg.steps) do
                for _, champ in ipairs({ "accept", "complete", "turnin" }) do
                    for _, q in ipairs(Liste(st[champ])) do
                        local f = ferme[q] or { etapes = {} }
                        ferme[q] = f
                        f[champ] = true
                        f.etapes[#f.etapes + 1] = st
                    end
                end
            end
        end
    end
    local connu, rendu, retirer, reprises, retirees = {}, {}, {}, 0, 0
    for _, cg in ipairs(guides) do
        if ouvert(cg) then
            local cartes = {}
            for _, st in ipairs(cg.steps) do if st.map then cartes[st.map] = true end end
            local nouvelles = {}
            local function reprendre(q, avecRendu)
                local f = ferme[q]
                local ici = false
                for _, st in ipairs(f.etapes) do if st.map and cartes[st.map] then ici = true end end
                if not ici then return false end
                for _, st in ipairs(f.etapes) do
                    local cp = CopieEtape(st)
                    cp.accept = Dans(Liste(st.accept), q) and { q } or nil
                    cp.complete = Dans(Liste(st.complete), q) and { q } or nil
                    cp.turnin = (avecRendu and Dans(Liste(st.turnin), q)) and { q } or nil
                    cp.manual, cp.level, cp.fly, cp.vol, cp.hearth, cp.bind, cp._orig, cp.reprise = nil, nil, nil, nil, nil, nil, nil, true
                    if cp.accept or cp.complete or cp.turnin then nouvelles[#nouvelles + 1] = cp end
                end
                connu[q] = true
                if avecRendu then rendu[q] = true end
                reprises = reprises + 1
                return true
            end
            for _, st in ipairs(cg.steps) do
                for _, q in ipairs(Liste(st.accept)) do
                    local e = W and W[q]
                    local pre = {}
                    for _, p in ipairs((e and e[5]) or {}) do pre[#pre + 1] = p end
                    local un = (e and e[6]) or {}
                    if #un > 0 then
                        local ok = false
                        for _, p in ipairs(un) do if rendu[p] or not (ferme[p] and ferme[p].turnin) then ok = true end end
                        if not ok then pre[#pre + 1] = un[1] end
                    end
                    for _, p in ipairs(pre) do
                        if ferme[p] and ferme[p].turnin and not rendu[p] and not retirer[p] then
                            if not reprendre(p, true) then retirer[q] = true end
                        elseif retirer[p] then retirer[q] = true end
                    end
                    connu[q] = true
                end
                for _, champ in ipairs({ "complete", "turnin" }) do
                    for _, q in ipairs(Liste(st[champ])) do
                        if not connu[q] and ferme[q] and ferme[q].accept and not retirer[q] then
                            if not reprendre(q, false) then retirer[q] = true end
                        end
                        if champ == "turnin" then rendu[q] = true end
                    end
                end
                for _, cp in ipairs(nouvelles) do st._avant = st._avant or {}; table.insert(st._avant, cp) end
                nouvelles = {}
            end
        end
    end
    -- application : étapes reprises insérées, quêtes retirées
    for _, cg in ipairs(guides) do
        if ouvert(cg) then
            local steps = {}
            for _, st in ipairs(cg.steps) do
                for _, cp in ipairs(st._avant or {}) do steps[#steps + 1] = cp end
                st._avant = nil
                local avait = st.accept or st.turnin or st.complete
                local function filtre(v)
                    local l = {}
                    for _, q in ipairs(Liste(v)) do if not retirer[q] then l[#l + 1] = q else retirees = retirees + 1 end end
                    return (#l > 0) and l or nil
                end
                st.accept, st.complete, st.turnin = filtre(st.accept), filtre(st.complete), filtre(st.turnin)
                if not avait or st.accept or st.turnin or st.complete or AutreContenu(st) then steps[#steps + 1] = st end
            end
            cg.steps = steps
        end
    end
    return reprises, retirees
end

--- Les chapitres d'une route, prêts pour TaverneRoutes : une route par chapitre, suivante enchaînée. Avec une race,
--- les quêtes commencées dans un chapitre fermé à cette race sont reprises ou retirées (P.ReprendreOrphelines).
function P.GuidesChapitres(g, race, W)
    local propre = P.Nettoyer(g)
    local chapitres = P.Chapitres(propre)
    local out = {}
    for k, c in ipairs(chapitres) do
        local steps = {}
        for i = c.i, c.j do steps[#steps + 1] = propre.steps[i] end
        out[k] = {
            id = g.id .. "-ch" .. k, name = c.nom, nomBase = c.nom,
            race = g.race, raceNom = g.raceNom, classe = g.classe, classeNom = g.classeNom, faction = g.faction,
            minLevel = c.debut, maxLevel = c.fin, debut = g.debut, startedAt = g.startedAt, prive = g.prive,
            steps = steps, quests = g.quests, notes = g.notes, racesFixees = c.races,
            chapitre = { base = g.id, rang = k, total = #chapitres,
                i = propre.steps[c.i] and propre.steps[c.i]._orig or c.i,
                j = propre.steps[c.j] and propre.steps[c.j]._orig or c.j, tranche = c.tranche,
                nom = c.nom, propreRace = c.propreRace, dernier = (k == #chapitres) or nil },
            next = (k < #chapitres) and (g.id .. "-ch" .. (k + 1)) or nil,
        }
    end
    if race then P.ReprendreOrphelines(out, race, W) end
    return out
end

--- Enregistre les chapitres d'une route dans TaverneRoutes (à la place de la route entière)
function TT:EnregistrerChapitres(g, kind)
    local PK = _G.TaverneRoutes
    if not (PK and PK.RegisterGuide) then return false end
    self.chapitresDe = self.chapitresDe or {}
    local avant = self.chapitresDe[g.id] or {}
    local liste = {}
    local race = UnitRace and select(2, UnitRace("player"))
    for _, cg in ipairs(P.GuidesChapitres(g, race, PK.worldQuests)) do
        local reg = self.Adaptation and self.Adaptation.PourPersonnage(cg, PK) or cg
        reg.chapitre, reg.racesFixees = cg.chapitre, cg.racesFixees
        if reg.next == nil then reg.next = cg.next end
        reg.kind = kind
        local ok = pcall(PK.RegisterGuide, PK, reg)
        if ok then
            liste[#liste + 1] = { id = reg.id, i = cg.chapitre.i, j = cg.chapitre.j }
            if PK.currentGuide and PK.currentGuide.id == reg.id then PK.currentGuide = reg end
        end
    end
    self.chapitresDe[g.id] = liste
    local garde = {}
    for _, c in ipairs(liste) do garde[c.id] = true end
    for _, c in ipairs(avant) do if not garde[c.id] then self:UnregisterGuide(c.id) end end
    -- la route entière n'est plus proposée : ses chapitres la remplacent (un personnage qui la suivait passe au chapitre
    -- où il en est)
    local suivie = PK.char and PK.char.guideId == g.id
    local enCours = PK.currentGuide and PK.currentGuide.id == g.id
    local etape = PK.char and PK.char.stepIndex or 1
    if PK.guides and PK.guides[g.id] then
        local garder = self.chapitresDe[g.id]
        self.chapitresDe[g.id] = nil
        self:UnregisterGuide(g.id)
        self.chapitresDe[g.id] = garder
    end
    if suivie and liste[1] then
        local cid, n = self:ChapitreContenant(g.id, type(etape) == "number" and etape or 1)
        -- jamais vers un chapitre réservé à d'autres races (07/12/2026 : un démoniste humain de niveau 3 se retrouvait
        -- sur « 12-13 Forêt d'Elwynn (Nain/Gnome) ») : TaverneRoutes cherche alors lui-même la bonne route jouée
        local c = PK.guides and PK.guides[cid]
        local raceJouee = UnitRace and select(2, UnitRace("player"))
        local ouvert = not (c and c.races and raceJouee)
        if not ouvert then for _, r in ipairs(c.races) do if r == raceJouee then ouvert = true end end end
        if ouvert then
            PK.char.guideId, PK.char.stepIndex = cid, n
            if enCours and PK.LoadGuide then pcall(PK.LoadGuide, PK, cid, n) end
        else
            PK.char.guideId, PK.char.stepIndex, PK.char.manualGuide = nil, 1, nil
            if PK.AutoSelectGuide then pcall(PK.AutoSelectGuide, PK, true) end
        end
    end
    return true
end

--- Chapitre qui contient l'étape n d'une route (pour charger une route à la bonne étape)
function TT:ChapitreContenant(baseId, n)
    local l = (self.chapitresDe or {})[baseId]
    if not (l and l[1]) then return nil end
    -- le dernier chapitre qui commence avant l'étape visée, puis la première de ses étapes venue de cette étape ou
    -- d'une suivante (les étapes retirées au nettoyage n'ont plus de place)
    local choix = l[1]
    for _, c in ipairs(l) do if c.i <= n then choix = c end end
    local PK = _G.TaverneRoutes
    local g = PK and PK.guides and PK.guides[choix.id]
    if g and g.steps then
        for k, st in ipairs(g.steps) do if st._orig and st._orig >= n then return choix.id, k end end
    end
    return choix.id, 1
end

--- Dans TaverneRoutes : le dernier chapitre d'une route mène au chapitre d'une autre route qui commence là où il finit,
--- ouvert à la race du personnage (un humain passe de « 5-12 Forêt d'Elwynn » à « 14-15 Marche de l'Ouest » de la route
--- d'un nain). En cas d'égalité, l'ordre de TaverneRoutes : même race et même classe d'abord (TT:Ordonner).
function TT:Enchainer()
    local PK = _G.TaverneRoutes
    if not (PK and PK.guides and PK.guideOrder) then return end
    local race = UnitRace and select(2, UnitRace("player"))
    local chapitres = {}
    for _, id in ipairs(PK.guideOrder) do
        local g = PK.guides[id]
        if type(id) == "string" and id:find("^trace%-") and g and g.chapitre and g.kind ~= "partie" then
            chapitres[#chapitres + 1] = { id = id, g = g }
        end
    end
    local function ouvert(g)
        local r = g.racesFixees or g.races
        return not race or not r or #r == 0 or Dans(r, race)
    end
    -- un chapitre réservé à d'autres races est sauté : la suite va au prochain chapitre ouvert de la même route, ou,
    -- s'il n'y en a plus, au chapitre d'une autre route comme pour le dernier
    for _, c in ipairs(chapitres) do
        local g = c.g
        if not g.nextAuto then
            local n = g.next
            local vus = {}
            while n and PK.guides[n] and not ouvert(PK.guides[n]) and not vus[n] do vus[n] = true; n = PK.guides[n].next end
            g.next = (n and PK.guides[n]) and n or nil
            g.finOuverte = (g.next == nil) or nil
        end
    end
    for _, c in ipairs(chapitres) do
        local g = c.g
        if (g.chapitre.dernier or g.finOuverte) and (g.nextAuto or not (g.next and PK.guides[g.next])) then
            local fin, meilleur, ecart = g.maxLevel or 1, nil, nil
            for _, d in ipairs(chapitres) do
                local h = d.g
                if h.chapitre.base ~= g.chapitre.base and ouvert(h) and (h.minLevel or 1) > (g.minLevel or 1)
                    and (h.minLevel or 1) >= fin - 2 and (h.minLevel or 1) <= fin + 3 then
                    local e = math.abs((h.minLevel or 1) - fin)
                    if not ecart or e < ecart then meilleur, ecart = d.id, e end
                end
            end
            g.next, g.nextAuto = meilleur, meilleur and true or nil
            -- la suite commence plus haut (12 → 13) : les quêtes de classe des niveaux entre les deux entrent à la fin
            -- de ce chapitre, sinon aucun chapitre ne les proposerait
            local suite = meilleur and PK.guides[meilleur]
            if suite and (suite.minLevel or 1) > fin and g.adaptee and A and A.Adapter then
                local cg = { id = g.id, steps = g.steps, quests = g.quests, classe = g.classeOrigine or g.classe,
                    race = g.raceOrigine or g.race, minLevel = g.minLevel, requisMin = fin, maxLevel = suite.minLevel,
                    chapitre = { dernier = true } }
                local ok, ad = pcall(A.Adapter, cg, select(2, UnitClass("player")), PK, nil, race)
                if ok and ad and ad.steps then g.steps, g.quests = ad.steps, ad.quests or g.quests end
            end
        end
    end
    -- chapitres d'une autre route que le chemin du personnage saute (il la rejoint en cours de route) : ses quêtes
    -- commencées là sont reprises ou retirées des chapitres qu'il joue
    if race then
        local dansChemin = {}
        for _, g in ipairs(P.Chemin(PK.guides, PK.guideOrder, race)) do dansChemin[g.id] = true end
        local parBase = {}
        for _, c in ipairs(chapitres) do
            local b = c.g.chapitre.base
            parBase[b] = parBase[b] or {}
            table.insert(parBase[b], c.g)
        end
        for _, liste in pairs(parBase) do
            table.sort(liste, function(a, b) return (a.chapitre.rang or 0) < (b.chapitre.rang or 0) end)
            local saute, joue = false, false
            for _, g in ipairs(liste) do if dansChemin[g.id] then joue = true else saute = true end end
            if saute and joue then
                P.ReprendreOrphelines(liste, race, PK.worldQuests, function(g) return dansChemin[g.id] end)
            end
        end
    end
end

--- Chemin du personnage : les chapitres dans l'ordre où TaverneRoutes les jouera (le plus bas ouvert à sa race, puis
--- les suites)
function P.Chemin(guides, ordre, race)
    local depart
    for _, id in ipairs(ordre or {}) do
        local g = guides[id]
        if type(id) == "string" and id:find("^trace%-") and g and g.chapitre and g.kind ~= "partie" then
            local r = g.racesFixees or g.races
            if not race or not r or Dans(r, race) then
                if not depart or (g.minLevel or 1) < (depart.minLevel or 1) then depart = g end
            end
        end
    end
    local chemin, vu, g = {}, {}, depart
    while g and not vu[g.id] and #chemin < 300 do
        vu[g.id] = true
        chemin[#chemin + 1] = g
        g = g.next and guides[g.next]
    end
    return chemin
end

---------------------------------------------------------------------------
-- Annonces, couverture et feuille de route
---------------------------------------------------------------------------

function TT:AnnoncerPartieEnCours()
    local niveau = UnitLevel and UnitLevel("player") or 1
    local t = P.TRANCHES[P.Tranche(niveau)]
    self:Print(("Tranche %d-%d du guide. Les chapitres se découpent seuls à chaque changement de zone : joue, puis /trace stop en fin de séance."):format(t[1], t[2]))
end

function TT:AnnoncerPartie(g)
    local ch = P.Chapitres(g)
    if #ch == 0 then return end
    local noms = {}
    for k = 1, math.min(#ch, 8) do noms[#noms + 1] = ch[k].nom end
    self:Print(("Route découpée en %d chapitre(s) : %s%s"):format(#ch, table.concat(noms, " · "), #ch > 8 and " …" or ""))
    -- la nouvelle séance prolonge d'autres séances du même personnage : rassemblement proposé
    if P.Propositions and self.db and self.db.routes then
        for _, p in ipairs(P.Propositions(self.db.routes)) do
            for _, r in ipairs(p.routes) do
                if r.id == g.id then
                    self:Print(("Rassemblement proposé : « %s » (%d séances). « Mes routes » › Propositions pour l'assembler."):format(p.titre, #p.routes))
                    return
                end
            end
        end
    end
end

--- Couverture par tranche : une tranche est faite quand chacun de ses niveaux est joué par un chapitre de la faction
function P.Couverture(routes, faction)
    local niveaux = {}
    for _, g in pairs(routes or {}) do
        if Faction(g) == faction then
            for _, c in ipairs(P.Chapitres(g)) do
                for l = c.debut, math.max(c.debut, c.fin - 1) do niveaux[l] = true end
            end
        end
    end
    local faites, n = {}, 0
    for k, t in ipairs(P.TRANCHES) do
        local tous = true
        for l = t[1], t[2] - 1 do if not niveaux[l] then tous = false break end end
        faites[k] = tous
        if tous then n = n + 1 end
    end
    return { faites = faites, n = n, total = #P.TRANCHES, niveaux = niveaux }
end

-- noms des tranches (affichage de la couverture)
P.PLAN = { Alliance = {}, Horde = {} }
for _, f in ipairs({ "Alliance", "Horde" }) do
    for _, t in ipairs(P.TRANCHES) do table.insert(P.PLAN[f], { nom = t[1] .. "-" .. t[2], min = t[1], max = t[2] }) end
end

--- Feuille de route du personnage connecté : les tranches, et dans chacune les chapitres de son chemin
function P.FeuilleDeRoute(PK, race, classe)
    local lignes = {}
    for k, t in ipairs(P.TRANCHES) do lignes[k] = { tranche = t, chapitres = {} } end
    if not (PK and PK.guides) then return lignes end
    for _, g in ipairs(P.Chemin(PK.guides, PK.guideOrder, race)) do
        local k = g.chapitre.tranche or P.Tranche(g.minLevel)
        table.insert(lignes[k].chapitres, {
            id = g.id, nom = g.chapitre.nom, guide = g,
            etat = ((g.raceOrigine or g.race) == race and (g.classeOrigine or g.classe) == classe) and "toi" or "adaptee",
        })
    end
    return lignes
end

function TT:ChargerChapitre(id)
    local PK = _G.TaverneRoutes
    if not (PK and PK.LoadGuide and PK.guides and PK.guides[id]) then self:Print("Chapitre introuvable dans TaverneRoutes.") return end
    local g = PK.guides[id]
    local debut = 1
    if g.adaptee and PK.FindResumeIndex then debut = PK:FindResumeIndex(g) or 1 end
    if PK.char then PK.char.manualGuide = true end
    PK:LoadGuide(id, debut)
    self:Print("Chapitre chargé dans TaverneRoutes : " .. (g.name or id))
end

--- /trace partie <n> : le premier chapitre de la tranche n de ton chemin
function TT:ChargerPartie(k)
    local race = UnitRace and select(2, UnitRace("player"))
    local classe = UnitClass and select(2, UnitClass("player"))
    local l = P.FeuilleDeRoute(_G.TaverneRoutes, race, classe)[tonumber(k) or 0]
    if not l then self:Print("Tranche inconnue : de 1 (1-20) à 5 (50-60).") return end
    if not l.chapitres[1] then
        self:Print(("Tranche %d-%d : aucun chapitre enregistré pour ce personnage."):format(l.tranche[1], l.tranche[2]))
        return
    end
    self:ChargerChapitre(l.chapitres[1].id)
end

function TT:FeuilleDansLeChat()
    local race = UnitRace and select(2, UnitRace("player"))
    local classe = UnitClass and select(2, UnitClass("player"))
    self:Print("Feuille de route (/trace partie <n> charge la tranche n) :")
    for k, l in ipairs(P.FeuilleDeRoute(_G.TaverneRoutes, race, classe)) do
        local noms = {}
        for _, c in ipairs(l.chapitres) do noms[#noms + 1] = c.nom end
        self:Print(("  %d. %d-%d : %s"):format(k, l.tranche[1], l.tranche[2], #noms > 0 and table.concat(noms, " · ") or "à enregistrer"))
    end
end

---------------------------------------------------------------------------
-- Propositions de rassemblement : les séances d'un même personnage (même race, même classe) qui s'enchaînent sans
-- trou de niveau, réunies tranche par tranche, avec le titre du modèle. Rien n'est fait sans case cochée.
---------------------------------------------------------------------------

local function DateDe(g)
    return (TT.DateRoute and TT.DateRoute(g)) or tonumber(g.debut) or 0
end

--- Titre du modèle pour un ensemble de routes : « Tranche 1-20 · Dun Morogh → Sombrivage », et les niveaux joués quand
--- la tranche n'est pas faite en entier (« · 1-19 »). Zones : celle du premier chapitre et celle du dernier.
function P.TitreRassemblement(routes)
    local tout = { id = "trace-proposition", steps = {}, minLevel = 99, maxLevel = 0 }
    for _, g in ipairs(routes) do
        tout.race, tout.classe, tout.faction = tout.race or g.race, tout.classe or g.classe, tout.faction or g.faction
        if (g.minLevel or 99) < tout.minLevel then tout.minLevel = g.minLevel end
        if (g.maxLevel or 0) > tout.maxLevel then tout.maxLevel = g.maxLevel end
        for _, st in ipairs(g.steps or {}) do tout.steps[#tout.steps + 1] = st end
    end
    local ch = P.Chapitres(tout)
    local a = ch[1] and NomCarte(ch[1].principale)
    local b = ch[#ch] and NomCarte(ch[#ch].principale)
    local zones = (a and b and a ~= b) and (a .. " → " .. b) or (a or b or "?")
    local debut, fin = tout.minLevel, tout.maxLevel
    local k = P.Tranche(debut)
    local t = P.TRANCHES[k]
    local depart = (k == 1) and 1 or t[1]
    local complete = debut <= depart and fin >= t[2]
    local titre = ("Tranche %d-%d · %s"):format(t[1], t[2], zones)
    if not complete then titre = titre .. " · " .. (debut == fin and tostring(debut) or (debut .. "-" .. fin)) end
    return titre, complete, debut, fin, k
end

--- Propositions : { routes = { g… } (ordre joué), titre, complete, debut, fin, tranche, personnage }
function P.Propositions(routes)
    local groupes = {}
    for _, g in pairs(routes or {}) do
        if g.race and g.classe and g.minLevel and g.maxLevel then
            local cle = g.race .. "|" .. g.classe
            groupes[cle] = groupes[cle] or {}
            table.insert(groupes[cle], g)
        end
    end
    local out = {}
    local function proposer(bloc)
        if #bloc < 2 then return end
        local titre, complete, debut, fin, k = P.TitreRassemblement(bloc)
        out[#out + 1] = { routes = bloc, titre = titre, complete = complete, debut = debut, fin = fin, tranche = k,
            personnage = TT.Personnage and TT.Personnage(bloc[1]) or nil }
    end
    for _, liste in pairs(groupes) do
        table.sort(liste, function(a, b) return DateDe(a) < DateDe(b) end)
        local bloc, haut = {}, nil
        for _, g in ipairs(liste) do
            -- une séance prolonge le bloc si elle reprend au niveau où il s'est arrêté (ou un niveau plus haut) ;
            -- un trou de niveau, ou une séance rejouée plus bas, ouvre un nouveau bloc
            local dernier = bloc[#bloc]
            local suit = dernier and haut and g.minLevel <= haut + 1 and g.minLevel >= (dernier.minLevel or 0)
            if not suit then proposer(bloc); bloc = {} end
            bloc[#bloc + 1] = g
            haut = math.max(suit and haut or 0, g.maxLevel)
            -- tranche atteinte : le bloc se ferme, la séance suivante commence la tranche d'après
            local t = P.TRANCHES[P.Tranche(bloc[1].minLevel)]
            if haut >= t[2] then proposer(bloc); bloc, haut = {}, nil end
        end
        proposer(bloc)
    end
    -- dans l'ordre du guide : par niveau de départ, puis par personnage
    table.sort(out, function(a, b)
        if a.debut ~= b.debut then return a.debut < b.debut end
        return (a.personnage or "") < (b.personnage or "")
    end)
    return out
end

--- Dans le chat : les propositions, avec leurs routes
function TT:PropositionsDansLeChat()
    local l = P.Propositions(self.db.routes)
    if #l == 0 then self:Print("Aucun rassemblement à proposer : chaque personnage n'a qu'une route par suite de séances.") return end
    self:Print(("%d rassemblement(s) proposé(s) (« Mes routes » › Propositions pour cocher et assembler) :"):format(#l))
    for k, p in ipairs(l) do
        local noms = {}
        for _, g in ipairs(p.routes) do noms[#noms + 1] = g.name or g.id end
        self:Print(("  %d. %s — %s, %d routes%s"):format(k, p.titre, p.personnage or "?", #p.routes,
            p.complete and "" or " (tranche à finir)"))
    end
end

--- Tranche de début et de fin d'une route
function P.PartieDe(g)
    local ch = P.Chapitres(g)
    if #ch == 0 or not Faction(g) then return nil end
    return ch[1].tranche, ch[#ch].tranche
end
function P.Prefixe() return "" end
