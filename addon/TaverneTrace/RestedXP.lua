-- TaverneTrace - lecture des guides de RestedXP Guides installés sur ce PC
--
-- Note, pour chaque guide que l'addon RestedXP (RXPGuides) sait lire pour ce personnage, toutes ses étapes :
-- quêtes à prendre, à faire (objectif) et à rendre, objets à ramasser, monstres visés, vols, maîtres de vol,
-- foyer, entraîneurs, marchands, niveaux, textes, et la position de chaque point (carte du jeu UiMap, x, y en %,
-- plus les coordonnées du monde). Pendant un enregistrement, note aussi chaque étape de RestedXP affichée,
-- avec l'heure et la position du joueur à ce moment-là.
--
-- Licence : les guides livrés avec RXPGuides sont sous Creative Commons BY-NC-SA 4.0 (attribution à RestedXP,
-- pas d'usage commercial, partage dans les mêmes conditions) ; un guide importé depuis l'application RestedXP
-- (guide acheté) reste la propriété de RestedXP. Tout reste dans la sauvegarde de TaverneTrace, pour un usage
-- personnel : rien n'entre dans le journal TTJ1 envoyé au site. TaverneRoutes peut suivre ces guides sur ce PC
-- (guides construits en mémoire à chaque connexion, jamais écrits dans ses fichiers ni dans les routes exportées).

local ADDON, TT = ...

local RXPX = {}
TT.LecteurRXP = RXPX
local Rafraichir -- défini plus bas (liste des guides de TaverneRoutes)

local LICENCE = "RestedXP Guides — CC BY-NC-SA 4.0 (guides livrés avec l'addon) ; guides importés : propriété de RestedXP. Usage personnel."

local function RXP()
    local r = rawget(_G, "RXP")
    if type(r) == "table" and type(r.guides) == "table" then return r end
end

local function Arrondi(v, pas)
    v = tonumber(v)
    if not v then return nil end
    pas = pas or 100
    return math.floor(v * pas + 0.5) / pas
end

local function VersionRXP()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
    if not get then return "" end
    local ok, v = pcall(get, "RXPGuides", "Version")
    return ok and v or ""
end

local function Personnage()
    local _, race = UnitRace("player")
    local _, classe = UnitClass("player")
    return race or "", classe or "", UnitFactionGroup("player") or ""
end

local function Base()
    local db = TT.db
    if not db then return nil end
    db.rxp = db.rxp or {}
    db.rxp.guides = db.rxp.guides or {}
    if db.rxp.auto == nil then db.rxp.auto = true end
    return db.rxp
end

local function Noms(t)
    if type(t) ~= "table" then return nil end
    local l = {}
    for k, v in pairs(t) do
        local nom = type(v) == "string" and v or (type(k) == "string" and v == true and k) or nil
        if nom then l[#l + 1] = nom end
    end
    table.sort(l)
    return #l > 0 and table.concat(l, ", ") or nil
end

local function Ids(t)
    if type(t) ~= "table" then return nil end
    local l = {}
    for k, v in pairs(t) do
        local id = tonumber(type(k) == "number" and k or v)
        if id then l[#l + 1] = id end
    end
    table.sort(l)
    return #l > 0 and l or nil
end

-- Une ligne d'étape de RestedXP (« élément ») ramenée à ce qui sert : quoi, sur quelle quête, où.
local function LireElement(el)
    local e = { tag = el.tag or (el.textOnly and "texte") or "ligne" }
    local q = tonumber(el.questId)
    if q then e.q = q end
    local obj = tonumber(el.obj)
    if obj then e.obj = obj end
    if e.tag == "collect" then
        e.objet = tonumber(el.id) or tonumber(el.ids)
        e.n = tonumber(el.qty)
    elseif (e.tag == "vendor" or e.tag == "train" or e.tag == "use" or e.tag == "usespell") and tonumber(el.id) then
        e.id = tonumber(el.id)
    end
    if el.location then e.lieu = tostring(el.location) end
    if el.fpId then e.vol = tonumber(el.fpId) or el.fpId end
    if el.level then e.niveau = tonumber(el.level) end
    e.cibles = Noms(el.mobs) or Noms(el.unitlist)
    e.objets = Ids(el.activeItems)
    if el.reward then e.recompense = tonumber(el.reward) or el.reward end
    if el.x and el.y and el.zone then
        e.carte = tonumber(el.zone) or el.zone
        e.x, e.y = Arrondi(el.x), Arrondi(el.y)
        if el.radius then e.rayon = Arrondi(el.radius, 10) end
        if el.wx and el.wy then
            e.wx, e.wy, e.inst = Arrondi(el.wx, 10), Arrondi(el.wy, 10), tonumber(el.instance)
        end
    end
    local texte = el.rawtext or el.text
    if type(texte) == "string" and texte ~= "" then e.texte = texte:sub(1, 240) end
    return e
end

-- Toutes les étapes d'un guide déjà lu par RestedXP (guide.steps), dans l'ordre du guide.
local function LireEtapes(guide)
    local etapes = {}
    for i, st in ipairs(guide.steps or {}) do
        local lignes, points = {}, 0
        local etape = { n = i }
        for _, el in ipairs(type(st.elements) == "table" and st.elements or {}) do
            if type(el) == "table" then
                local ok, e = pcall(LireElement, el)
                if ok and e then
                    lignes[#lignes + 1] = e
                    if e.x then
                        points = points + 1
                        if not etape.carte then etape.carte, etape.x, etape.y = e.carte, e.x, e.y end
                    end
                end
            end
        end
        etape.lignes = lignes
        etape.points = points
        if st.label then etape.repere = tostring(st.label) end
        if st.requires then etape.exige = tostring(st.requires) end
        if st.sticky then etape.permanente = true end
        if st.optional then etape.facultative = true end
        etapes[i] = etape
    end
    return etapes
end

local function Cle(guide)
    return (guide.key or ((guide.group or "?") .. "|" .. (guide.name or "?")))
end

-- Lit un guide (le fait analyser par RestedXP s'il ne l'est pas encore) et le range dans la sauvegarde.
function RXPX.Lire(guide)
    local rxp, base = RXP(), Base()
    if not (rxp and base and type(guide) == "table" and guide.name) then return nil, "RestedXP absent" end
    if rxp.emptyGuide and guide == rxp.emptyGuide then return nil, "guide vide" end
    local lu = guide
    if type(guide.steps) ~= "table" then
        if type(rxp.FetchGuide) ~= "function" then return nil, "RestedXP trop ancien" end
        local ok, g = pcall(rxp.FetchGuide, rxp, guide)
        if not ok or type(g) ~= "table" or type(g.steps) ~= "table" then return nil, "illisible pour ce personnage" end
        lu = g
    end
    local race, classe, faction = Personnage()
    local cle = Cle(lu)
    local etapes = LireEtapes(lu)
    local fiche = {
        cle = cle, nom = lu.name, groupe = lu.group, sousgroupe = lu.subgroup, version = tonumber(lu.version),
        suivant = lu.next and tostring(lu.next) or nil, importe = lu.imported and true or nil,
        race = race, classe = classe, faction = faction, lu = time(), rxp = VersionRXP(), licence = LICENCE,
        etapes = etapes,
    }
    -- les étapes dépendent de la race et de la classe (lignes « << Classe Race » du guide)
    base.guides[cle .. "@" .. race .. "-" .. classe] = fiche
    if RXPX.Enregistrer then RXPX.Enregistrer(fiche); Rafraichir() end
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

-- Tous les guides proposés par RestedXP, un toutes les 0,1 s pour ne pas figer le jeu.
function RXPX.LireTout()
    local rxp = RXP()
    if not rxp then TT:Print("RestedXP Guides n'est pas chargé."); return end
    if RXPX.enCours then TT:Print("Lecture déjà en cours…"); return end
    local liste = ListeGuides(rxp)
    RXPX.enCours = true
    local i, ok, refus, etapes = 0, 0, 0, 0
    TT:Print(("Lecture de %d guides RestedXP…"):format(#liste))
    local function Suite()
        i = i + 1
        local g = liste[i]
        if not g then
            RXPX.enCours = false
            TT:Print(("RestedXP : %d guides notés (%d étapes), %d illisibles pour ce personnage. /tt rxp liste"):format(ok, etapes, refus))
            return
        end
        local fiche = RXPX.Lire(g)
        if fiche then ok = ok + 1; etapes = etapes + #fiche.etapes else refus = refus + 1 end
        C_Timer.After(0.1, Suite)
    end
    Suite()
end

-- Pendant un enregistrement : chaque étape de RestedXP affichée, avec l'heure et la position du joueur.
local function NoterSuivi(n)
    local rec = TT.recording and TT.rec
    local guide = RXPX.Courant()
    if not (rec and guide and tonumber(n)) then return end
    local cle = Cle(guide)
    rec.rxpSuivi = rec.rxpSuivi or {}
    local der = rec.rxpSuivi[#rec.rxpSuivi]
    if der and der.g == cle and der.n == n then return end
    if #rec.rxpSuivi >= 20000 then return end
    local map, x, y = TT.Position()
    rec.rxpSuivi[#rec.rxpSuivi + 1] = { t = time() - (rec.startedAt or 0), g = cle, n = tonumber(n), m = map, x = x, y = y }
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
    local base = Base()
    local g = RXPX.Courant()
    if base and base.auto and g then RXPX.Lire(g) end
end

---------------------------------------------------------------------------
-- Guides de RestedXP suivis dans TaverneRoutes (à la demande, jamais choisis tout seuls)
---------------------------------------------------------------------------
-- Chaque guide noté devient un guide de TaverneRoutes, construit en mémoire à chaque connexion à partir de la
-- sauvegarde de TaverneTrace : rien n'est écrit dans les fichiers de TaverneRoutes ni dans ses routes. Il porte
-- kind = "rxp" : TaverneRoutes le propose dans « Choisir un guide » et par /tr load, mais ne le charge jamais de
-- lui-même à la place de tes routes.

local function Slug(t)
    return (tostring(t or ""):lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", ""))
end

local function Ajouter(liste, v)
    for _, x in ipairs(liste) do if x == v then return end end
    liste[#liste + 1] = v
end

local function TexteLisible(t)
    if type(t) ~= "string" then return nil end
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("%*quest%*", ""):gsub("%s+", " ")
    t = t:gsub("^%s+", ""):gsub("%s+$", "")
    return t ~= "" and t or nil
end

-- Une étape de RestedXP → une étape de TaverneRoutes (prendre, faire, rendre, niveau, foyer, point à atteindre).
local function VersEtape(e)
    local accept, complete, turnin, points, textes = {}, {}, {}, {}, {}
    local s, objs = {}, {}
    for _, l in ipairs(e.lignes or {}) do
        if l.tag == "accept" and l.q then Ajouter(accept, l.q)
        elseif l.tag == "turnin" and l.q then Ajouter(turnin, l.q)
        elseif l.tag == "complete" and l.q then Ajouter(complete, l.q); objs[#objs + 1] = l.obj or false
        elseif l.tag == "collect" and l.q then Ajouter(complete, l.q); objs[#objs + 1] = false
        elseif l.tag == "xp" and l.niveau then s.level = l.niveau
        elseif l.tag == "home" and l.lieu then s.bind = { l.lieu }
        end
        if l.carte and l.x and l.y and #points < 8 then points[#points + 1] = { l.carte, l.x, l.y } end
        local t = l.tag ~= "goto" and TexteLisible(l.texte)
        if t and #textes < 3 then textes[#textes + 1] = t end
    end
    if #accept > 0 then s.accept = accept end
    if #complete > 0 then
        s.complete = complete
        -- un seul objectif d'une seule quête : TaverneRoutes le suit à part (comme une route de TaverneTrace)
        if #complete == 1 and #objs == 1 and objs[1] then s.obj = objs[1] end
        if #points > 1 then s.spots = points end
    end
    if #turnin > 0 then s.turnin = turnin end
    if points[1] then s.map, s.at = points[1][1], { points[1][2], points[1][3] } end
    if #textes > 0 then s.text = table.concat(textes, " — ") end
    -- une étape sans quête, sans niveau, sans foyer et sans lieu n'est qu'un conseil : on la laisse
    if not (s.accept or s.complete or s.turnin or s.level or s.bind or s.at) then return nil end
    if e.facultative then s.optional = true end
    s.rxp = e.n
    return s
end

function RXPX.VersGuide(fiche)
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
    local a, b = tostring(fiche.nom or ""):match("(%d+)%s*%-%s*(%d+)")
    local map
    for _, s in ipairs(steps) do if s.map then map = s.map break end end
    return {
        id = "rxp-" .. Slug(fiche.cle),
        name = "RestedXP · " .. tostring(fiche.nom or fiche.cle),
        kind = "rxp",
        source = "RestedXP",
        licence = fiche.licence,
        faction = fiche.faction ~= "" and fiche.faction or nil,
        minLevel = tonumber(a), maxLevel = tonumber(b),
        map = map,
        rev = "rxp-" .. tostring(fiche.version or 0) .. "-" .. tostring(fiche.lu or 0),
        quests = quests,
        steps = steps,
    }
end

-- Pour chaque guide noté, la fiche lue par le personnage le plus proche : même race et même classe, puis même
-- classe, puis même race, dans sa faction (RestedXP saute les lignes réservées à une autre race ou classe).
local function Choisir(base)
    local race, classe, faction = Personnage()
    local meilleures = {}
    for _, f in pairs(base.guides) do
        if f.faction == faction or f.faction == "" or not f.faction then
            local score = (f.race == race and 1 or 0) + (f.classe == classe and 2 or 0)
            local m = meilleures[f.cle]
            if not m or score > m[1] or (score == m[1] and (f.lu or 0) > (m[2].lu or 0)) then meilleures[f.cle] = { score, f } end
        end
    end
    return meilleures
end

local enregistres = {}

function Rafraichir()
    local PK = _G.TaverneRoutes
    if PK and PK.RefreshHub then pcall(PK.RefreshHub, PK) end
end

function RXPX.Enregistrer(fiche)
    local base = Base()
    if not (base and base.routes ~= false and fiche) then return end
    local ok, guide = pcall(RXPX.VersGuide, fiche)
    if not (ok and guide) then return end
    local _, classe = UnitClass("player")
    if fiche.classe ~= classe then guide.name = guide.name .. " (lu en " .. tostring(fiche.classe):lower() .. ")" end
    if TT:RegisterGuide(guide) then enregistres[guide.id] = true end
    return guide
end

function RXPX.EnregistrerTout()
    local base = Base()
    if not (base and base.routes ~= false) then return 0 end
    local n = 0
    for _, m in pairs(Choisir(base)) do
        if RXPX.Enregistrer(m[2]) then n = n + 1 end
    end
    Rafraichir()
    return n
end

function RXPX.Retirer()
    for id in pairs(enregistres) do TT:UnregisterGuide(id) end
    enregistres = {}
    Rafraichir()
end

---------------------------------------------------------------------------
-- Texte à copier (format TTR1, usage personnel)
---------------------------------------------------------------------------

local function Propre(v)
    return (tostring(v):gsub("[|;=\r\n]", "/"))
end

local function Champs(t, ignore)
    local cles = {}
    for k, v in pairs(t) do
        if not ignore[k] and type(v) ~= "table" then cles[#cles + 1] = k end
    end
    table.sort(cles)
    local l = {}
    for _, k in ipairs(cles) do l[#l + 1] = k .. "=" .. Propre(t[k]) end
    if type(t.objets) == "table" then l[#l + 1] = "objets=" .. table.concat(t.objets, ",") end
    return table.concat(l, ";")
end

local IGNORE_LIGNE = { tag = true, carte = true, x = true, y = true }

function RXPX.Texte(fiche)
    local o = { "TTR1", "# " .. LICENCE,
        table.concat({ "g", Propre(fiche.cle), Propre(fiche.nom or ""), Propre(fiche.groupe or ""), fiche.version or 0,
            fiche.race or "", fiche.classe or "", fiche.faction or "", fiche.rxp or "", fiche.importe and "importe" or "livre" }, "|") }
    local n = 0
    for _, e in ipairs(fiche.etapes or {}) do
        o[#o + 1] = table.concat({ "e", e.n, e.carte or "", e.x or "", e.y or "", Propre(e.repere or "") }, "|")
        for _, l in ipairs(e.lignes or {}) do
            n = n + 1
            o[#o + 1] = table.concat({ "l", e.n, l.tag, l.carte or "", l.x or "", l.y or "", Champs(l, IGNORE_LIGNE) }, "|")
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
        if (f.nom or ""):lower():find(arg, 1, true) or k:lower():find(arg, 1, true) then
            if f.race == race and f.classe == classe then return f end
            trouve = trouve or f
        end
    end
    return trouve
end

function TT:RestedXP(arg)
    local base = Base()
    if not base then return end
    local cmd, reste = (arg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    local rxp = RXP()
    if cmd == "" or cmd == "statut" then
        local n = 0
        for _ in pairs(base.guides) do n = n + 1 end
        local g = RXPX.Courant()
        self:Print(("RestedXP %s : %d guide(s) noté(s), lecture automatique %s, proposés dans TaverneRoutes : %s."):format(
            rxp and VersionRXP() or "absent", n, base.auto and "en marche" or "arrêtée", base.routes ~= false and "oui" or "non"))
        if g then self:Print(("Guide affiché : %s — étape %s."):format(g.name, tostring(rawget(_G, "RXPCData") and RXPCData.currentStep or "?"))) end
        self:Print("/tt rxp lire | tout | liste | export [nom] | suivi | routes | auto | oublier")
    elseif cmd == "lire" then
        local g = RXPX.Courant()
        if not g then self:Print("Aucun guide RestedXP affiché."); return end
        local f, err = RXPX.Lire(g)
        if f then self:Print(("%s : %d étapes notées."):format(f.nom, #f.etapes)) else self:Print("Lecture impossible : " .. (err or "?")) end
    elseif cmd == "tout" or cmd == "all" then
        RXPX.LireTout()
    elseif cmd == "liste" or cmd == "list" then
        local l = {}
        for k, f in pairs(base.guides) do l[#l + 1] = { k, f } end
        table.sort(l, function(a, b) return a[1] < b[1] end)
        if #l == 0 then self:Print("Aucun guide noté : /tt rxp lire ou /tt rxp tout."); return end
        for _, p in ipairs(l) do
            local f = p[2]
            self:Print(("%s — %d étapes (%s %s)%s"):format(f.nom or p[1], #(f.etapes or {}), f.race or "", f.classe or "", f.importe and ", importé" or ""))
        end
    elseif cmd == "export" or cmd == "exporter" then
        local f
        if reste ~= "" then f = Trouver(base, reste) else
            local g = RXPX.Courant()
            if g then f = RXPX.Lire(g) end
        end
        if not f then self:Print("Guide introuvable : /tt rxp liste."); return end
        local texte, n = RXPX.Texte(f)
        self:ShowTextWindow(("RestedXP — %s (%d étapes)"):format(f.nom or "?", n), texte,
            "Usage personnel (licence de RestedXP). Lignes : e|étape|carte|x|y|repère, l|étape|quoi|carte|x|y|détails.")
    elseif cmd == "suivi" then
        local suivi = (self.rec and self.rec.rxpSuivi)
        if not (suivi and #suivi > 0) then
            local id = reste ~= "" and reste or self.db.lastId
            local j = id and self.db.journaux and self.db.journaux[id]
            suivi = j and j.rxp
        end
        if not (suivi and #suivi > 0) then self:Print("Aucune étape RestedXP suivie pendant un enregistrement."); return end
        self:ShowTextWindow(("RestedXP suivi — %d étapes"):format(#suivi), TexteSuivi(suivi),
            "Étapes de RestedXP affichées pendant l'enregistrement : s|secondes|guide|étape|carte|x|y.")
    elseif cmd == "routes" or cmd == "taverneroutes" then
        base.routes = base.routes == false
        if base.routes then
            self:Print(("Guides RestedXP dans TaverneRoutes : proposés (%d). Choisis-en un dans « Choisir un guide » ou par /tr load."):format(RXPX.EnregistrerTout()))
        else
            RXPX.Retirer()
            self:Print("Guides RestedXP dans TaverneRoutes : retirés.")
        end
    elseif cmd == "auto" then
        base.auto = not base.auto
        self:Print("Lecture automatique du guide RestedXP affiché : " .. (base.auto and "en marche." or "arrêtée."))
    elseif cmd == "oublier" or cmd == "effacer" then
        base.guides = {}
        RXPX.Retirer()
        self:Print("Guides RestedXP notés : effacés.")
    else
        self:Print("/tt rxp lire | tout | liste | export [nom] | suivi | routes | auto | oublier")
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    -- les guides déjà notés sont proposés à TaverneRoutes dès la connexion, même sans RestedXP
    pcall(RXPX.EnregistrerTout)
    -- RestedXP prépare ses guides après la connexion : on attend un peu avant de s'y accrocher
    C_Timer.After(5, function() pcall(RXPX.Accrocher) end)
end)
