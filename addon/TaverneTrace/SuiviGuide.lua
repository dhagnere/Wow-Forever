-- TaverneTrace - lecture des guides de l'addon de guide installé sur ce PC (RXPGuides)
--
-- 1. Relevé : pour chaque guide que RXPGuides sait lire pour ce personnage, TaverneTrace garde exactement ce que
--    RXPGuides en a tiré : les champs du guide, de chaque étape et de chaque ligne d'étape (quête, objectif, objet,
--    monstres, PNJ, vol, foyer, entraîneur, marchand, niveau, textes, positions sur la carte du jeu et dans le
--    monde, rayons, conditions…), tels quels, sans tri. Seuls sont laissés de côté les fonctions, les cadres de
--    l'interface et les renvois d'une ligne vers son étape (boucles). Les étapes dépendent de la race et de la
--    classe : chaque guide est gardé pour le couple race-classe qui l'a lu.
-- 2. Guide de classe pour TaverneRoutes : à chaque connexion, les guides lus par la classe du personnage sont
--    mis au format de TaverneRoutes (prendre, faire, rendre, objectif seul, endroits, niveau, foyer, PNJ…),
--    enchaînés comme dans RXPGuides (champ « next ») et suivis comme route du personnage (/trace rxp suivre).
-- 3. Suivi : pendant un enregistrement, chaque étape affichée par RXPGuides est notée avec l'heure et la position.
--
-- Les routes que tu enregistres sont les tiennes : ce sont les étapes faites en jeu. Ce qui en sort (export pour
-- TaverneRoutes, texte pour le site) ne garde que les données et les textes de TaverneTrace ; les textes de la fenêtre
-- du guide suivi ne servent qu'en jeu, sur ce PC. Marque interne `prive = "rxp"` : route jouée avec la fenêtre.

local ADDON, TT = ...

local RXPX = {}
TT.LecteurRXP = RXPX

local LICENCE = "Relevé de la fenêtre du guide suivi, pour un usage en jeu sur ce PC."

local function RXP()
    local r = rawget(_G, "RXP")
    if type(r) == "table" and type(r.guides) == "table" then return r end
end

local function VersionRXP()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
    if not get then return "" end
    local ok, v = pcall(get, "RXPGuides", "Version")
    return ok and v or ""
end

local function Personnage()
    local _, race = UnitRace("player")
    local classeNom, classe = UnitClass("player")
    return race or "", classe or "", UnitFactionGroup("player") or "", classeNom or classe or ""
end

local function Base()
    local db = TT.db
    if not db then return nil end
    db.rxp = db.rxp or {}
    db.rxp.guides = db.rxp.guides or {}
    if db.rxp.auto == nil then db.rxp.auto = true end
    if db.rxp.suivre == nil then db.rxp.suivre = true end
    if db.rxp.allege ~= 2 then
        local ok, retires, alleges = pcall(RXPX.Alleger, db.rxp)
        db.rxp.allege = 2
        if ok and (retires > 0 or alleges > 0) and TT.Print then
            TT:Print(("Sauvegarde allégée : %d guides hors faction, de donjon ou hors montée de niveau retirés, %d guides réduits à l'essentiel."):format(retires, alleges))
        end
    end
    return db.rxp
end

---------------------------------------------------------------------------
-- Copie fidèle de ce que RXPGuides a lu
---------------------------------------------------------------------------

local IGNORER = { step = true, parent = true, element = true, guide = true, frame = true, button = true }

local function Copie(v, prof, vus, ignorer)
    local t = type(v)
    if t == "string" or t == "number" or t == "boolean" then return v end
    if t ~= "table" or prof > 4 or vus[v] then return nil end
    if type(rawget(v, 0)) == "userdata" then return nil end -- cadre de l'interface
    vus[v] = true
    local out, n = {}, 0
    for k, x in pairs(v) do
        local tk = type(k)
        if (tk == "string" or tk == "number") and not IGNORER[k] and not (ignorer and ignorer[k]) then
            local c = Copie(x, prof + 1, vus)
            if c ~= nil then out[k] = c; n = n + 1 end
            if n >= 400 then break end
        end
    end
    vus[v] = nil
    return n > 0 and out or nil
end

local SANS_ETAPES = { steps = true }

-- Ce que la sauvegarde garde de chaque guide : seulement ce qui en fait un guide (quêtes, objectifs, lieux, niveaux,
-- PNJ, le texte de la ligne). Les doublons d'affichage (texte remplacé, texte seul, infobulle, texte caché, icônes,
-- drapeaux, état interne) ne sont plus gardés : la sauvegarde passait les 80 Mo. Ils restent lisibles en jeu.
local GARDER_LIGNE = { tag = true, questId = true, obj = true, level = true, location = true, unitlist = true, mobs = true,
    x = true, y = true, zone = true, id = true, qty = true }
local GARDER_ETAPE = { optional = true, level = true }

