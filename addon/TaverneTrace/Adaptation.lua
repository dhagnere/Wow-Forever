-- TaverneTrace - une route enregistrée avec une classe, suivie par une autre classe de la même race.
--
-- La route enregistrée n'est jamais modifiée : TaverneRoutes reçoit une copie faite pour la classe du personnage, refaite
-- à chaque connexion.
--   1. Les quêtes réservées à une autre classe sortent des étapes (une étape vidée de ses quêtes disparaît).
--   2. Les quêtes de la classe jouée (et de sa race) que la base de TaverneRoutes connaît sont ajoutées : prendre, faire,
--      rendre, au premier endroit de la route où le niveau requis est atteint sur la carte du donneur ; une suite de
--      quête vient après celle qui la débloque.
--   3. Chaque visite au maître de classe mène au maître de la classe jouée le plus proche, sur la même carte.
-- Données lues dans TaverneRoutes : PK.worldQuests (race, classe, niveaux, prérequis, donneur, receveur) et
-- PK.trainerData (maîtres de chaque classe). Une route enregistrée avec la classe elle-même passe toujours devant.
local ADDON, TT = ...

local A = {}
TT.Adaptation = A

A.BITS_CLASSES = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
A.BITS_RACES = { Human = 1, Orc = 2, Dwarf = 4, NightElf = 8, Scourge = 16, Tauren = 32, Gnome = 64, Troll = 128 }
local CLASSIC_RACES = A.BITS_RACES

-- Classes de chaque race (Azeroth d'origine), pour le bilan de /tt classes ; une race propre à Forever n'y figure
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

--- Quête réservée à des classes qui n'incluent pas `classe` ?
local function AutreClasse(W, q, bitClasse)
    local e = W and W[q]
    if not e then return false end
    local masque = e[4] or 0
    return masque ~= 0 and band(masque, bitClasse) == 0
end

local function Filtrer(liste, W, bitClasse)
    if not liste then return nil end
    local out = {}
    for _, q in ipairs(liste) do if not AutreClasse(W, q, bitClasse) then out[#out + 1] = q end end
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

--- Copie de la route pour `classe` (jeton anglais du jeu : PALADIN…), d'après les données de TaverneRoutes.
--- Rend la copie et le bilan { retirees, ajoutees, maitres }.
function A.Adapter(g, classe, PK)
    local W = PK and PK.worldQuests or {}
    local bitClasse = A.BITS_CLASSES[classe]
    local bitRace = A.BITS_RACES[g.race or ""]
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
            n[k] = Filtrer(n[k], W, bitClasse)
            if avant and #avant > #(n[k] or {}) then
                for _, q in ipairs(avant) do
                    if AutreClasse(W, q, bitClasse) and k == "accept" then bilan.retirees[#bilan.retirees + 1] = q end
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

    -- 2 : quêtes de la classe jouée, dans la tranche de niveaux de la route et sur une carte qu'elle traverse
    local cartes = {}
    for _, r in pairs(reperes) do if r.carte then cartes[r.carte] = true end end
    local maxL = g.maxLevel or niveau
    local candidates = {}
    for q, e in pairs(W) do
        local requis, races, classes = e[2] or e[1] or 1, e[3] or 0, e[4] or 0
        if classes ~= 0 and band(classes, bitClasse) ~= 0 and (races == 0 or not bitRace or band(races, bitRace) ~= 0)
            and requis >= (g.minLevel or 1) and requis <= maxL and cartes[e[7]] and not dansRoute[q] then
            candidates[q] = e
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
    local ancres, finDe = {}, {}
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
            e.dehors = #dehors > 0 and dehors or nil
        end
    end
    if next(ancres) then
        local etapes = {}
        for i, s in ipairs(copieG.steps) do
            etapes[#etapes + 1] = s
            for _, q in ipairs(ancres[i] or {}) do
                local e = candidates[q]
                local commun = { class = classe, needs = e.dehors }
                local function etape(t) for k, v in pairs(commun) do t[k] = v end return t end
                etapes[#etapes + 1] = etape({ accept = { q }, map = e[7], at = { e[8], e[9] }, npc = e[10], text = e[15] })
                etapes[#etapes + 1] = etape({ complete = { q }, map = e[7] })
                etapes[#etapes + 1] = etape({ turnin = { q }, map = e[11], at = { e[12], e[13] }, npc = e[14] })
                copieG.quests = copieG.quests or {}
                copieG.quests[q] = copieG.quests[q] or e[15]
                bilan.ajoutees[#bilan.ajoutees + 1] = q
            end
        end
        copieG.steps = etapes
    end
    copieG.adaptee, copieG.classeOrigine = classe, g.classe
    return copieG, bilan
end

--- Races acceptées par TaverneRoutes pour la route (une race propre à Forever y est appelée « Skyborne »).
function A.Races(g)
    if not g.race then return nil end
    if CLASSIC_RACES[g.race] then return { g.race } end
    return { "Skyborne", g.race }
end

--- Ce que TaverneRoutes reçoit pour le personnage connecté : la route elle-même (avec sa race), ou sa copie adaptée.
function A.PourPersonnage(g, PK)
    if not (g and g.classe and type(g.id) == "string" and g.id:find("^trace%-")) then return g end
    local classe = UnitClass and select(2, UnitClass("player"))
    local out
    if classe and classe ~= g.classe and A.BITS_CLASSES[classe] then
        local ok, c = pcall(A.Adapter, g, classe, PK)
        out = ok and c or nil
        if out then
            local nom = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[classe] or classe
            out.name = (g.name or g.id) .. " · pour " .. nom
        end
    end
    out = out or copie(g)
    out.races = A.Races(g)
    return out
end

--- Bilan pour chaque autre classe de la race : quêtes de classe ajoutées, retirées, maîtres changés.
function A.Bilan(g, PK)
    local lignes = {}
    for _, classe in ipairs(A.CLASSES_RACE[g.race or ""] or {}) do
        if classe ~= g.classe then
            local ok, _, b = pcall(A.Adapter, g, classe, PK)
            if ok and b then
                lignes[#lignes + 1] = { classe = classe, ajoutees = #b.ajoutees, retirees = #b.retirees, maitres = b.maitres, apart = A.A_PART[classe] }
            end
        end
    end
    return lignes
end

local function NomClasse(c) return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c] or c end

--- /tt classes [n°] : ce que la route donnerait aux autres classes de sa race.
function TT:BilanClasses(ref, discret)
    local g = self:TrouverRoute(ref)
    if not g then if not discret then self:Print("Route introuvable. /tt liste pour les numéros.") end return end
    local PK = _G.TaverneRoutes
    if not (PK and PK.worldQuests) then if not discret then self:Print("TaverneRoutes n'est pas chargé : bilan impossible.") end return end
    local l = A.Bilan(g, PK)
    if #l == 0 then if not discret then self:Print("Aucune autre classe connue pour cette race.") end return end
    local morceaux = {}
    for _, x in ipairs(l) do
        local t = ("%s +%d / −%d"):format(NomClasse(x.classe), x.ajoutees, x.retirees)
        if x.apart then t = t .. " (à enregistrer à part : " .. x.apart .. ")" end
        morceaux[#morceaux + 1] = t
    end
    self:Print("Pour les autres classes (quêtes de classe ajoutées / retirées) : " .. table.concat(morceaux, " · "))
end