local function Compacte(el, garder)
    local c, n = {}, 0
    for k in pairs(garder) do
        local v = el[k]
        local t = type(v)
        if t == "string" or t == "number" or t == "boolean" then c[k] = v; n = n + 1
        elseif t == "table" then
            local l = {}
            for _, x in ipairs(v) do if type(x) == "string" or type(x) == "number" then l[#l + 1] = x end end
            if #l > 0 then c[k] = l; n = n + 1 end
        end
    end
    return c, n
end

local function LigneCompacte(el)
    local c, n = Compacte(el, GARDER_LIGNE)
    local t = el.rawtext or el.text -- un seul texte par ligne
    if type(t) == "string" and t ~= "" then c.text = t; n = n + 1 end
    return n > 0 and c or nil
end

local function LireEtapes(guide)
    local etapes = {}
    for i, st in ipairs(guide.steps or {}) do
        local lignes = {}
        for _, el in ipairs(type(st.elements) == "table" and st.elements or {}) do
            if type(el) == "table" then
                local c = LigneCompacte(el)
                if c then lignes[#lignes + 1] = c end
            end
        end
        etapes[i] = { n = i, champs = (Compacte(st, GARDER_ETAPE)), lignes = lignes }
    end
    return etapes
end

-- Guides gardés : ceux de la faction du personnage, repérés au « (A) » ou « (H) » de leur groupe (guides de montée
-- de niveau, avec ou sans donjons, quêtes de donjon). Les guides sans faction (fin de jeu, clés, ensembles d'objets)
-- et ceux de l'autre faction ne sont ni lus ni gardés.
local function FactionDuGroupe(groupe)
    local m = tostring(groupe or ""):match("%((%u)%)")
    return m == "A" and "Alliance" or m == "H" and "Horde" or nil
end

-- 1.10.14 (13/12/2026, sauvegarde de 61 Mo) : les guides de donjon ne font pas de route de classe ; ils pesaient
-- près de la moitié de la sauvegarde, recopiés pour chaque race et chaque classe jouées.
function RXPX.EstDonjon(groupe)
    local g = tostring(groupe or ""):lower()
    return g:find("donjon", 1, true) ~= nil or g:find("dungeon", 1, true) ~= nil
end

function RXPX.Garder(groupe, faction)
    local f = FactionDuGroupe(groupe)
    return f ~= nil and f == faction and not RXPX.EstDonjon(groupe)
end

-- Allège une sauvegarde faite avant la 1.7.4 : guides hors sujet retirés, les autres réduits à l'essentiel.
function RXPX.Alleger(base)
    local retires, alleges = 0, 0
    for cle, f in pairs(base and base.guides or {}) do
        local groupe = f.guide and f.guide.group or (f.cle or ""):match("^([^|]*)")
        if not RXPX.Garder(groupe, f.faction) then
            base.guides[cle] = nil
            retires = retires + 1
        elseif not f.compacte then
            for _, e in ipairs(f.etapes or {}) do
                local lignes = {}
                for _, l in ipairs(e.lignes or {}) do
                    local c = type(l) == "table" and LigneCompacte(l)
                    if c then lignes[#lignes + 1] = c end
                end
                e.lignes = lignes
                e.champs = (Compacte(e.champs or {}, GARDER_ETAPE))
            end
            f.compacte = true
            alleges = alleges + 1
        end
    end
    return retires, alleges
end

local function Cle(guide)
    return guide.key or ((guide.group or "?") .. "|" .. (guide.subgroup or "") .. "|" .. (guide.name or "?"))
end

local Enregistrer -- défini plus bas
local VersEtape   -- défini plus bas (mise au format de TaverneRoutes)

-- Lit un guide (le fait analyser par RXPGuides s'il ne l'est pas encore) et le range dans la sauvegarde.
function RXPX.Lire(guide, sansTaverneRoutes)
    local rxp, base = RXP(), Base()
    if not (rxp and base and type(guide) == "table" and guide.name) then return nil, "RXPGuides absent" end
    if rxp.emptyGuide and guide == rxp.emptyGuide then return nil, "guide vide" end
    local lu = guide
    if type(guide.steps) ~= "table" then
        if type(rxp.FetchGuide) ~= "function" then return nil, "RXPGuides trop ancien" end
        local ok, g = pcall(rxp.FetchGuide, rxp, guide)
        if not ok or type(g) ~= "table" or type(g.steps) ~= "table" then return nil, "illisible pour ce personnage" end
        lu = g
    end
    local race, classe, faction, classeNom = Personnage()
    local fiche = {
        cle = Cle(lu), guide = Copie(lu, 1, {}, SANS_ETAPES) or {}, etapes = LireEtapes(lu),
        race = race, classe = classe, classeNom = classeNom, faction = faction,
        lu = time(), rxp = VersionRXP(), licence = LICENCE, compacte = true,
    }
    base.guides[fiche.cle .. "@" .. race .. "-" .. classe] = fiche
    if not sansTaverneRoutes and Enregistrer then Enregistrer() end
    return fiche
end

function RXPX.Courant()
    local rxp = RXP()
    return rxp and type(rxp.currentGuide) == "table" and rxp.currentGuide.name and rxp.currentGuide or nil
end

local function ListeGuides(rxp)
    local vus, liste = {}, {}
    for _, g in pairs(rxp.guides) do
        if type(g) == "table" and g.name and g ~= rxp.emptyGuide and not vus[g] then
            vus[g] = true
            liste[#liste + 1] = g
        end
    end
    table.sort(liste, function(a, b) return Cle(a) < Cle(b) end)
    return liste
end

-- Lit une liste de guides, un toutes les 0,1 s pour ne pas figer le jeu, puis met TaverneRoutes à jour.
local function LireListe(liste, bavard)
    if RXPX.enCours then if bavard then TT:Print("Lecture déjà en cours…") end return end
    RXPX.enCours = true
    local i, ok, refus, etapes = 0, 0, 0, 0
    if bavard then TT:Print(("Lecture de %d guides…"):format(#liste)) end
    local function Suite()
        i = i + 1
        local g = liste[i]
        if not g then
            RXPX.enCours = false
            if Enregistrer then Enregistrer() end
            if bavard or ok > 0 then
                TT:Print(("Guides de classe : %d lus (%d étapes)%s."):format(ok, etapes,
                    refus > 0 and (", " .. refus .. " sans étape pour ce personnage") or ""))
            end
            return
        end
        local fiche = RXPX.Lire(g, true)
        if fiche then ok = ok + 1; etapes = etapes + #fiche.etapes else refus = refus + 1 end
        C_Timer.After(0.1, Suite)
    end
    Suite()
end

function RXPX.LireTout()
    local rxp = RXP()
    if not rxp then TT:Print("RXPGuides n'est pas chargé."); return end
    local _, _, faction = Personnage()
    local l = {}
    for _, g in ipairs(ListeGuides(rxp)) do if RXPX.Garder(g.group, faction) then l[#l + 1] = g end end
    LireListe(l, true)
end

-- Guides pas encore lus par cette race et cette classe, ou lus dans une version plus ancienne.
local function AMettreAJour(rxp, base)
    local race, classe, faction = Personnage()
    local liste = {}
    for _, g in ipairs(ListeGuides(rxp)) do
        if RXPX.Garder(g.group, faction) then
            local f = base.guides[Cle(g) .. "@" .. race .. "-" .. classe]
            local v = tonumber(g.version) or 0
            if not f or (tonumber(f.guide and f.guide.version) or 0) < v or f.rxp ~= VersionRXP() then liste[#liste + 1] = g end
        end
    end
    return liste
end

---------------------------------------------------------------------------
-- Suivi pendant un enregistrement
---------------------------------------------------------------------------

local function NoterSuivi(n)
    local rec = TT.recording and TT.rec
    local guide = RXPX.Courant()
    if not (rec and guide and tonumber(n)) then return end
    local cle = Cle(guide)
    rec.rxpSuivi = rec.rxpSuivi or {}
    local der = rec.rxpSuivi[#rec.rxpSuivi]
    if der and der.g == cle and der.n == n then return end
    -- une étape déjà notée pendant cet enregistrement (par le crochet ou par la surveillance de la fenêtre) ne l'est pas deux fois
    rec.rxpVus = rec.rxpVus or {}
    local k = cle .. "#" .. tostring(n)
    if rec.rxpVus[k] then return end
    rec.rxpVus[k] = true
    if #rec.rxpSuivi >= 20000 then return end
    local map, x, y = TT.Position()
    local e = { t = time() - (rec.startedAt or 0), g = cle, n = tonumber(n), m = map, x = x, y = y }
    -- ce que la fenêtre de RXPGuides demande à cette étape, au format de TaverneRoutes
    local st = type(guide.steps) == "table" and guide.steps[tonumber(n)]
    if st and VersEtape then
        local lignes = {}
        for _, el in ipairs(type(st.elements) == "table" and st.elements or {}) do
            if type(el) == "table" then lignes[#lignes + 1] = el end
        end
        local ok, s = pcall(VersEtape, { lignes = lignes, champs = st, n = tonumber(n) })
        if ok and s then e.etape = s end
    end
    rec.rxpSuivi[#rec.rxpSuivi + 1] = e
    -- étape d'achat à l'hôtel des ventes : notée comme étape de la route (achat facultatif, 1.10.10)
    if st and st.ah and TT.NoterAchatHV then pcall(TT.NoterAchatHV, TT, tonumber(n), true) end
end

-- Surveillance de la fenêtre d'étape : chaque seconde d'enregistrement, les étapes que la fenêtre du guide affiche
-- comme en cours (son cadre « Étape n » et les étapes actives de la liste, RXPFrame.activeSteps) sont notées dès qu'elles
-- y apparaissent. Le crochet sur le changement d'étape ne voit pas toujours tout (étapes actives en même temps,
-- fenêtre de nouvelle génération) : la surveillance suit la fenêtre telle qu'elle s'affiche, dans l'ordre où elle avance.
local indexDe = setmetatable({}, { __mode = "k" }) -- [guide] = { [étape] = numéro }
local function NumeroEtape(guide, step)
    if type(step) ~= "table" then return nil end
    local t = indexDe[guide]
    if not t then
        t = {}
        for i, st in ipairs(type(guide.steps) == "table" and guide.steps or {}) do t[st] = i end
        indexDe[guide] = t
    end
    return t[step]
end

function RXPX.EtapesAffichees()
    local rxp, guide = RXP(), RXPX.Courant()
    local cadre = rxp and (rxp.RXPFrame or rawget(_G, "RXPFrame"))
    local actives = cadre and cadre.activeSteps
    if not (guide and type(actives) == "table") then return {} end
    local l = {}
    for _, st in ipairs(actives) do
        local n = NumeroEtape(guide, st)
        if n then l[#l + 1] = n end
    end
    table.sort(l)
    return l
end

local surveillance
function RXPX.Surveiller()
    if surveillance or not (C_Timer and C_Timer.NewTicker) then return end
    surveillance = C_Timer.NewTicker(1, function()
        if not (TT.recording and TT.rec) then return end
        local ok, l = pcall(RXPX.EtapesAffichees)
        if not ok then return end
        for _, n in ipairs(l) do pcall(NoterSuivi, n) end
    end)
end

local accroche = false
function RXPX.Accrocher()
    local rxp = RXP()
    if accroche or not rxp then return end
    accroche = true
    if type(rxp.LoadGuide) == "function" then
        hooksecurefunc(rxp, "LoadGuide", function()
            local base = Base()
            if base and base.auto then C_Timer.After(1, function() local g = RXPX.Courant(); if g then RXPX.Lire(g) end end) end
        end)
    end
    if type(rxp.SetStep) == "function" then
        hooksecurefunc(rxp, "SetStep", function(n) pcall(NoterSuivi, n) end)
    end
    RXPX.Surveiller()
    local base = Base()
    if base and base.auto then
        local liste = AMettreAJour(rxp, base)
        if #liste > 0 then LireListe(liste, false) end
    end
end

---------------------------------------------------------------------------
-- Mise au format de TaverneRoutes
---------------------------------------------------------------------------

local function Slug(t)
    return (tostring(t or ""):lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", ""))
end

local function Ajouter(liste, v)
    for _, x in ipairs(liste) do if x == v then return end end
    liste[#liste + 1] = v
end

local function Arrondi(v, pas)
    v = tonumber(v)
    if not v then return nil end
    pas = pas or 100
    return math.floor(v * pas + 0.5) / pas
end

local function TexteLisible(t)
    if type(t) ~= "string" then return nil end
    if t:find("%*quest%*") then return nil end -- texte générique (« Prendre *quest* ») : TaverneRoutes l'écrit lui-même
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("\\n", " "):gsub("%s+", " ")
    t = t:gsub("^%s+", ""):gsub("%s+$", "")
    return t ~= "" and t or nil
end

local function Noms(t)
    if type(t) == "string" then return { t } end
    if type(t) ~= "table" then return {} end
    local l = {}
    for k, v in pairs(t) do
        if type(v) == "string" then l[#l + 1] = v elseif type(k) == "string" and v == true then l[#l + 1] = k end
    end
    table.sort(l)
    return l
end

-- Une étape lue → une étape de TaverneRoutes.
function VersEtape(e)
    local accept, complete, turnin, points, textes = {}, {}, {}, {}, {}
    local s, objs, pnj = {}, {}, nil
    for _, l in ipairs(e.lignes or {}) do
        local tag, q = l.tag, tonumber(l.questId)
        if tag == "accept" and q then Ajouter(accept, q)
        elseif tag == "turnin" and q then Ajouter(turnin, q)
        elseif tag == "complete" and q then Ajouter(complete, q); objs[#objs + 1] = tonumber(l.obj) or false
        elseif tag == "collect" and q then Ajouter(complete, q); objs[#objs + 1] = false
        elseif tag == "xp" and tonumber(l.level) then s.level = tonumber(l.level)
        elseif tag == "home" and l.location then s.bind = { l.location }
        elseif tag == "hs" then s.hearth = true
        elseif tag == "trainer" or tag == "train" then s.trainer = true
        elseif tag == "fly" and l.location then s.vol = tostring(l.location)
        elseif (tag == "target" or tag == "unitscan") and not pnj then pnj = Noms(l.unitlist or l.mobs)[1]
        end
        local x, y, carte = tonumber(l.x), tonumber(l.y), tonumber(l.zone)
        if carte and x and y and #points < 8 then points[#points + 1] = { carte, Arrondi(x), Arrondi(y) } end
        -- textes de la fenêtre (les textes génériques « Prendre *quest* » sont écartés par TexteLisible)
        local t = TexteLisible(l.rawtext or l.text)
        if t and #textes < 3 then Ajouter(textes, t) end
    end
    if #accept > 0 then s.accept = accept end
    if #complete > 0 then
        s.complete = complete
        -- un seul objectif d'une seule quête : TaverneRoutes le suit à part, comme une route de TaverneTrace
        if #complete == 1 and #objs == 1 and objs[1] then s.obj = objs[1] end
        if #points > 1 then s.spots = points end
    end
    if #turnin > 0 then s.turnin = turnin end
    if pnj and (s.accept or s.turnin) then s.npc = pnj end
    if points[1] then s.map, s.at = points[1][1], { points[1][2], points[1][3] } end
    if #textes > 0 then s.text = table.concat(textes, " — ") end
    -- maître de classe : étape « manuelle » de TaverneRoutes, passée quand il n'y a plus rien à apprendre
    if s.trainer then
        s.trainer = nil
        -- 1.10.15 : étape de la fenêtre qui fait apprendre une technique au familier du chasseur : jamais notée
        local bas = table.concat(textes, " "):lower()
        if select(2, UnitClass("player")) == "HUNTER" and not (s.accept or s.complete or s.turnin)
            and (bas:find("familier", 1, true) or bas:find(" pet ", 1, true)) then
            return nil
        end
        s.manual, s.class = true, select(2, UnitClass("player"))
        s.text = "Maître de classe : " .. (s.text or "apprends tes nouveaux sorts.")
    end
    -- une étape sans quête, sans niveau, sans foyer et sans lieu n'est qu'un conseil : on la laisse
    if not (s.accept or s.complete or s.turnin or s.level or s.bind or s.hearth or s.at or s.manual) then return nil end
    local c = e.champs or {}
    if c.optional then s.optional = true end
    s.source = e.n
    return s
end

local function NomGuide(fiche)
    local g = fiche.guide or {}
    return tostring(g.displayname or g.name or fiche.cle)
end

local function IdGuide(fiche)
    local g = fiche.guide or {}
    return "classe-" .. Slug(fiche.classe) .. "-" .. Slug(fiche.faction) .. "-" .. Slug(g.name or fiche.cle)
end

function RXPX.VersGuide(fiche, suivre)
    local steps, quests = {}, {}
    for _, e in ipairs(fiche.etapes or {}) do
        local s = VersEtape(e)
        if s then
            steps[#steps + 1] = s
            for _, champ in ipairs({ "accept", "complete", "turnin" }) do
                for _, q in ipairs(s[champ] or {}) do
                    if not quests[q] and TT.QuestName then
                        local ok, nom = pcall(TT.QuestName, q)
                        quests[q] = ok and nom or ""
                    end
                end
            end
        end
    end
    if #steps == 0 then return nil end
    local nom = NomGuide(fiche)
    local a, b = nom:match("(%d+)%s*%-%s*(%d+)")
    local map
    for _, s in ipairs(steps) do if s.map then map = s.map break end end
    return {
        id = IdGuide(fiche),
        name = nom .. " (" .. tostring(fiche.classeNom or fiche.classe) .. ")",
        kind = (not suivre) and "choix" or nil, -- hors suivi : seulement au choix du joueur
        prive = "rxp",
        faction = fiche.faction ~= "" and fiche.faction or nil,
        minLevel = tonumber(a), maxLevel = tonumber(b),
        map = map,
        rev = "cl-" .. tostring(fiche.guide and fiche.guide.version or 0) .. "-" .. tostring(fiche.lu or 0),
        quests = quests,
        steps = steps,
    }
end

-- Guides lus par la classe du personnage, dans sa faction : pour chacun, la fiche de sa race si elle existe.
local function Choisir(base)
    local race, classe, faction = Personnage()
    local meilleures = {}
    for _, f in pairs(base.guides) do
        if f.classe == classe and (f.faction == faction or f.faction == "" or not f.faction) then
            local score = f.race == race and 1 or 0
            local m = meilleures[f.cle]
            if not m or score > m[1] or (score == m[1] and (f.lu or 0) > (m[2].lu or 0)) then meilleures[f.cle] = { score, f } end
        end
    end
    local l = {}
    for _, m in pairs(meilleures) do l[#l + 1] = m[2] end
    return l
end

local enregistres = {}   -- [id] = true
RXPX.depart = nil

local function TR() return rawget(_G, "TaverneRoutes") end

local function Rafraichir()
    local PK = TR()
    if PK and PK.RefreshHub then pcall(PK.RefreshHub, PK) end
end

-- Prévu pour ce personnage par RXPGuides (sinon guide « d'appoint », défaut d'une autre race ou classe)
local function Prevu(f) return not (f.guide and f.guide.lowPrio) end

local function EnregistrerTout()
    local base = Base()
    if not base then return 0 end
    for id in pairs(enregistres) do TT:UnregisterGuide(id) end
    enregistres = {}
    local parNom, guides = {}, {}
    for _, f in ipairs(Choisir(base)) do
        local ok, g = pcall(RXPX.VersGuide, f, base.suivre)
        if ok and g then
            guides[#guides + 1] = { f = f, g = g }
            parNom[tostring(f.guide.group) .. "|" .. tostring(f.guide.name)] = { f = f, g = g }
        end
    end
    -- enchaînement : premier guide suivant prévu pour ce personnage, sinon le premier qui existe
    for _, p in ipairs(guides) do
        local suite = p.f.guide.next
        if type(suite) == "string" then
            local premier
            for nom in suite:gmatch("[^;]+") do
                nom = nom:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^.*\\", "")
                local c = parNom[tostring(p.f.guide.group) .. "|" .. nom]
                if c then
                    premier = premier or c
                    if Prevu(c.f) then premier = c break end
                end
            end
            if premier then p.g.next = premier.g.id end
        end
    end
    -- départ : le guide prévu pour ce personnage qui commence au plus bas niveau
    local depart
    for _, p in ipairs(guides) do
        if TT:RegisterGuide(p.g) then enregistres[p.g.id] = true end
        if Prevu(p.f) and p.g.minLevel and (not depart or p.g.minLevel < depart.minLevel) then depart = p.g end
    end
    RXPX.depart = depart and depart.id or nil
    Rafraichir()
    return #guides
end

local function NotreRoute(id)
    return type(id) == "string" and (enregistres[id] or id:find("^classe%-")) and true or false
end

-- Route du personnage dans TaverneRoutes : le guide de classe, sauf si une autre route a été choisie à la main.
local function Suivre()
    local base, PK = Base(), TR()
    if not (base and base.suivre and RXPX.depart and PK and PK.char and PK.SetGroupRoute) then return end
    local cur = PK.char.groupRoute
    if cur == RXPX.depart then return end
    if cur == nil or NotreRoute(cur) then pcall(PK.SetGroupRoute, PK, RXPX.depart) end
end

function Enregistrer()
    local n = EnregistrerTout()
    C_Timer.After(1, function() pcall(Suivre) end)
    return n
end
RXPX.Enregistrer = Enregistrer

---------------------------------------------------------------------------
-- Route enregistrée en suivant la fenêtre de RXPGuides
---------------------------------------------------------------------------
-- À l'arrêt, les étapes que la fenêtre a affichées pendant l'enregistrement se mêlent aux étapes de TaverneTrace,
-- dans l'ordre où elles ont été faites : une étape de quête déjà notée par TaverneTrace (ce que tu as réellement
-- fait) garde ses données et prend le texte de la fenêtre (« à l'intérieur, en haut des escaliers ») ; une étape
-- que TaverneTrace ne voit pas (aller à un endroit, parler à un PNJ, maître de classe, vol, foyer) est ajoutée à
-- l'heure où la fenêtre est passée à la suivante. La route porte alors la marque interne `prive = "rxp"`.

local MEMES = { "accept", "complete", "turnin" }

local function MemeQuete(a, b)
    for _, champ in ipairs(MEMES) do
        for _, q in ipairs(b[champ] or {}) do
            for _, r in ipairs(a[champ] or {}) do if q == r then return true end end
        end
    end
    return false
end

local function GenreSimple(s)
    return (s.manual and "maitre") or (s.hearth and "foyer") or (s.bind and "lien") or (s.level and "niveau") or nil
end

local function Copier(s)
    local c = {}
    for k, v in pairs(s) do
        if type(v) == "table" then local t = {} for i, x in pairs(v) do t[i] = x end c[k] = t else c[k] = v end
    end
    return c
end

function RXPX.Fusionner(rec)
    local base = Base()
    local suivi = rec and rec.rxpSuivi
    if not (base and base.etapes ~= false and type(suivi) == "table" and #suivi > 0) then return rec and rec.steps, false end
    local debut = rec.startedAt or 0
    local steps = {}
    for i, s in ipairs(rec.steps or {}) do steps[i] = s end
    local touche = false
    for i, e in ipairs(suivi) do
        local s = e.etape
        if s then
            local suivant = suivi[i + 1]
            local tDeb = debut + (e.t or 0)
            local tFin = suivant and (debut + (suivant.t or 0)) or (rec.updated or time())
            local relie = false
            if s.accept or s.complete or s.turnin then
                -- même quête déjà notée par TaverneTrace : on garde ses données, avec le texte de la fenêtre
                for _, ts in ipairs(steps) do
                    if not ts.source and MemeQuete(ts, s) then
                        relie = true
                        local t = ts.t or tFin
                        if s.text and t >= tDeb - 10 and t <= tFin + 60 and not ts.texteFenetre then
                            ts.texteTrace, ts.text, ts.texteFenetre = ts.text, s.text, true
                            touche = true
                        end
                        break
                    end
                end
            else
                local genre = GenreSimple(s)
                if genre then
                    -- niveau, foyer, maître déjà notés par TaverneTrace à ce moment-là : rien à ajouter
                    for _, ts in ipairs(steps) do
                        if GenreSimple(ts) == genre and math.abs((ts.t or 0) - tFin) <= 120 then relie = true break end
                    end
                    if genre == "niveau" then relie = true end -- les niveaux viennent toujours du jeu
                end
            end
            if not relie then
                local c = Copier(s)
                c.t, c.source, c.rxp = tFin, "rxp", e.n
                if not c.at and suivant and suivant.m then c.map, c.at = suivant.m, { suivant.x, suivant.y } end
                steps[#steps + 1] = c
                touche = true
            end
        end
    end
    if not touche then return rec.steps, false end
    -- ordre chronologique ; une étape sans heure garde la place de la précédente
    local cle, der = {}, debut
    for i, s in ipairs(steps) do
        if s.t then der = s.t end
        cle[s] = { der, i }
    end
    table.sort(steps, function(a, b)
        local x, y = cle[a], cle[b]
        if x[1] ~= y[1] then return x[1] < y[1] end
        return x[2] < y[2]
    end)
    return steps, true
end

---------------------------------------------------------------------------
-- Texte à copier (format TTR1, tout ce qui a été lu)
---------------------------------------------------------------------------

local function Propre(v)
    return (tostring(v):gsub("[|;=\r\n]", "/"))
end

local function Aplatir(t, prefixe, out)
    local cles = {}
    for k in pairs(t) do cles[#cles + 1] = k end
    table.sort(cles, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(cles) do
        local v, nom = t[k], prefixe and (prefixe .. "." .. tostring(k)) or tostring(k)
        if type(v) == "table" then Aplatir(v, nom, out) else out[#out + 1] = nom .. "=" .. Propre(v) end
    end
    return out
end

function RXPX.Texte(fiche)
    local o = { "TTR1", "# " .. LICENCE,
        "g|" .. Propre(fiche.cle) .. "|" .. table.concat({ fiche.race or "", fiche.classe or "", fiche.faction or "", fiche.rxp or "" }, "|")
            .. "|" .. table.concat(Aplatir(fiche.guide or {}, nil, {}), ";") }
    local n = 0
    for _, e in ipairs(fiche.etapes or {}) do
        o[#o + 1] = "e|" .. e.n .. "|" .. table.concat(Aplatir(e.champs or {}, nil, {}), ";")
        for _, l in ipairs(e.lignes or {}) do
            n = n + 1
            o[#o + 1] = "l|" .. e.n .. "|" .. table.concat(Aplatir(l, nil, {}), ";")
        end
    end
    o[#o + 1] = "fin|" .. #(fiche.etapes or {}) .. "|" .. n
    return table.concat(o, "\n"), #(fiche.etapes or {})
end

local function TexteSuivi(suivi)
    local o = { "TTR1", "# " .. LICENCE }
    for _, s in ipairs(suivi) do
        o[#o + 1] = table.concat({ "s", s.t or 0, Propre(s.g), s.n, s.m or "", s.x or "", s.y or "" }, "|")
    end
    o[#o + 1] = "fin|" .. #suivi
    return table.concat(o, "\n")
end

local function Trouver(base, arg)
    if base.guides[arg] then return base.guides[arg] end
    local race, classe = Personnage()
    arg = arg:lower()
    local trouve
    for k, f in pairs(base.guides) do
        if NomGuide(f):lower():find(arg, 1, true) or k:lower():find(arg, 1, true) then
            if f.race == race and f.classe == classe then return f end
            trouve = trouve or f
        end
    end
    return trouve
end

local AIDE = "/trace rxp lire | tout | liste | export [nom] | suivi | suivre | etapes | auto | placer [oui|non] | oublier"

-- Fenêtres du guide suivi placées comme sur l'interface de référence (Ahunt, 06/12/2026 : celle que lit l'analyse
-- vidéo, config/analyse-video.ts), pour un personnage qui ne les a jamais déplacées (positions par défaut du guide :
-- fenêtre à gauche, objet et cible au milieu de l'écran) ; 08/12/2026, nouveau druide. Le guide garde ensuite la position,
-- qu'il enregistre lui-même à la déconnexion. Une fenêtre déjà déplacée à la main n'est jamais touchée.
RXPX.POSITIONS = {
    RXPFrame = { point = { "BOTTOMRIGHT", "BOTTOMRIGHT", -80, 155.5 }, taille = { 486, 134 }, defaut = { "LEFT", 0, 35 } },
    activeItemFrame = { point = { "BOTTOM", "BOTTOM", 211, 169.5 }, defaut = { "CENTER", 0, 0 } },
    activeTargetFrame = { point = { "BOTTOM", "BOTTOM", 616, 91.5 }, defaut = { "CENTER", 0, -50 }, defaut2 = { "CENTER", 0, 0 } },
    arrowFrame = { point = { "TOP", "TOP", 0, -69 }, defaut = { "TOP", 0, 0 } },
}

local function ParDefaut(pos, conf)
    local p = type(pos) == "table" and pos[1]
    if type(p) ~= "table" then return true end -- jamais enregistrée : position par défaut du guide
    for _, d in ipairs({ conf.defaut, conf.defaut2 }) do
        if d and p[1] == d[1] and math.abs((tonumber(p[4]) or 0) - d[2]) < 1 and math.abs((tonumber(p[5]) or 0) - d[3]) < 1 then
            return true
        end
    end
    return false
end

--- Place les fenêtres restées à leur position par défaut ; rend le nombre de fenêtres placées (force : toutes).
function RXPX.Placer(force)
    local rxp = RXP()
    local prof = rxp and rxp.settings and rxp.settings.profile
    if not prof or (InCombatLockdown and InCombatLockdown()) then return 0 end
    prof.framePositions = prof.framePositions or {}
    prof.frameSizes = prof.frameSizes or {}
    local n = 0
    for nom, conf in pairs(RXPX.POSITIONS) do
        local cadre = (rxp.enabledFrames and rxp.enabledFrames[nom]) or (nom == "RXPFrame" and (rxp.RXPFrame or rawget(_G, "RXPFrame"))) or nil
        if cadre and cadre.ClearAllPoints and (force or ParDefaut(prof.framePositions[nom], conf)) then
            local pt = conf.point
            local ok = pcall(function()
                cadre:ClearAllPoints()
                cadre:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
                if conf.taille and cadre.SetSize then cadre:SetSize(conf.taille[1], conf.taille[2]) end
            end)
            if ok then
                prof.framePositions[nom] = { { pt[1], nil, pt[2], pt[3], pt[4] } }
                if conf.taille then prof.frameSizes[nom] = { conf.taille[1], conf.taille[2] } end
                if nom == "RXPFrame" and conf.taille then prof.frameHeight = conf.taille[2] end
                n = n + 1
            end
        end
    end
    return n
end

function TT:RestedXP(arg)
    local base = Base()
    if not base then return end
    local cmd, reste = (arg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    local rxp = RXP()
    if cmd == "" or cmd == "statut" then
        local n, cl = 0, 0
        local _, classe = Personnage()
        for _, f in pairs(base.guides) do n = n + 1; if f.classe == classe then cl = cl + 1 end end
        self:Print(("RXPGuides %s : %d guide(s) lu(s), dont %d par ta classe ; lecture automatique %s ; guide de classe suivi dans TaverneRoutes : %s."):format(
            rxp and VersionRXP() or "absent", n, cl, base.auto and "oui" or "non", base.suivre and "oui" or "non"))
        local g = RXPX.Courant()
        if g then self:Print(("Guide affiché dans RXPGuides : %s — étape %s."):format(g.name, tostring(rawget(_G, "RXPCData") and RXPCData.currentStep or "?"))) end
        self:Print(AIDE)
    elseif cmd == "lire" then
        local g = RXPX.Courant()
        if not g then self:Print("Aucun guide affiché dans RXPGuides."); return end
        local f, err = RXPX.Lire(g)
        if f then self:Print(("%s : %d étapes lues."):format(NomGuide(f), #f.etapes)) else self:Print("Lecture impossible : " .. (err or "?")) end
    elseif cmd == "tout" or cmd == "all" then
        RXPX.LireTout()
    elseif cmd == "liste" or cmd == "list" then
        local l = {}
        for k, f in pairs(base.guides) do l[#l + 1] = { k, f } end
        table.sort(l, function(a, b) return a[1] < b[1] end)
        if #l == 0 then self:Print("Aucun guide lu : /trace rxp tout."); return end
        for _, p in ipairs(l) do
            local f = p[2]
            self:Print(("%s — %d étapes (%s %s)"):format(NomGuide(f), #(f.etapes or {}), f.race or "", f.classe or ""))
        end
    elseif cmd == "export" or cmd == "exporter" then
        local f
        if reste ~= "" then f = Trouver(base, reste) else
            local g = RXPX.Courant()
            if g then f = RXPX.Lire(g) end
        end
        if not f then self:Print("Guide introuvable : /trace rxp liste."); return end
        local texte, n = RXPX.Texte(f)
        self:ShowTextWindow(("%s — %d étapes"):format(NomGuide(f), n), texte,
            "Usage en jeu. Lignes : g| guide, e| étape, l| ligne d'étape, champs tels que lus.")
    elseif cmd == "suivi" then
        local suivi = (self.rec and self.rec.rxpSuivi)
        if not (suivi and #suivi > 0) then
            local id = reste ~= "" and reste or self.db.lastId
            local j = id and self.db.journaux and self.db.journaux[id]
            suivi = j and j.rxp
        end
        if not (suivi and #suivi > 0) then self:Print("Aucune étape suivie pendant un enregistrement."); return end
        self:ShowTextWindow(("Étapes suivies — %d"):format(#suivi), TexteSuivi(suivi),
            "Étapes affichées pendant l'enregistrement : s|secondes|guide|étape|carte|x|y.")
    elseif cmd == "suivre" or cmd == "routes" then
        base.suivre = not base.suivre
        local PK = TR()
        if not base.suivre and PK and PK.char and NotreRoute(PK.char.groupRoute) and PK.SetGroupRoute then
            pcall(PK.SetGroupRoute, PK, nil)
        end
        local n = Enregistrer()
        if base.suivre then
            self:Print(("Guide de classe suivi dans TaverneRoutes (%d guides lus par ta classe)."):format(n))
        else
            self:Print("Guide de classe : plus suivi d'office, toujours proposé dans « Choisir un guide ».")
        end
    elseif cmd == "etapes" or cmd == "étapes" then
        base.etapes = base.etapes == false
        self:Print("Étapes de la fenêtre de RXPGuides mêlées à tes routes enregistrées : " .. (base.etapes and "oui." or "non (seulement ce que tu fais)."))
    elseif cmd == "auto" then
        base.auto = not base.auto
        self:Print("Lecture automatique des guides de RXPGuides : " .. (base.auto and "en marche." or "arrêtée."))
    elseif cmd == "placer" then
        if reste == "non" then base.placer = false; self:Print("Fenêtres du guide suivi : plus placées d'office.")
        elseif reste == "oui" then base.placer = nil; self:Print("Fenêtres du guide suivi : placées d'office pour un personnage qui ne les a jamais déplacées.")
        else
            local n = RXPX.Placer(true)
            self:Print(n > 0 and ("Fenêtres du guide suivi placées comme sur l'interface de référence (%d)."):format(n)
                or "Rien à placer : guide absent, ou en combat.")
        end
    elseif cmd == "oublier" or cmd == "effacer" then
        base.guides = {}
        Enregistrer()
        self:Print("Guides lus : effacés.")
    else
        self:Print(AIDE)
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    -- les guides déjà lus sont proposés à TaverneRoutes dès la connexion, RXPGuides installé ou non
    C_Timer.After(2, function() pcall(Enregistrer) end)
    -- RXPGuides prépare ses guides après la connexion : on attend un peu avant de s'y accrocher
    C_Timer.After(5, function() pcall(RXPX.Accrocher) end)
    -- nouveau personnage : fenêtres du guide suivi à leur place pour l'analyse vidéo
    C_Timer.After(6, function()
        local base = Base()
        if base and base.placer == false then return end
        local ok, n = pcall(RXPX.Placer)
        if ok and n and n > 0 then
            TT:Print(("Fenêtres du guide suivi placées comme sur ton interface de référence (%d). /trace rxp placer non pour ne plus le faire."):format(n))
        end
    end)
end)

---------------------------------------------------------------------------
-- Achats à l'hôtel des ventes (1.10.10, 09/12/2026, druide elfe de la nuit à Darnassus) : une étape de la fenêtre du
-- guide suivi qui demande d'acheter des objets (lignes « collect », étape marquée hôtel des ventes) devient une étape
-- d'achat de la route (`achat = "hv"`), facultative, avec ses objets, leurs quantités et la quête qu'ils servent.
-- Notée d'office pendant l'enregistrement, ou à la demande par /trace achat [n° de l'étape]. Textes de TaverneTrace.
---------------------------------------------------------------------------

-- Fonction pure : les objets à acheter d'une étape (éléments de la fenêtre), son lieu et ses PNJ
function RXPX.Achats(elements)
    local achats, vus, pnjs, map, x, y = {}, {}, {}, nil, nil, nil
    for _, el in ipairs(type(elements) == "table" and elements or {}) do
        if type(el) == "table" then
            local id = tonumber(el.id)
            if el.tag == "collect" and id and not vus[id] then
                vus[id] = true
                achats[#achats + 1] = { id = id, n = math.max(1, math.floor(tonumber(el.qty) or 1)), q = tonumber(el.questId) or false, nom = el.itemName }
            elseif (el.tag == "target" or el.tag == "unitscan") then
                for _, nom in ipairs(Noms(el.unitlist or el.mobs)) do pnjs[#pnjs + 1] = nom end
            end
            local ex, ey, ez = tonumber(el.x), tonumber(el.y), tonumber(el.zone)
            if not map and ex and ey and ez then map, x, y = ez, Arrondi(ex, 10), Arrondi(ey, 10) end
        end
    end
    return achats, map, x, y, pnjs
end

-- Fonction pure : le texte de l'étape, avec les noms d'objets et de quêtes que l'on connaît
function TT.TexteAchatHV(achats, nomObjet, nomQuete)
    local l = {}
    for _, a in ipairs(achats) do
        local nom = (nomObjet and nomObjet(a.id)) or a.nom or ("objet " .. a.id)
        local q = a.q and nomQuete and nomQuete(a.q)
        l[#l + 1] = ("%d × %s%s"):format(a.n, nom, q and (" (pour « " .. q .. " »)") or "")
    end
    return "Hôtel des ventes (facultatif) : achète " .. table.concat(l, ", ") .. "."
end

local function NomObjet(id)
    local nom = GetItemInfo and GetItemInfo(id)
    if not nom and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nom
end

local function NomQuete(q)
    local nom = TT.QuestName and TT.QuestName(q)
    if nom then return nom end
    local PK = rawget(_G, "TaverneRoutes")
    local e = PK and PK.worldQuests and PK.worldQuests[q]
    return e and e[15] or nil
end

function TT:NoterAchatHV(n, auto)
    local rec = self.rec or (self.db and self.db.current)
    local guide = RXPX.Courant()
    if not rec then
        if not auto then self:Print("Aucune séance en cours : /trace start, puis /trace achat.") end
        return
    end
    if not guide then
        if not auto then self:Print("Aucun guide suivi n'est chargé : rien à lire.") end
        return
    end
    n = tonumber(n) or (RXPX.EtapesAffichees()[1])
    local st = n and type(guide.steps) == "table" and guide.steps[n]
    if not st then
        if not auto then self:Print("Étape introuvable dans le guide suivi : /trace achat <numéro de l'étape>.") end
        return
    end
    local achats, map, x, y, pnjs = RXPX.Achats(st.elements)
    if #achats == 0 then
        if not auto then self:Print(("L'étape %d du guide suivi n'a rien à acheter."):format(n)) end
        return
    end
    rec.hvVus = rec.hvVus or {}
    local cle = Cle(guide) .. "#" .. n
    if rec.hvVus[cle] then
        if not auto then self:Print("Cet achat est déjà dans la séance.") end
        return
    end
    rec.hvVus[cle] = true
    if not map then map, x, y = TT.Position() end
    local step = { achat = "hv", optional = true, objets = {}, quantites = {}, pourQuete = {},
        map = map, at = map and { x, y } or nil, npc = pnjs[1], hvLieu = false }
    for _, a in ipairs(achats) do
        step.objets[#step.objets + 1] = a.id
        step.quantites[#step.quantites + 1] = a.n
        step.pourQuete[#step.pourQuete + 1] = a.q
        if a.q then local nq = NomQuete(a.q); if nq then rec.quests = rec.quests or {}; rec.quests[a.q] = nq end end
    end
    step.text = TT.TexteAchatHV(achats, NomObjet, NomQuete)
    self.rec = rec
    TT.AddStep(step)
    return step
end

-- À l'ouverture de l'hôtel des ventes : l'étape d'achat prend l'endroit et le nom du commissaire-priseur
local function HVOuvert()
    local rec = TT.rec
    if not (rec and rec.steps) then return end
    for i = #rec.steps, math.max(1, #rec.steps - 4), -1 do
        local s = rec.steps[i]
        if s.achat == "hv" and not s.hvLieu then
            local map, x, y = TT.Position("npc")
            if not map then map, x, y = TT.Position("player") end
            if map then s.map, s.at = map, { x, y } end
            local nom = UnitName and UnitName("npc")
            if nom and nom ~= "" then s.npc = nom end
            s.hvLieu = true
            TT.db.current = rec
            return
        end
    end
end

if CreateFrame then
    local f = CreateFrame("Frame")
    f:RegisterEvent("AUCTION_HOUSE_SHOW")
    f:SetScript("OnEvent", function() pcall(HVOuvert) end)
end
