-- TaverneTrace - enregistreur de routes pour TaverneRoutes
-- Capture les quêtes acceptées, terminées et rendues, les PNJ et les positions,
-- puis fabrique un guide au format TaverneRoutes (utilisable directement ou exportable).

local ADDON, TT = ...
TaverneTrace = TT

TT.version = "1.11.0"

-- Les erreurs Lua sont souvent masquées par le jeu : TaverneTrace note les siennes (sauvegarde, /trace diag) et en
-- prévient une fois dans la discussion, pour qu'un enregistrement ne s'arrête plus en silence.
function TT:NoterErreur(ou, err)
    local db = self.db
    local msg = tostring(err)
    if db then
        db.erreurs = db.erreurs or {}
        for _, e in ipairs(db.erreurs) do
            if e.msg == msg then e.n = (e.n or 1) + 1; e.der = time and time() or 0 return end
        end
        table.insert(db.erreurs, 1, { ou = ou, msg = msg, n = 1, der = time and time() or 0, version = TT.version,
            pile = debugstack and debugstack(3, 6, 0) or nil })
        while #db.erreurs > 20 do table.remove(db.erreurs) end
    end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555TaverneTrace - erreur|r (" .. tostring(ou) .. ") : " .. msg .. "  — /trace diag")
    end
end

-- 1.10.14 (13/12/2026, « Vos add-ons subissent un grand nombre d'erreurs » sans savoir lequel) : relevé des erreurs Lua
-- de tous les addons, gardé dans la sauvegarde (db.erreursJeu, 40 au plus, regroupées par message) et lu par
-- /trace erreurs. Le gestionnaire du jeu reste appelé ensuite : rien ne change à l'affichage habituel.
TT.ERREURS_MAX = 40

-- Fonction pure : range une erreur dans la liste (la plus récente en tête), renvoie l'entrée.
function TT.RangerErreur(liste, msg, pile, quand)
    msg = tostring(msg or "?"):sub(1, 400)
    for i, e in ipairs(liste) do
        if e.msg == msg then
            e.n, e.der = (e.n or 1) + 1, quand
            if i > 1 then table.remove(liste, i); table.insert(liste, 1, e) end
            return e
        end
    end
    local ou = msg:match("[Aa]dd[Oo]ns[\\/]([^\\/]+)[\\/]")
        or (type(pile) == "string" and pile:match("[Aa]dd[Oo]ns[\\/]([^\\/]+)[\\/]")) or "?"
    local e = { msg = msg, addon = ou, n = 1, prem = quand, der = quand,
        pile = type(pile) == "string" and pile:sub(1, 1200) or nil, version = TT.version }
    table.insert(liste, 1, e)
    while #liste > TT.ERREURS_MAX do table.remove(liste) end
    return e
end

-- Fonction pure : les erreurs regroupées par addon, la plus fréquente d'abord (« Questie ×12, TaverneMacros ×2 »).
function TT.BilanErreurs(liste, depuis)
    local par, ordre = {}, {}
    for _, e in ipairs(liste or {}) do
        if not depuis or (e.der or 0) >= depuis then
            local a = e.addon or "?"
            if not par[a] then par[a] = 0; ordre[#ordre + 1] = a end
            par[a] = par[a] + (e.n or 1)
        end
    end
    table.sort(ordre, function(x, y) return par[x] > par[y] or (par[x] == par[y] and x < y) end)
    local l, total = {}, 0
    for _, a in ipairs(ordre) do l[#l + 1] = a .. " ×" .. par[a]; total = total + par[a] end
    return total, table.concat(l, ", ")
end

TT.erreursTampon = {}
local function ListeErreurs()
    local db = TT.db
    if type(db) == "table" then
        db.erreursJeu = db.erreursJeu or {}
        return db.erreursJeu
    end
    return TT.erreursTampon
end

if type(seterrorhandler) == "function" and type(geterrorhandler) == "function" then
    local ancien = geterrorhandler()
    local dedans = false
    seterrorhandler(function(msg, ...)
        if not dedans then
            dedans = true
            pcall(function()
                local pile = debugstack and debugstack(3, 12, 0) or nil
                TT.RangerErreur(ListeErreurs(), msg, pile, time and time() or 0)
            end)
            dedans = false
        end
        if ancien then return ancien(msg, ...) end
    end)
end

function TT:ListeErreursJeu(arg)
    local liste = ListeErreurs()
    arg = (arg or ""):lower()
    if arg == "effacer" or arg == "vider" or arg == "reset" then
        if self.db then self.db.erreursJeu = {} end
        TT.erreursTampon = {}
        self:Print("Relevé des erreurs Lua vidé.")
        return
    end
    if #liste == 0 then self:Print("Aucune erreur Lua relevée depuis le dernier effacement.") return end
    local total, bilan = TT.BilanErreurs(liste)
    self:Print(("%d erreur(s) Lua relevée(s) : %s. Détail ci-dessous (les plus récentes d'abord) ; /trace erreurs effacer pour vider."):format(total, bilan))
    for i, e in ipairs(liste) do
        if i > 8 then self:Print(("… et %d autre(s) : le détail complet est dans la sauvegarde de TaverneTrace."):format(#liste - 8)) break end
        self:Print(("|cffff8080%s|r ×%d (%s) : %s"):format(e.addon or "?", e.n or 1, date and date("%d/%m %H:%M", e.der or 0) or "", e.msg))
    end
end

TT.vus = {}   -- événements reçus depuis la connexion, par module (/trace diag)
local unpack = unpack or table.unpack
function TT.Protege(ou, fn)
    return function(...)
        local args, n = { ... }, select("#", ...)
        local ev = type(args[2]) == "string" and args[2] or "?"
        TT.vus[ou] = TT.vus[ou] or { n = 0 }
        TT.vus[ou].n, TT.vus[ou].der, TT.vus[ou].t = TT.vus[ou].n + 1, ev, GetTime and GetTime() or 0
        local ok, err = pcall(fn, unpack(args, 1, n))
        if not ok then TT:NoterErreur(ou .. (type(args[2]) == "string" and (" " .. args[2]) or ""), err) end
    end
end
TT.recording = false
TT.rec = nil
TT.buttons = {}

local DEFAULTS = {
    routes = {},
    buttons = {},
    levels = true,
    messages = true,   -- une ligne dans la discussion à chaque étape (/trace messages pour couper, utile en vidéo)
    voyages = true,    -- vols, bateaux, zeppelins, pierre de foyer
    maitres = true,    -- visites au maître de classe
    journal = true,    -- journal complet de la partie pendant l'enregistrement (Journal.lua)
    current = nil,
    lastId = nil,
}

local function applyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            applyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

local function notifyRoutes()
    local PK = _G.TaverneRoutes
    if PK and PK.RefreshHub then PK:RefreshHub() end
    if TT.RafraichirRoutes then pcall(TT.RafraichirRoutes, TT) end
end

function TT:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffe0a23bTaverneTrace|r : " .. tostring(msg))
    end
end

---------------------------------------------------------------------------
-- Outils : position, PNJ, quêtes, noms de fichiers
---------------------------------------------------------------------------

local function posRound(v)
    return math.floor(v * 1000 + 0.5) / 10
end

-- Position du joueur (ou d'une unité) sur la carte courante : map, x (0-100), y (0-100)
local function Position(unit)
    unit = unit or "player"
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
        local map = C_Map.GetBestMapForUnit("player")
        if map then
            local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, unit)
            if ok and pos and pos.GetXY then
                local x, y = pos:GetXY()
                if x and y and x > 0 and y > 0 then
                    return map, posRound(x), posRound(y)
                end
            end
        end
    end
    if GetPlayerMapPosition then
        local ok, x, y = pcall(GetPlayerMapPosition, unit)
        if ok and x and y and x > 0 and y > 0 then
            local map = (GetCurrentMapAreaID and GetCurrentMapAreaID()) or 0
            return map, posRound(x), posRound(y)
        end
    end
end

local function NpcName()
    for _, unit in ipairs({ "npc", "target", "mouseover" }) do
        local name = UnitName(unit)
        if name and name ~= "" and name ~= UNKNOWNOBJECT then
            return name
        end
    end
end

local function QuestName(id)
    if not id or id == 0 then return nil end
    if C_QuestLog then
        if C_QuestLog.GetTitleForQuestID then
            local ok, name = pcall(C_QuestLog.GetTitleForQuestID, id)
            if ok and name then return name end
        end
        if C_QuestLog.GetInfo and C_QuestLog.GetLogIndexForQuestID then
            local i = C_QuestLog.GetLogIndexForQuestID(id)
            local info = i and C_QuestLog.GetInfo(i)
            if info and info.title then return info.title end
        end
    end
    if GetQuestLogIndexByID and GetQuestLogTitle then
        local ok, i = pcall(GetQuestLogIndexByID, id)
        if ok and i and i > 0 then
            local title = GetQuestLogTitle(i)
            if title then return title end
        end
    end
    if GetQuestInfo then
        local ok, name = pcall(GetQuestInfo, id)
        if ok and name and name ~= "" then return name end
    end
    -- quête absente du cache du jeu : la base de TaverneRoutes, puis TaverneRoutes lui-même (Questie, noms retenus)
    local PK = rawget(_G, "TaverneRoutes")
    local e = PK and PK.worldQuests and PK.worldQuests[id]
    if e and type(e[15]) == "string" and e[15] ~= "" then return e[15] end
    if PK and PK.GetQuestName then
        local ok, name = pcall(PK.GetQuestName, PK, id)
        if ok and type(name) == "string" and not name:find("#%d") then return name end
    end
end

local ACCENTS = {
    { "à", "a" }, { "á", "a" }, { "â", "a" }, { "ä", "a" }, { "ã", "a" }, { "å", "a" },
    { "ç", "c" }, { "é", "e" }, { "è", "e" }, { "ê", "e" }, { "ë", "e" },
    { "î", "i" }, { "ï", "i" }, { "í", "i" }, { "ì", "i" },
    { "ô", "o" }, { "ö", "o" }, { "ó", "o" }, { "ò", "o" }, { "õ", "o" },
    { "ù", "u" }, { "û", "u" }, { "ü", "u" }, { "ú", "u" },
    { "ñ", "n" }, { "ÿ", "y" }, { "œ", "oe" }, { "æ", "ae" },
}

local function slug(text)
    local s = string.lower(tostring(text or "route"))
    for _, pair in ipairs(ACCENTS) do s = s:gsub(pair[1], pair[2]) end
    s = s:gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")
    if s == "" then s = "route" end
    return s
end

---------------------------------------------------------------------------
-- Étapes : ajout, fusion, annulation
---------------------------------------------------------------------------

-- clé de dédoublonnage d'une étape de quête : genre et quête (une étape d'objectif : quête et rang de l'objectif)
local function stepKey(step)
    if step.complete and step.obj then return "obj", step.complete[1] .. "-" .. step.obj end
    for _, kind in ipairs({ "accept", "complete", "turnin" }) do
        if step[kind] then return kind, step[kind][1] end
    end
end

local function rebuildSeen(rec)
    rec.seen = {}
    rec.objSteps = {}
    for _, step in ipairs(rec.steps) do
        local kind, q = stepKey(step)
        if kind and q then
            rec.seen[kind] = rec.seen[kind] or {}
            rec.seen[kind][q] = true
        end
        if step.obj and step.complete then rec.objSteps[step.complete[1]] = true end
    end
end

local function lastStep()
    return TT.rec and TT.rec.steps[#TT.rec.steps]
end

local function stepLabel(step)
    if step.obj and step.text then return step.text end
    for _, kind in ipairs({ "accept", "complete", "turnin" }) do
        if step[kind] then
            local name = QuestName(step[kind][1]) or ("quête " .. tostring(step[kind][1]))
            local verb = kind == "accept" and "Prendre" or (kind == "complete" and "Faire" or "Rendre")
            if step.npc and step.action == "parler" then return verb .. " : " .. name .. " (parler à " .. step.npc .. ")" end
            if step.npc and step.action == "cliquer" then return verb .. " : " .. name .. " (cliquer sur " .. step.npc .. ")" end
            if step.action == "objet" then return verb .. " : " .. name .. " (objet des sacs)" end
            return verb .. " : " .. name
        end
    end
    if step.level then return "Niveau " .. step.level end
    if step.bind then return "Lier la pierre de foyer : " .. tostring(step.bind[1]) end
    if step.hearth then return step.text or "Pierre de foyer" end
    return step.text or "Étape"
end

-- Objectifs avancés sous l'eau (08/12/2026, épreuve du lion de mer du druide) : l'étape qui en sort reçoit d'office
-- une note « Sous l'eau », que TaverneRoutes affiche comme conseil de la route. Sous l'eau : IsSubmerged, sinon la barre
-- de souffle (MIRROR_TIMER_START « BREATH »).
local sousEau = {} -- [quête] = { [rang de l'objectif] = { map, x, y, nom } }
local souffle = false
TT.SousEauVu = sousEau
function TT.SousEau()
    if IsSubmerged then
        local ok, v = pcall(IsSubmerged)
        if ok and v then return true end
    end
    return souffle
end
function TT.SouffleChange(actif) souffle = actif and true or false end

local function NoteSousEau(step)
    local q = type(step.complete) == "table" and step.complete[1]
    local e = q and sousEau[q]
    if not e then return end
    local v = step.obj and e[step.obj]
    if not v and not step.obj then local _, w = next(e); v = w end
    if not v then return end
    local ou = (v[2] and v[3]) and (" (%.1f, %.1f)"):format(v[2], v[3]) or ""
    local texte = ("Sous l'eau : %s%s. Surveille ta barre de souffle."):format(v[4] or "l'objectif se fait ici", ou)
    if not (step.note and step.note:find("Sous l'eau", 1, true)) then
        step.note = step.note and (step.note .. " · " .. texte) or texte
        step.noteAuto = true
    end
    if step.obj then e[step.obj] = nil else sousEau[q] = nil end
    if sousEau[q] and not next(sousEau[q]) then sousEau[q] = nil end
end
TT.NoteSousEau = NoteSousEau

local function addStep(step)
    local rec = TT.rec
    if not rec then return end
    step.t = step.t or time() -- heure de l'étape : sert à ranger les étapes de la fenêtre du guide suivi
    -- sous-zone où l'étape est faite (« Vallée des Frigères », « Kharanos ») : coupe et nomme les chapitres (Parties.lua)
    if step.sz == nil and GetSubZoneText then
        local ok, sz = pcall(GetSubZoneText)
        if ok and type(sz) == "string" and sz ~= "" then step.sz = sz end
    end

    local kind, qid = stepKey(step)
    if kind and qid then
        rec.seen = rec.seen or {}
        rec.seen[kind] = rec.seen[kind] or {}
        if rec.seen[kind][qid] then return end
        rec.seen[kind][qid] = true
    end

    -- fusionne deux étapes identiques consécutives (double événement, reprise)
    local prev = rec.steps[#rec.steps]
    if prev then
        local k1, q1 = stepKey(step)
        local k2, q2 = stepKey(prev)
        local same = k1 ~= nil and k1 == k2 and q1 == q2
        if same then
            prev.npc = prev.npc or step.npc
            prev.npcid = prev.npcid or step.npcid
            prev.map = prev.map or step.map
            prev.at = prev.at or step.at
            rec.updated = time()
            TT.db.current = rec
            if TT.RefreshButtons then TT:RefreshButtons() end
            return
        end
    end

    pcall(NoteSousEau, step)
    -- niveau du personnage avec la part de sa barre d'expérience (1.11.0), et monstres tués hors quête depuis la dernière
    -- étape : une étape d'expérience avant celle-ci
    if step.nv == nil and TT.NiveauPrecis then
        local ok, nv = pcall(TT.NiveauPrecis)
        if ok then step.nv = nv end
    end
    if step.source ~= "rxp" and not step.xp and TT.FarmAvant then pcall(TT.FarmAvant, TT) end
    rec.steps[#rec.steps + 1] = step
    rec.updated = time()
    TT.db.current = rec
    if TT.RefreshButtons then TT:RefreshButtons() end
    if TT.RafraichirRoutes then pcall(TT.RafraichirRoutes, TT) end
    if TT.db.messages ~= false then TT:Print(("%d. %s"):format(#rec.steps, stepLabel(step))) end
end
TT.AddStep = addStep

-- Rendus oubliés (09/12/2026, druide elfe de la nuit : « Haine folle » et « Ferocitas le Mangeur de rêves » rendus à
-- Tallonkai Swiftroot pendant que l'enregistrement était en pause) : /trace oublis ajoute à la fin de la séance les
-- quêtes prises ou faites dans la séance que le jeu donne pour rendues sans étape de rendu, puis les quêtes du journal
-- que le même PNJ donne et que la séance n'a pas notées (la suite prise dans la foulée). Fonction pure, testée.
function TT.Oublis(rec, W, rendue, journal)
    local acc, tur, faites, dernier = {}, {}, {}, {}
    for i, s in ipairs(rec.steps or {}) do
        for _, q in ipairs(type(s.accept) == "table" and s.accept or {}) do acc[q] = true; dernier[q] = i end
        for _, q in ipairs(type(s.turnin) == "table" and s.turnin or {}) do tur[q] = true end
        for _, q in ipairs(type(s.complete) == "table" and s.complete or {}) do faites[q] = true; dernier[q] = i end
    end
    local liste = {}
    for q in pairs(dernier) do
        if not tur[q] and rendue(q) then liste[#liste + 1] = q end
    end
    table.sort(liste, function(a, b) return dernier[a] < dernier[b] end)
    -- le PNJ là où la séance l'a vu (dernière étape qui le nomme), sinon la base de TaverneRoutes
    local function Lieu(nom, e, champ)
        for i = #(rec.steps or {}), 1, -1 do
            local s = rec.steps[i]
            if nom and s.npc == nom and s.map and s.at then return s.map, s.at[1], s.at[2], s.sz end
        end
        if e then return e[champ], e[champ + 1], e[champ + 2], nil end
    end
    local out, pnjs = {}, {}
    for _, q in ipairs(liste) do
        local e = W and W[q]
        local nom = e and e[14] or nil
        local map, x, y, sz = Lieu(nom, e, 11)
        out[#out + 1] = { kind = "turnin", q = q, npc = nom, map = map, x = x, y = y, sz = sz }
        if nom and map then pnjs[nom] = { map, x, y, sz } end
    end
    for _, q in ipairs(journal or {}) do
        local e = W and W[q]
        local nom = e and e[10]
        local p = nom and pnjs[nom]
        if p and not acc[q] and not tur[q] then
            out[#out + 1] = { kind = "accept", q = q, npc = nom, map = p[1], x = p[2], y = p[3], sz = p[4] }
        end
    end
    return out
end

-- Plan complet des oublis (1.10.9) : la séance en cours, la route précédente du même personnage (une séance arrêtée
-- puis relancée), et ce que l'addon a noté hors enregistrement (`hors` : quêtes prises ou rendues pendant une pause,
-- avec le PNJ, l'endroit et l'heure). Chaque étape porte `avant` : rang de l'étape de la séance devant laquelle
-- l'insérer (nil : à la fin). Une quête faite dans la séance mais jamais prise par ce personnage reçoit sa prise
-- chez son donneur, avant sa première étape. Fonction pure, testée.
function TT.PlanOublis(rec, prec, W, rendue, journal, hors, prises)
    local steps = rec.steps or {}
    local vu = { accept = {}, turnin = {} }
    local premiere = {}
    for i, s in ipairs(steps) do
        for _, k in ipairs({ "accept", "complete", "turnin" }) do
            for _, q in ipairs(type(s[k]) == "table" and s[k] or {}) do
                if vu[k] then vu[k][q] = true end
                premiere[q] = premiere[q] or i
            end
        end
    end
    local exact = {}
    for _, h in ipairs(hors or {}) do exact[h.kind .. h.q] = h end
    local function Avant(t)
        if not t then return nil end
        for i, s in ipairs(steps) do
            if s.t and s.t > t then return i end
        end
    end
    local out, pris = {}, {}
    local function Ajouter(o, avantDefaut)
        local cle = o.kind .. o.q
        if pris[cle] or vu[o.kind][o.q] then return end
        pris[cle] = true
        local h = exact[cle]
        if h then
            o.npc, o.map, o.x, o.y, o.sz, o.t = h.npc or o.npc, h.map or o.map, h.x or o.x, h.y or o.y, h.sz or o.sz, h.t
            o.avant = Avant(h.t)
        else
            o.avant = avantDefaut
        end
        out[#out + 1] = o
    end
    if prec then
        for _, o in ipairs(TT.Oublis(prec, W, rendue, journal)) do Ajouter(o, 1) end
    end
    for _, o in ipairs(TT.Oublis(rec, W, rendue, journal)) do Ajouter(o, nil) end
    -- prises notées pendant la pause et encore utiles (quête au journal ou déjà rendue)
    local auJournal = {}
    for _, q in ipairs(journal or {}) do auJournal[q] = true end
    for _, h in ipairs(hors or {}) do
        if h.kind == "accept" and (auJournal[h.q] or rendue(h.q)) and not (prises and prises[h.q]) then
            Ajouter({ kind = "accept", q = h.q, npc = h.npc, map = h.map, x = h.x, y = h.y, sz = h.sz }, nil)
        end
    end
    -- quête faite dans la séance sans avoir jamais été prise par ce personnage : sa prise chez le donneur
    local sansPrise = {}
    for q, i in pairs(premiere) do
        if not vu.accept[q] and not (prises and prises[q]) and not pris["accept" .. q] then sansPrise[#sansPrise + 1] = q end
    end
    table.sort(sansPrise, function(a, b) return premiere[a] < premiere[b] end)
    for _, q in ipairs(sansPrise) do
        local e = W and W[q]
        if e and e[10] then
            Ajouter({ kind = "accept", q = q, npc = e[10], map = e[7], x = e[8], y = e[9] }, premiere[q])
        end
    end
    return out
end

local function RendueEnJeu(q)
    local f = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or rawget(_G, "IsQuestFlaggedCompleted")
    if not f then return false end
    local ok, v = pcall(f, q)
    return ok and v and true or false
end

local function QuetesDuJournal()
    local out = {}
    if GetNumQuestLogEntries and GetQuestLogTitle then
        for i = 1, (GetNumQuestLogEntries() or 0) do
            local _, _, _, entete, _, _, _, id = GetQuestLogTitle(i)
            if not entete and id and id > 0 then out[#out + 1] = id end
        end
    end
    return out
end

-- Quêtes prises ou rendues pendant que l'enregistrement est arrêté ou en pause : notées pour /trace oublis
local function NoterHors(kind, qid)
    local db = TT.db
    if not (db and qid and qid > 0) then return end
    local race, classe = select(2, UnitRace("player")), select(2, UnitClass("player"))
    local prec = db.lastId and db.routes and db.routes[db.lastId]
    local suivi = (TT.rec and #(TT.rec.steps or {}) > 0) or (prec and prec.race == race and prec.classe == classe)
    if not suivi then return end
    local map, x, y = Position("npc")
    if not map then map, x, y = Position("player") end
    local sz = GetSubZoneText and GetSubZoneText() or nil
    db.horsEnreg = db.horsEnreg or {}
    table.insert(db.horsEnreg, { kind = kind, q = qid, npc = NpcName(), map = map, x = x, y = y,
        sz = (sz ~= "" and sz) or nil, t = time(), perso = UnitName("player"), race = race, classe = classe })
    while #db.horsEnreg > 60 do table.remove(db.horsEnreg, 1) end
    local nom = QuestName(qid) or ("quête " .. qid)
    local msg = ("Quête %s hors enregistrement : %s. /trace start, puis /trace oublis."):format(kind == "turnin" and "rendue" or "prise", nom)
    if UIErrorsFrame and UIErrorsFrame.AddMessage then UIErrorsFrame:AddMessage(msg, 1, 0.75, 0.3) else TT:Print(msg) end
end
TT.NoterHors = NoterHors

-- même nom, même race, même classe : plusieurs personnages peuvent porter le même nom sur le compte
local function HorsDuPerso()
    local out, perso = {}, UnitName("player")
    local race, classe = select(2, UnitRace("player")), select(2, UnitClass("player"))
    for _, h in ipairs((TT.db and TT.db.horsEnreg) or {}) do
        if h.perso == perso and (not h.race or h.race == race) and (not h.classe or h.classe == classe) then out[#out + 1] = h end
    end
    return out
end
TT.HorsDuPerso = HorsDuPerso

function TT:RattraperOublis()
    -- une séance qui vient de démarrer (aucune étape encore) compte : c'est le cas le plus courant après une pause
    local rec = self.rec or self.db.current
    if not (rec and type(rec.steps) == "table") then
        local n = #HorsDuPerso()
        self:Print(n > 0 and ("Aucune séance en cours : /trace start, puis /trace oublis (%d quête(s) en attente)."):format(n)
            or "Aucune séance en cours : /trace start, puis /trace oublis.")
        return 0
    end
    local PK = rawget(_G, "TaverneRoutes")
    local W = PK and PK.worldQuests
    -- route précédente du même personnage (séance arrêtée puis relancée) et quêtes déjà prises dans ses routes
    local prec = self.db.lastId and self.db.routes[self.db.lastId]
    if prec and (prec.race ~= rec.race or prec.classe ~= rec.classe or prec.id == rec.id) then prec = nil end
    local prises = {}
    for _, g in pairs(self.db.routes or {}) do
        if g.race == rec.race and g.classe == rec.classe then
            for _, s in ipairs(g.steps or {}) do
                for _, q in ipairs(type(s.accept) == "table" and s.accept or {}) do prises[q] = true end
            end
        end
    end
    local hors = HorsDuPerso()
    local journal = QuetesDuJournal()
    local liste = TT.PlanOublis(rec, prec, W, RendueEnJeu, journal, hors, prises)
    if #liste == 0 then
        -- dire pourquoi : les quêtes prises sans rendu qui ne sont pas encore rendues en jeu
        local attente, vus = {}, {}
        for _, g in ipairs({ prec or {}, rec }) do
            local tur = {}
            for _, s in ipairs(g.steps or {}) do
                for _, q in ipairs(type(s.turnin) == "table" and s.turnin or {}) do tur[q] = true end
            end
            for _, s in ipairs(g.steps or {}) do
                for _, q in ipairs(type(s.accept) == "table" and s.accept or {}) do
                    if not tur[q] and not vus[q] and not RendueEnJeu(q) then
                        vus[q] = true
                        attente[#attente + 1] = (QuestName(q) or ("#" .. q))
                    end
                end
            end
        end
        self:Print("Aucun oubli : chaque quête rendue en jeu a son étape de rendu.")
        if #attente > 0 then
            self:Print("Pas encore rendues en jeu : " .. table.concat(attente, ", ", 1, math.min(#attente, 8)) .. (#attente > 8 and "…" or "") .. ".")
        end
        return 0
    end
    self.rec = rec
    local t0 = (rec.steps[1] and rec.steps[1].t) or time()
    local function Etape(o)
        local nom = QuestName(o.q) or (W and W[o.q] and W[o.q][15])
        if nom then rec.quests = rec.quests or {}; rec.quests[o.q] = nom end
        local avant = o.avant and rec.steps[o.avant]
        return {
            [o.kind] = { o.q }, npc = o.npc, action = o.npc and "parler" or nil,
            map = o.map, at = o.map and { o.x, o.y } or nil, sz = o.sz or false, rattrapee = true,
            t = o.t or (avant and avant.t and (avant.t - 1)) or (o.avant and t0 - 1) or time(),
            text = o.npc and ("Parler à %s pour %s la quête"):format(o.npc, o.kind == "turnin" and "rendre" or "prendre") or nil,
        }
    end
    -- insertions : de la plus loin à la plus proche, pour garder les rangs ; même rang : dans l'ordre de la liste
    local fin, dedans = {}, {}
    for i, o in ipairs(liste) do
        if o.avant then dedans[#dedans + 1] = { o = o, i = i } else fin[#fin + 1] = o end
    end
    table.sort(dedans, function(a, b)
        if a.o.avant ~= b.o.avant then return a.o.avant > b.o.avant end
        return a.i > b.i
    end)
    local etapesFin = {}
    for _, o in ipairs(fin) do etapesFin[#etapesFin + 1] = Etape(o) end
    for _, d in ipairs(dedans) do table.insert(rec.steps, d.o.avant, Etape(d.o)) end
    for _, e in ipairs(etapesFin) do rec.steps[#rec.steps + 1] = e end
    rebuildSeen(rec)
    rec.updated = time()
    self.db.current = rec
    -- les notes hors enregistrement servies sont retirées
    local servies = {}
    for _, o in ipairs(liste) do servies[o.kind .. o.q] = true end
    local miens, reste = {}, {}
    for _, h in ipairs(HorsDuPerso()) do miens[h] = true end
    for _, h in ipairs(self.db.horsEnreg or {}) do
        if not (miens[h] and servies[h.kind .. h.q]) then reste[#reste + 1] = h end
    end
    self.db.horsEnreg = reste
    if self.RefreshButtons then self:RefreshButtons() end
    if self.RafraichirRoutes then pcall(self.RafraichirRoutes, self) end
    for _, o in ipairs(liste) do
        self:Print(("  + %s « %s »%s%s"):format(o.kind == "turnin" and "rendre" or "prendre",
            QuestName(o.q) or (W and W[o.q] and W[o.q][15]) or ("#" .. o.q),
            o.npc and (" chez " .. o.npc) or "", o.avant and (" (avant l'étape " .. o.avant .. ")") or " (à la fin)"))
    end
    self:Print(("%d étape(s) rattrapée(s) ; la séance compte maintenant %d étapes."):format(#liste, #rec.steps))
    return #liste
end
TT.Position = Position
TT.QuestName = QuestName

---------------------------------------------------------------------------
-- Enregistrement
---------------------------------------------------------------------------

local function newRecording()
    local race = select(2, UnitRace("player"))
    local level = UnitLevel("player") or 1
    local map = Position("player")
    local zone = (GetZoneText and GetZoneText()) or "Zone"
    return {
        id = "trace-" .. slug(zone) .. "-" .. tostring(time()),
        startedAt = time(),
        zone = zone,
        faction = UnitFactionGroup("player"),
        race = race,
        raceNom = (UnitRace("player")),
        classe = select(2, UnitClass("player")),
        classeNom = (UnitClass("player")),
        build = GetBuildInfo and (select(1, GetBuildInfo()) .. "." .. tostring(select(2, GetBuildInfo()))) or nil,
        journal = {},
        map = map,
        startLevel = level,
        maxLevel = level,
        steps = {},
        quests = {},
        seen = {},
    }
end

function TT:Start()
    if self.recording then
        self:Print("L'enregistrement est déjà en cours. /trace stop pour le terminer.")
        return
    end
    if not (self.rec and #self.rec.steps > 0) then
        self.rec = newRecording()
    else
        self:Print("Reprise de l'enregistrement en cours (" .. #self.rec.steps .. " étapes).")
    end
    self.db.current = self.rec
    self.recording = true
    if self.RefreshButtons then self:RefreshButtons() end
    notifyRoutes()
    self:Print("Enregistrement démarré. Les quêtes prises, faites et rendues sont notées automatiquement.")
    local n = #HorsDuPerso()
    if n > 0 then self:Print(("%d quête(s) prise(s) ou rendue(s) pendant la pause : /trace oublis pour les ajouter à la route."):format(n)) end
    if self.AnnoncerPartieEnCours then pcall(self.AnnoncerPartieEnCours, self) end
    self:Print("Icônes : clic sur la note pour arrêter. Commandes : /trace etape <texte>, /trace note (fenêtre), /trace stop.")
end

function TT:BuildGuide(rec)
    local zone = rec.zone or "Zone"
    local firstMap
    for _, step in ipairs(rec.steps) do
        if step.map then firstMap = step.map break end
    end
    local minL = rec.startLevel or 1
    local maxL = rec.maxLevel or minL
    if maxL < minL then maxL = minL end
    local guide = {
        id = rec.id or ("trace-" .. slug(zone) .. "-" .. tostring(rec.startedAt or time())),
        zone = zone,
        faction = rec.faction,
        race = rec.race, raceNom = rec.raceNom,
        classe = rec.classe, classeNom = rec.classeNom,
        debut = rec.startedAt,
        minLevel = minL,
        maxLevel = maxL,
        map = firstMap or rec.map,
        rev = "tt-" .. tostring(rec.startedAt or time()),
        quests = rec.quests or {},
        steps = rec.steps,
        notes = rec.notes, -- remarques écrites pendant l'enregistrement (Notes.lua)
    }
    -- étapes de la fenêtre du guide suivi (RXPGuides), mêlées dans l'ordre où elles ont été faites
    if TT.LecteurRXP and TT.LecteurRXP.Fusionner then
        local ok, steps, avecGuide = pcall(TT.LecteurRXP.Fusionner, rec)
        if ok and steps then
            guide.steps = steps
            if avecGuide then guide.prive = "rxp" end
        end
    end
    guide.zones = TT.ZonesRoute(guide)
    guide.name = TT.NomAuto(guide)
    return guide
end

---------------------------------------------------------------------------
-- Routes enregistrées : nom lisible, liste par date, recherche par numéro ou par nom
---------------------------------------------------------------------------

local function NomCarte(map)
    if not (map and C_Map and C_Map.GetMapInfo) then return nil end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    return ok and info and info.name or nil
end

TT.NomCarte = NomCarte

-- Zones traversées, dans l'ordre (d'après la carte de chaque étape)

function TT.ZonesRoute(g)
    if type(g.zones) == "table" and #g.zones > 0 then return g.zones end
    local zones, vu = {}, {}
    for _, s in ipairs(g.steps or {}) do
        local n = NomCarte(s.map)
        if n and not vu[n] then vu[n] = true; zones[#zones + 1] = n end
    end
    if #zones == 0 and g.zone then zones[1] = g.zone end
    return zones
end

local function NomClasse(g)
    if g.classeNom then return g.classeNom end
    local t = g.classe
    return t and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[t]) or t
end

local function NomRace(g)
    if g.raceNom then return g.raceNom end
    return g.race
end

-- Nom sur un modèle fixe : « Zone · niveaux », par exemple « Dun Morogh · 1-11 » ou « Clairières de Tirisfal → Forêt des
-- Pins-Argentés · 5-12 », avec « · départ » ou « · suite » pour les morceaux d'une chaîne. Ni race ni classe : la route sert
-- toutes les classes de sa race (et les races de sa zone de départ, voir Adaptation.lua), et TaverneRoutes y ajoute la
-- classe du personnage connecté (« Dun Morogh · 1-11 · Chaman »). Le personnage enregistré reste affiché à part
-- (« Mes routes », /trace liste) et part avec la route sur le site (TT.NomComplet).
function TT.NomAuto(g)
    local zones = TT.ZonesRoute(g)
    local lieu = zones[1] or "Zone"
    if #zones > 1 then lieu = lieu .. " → " .. zones[#zones] end
    local a, b = g.minLevel, g.maxLevel
    local niv = (a and b and a ~= b) and (a .. "-" .. b) or tostring(a or b or "?")
    local partie = g.partie == "depart" and " · départ" or g.partie == "suite" and " · suite" or ""
    return lieu .. " · " .. niv .. partie
end

--- Personnage qui a joué la route : « Nain Chaman »
function TT.Personnage(g)
    local qui = {}
    if NomRace(g) then qui[#qui + 1] = NomRace(g) end
    if NomClasse(g) then qui[#qui + 1] = NomClasse(g) end
    return #qui > 0 and table.concat(qui, " ") or nil
end

--- Nom avec le personnage, pour le site et les messages : « Nain Chaman · Dun Morogh · 1-11 »
function TT.NomComplet(g)
    local nom, qui = g.name or g.id or "", TT.Personnage(g)
    if not qui or nom:sub(1, #qui) == qui then return nom end
    return qui .. " · " .. nom
end

-- Enchaînement des routes d'un même personnage (même race, même classe), refait à chaque changement :
-- une route commencée au niveau 1 est un « départ » ; une route qui commence au niveau où une route plus ancienne
-- s'est arrêtée (ou un niveau plus haut) en est la « suite ». La route précédente reçoit `next` : TaverneRoutes
-- ouvre la suite tout seul quand elle est finie. De deux suites d'une même route, la plus récente l'emporte
-- (route rejouée). Les liens sont recalculés à chaque fois : supprimer une route ne laisse pas de lien cassé.
function TT:Chainer()
    local groupes = {}
    for id, g in pairs(self.db.routes or {}) do
        g.partie, g.suiteDe, g.next = nil, nil, nil
        local cle = tostring(g.race or "?") .. "|" .. tostring(g.classe or "?")
        groupes[cle] = groupes[cle] or {}
        table.insert(groupes[cle], g)
    end
    for _, liste in pairs(groupes) do
        table.sort(liste, function(a, b) return (TT.DateRoute(a) or 0) < (TT.DateRoute(b) or 0) end)
        for i, g in ipairs(liste) do
            local debut = tonumber(g.minLevel)
            if debut == 1 then
                g.partie = "depart"
            elseif debut then
                -- la route la plus récente, avant celle-ci, qui s'arrête au niveau de départ (ou juste en dessous) ;
                -- à égalité de niveau, celle qui finit dans la zone où celle-ci commence
                local avant, zoneDebut = nil, TT.ZonesRoute(g)[1]
                for j = i - 1, 1, -1 do
                    local p = liste[j]
                    local fin = tonumber(p.maxLevel)
                    if fin and fin <= debut and fin >= debut - 1 then
                        local zp = TT.ZonesRoute(p)
                        local memeZone = zp[#zp] == zoneDebut
                        if not avant or (memeZone and not avant.memeZone) then
                            avant = { g = p, memeZone = memeZone }
                            if memeZone then break end
                        end
                    end
                end
                if avant then
                    g.partie, g.suiteDe = "suite", avant.g.id
                    avant.g.next = g.id
                end
            end
        end
    end
end

function TT.DateRoute(g)
    return tonumber(g.debut) or tonumber((g.rev or ""):match("tt%-(%d+)")) or tonumber((g.id or ""):match("%-(%d+)$"))
end

-- Détail affiché à côté du nom : personnage enregistré, date et nombre d'étapes
function TT:InfoRoute(g)
    local t = TT.DateRoute(g)
    local d = (t and date) and date("%d/%m %Hh%M", t) or "?"
    local qui = TT.Personnage(g)
    if qui then d = qui .. " · " .. d end
    local lien = g.rassemblee and (" · rassemble " .. #g.rassemblee .. " routes") or ""
    if g.suiteDe and self.db.routes[g.suiteDe] then lien = " · après « " .. (self.db.routes[g.suiteDe].name or g.suiteDe) .. " »" end
    if g.next and self.db.routes[g.next] then lien = lien .. " · puis la suite" end
    return ("%s · %d étapes%s"):format(d, #(g.steps or {}), lien)
end

-- Routes de la plus récente à la plus ancienne ; filtre : texte cherché dans le nom, les zones ou l'identifiant
function TT:RoutesTriees(filtre)
    local l = {}
    filtre = filtre and filtre ~= "" and filtre:lower() or nil
    for id, g in pairs(self.db.routes or {}) do
        local ok = true
        if filtre then
            local texte = (TT.NomComplet(g) .. " " .. id .. " " .. table.concat(TT.ZonesRoute(g), " ")):lower()
            ok = texte:find(filtre, 1, true) ~= nil
        end
        if ok then l[#l + 1] = g end
    end
    table.sort(l, function(x, y)
        local tx, ty = TT.DateRoute(x) or 0, TT.DateRoute(y) or 0
        if tx ~= ty then return tx > ty end
        return (x.id or "") < (y.id or "")
    end)
    return l
end

-- Une route d'après ce qui est tapé : rien (la dernière), son numéro dans /trace liste, son identifiant ou un bout de son nom
function TT:TrouverRoute(arg)
    if not arg or arg == "" then return self.db.lastId and self.db.routes[self.db.lastId] or nil end
    if self.db.routes[arg] then return self.db.routes[arg] end
    local n = tonumber(arg)
    if n then return self:RoutesTriees()[n] end
    return self:RoutesTriees(arg)[1]
end

-- Les routes enregistrées avant la 1.6.0 s'appelaient « Ma route — Zone (a-b) » : nom refait, classe retrouvée dans leur journal
function TT:RenommerAnciennes()
    pcall(TT.Chainer, self)
    for id, g in pairs(self.db.routes or {}) do
        -- nom de l'ancien modèle (« Nain Chaman · Dun Morogh · 1-11 », avant la 1.7.6) gardé à l'Entrée : il suit le modèle
        local qui = TT.Personnage(g)
        if g.nomPerso and qui and g.name == qui .. " · " .. TT.NomAuto(g) then g.nomPerso = nil end
        if not g.nomPerso then
            local j = self.db.journaux and self.db.journaux[id]
            if j then g.classe = g.classe or j.classe; g.race = g.race or j.race; g.debut = g.debut or j.debut end
            g.name = TT.NomAuto(g)
        end
    end
end

function TT:RenommerRoute(arg)
    local ref, nom = (arg or ""):match("^%s*(%S+)%s*(.-)%s*$")
    local g = ref and self:TrouverRoute(ref)
    if not g then self:Print("Route introuvable. /trace liste pour les numéros."); return end
    local avant = g.name
    local qui = TT.Personnage(g)
    if not nom or nom == "" or nom == TT.NomAuto(g) or (qui and nom == qui .. " · " .. TT.NomAuto(g)) then
        g.nomPerso = nil -- nom du modèle : il suivra le modèle
        g.name = TT.NomAuto(g)
    else
        g.nomPerso = true
        g.name = nom
    end
    if g.name == avant then return end
    self:RegisterGuide(g)
    notifyRoutes()
    if self.RafraichirRoutes then self:RafraichirRoutes() end
    self:Print("Route renommée : " .. g.name)
end

function TT:RegisterGuide(guide)
    local PK = _G.TaverneRoutes
    if not (PK and PK.RegisterGuide) then return false end
    pcall(TT.CorrigerVoyages, guide)
    -- une séance d'une chaîne (départ, suites) reste chargeable, mais c'est la chaîne entière que TaverneRoutes propose
    local partie = false
    if self.db.grouper ~= false and type(guide.id) == "string" and not guide.groupe then
        local r0 = self.db.routes[guide.id]
        local routes = self.db.routes
        if r0 and ((r0.suiteDe and routes[r0.suiteDe]) or (r0.next and routes[r0.next])) then partie = true end
    end
    -- chapitres (Parties.lua) : TaverneRoutes reçoit un chapitre par zone traversée, à la place de la route entière
    if not partie and self.db.chapitres ~= false and self.EnregistrerChapitres and type(guide.id) == "string"
        and guide.id:find("^trace%-") then
        return self:EnregistrerChapitres(guide)
    end
    -- la route de sa race, ou sa copie adaptée à la classe du personnage connecté (Adaptation.lua)
    if self.Adaptation then guide = self.Adaptation.PourPersonnage(guide, PK) end
    if partie then guide.kind = "partie" end
    local ok, err = pcall(PK.RegisterGuide, PK, guide)
    if ok and PK.currentGuide and PK.currentGuide.id == guide.id then PK.currentGuide = guide end
    if not ok then
        self:Print("TaverneRoutes a refusé la route : " .. tostring(err))
        return false
    end
    return true
end

-- Après un ajout ou un retrait : liens refaits, noms du modèle à jour, routes reproposées à TaverneRoutes
function TT:RechainerEtNommer()
    self:RenommerAnciennes()
    self:ReproposerTout()
end

-- Toutes les routes proposées à TaverneRoutes, puis chaque chaîne d'un seul tenant
function TT:ReproposerTout()
    for _, g in pairs(self.db.routes or {}) do self:RegisterGuide(g) end
    pcall(self.Grouper, self)
    pcall(self.Ordonner, self)
    if self.Enchainer then pcall(self.Enchainer, self) end
end

-- Plusieurs routes servent maintenant le même personnage (sa race, sa zone de départ, sa faction) : TaverneRoutes
-- essaie en premier celle jouée par la même race et la même classe, puis la même classe, puis la même race, puis les
-- autres, la plus récente d'abord. Seules les places des routes TaverneTrace changent dans guideOrder.
function TT:Ordonner()
    local PK = _G.TaverneRoutes
    if not (PK and PK.guideOrder and PK.guides) then return end
    local classe = UnitClass and select(2, UnitClass("player"))
    local race = UnitRace and select(2, UnitRace("player"))
    local places, ids = {}, {}
    for i, id in ipairs(PK.guideOrder) do
        if type(id) == "string" and id:find("^trace%-") then places[#places + 1] = i; ids[#ids + 1] = id end
    end
    local function rang(id)
        local g = PK.guides[id] or {}
        local c, r = g.classeOrigine or g.classe, g.raceOrigine or g.race
        local memeC, memeR = c and c == classe, r and r == race
        return (memeC and memeR) and 0 or memeC and 1 or memeR and 2 or 3
    end
    local function quand(id)
        local g = PK.guides[id] or {}
        return TT.DateRoute(g) or tonumber(g.debut) or 0
    end
    table.sort(ids, function(a, b)
        local ra, rb = rang(a), rang(b)
        if ra ~= rb then return ra < rb end
        local da, db = quand(a), quand(b)
        if da ~= db then return da > db end
        return a < b
    end)
    for k, i in ipairs(places) do PK.guideOrder[i] = ids[k] end
end

-- Lecture d'un seul tenant : une route enregistrée en plusieurs parties (départ, puis suites, liées par Chainer) est
-- proposée à TaverneRoutes comme une seule route, « Partie 1 · Dun Morogh · 1-7 · Chaman · 3 séances », étapes mises bout à
-- bout dans l'ordre joué. Les parties restent enregistrées telles quelles (export, site, Charger) ; TaverneRoutes ne les
-- choisit plus seul, et sa reprise intelligente place le joueur au bon endroit de la route groupée.
function TT:RouteGroupee(liste)
    local tete, fin = liste[1], liste[#liste]
    local g = {
        id = "trace-chaine-" .. tete.id, groupe = {}, quests = {}, steps = {},
        race = tete.race, raceNom = tete.raceNom, classe = tete.classe, classeNom = tete.classeNom, faction = tete.faction,
        minLevel = tete.minLevel, maxLevel = fin.maxLevel, debut = tete.debut, startedAt = tete.startedAt,
    }
    for k, p in ipairs(liste) do
        g.groupe[#g.groupe + 1] = p.id
        if p.prive then g.prive = p.prive end
        for q, t in pairs(p.quests or {}) do if g.quests[q] == nil then g.quests[q] = t end end
        for _, st in ipairs(p.steps or {}) do
            local c = {}
            for cle, v in pairs(st) do c[cle] = v end
            c.partie, c.parties = k, #liste -- affiché par TaverneRoutes : « Étape 30 / 101 · séance 2/3 »
            g.steps[#g.steps + 1] = c
        end
        if (p.maxLevel or 0) > (g.maxLevel or 0) then g.maxLevel = p.maxLevel end
    end
    g.nomBase, g.nomSuffixe = TT.NomAuto(g), (" · %d séances"):format(#liste)
    g.name = g.nomBase .. g.nomSuffixe -- la classe du personnage connecté s'insère entre les deux (Adaptation.NomPour)
    return g
end

function TT:Grouper()
    local avant = self.chaines or {}
    self.chaines = {}
    if self.db.grouper ~= false then
        local routes = self.db.routes or {}
        for _, g in pairs(routes) do
            if g.next and routes[g.next] and not (g.suiteDe and routes[g.suiteDe]) then
                local liste = self:ChaineDe(g)
                if #liste >= 2 then
                    local c = self:RouteGroupee(liste)
                    self.chaines[c.id] = c
                    self:RegisterGuide(c)
                end
            end
        end
    end
    for id in pairs(avant) do if not self.chaines[id] then self:UnregisterGuide(id) end end
end

function TT:UnregisterGuide(id)
    local PK = _G.TaverneRoutes
    if not PK then return end
    local ch = self.chapitresDe and self.chapitresDe[id]
    if ch then
        self.chapitresDe[id] = nil
        for _, c in ipairs(ch) do self:UnregisterGuide(c.id) end
    end
    if PK.guides then PK.guides[id] = nil end
    if PK.guideOrder then
        for i = #PK.guideOrder, 1, -1 do
            if PK.guideOrder[i] == id then table.remove(PK.guideOrder, i) end
        end
    end
    if PK.currentGuide and PK.currentGuide.id == id then
        PK.currentGuide = nil
        if PK.UpdateUI then PK:UpdateUI() end
    end
end

-- Filet : l'enregistrement abandonné ou arrêté sans étape reste récupérable par /trace recuperer
function TT:GarderDernier(rec, raison)
    if not rec then return end
    rec.retireLe, rec.raison = time(), raison
    self.db.dernier = rec
end

function TT:Recuperer()
    local d = self.db.dernier
    if not d then self:Print("Rien à récupérer."); return end
    if self.rec and (#(self.rec.steps or {}) > 0) then
        self:Print("Un enregistrement est déjà en cours : arrête-le d'abord (/trace stop).")
        return
    end
    self.db.dernier = nil
    d.retireLe, d.raison = nil, nil
    self.rec, self.db.current, self.recording = d, d, false
    if self.RefreshButtons then self:RefreshButtons() end
    self:Print(("Enregistrement récupéré (%d étapes), en pause : /trace start pour reprendre, /trace stop charger pour en faire une route."):format(#(d.steps or {})))
end

function TT:Stop(charger)
    -- un enregistrement en pause (retrouvé après un /reload) s'enregistre aussi
    if not self.recording and not (self.rec and #(self.rec.steps or {}) > 0) then
        self:Print("Aucun enregistrement en cours.")
        return
    end
    self.recording = false
    local rec = self.rec
    if not rec or #rec.steps == 0 then
        self:GarderDernier(rec, "vide")
        self.db.current = nil
        self.rec = nil
        if self.RefreshButtons then self:RefreshButtons() end
        self:Print("Enregistrement vide (aucune quête prise, faite ou rendue) : pas de route. /trace recuperer pour le reprendre.")
        return
    end
    -- monstres tués hors quête après la dernière étape : étape d'expérience en fin de route
    if self.FarmAvant then pcall(self.FarmAvant, self) end
    local guide = self:BuildGuide(rec)
    -- couverture de la faction avant la nouvelle route, pour dire ensuite ce qu'elle ajoute
    local A = self.Adaptation
    local avant = A and A.Couverture and select(2, pcall(A.Couverture, self.db.routes, A.FactionDe(guide)))
    self.db.routes[guide.id] = guide
    self:RechainerEtNommer()
    if self.GarderJournal then self:GarderJournal(rec, guide.id) end
    self.db.lastId = guide.id
    self.db.current = nil
    self.rec = nil
    self:RegisterGuide(guide)
    if self.RefreshButtons then self:RefreshButtons() end
    notifyRoutes()
    self:Print(("Route « %s » enregistrée : %d étapes."):format(guide.name, #guide.steps))
    if self.db.nommer ~= false and self.OuvrirRenommer then self:OuvrirRenommer(guide.id) end
    if self.BilanClasses then pcall(self.BilanClasses, self, guide.id, true) end
    if type(avant) == "table" and self.AnnoncerApport then pcall(self.AnnoncerApport, self, avant, guide) end
    if self.AnnoncerPartie then pcall(self.AnnoncerPartie, self, guide) end
    if charger then
        -- /trace stop charger : la route s'ouvre aussitôt dans TaverneRoutes, à sa première étape
        self:LoadRoute(guide.id)
    elseif _G.TaverneRoutes and _G.TaverneRoutes.LoadGuide then
        self:Print("Pour la suivre : /trace charger (ou /trace stop charger la prochaine fois)  ·  Export : /trace export")
    else
        self:Print("TaverneRoutes n'est pas chargé : la route sera ajoutée à son prochain chargement.")
    end
end

-- Maj + clic sur l'icône de la minicarte : comme /trace stop charger ; une route en pause est reprise puis
-- enregistrée ; sans enregistrement, la dernière route s'ouvre dans TaverneRoutes.
function TT:StopEtCharger()
    if self.recording then return self:Stop(true) end
    if self.rec and #(self.rec.steps or {}) > 0 then
        self.recording = true
        return self:Stop(true)
    end
    if self.db.lastId then return self:LoadRoute(self.db.lastId) end
    self:Print("Aucune route à ouvrir : clic sur l'icône pour démarrer un enregistrement.")
end

function TT:Toggle()
    if self.recording then self:Stop() else self:Start() end
end

function TT:ManualStep(text)
    if not self.recording then
        self:Print("Démarre d'abord l'enregistrement : /trace start")
        return
    end
    local map, x, y = Position("player")
    local step = { text = (text ~= "" and text) or nil, manual = true }
    if map then
        step.map, step.at, step.manual = map, { x, y }, nil
    end
    addStep(step)
end

-- TT:Note, la fenêtre de note et le carnet : Notes.lua

function TT:CancelLast()
    if not (self.rec and #self.rec.steps > 0) then
        self:Print("Aucune étape à retirer.")
        return
    end
    table.remove(self.rec.steps)
    rebuildSeen(self.rec)
    self.db.current = self.rec
    if self.RefreshButtons then self:RefreshButtons() end
    self:Print("Dernière étape retirée (" .. #self.rec.steps .. " restantes).")
end

-- Retirer des étapes de la séance par leur numéro (1.10.13, 12/12/2026 : téléportation vers Reflet-de-Lune, visite au
-- maître et retour notés alors qu'il n'y avait rien à apprendre). « 102-104 », « 102 104 » ou « 102 ». Fonction pure :
-- rend les étapes retirées, dans l'ordre, ou nil et la raison.
function TT.PlageEtapes(arg, n)
    local a, b = tostring(arg or ""):match("^%s*(%d+)%s*[%-à%s]+%s*(%d+)%s*$")
    if not a then a = tostring(arg or ""):match("^%s*(%d+)%s*$"); b = a end
    a, b = tonumber(a), tonumber(b)
    if not a then return nil, "numéro manquant" end
    if b < a then a, b = b, a end
    if a < 1 or b > n then return nil, ("la séance va de 1 à %d"):format(n) end
    return a, b
end

function TT:RetirerEtapes(arg)
    local rec = self.rec or self.db.current
    if not (rec and rec.steps and #rec.steps > 0) then
        self:Print("Aucune séance en cours : rien à retirer.")
        return
    end
    local a, b = TT.PlageEtapes(arg, #rec.steps)
    if not a then
        self:Print(("Usage : /trace retirer 102-104 (%s)."):format(tostring(b)))
        return
    end
    local retirees = {}
    for i = b, a, -1 do table.insert(retirees, 1, table.remove(rec.steps, i)) end
    rec.retireesDernieres = { a = a, steps = retirees }
    rebuildSeen(rec)
    rec.updated = time()
    self.rec = rec
    self.db.current = rec
    if self.RefreshButtons then self:RefreshButtons() end
    for k, st in ipairs(retirees) do
        self:Print(("  - %d. %s"):format(a + k - 1, stepLabel(st)))
    end
    self:Print(("%d étape(s) retirée(s) ; la séance compte %d étapes. /trace remettre pour les rendre."):format(#retirees, #rec.steps))
end

function TT:RemettreEtapes()
    local rec = self.rec or self.db.current
    local r = rec and rec.retireesDernieres
    if not r then self:Print("Rien à remettre.") return end
    for k, st in ipairs(r.steps) do table.insert(rec.steps, math.min(r.a + k - 1, #rec.steps + 1), st) end
    rec.retireesDernieres = nil
    rebuildSeen(rec)
    self.db.current = rec
    if self.RefreshButtons then self:RefreshButtons() end
    self:Print(("%d étape(s) remise(s) à leur place ; la séance compte %d étapes."):format(#r.steps, #rec.steps))
end

function TT:Discard()
    self:GarderDernier(self.rec, "abandon")
    self.recording = false
    self.rec = nil
    self.db.current = nil
    if self.RefreshButtons then self:RefreshButtons() end
    self:Print("Enregistrement abandonné. /trace recuperer pour revenir en arrière.")
end

---------------------------------------------------------------------------
-- Export Lua pour TaverneRoutes/Guides/
---------------------------------------------------------------------------

local function qstr(s)
    local out = string.format("%q", tostring(s))
    return (out:gsub("\\\n", "\\n"))
end

local function num(v)
    if type(v) ~= "number" then return tostring(v) end
    if v == math.floor(v) then return tostring(math.floor(v)) end
    return string.format("%.1f", v)
end

local function arraySource(t)
    local out = {}
    for i = 1, #t do out[i] = num(t[i]) end
    return "{ " .. table.concat(out, ", ") .. " }"
end

function TT:StepSource(step)
    local parts = {}
    if step.accept then parts[#parts + 1] = "accept = " .. arraySource(step.accept) end
    if step.complete then parts[#parts + 1] = "complete = " .. arraySource(step.complete) end
    if step.turnin then parts[#parts + 1] = "turnin = " .. arraySource(step.turnin) end
    if step.level then parts[#parts + 1] = "level = " .. num(step.level) end
    if step.obj then parts[#parts + 1] = "obj = " .. num(step.obj) end
    if step.action then parts[#parts + 1] = "action = " .. qstr(step.action) end
    if step.spots then
        local sp = {}
        for i, p in ipairs(step.spots) do sp[i] = ("{ %s, %s, %s }"):format(num(p[1]), num(p[2]), num(p[3])) end
        parts[#parts + 1] = "spots = { " .. table.concat(sp, ", ") .. " }"
    end
    if step.talk then parts[#parts + 1] = "talk = " .. num(step.talk) end
    if step.kill then parts[#parts + 1] = "kill = " .. arraySource(step.kill) end
    if step.loot then parts[#parts + 1] = "loot = " .. num(step.loot) end
    if step.from then
        local f = {}
        for i, v in ipairs(step.from) do f[i] = type(v) == "number" and num(v) or qstr(v) end
        parts[#parts + 1] = "from = { " .. table.concat(f, ", ") .. " }"
    end
    if step.use then parts[#parts + 1] = "use = " .. num(step.use) end
    if step.npc then parts[#parts + 1] = "npc = " .. qstr(step.npc) end
    if step.npcid then parts[#parts + 1] = "npcid = " .. num(step.npcid) end
    if step.fly then parts[#parts + 1] = "fly = " .. num(step.fly) end
    if step.map then parts[#parts + 1] = "map = " .. num(step.map) end
    if step.at then parts[#parts + 1] = ("at = { %s, %s }"):format(num(step.at[1]), num(step.at[2])) end
    if step.class then parts[#parts + 1] = "class = " .. qstr(step.class) end
    if type(step.race) == "table" then
        local r = {}
        for i, v in ipairs(step.race) do r[i] = qstr(v) end
        parts[#parts + 1] = "race = { " .. table.concat(r, ", ") .. " }"
    elseif step.race then
        parts[#parts + 1] = "race = { " .. qstr(step.race) .. " }"
    end
    if step.bind then
        local b = {}
        for i, v in ipairs(step.bind) do b[i] = qstr(v) end
        parts[#parts + 1] = "bind = { " .. table.concat(b, ", ") .. " }"
    end
    if step.hearth then parts[#parts + 1] = "hearth = true" end
    -- texte exporté : celui de TaverneTrace (ce que tu as fait) ; les textes de la fenêtre du guide suivi restent en jeu
    local texte = step.text
    if step.texteFenetre then texte = step.texteTrace
    elseif step.source == "rxp" then texte = step.manual and "Maître de classe : apprends tes nouveaux sorts." or nil end
    if texte then parts[#parts + 1] = "text = " .. qstr(texte) end
    if step.manual then parts[#parts + 1] = "manual = true" end
    return "        { " .. table.concat(parts, ", ") .. " },"
end

function TT:SourceFor(guide)
    local out = {}
    out[#out + 1] = "-- TaverneRoutes - route enregistrée avec TaverneTrace"
    out[#out + 1] = "local _, PK = ..."
    out[#out + 1] = ""
    out[#out + 1] = "PK:RegisterGuide({"
    out[#out + 1] = "    id = " .. qstr(guide.id) .. ","
    out[#out + 1] = "    name = " .. qstr(guide.name) .. ","
    if guide.faction then out[#out + 1] = "    faction = " .. qstr(guide.faction) .. "," end
    if guide.minLevel then out[#out + 1] = "    minLevel = " .. num(guide.minLevel) .. "," end
    if guide.maxLevel then out[#out + 1] = "    maxLevel = " .. num(guide.maxLevel) .. "," end
    if guide.map then out[#out + 1] = "    map = " .. num(guide.map) .. "," end
    if guide.rev then out[#out + 1] = "    rev = " .. qstr(guide.rev) .. "," end
    if guide.next then out[#out + 1] = "    next = " .. qstr(guide.next) .. ", -- route suivante du même personnage" end

    local ids = {}
    for id in pairs(guide.quests or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    if #ids > 0 then
        out[#out + 1] = "    quests = {"
        for _, id in ipairs(ids) do
            out[#out + 1] = ("        [%d] = %s,"):format(id, qstr(guide.quests[id]))
        end
        out[#out + 1] = "    },"
    end

    out[#out + 1] = "    steps = {"
    for _, step in ipairs(guide.steps) do out[#out + 1] = self:StepSource(step) end
    out[#out + 1] = "    },"
    out[#out + 1] = "})"
    return table.concat(out, "\n")
end

function TT:Export(id)
    if id == "tout" or id == "toutes" or id == "all" then return self:ExportTout() end
    local guide = self:TrouverRoute(id)
    if not guide and id and id ~= "" then
        self:Print("Route introuvable : " .. tostring(id) .. ". /trace liste pour les numéros.")
        return
    end
    if not guide and self.rec and #self.rec.steps > 0 then guide = self:BuildGuide(self.rec) end
    if not guide then
        self:Print("Aucune route à exporter. Enregistre une route ou tape /trace liste.")
        return
    end
    if self.ShowExportWindow then
        self:ShowExportWindow(guide)
    else
        self:Print("Fenêtre d'export indisponible.")
    end
end

---------------------------------------------------------------------------
-- Chargement dans TaverneRoutes
---------------------------------------------------------------------------

---------------------------------------------------------------------------
-- Export pour le site (format TTG1) : la route, étape par étape, collée dans /admin/probe/ du site
---------------------------------------------------------------------------
-- TTG1
-- v|<version de TaverneTrace>
-- r|<route>|<race>|<classe>|<faction>|<niveau min>|<niveau max>|<début>|<nom>
-- q|<numéro>|<titre>                           (une ligne par quête de la route)
-- e|<n°>|prendre|faire|rendre|<quête>|<carte>|<x>|<y>|<objectif>
-- e|<n°>|niveau|<niveau>|<carte>|<x>|<y>
-- fin|<nombre de lignes>
local function propreSite(v) return (tostring(v or ""):gsub("[|\r\n]", "/")) end

function TT:TexteSite(g)
    local j = self.db.journaux and self.db.journaux[g.id] or {}
    local o = { "TTG1", "v|" .. TT.version,
        table.concat({ "r", propreSite(g.id), g.race or j.race or "", g.classe or j.classe or "", g.faction or j.faction or "",
            g.minLevel or "", g.maxLevel or "", TT.DateRoute(g) or "", propreSite(TT.NomComplet(g)) }, "|") }
    local quetes = {}
    for q in pairs(g.quests or {}) do if tonumber(q) then quetes[#quetes + 1] = tonumber(q) end end
    table.sort(quetes)
    for _, q in ipairs(quetes) do
        local nom = g.quests[q] or g.quests[tostring(q)]
        if nom and nom ~= "" then o[#o + 1] = "q|" .. q .. "|" .. propreSite(nom) end
    end
    local function pos(s)
        local at = s.at or {}
        return (s.map or "") .. "|" .. (at[1] or "") .. "|" .. (at[2] or "")
    end
    for n, s in ipairs(g.steps or {}) do
        -- dans une même étape, on rend d'abord (fin de chaîne), puis on prend la suite, puis on fait
        for _, q in ipairs(s.turnin or {}) do o[#o + 1] = ("e|%d|rendre|%s|%s|"):format(n, q, pos(s)) end
        for _, q in ipairs(s.accept or {}) do o[#o + 1] = ("e|%d|prendre|%s|%s|"):format(n, q, pos(s)) end
        for _, q in ipairs(s.complete or {}) do o[#o + 1] = ("e|%d|faire|%s|%s|%s"):format(n, q, pos(s), s.obj or "") end
        if s.level then o[#o + 1] = ("e|%d|niveau|%s|%s"):format(n, s.level, pos(s)) end
    end
    o[#o + 1] = "fin|" .. (#o + 1)
    return table.concat(o, "\n")
end

-- La chaîne d'une route : du départ (en remontant les suiteDe) jusqu'à la dernière suite (en suivant next)
function TT:ChaineDe(g)
    local routes, vus = self.db.routes or {}, {}
    local tete = g
    while tete.suiteDe and routes[tete.suiteDe] and not vus[tete.id] do vus[tete.id] = true; tete = routes[tete.suiteDe] end
    local liste, deja = {}, {}
    local cur = tete
    while cur and not deja[cur.id] do
        deja[cur.id] = true
        liste[#liste + 1] = cur
        cur = cur.next and routes[cur.next]
    end
    return liste
end

-- /trace site <n°> : toute la chaîne de la route (départ et suites), un bloc TTG1 par route, collés en une fois ;
-- le site les assemble et vérifie le parcours entier. /trace site <n°> seule : cette route seulement.
function TT:ExportSite(ref)
    local seule = false
    if ref then
        local r2 = ref:match("^(.-)%s+seule$")
        if r2 then ref, seule = r2, true end
    end
    local g = self:TrouverRoute(ref)
    if not g then self:Print("Route introuvable. /trace liste pour les numéros."); return end
    local liste = seule and { g } or self:ChaineDe(g)
    local blocs = {}
    for _, x in ipairs(liste) do blocs[#blocs + 1] = self:TexteSite(x) end
    local titre = #liste > 1 and ("Pour le site — chaîne de %d routes, de « %s » à « %s »"):format(#liste, liste[1].name or liste[1].id, liste[#liste].name or liste[#liste].id)
        or ("Pour le site — " .. (g.name or g.id))
    self:ShowTextWindow(titre, table.concat(blocs, "\n"),
        "Ctrl+A puis Ctrl+C, puis collez dans l'administration du site : Routes à valider (/admin/probe/)."
        .. (#liste > 1 and " Toute la chaîne part d'un coup (/trace site <n°> seule : cette route seulement)." or ""))
end

function TT:ExportTout(filtre)
    local l = self:RoutesTriees(filtre)
    if #l == 0 then self:Print("Aucune route enregistrée."); return end
    local morceaux = {}
    for _, g in ipairs(l) do morceaux[#morceaux + 1] = "-- " .. (g.name or g.id) .. " (" .. self:InfoRoute(g) .. ")\n" .. self:SourceFor(g) end
    self:ShowTextWindow(("Exporter — %d route(s)"):format(#l), table.concat(morceaux, "\n\n"),
        "Ctrl+A puis Ctrl+C pour copier. Chaque route est un fichier à coller dans TaverneRoutes/Guides/ (ajouté au .toc).")
end

function TT:LoadRoute(id)
    local guide = self:TrouverRoute(id)
    if not guide then
        self:Print("Route inconnue : " .. tostring(id) .. ". /trace liste pour les numéros.")
        return
    end
    id = guide.id
    local PK = _G.TaverneRoutes
    if not (PK and PK.LoadGuide and PK.char) then
        self:Print("TaverneRoutes n'est pas chargé : impossible de suivre la route.")
        return
    end
    self:RegisterGuide(guide)
    -- partie d'une chaîne : c'est la route groupée qui se charge, au début de cette partie
    local debut = 1
    if self.db.grouper ~= false then
        pcall(self.Grouper, self)
        local liste = self:ChaineDe(guide)
        local c = #liste >= 2 and self.chaines and self.chaines["trace-chaine-" .. liste[1].id]
        if c then
            for _, p in ipairs(liste) do
                if p.id == guide.id then break end
                debut = debut + #(p.steps or {})
            end
            id = c.id
        end
    end
    -- chapitres : celui qui contient l'étape visée
    if self.chapitresDe and self.chapitresDe[id] then
        local cid, n = self:ChapitreContenant(id, debut)
        if cid then id, debut = cid, n end
    end
    -- copie adaptée à une autre classe : ses étapes ne tombent plus aux mêmes rangs, la reprise de TaverneRoutes décide
    local reg = PK.guides and PK.guides[id]
    if reg and reg.adaptee and PK.FindResumeIndex then debut = PK:FindResumeIndex(reg) or debut end
    PK.char.manualGuide = true
    PK:LoadGuide(id, debut)
    self:Print("Route chargée dans TaverneRoutes : " .. ((PK.guides and PK.guides[id] and PK.guides[id].name) or id)
        .. (debut > 1 and (" (étape " .. debut .. ")") or ""))
end

function TT:ListRoutes(filtre)
    local enCours = self:EnCours()
    if enCours then self:Print(enCours .. " : /trace stop charger pour en faire une route.") end
    local l = self:RoutesTriees(filtre)
    if #l == 0 then
        self:Print(filtre and filtre ~= "" and ("Aucune route ne contient « " .. filtre .. " ».") or "Aucune route enregistrée. /trace start pour enregistrer.")
        return
    end
    self:Print("Routes enregistrées, de la plus récente à la plus ancienne (" .. #l .. ") :")
    local numeros = {}
    for i, g in ipairs(self:RoutesTriees()) do numeros[g.id] = i end
    for _, g in ipairs(l) do
        self:Print(("  %d. %s — %s"):format(numeros[g.id], g.name or g.id, self:InfoRoute(g)))
    end
    self:Print("Avec le numéro : /trace export 2 · /trace charger 2 · /trace renommer 2 <nom> · /trace supprimer 2 · fenêtre : /trace routes")
end

function TT:DeleteRoute(ref)
    local g = ref and ref ~= "" and self:TrouverRoute(ref)
    if not g then
        self:Print("Route inconnue : " .. tostring(ref) .. ". /trace liste pour les numéros.")
        return
    end
    local id = g.id
    self.db.routes[id] = nil
    if self.db.lastId == id then self.db.lastId = nil end
    self:UnregisterGuide(id)
    self:RechainerEtNommer()
    notifyRoutes()
    if self.RafraichirRoutes then self:RafraichirRoutes() end
    self:Print("Route supprimée : " .. (g.name or id))
end

-- Rassembler plusieurs routes d'un même personnage (même race, même classe) en une seule, par exemple toutes les
-- séances de Dun Morogh d'un chaman nain en « Dun Morogh · 1-11 » : étapes mises bout à bout dans l'ordre joué, quêtes et
-- journaux réunis, niveaux de la plus basse à la plus haute. Les routes d'origine sont mises de côté (db.archives) et
-- reviennent par /trace separer <n°> ; la route rassemblée est une route comme les autres (export, site, chaîne).
function TT:Rassembler(refs, nom)
    local routes, vus = {}, {}
    for _, ref in ipairs(refs or {}) do
        local g = self:TrouverRoute(ref)
        if g and not vus[g.id] then vus[g.id] = true; routes[#routes + 1] = g end
    end
    if #routes < 2 then self:Print("Rassembler : coche au moins deux routes.") return end
    local p = routes[1]
    for _, g in ipairs(routes) do
        if g.race ~= p.race or g.classe ~= p.classe then
            self:Print(("Rassembler : « %s » et « %s » ne sont pas du même personnage (race et classe)."):format(TT.NomComplet(p), TT.NomComplet(g)))
            return
        end
    end
    table.sort(routes, function(a, b) return (TT.DateRoute(a) or 0) < (TT.DateRoute(b) or 0) end)
    p = routes[1]
    local id = p.id .. "-r" .. time()
    local g = { id = id, quests = {}, steps = {}, rassemblee = {} }
    for k, v in pairs(p) do
        if type(v) ~= "table" and k ~= "id" and k ~= "name" and k ~= "nomPerso" and k ~= "next" and k ~= "suiteDe" and k ~= "partie" then g[k] = v end
    end
    local journal = { entrees = {}, race = p.race, classe = p.classe, faction = p.faction, debut = p.startedAt or p.debut, rxp = {} }
    local archive = { routes = {}, journaux = {}, le = time() }
    for _, r0 in ipairs(routes) do
        g.rassemblee[#g.rassemblee + 1] = r0.name or r0.id
        if (r0.minLevel or 99) < (g.minLevel or 99) then g.minLevel = r0.minLevel end
        if (r0.maxLevel or 0) > (g.maxLevel or 0) then g.maxLevel = r0.maxLevel end
        if r0.prive then g.prive = r0.prive end
        for q, t in pairs(r0.quests or {}) do if g.quests[q] == nil then g.quests[q] = t end end
        for _, n in ipairs(r0.notes or {}) do g.notes = g.notes or {}; table.insert(g.notes, n) end
        for _, st in ipairs(r0.steps or {}) do
            local c = {}
            for cle, v in pairs(st) do c[cle] = v end
            g.steps[#g.steps + 1] = c
        end
        local j = self.db.journaux and self.db.journaux[r0.id]
        if j then
            for _, e in ipairs(j.entrees or {}) do journal.entrees[#journal.entrees + 1] = e end
            for _, e in ipairs(j.rxp or {}) do journal.rxp[#journal.rxp + 1] = e end
            archive.journaux[r0.id] = j
            self.db.journaux[r0.id] = nil
        end
        archive.routes[r0.id] = r0
        self.db.routes[r0.id] = nil
        if self.db.lastId == r0.id then self.db.lastId = nil end
        self:UnregisterGuide(r0.id)
    end
    self.db.routes[id] = g
    if #journal.entrees > 0 or #journal.rxp > 0 then
        self.db.journaux = self.db.journaux or {}
        self.db.journaux[id] = journal
    end
    self.db.archives = self.db.archives or {}
    self.db.archives[id] = archive
    -- titre choisi dans les propositions (« Tranche 1-20 · Dun Morogh → Sombrivage ») : gardé tel quel
    if type(nom) == "string" and nom:match("%S") then g.name, g.nomPerso = nom, true end
    self:RechainerEtNommer() -- nom du modèle (« Dun Morogh · 1-11 »), chaîne refaite
    notifyRoutes()
    if self.RafraichirRoutes then self:RafraichirRoutes() end
    self:Print(("%d routes rassemblées en « %s » (%d étapes). /trace separer pour revenir aux routes d'origine."):format(#routes, g.name or id, #g.steps))
    if not g.nomPerso and self.OuvrirRenommer then self:OuvrirRenommer(id, "Route rassemblée — zone et niveaux (la classe s'ajoute à la connexion)") end
    return g
end

-- Défait un rassemblement : la route rassemblée disparaît, les routes d'origine et leurs journaux reviennent.
function TT:Separer(ref)
    local g = self:TrouverRoute(ref)
    local a = g and self.db.archives and self.db.archives[g.id]
    if not a then self:Print("Cette route n'est pas un rassemblement (ou il est trop ancien pour être défait).") return end
    for id, r0 in pairs(a.routes or {}) do self.db.routes[id] = r0 end
    for id, j in pairs(a.journaux or {}) do self.db.journaux = self.db.journaux or {}; self.db.journaux[id] = j end
    self.db.routes[g.id] = nil
    if self.db.journaux then self.db.journaux[g.id] = nil end
    self.db.archives[g.id] = nil
    self:UnregisterGuide(g.id)
    self:RechainerEtNommer()
    notifyRoutes()
    if self.RafraichirRoutes then self:RafraichirRoutes() end
    self:Print("Rassemblement défait : les routes d'origine sont revenues.")
end

-- Tout effacer : routes, journaux de ces routes et enregistrement mis de côté. Les positions des PNJ (lieux), le
-- butin et les guides lus restent. Deux temps : /trace vider, puis /trace vider confirmer.
function TT:Vider(arg)
    local n = 0
    for _ in pairs(self.db.routes or {}) do n = n + 1 end
    if arg ~= "confirmer" then
        self:Print(("%d route(s) et leurs journaux seront effacés (positions des PNJ, butin et guides gardés). Tape /trace vider confirmer."):format(n))
        return
    end
    for id in pairs(self.db.routes or {}) do self:UnregisterGuide(id) end
    self.db.routes, self.db.journaux, self.db.dernier, self.db.lastId = {}, {}, nil, nil
    notifyRoutes()
    if self.RafraichirRoutes then self:RafraichirRoutes() end
    self:Print(("%d route(s) effacée(s). Fais /reload pour l'écrire tout de suite dans la sauvegarde."):format(n))
end

-- L'enregistrement en cours (ou en pause) n'est pas encore une route : il le devient à l'arrêt.
function TT:EnCours()
    local rec = self.rec
    if not rec then return nil end
    local n = #(rec.steps or {})
    if not self.recording and n == 0 then return nil end
    local etat = self.recording and "Enregistrement EN COURS" or "Enregistrement en pause"
    local qui = rec.classeNom or rec.classe
    local depuis = (rec.startedAt and date) and date("%d/%m %Hh%M", rec.startedAt) or "?"
    return ("%s — %d étape(s) depuis le %s · %s%s · niv. %s"):format(etat, n, depuis, rec.zone or "?",
        qui and (" · " .. (rec.raceNom and (rec.raceNom .. " ") or "") .. qui) or "", tostring(rec.startLevel or "?")),
        n, self.recording
end

-- Diagnostic : ce que TaverneTrace a en mémoire et reçoit du jeu
function TT:Diag()
    local rec = self.rec
    self:Print(("TaverneTrace %s — enregistrement : %s ; étapes : %d ; journal : %d entrées ; étapes de la fenêtre du guide : %d."):format(
        TT.version, self.recording and "EN COURS" or (rec and "en pause" or "aucun"), rec and #(rec.steps or {}) or 0,
        rec and #(rec.journal or {}) or 0, rec and #(rec.rxpSuivi or {}) or 0))
    local maintenant = GetTime and GetTime() or 0
    for ou, v in pairs(self.vus) do
        self:Print(("  %s : %d événement(s), dernier « %s » il y a %d s"):format(ou, v.n, tostring(v.der), math.floor(maintenant - (v.t or 0))))
    end
    local errs = self.db.erreurs or {}
    if #errs == 0 then self:Print("  Aucune erreur notée.") end
    for i = 1, math.min(3, #errs) do
        local e = errs[i]
        self:Print(("  |cffff5555Erreur|r ×%d (%s) : %s"):format(e.n or 1, tostring(e.ou), tostring(e.msg)))
    end
end

function TT:Status()
    local texte = self:EnCours()
    local n = 0
    for _ in pairs(self.db.routes) do n = n + 1 end
    self:Print(texte and (texte .. ".") or "Aucun enregistrement en cours.")
    self:Print(("%d route(s) enregistrée(s). %s"):format(n, texte
        and "Pour en faire une route : /trace stop charger (ou Maj + clic sur l'icône), puis /reload pour l'écrire sur le disque."
        or "Clic sur l'icône (ou /trace start) pour enregistrer."))
end

---------------------------------------------------------------------------
-- Commandes
---------------------------------------------------------------------------

local function helpLines()
    return {
        "/trace start | stop | toggle — démarrer, arrêter ou basculer l'enregistrement",
        "/trace stop charger — arrêter, sauvegarder et ouvrir aussitôt la route dans TaverneRoutes",
        "/trace etape <texte> — ajouter une étape à ta position",
        "/trace erreurs — erreurs Lua de tous les addons relevées par TaverneTrace (par addon) ; /trace erreurs effacer",
        "/trace oublis — ajoute à la séance les quêtes rendues (ou prises chez le même PNJ) pendant une pause de l'enregistrement",
        "/trace retirer 102-104 — retire ces étapes de la séance en cours (/trace remettre les rend)",
        "/trace achat [n] — achat à l'hôtel des ventes de l'étape affichée (ou n) du guide suivi, ajouté à la séance",
        "/trace note — fenêtre pour écrire une remarque (ou /trace note <texte> ; raccourci clavier possible : Options > Raccourcis > TaverneTrace)",
        "/trace notes [mot] — relire et copier toutes les notes ; /trace notes effacer pour vider le carnet",
        "/trace annuler — retirer la dernière étape",
        "/trace abandonner — abandonner l'enregistrement en cours (/trace recuperer pour revenir en arrière)",
        "/trace routes — fenêtre « Mes routes » : chercher, exporter, charger, renommer, supprimer (aussi clic droit sur l'icône)",
        "/trace liste [mot] — routes numérotées, de la plus récente à la plus ancienne (mot : filtre sur le nom ou la zone)",
        "/trace charger [n° ou nom] — charger une route dans TaverneRoutes (sans rien : la dernière)",
        "/trace export [n° ou nom | tout] — code Lua à coller dans TaverneRoutes/Guides",
        "/trace site [n° ou nom] — la route et toute sa chaîne (départ, suites) pour le site (Routes à valider, /admin/probe/) ; « seule » à la fin : cette route seulement",
        "/trace renommer <n°> <nom> — donner un nom à une route (sans nom : nom automatique)",
        "/trace nommer oui|non — proposer le nom de la route à l'arrêt de l'enregistrement",
        "/trace supprimer <n° ou nom> — supprimer une route",
        "/trace vider — effacer toutes les routes et leurs journaux (puis /trace vider confirmer)",
        "/trace classes [n°] — ce que la route donne aux autres classes et aux autres races (quêtes ajoutées / retirées)",
        "/trace couverture [alliance|horde] — races, niveaux et classes couverts par tes routes, et quoi enregistrer ensuite",
        "/trace feuille — feuille de route : les cinq tranches du guide et leurs chapitres pour ce personnage ; /trace partie <n> charge la tranche n",
        "/trace propositions — rassemblements proposés (séances d'un même personnage, tranche par tranche, titre du modèle) à cocher ; /trace propositions chat pour la liste",
        "/trace chapitres oui|non — TaverneRoutes reçoit un chapitre par zone (par défaut) ou la route entière",
        "/trace quetes — quêtes de classe de Forever apprises en jeu (absentes de la base de TaverneRoutes)",
        "/trace grouper oui|non — lire une route en plusieurs parties d'un seul tenant dans TaverneRoutes",
        "/trace rassembler 1 2 3 — rassembler plusieurs routes d'un même personnage en une seule (ou les cocher dans « Mes routes »)",
        "/trace separer <n°> — défaire un rassemblement : les routes d'origine reviennent",
        "/trace statut — état de l'enregistrement",
        "/trace diag — diagnostic : événements reçus, étapes, journal, erreurs notées",
        "/trace niveaux — enregistrer ou non les montées de niveau",
        "/trace messages — une ligne dans la discussion à chaque étape, ou rien (pour filmer)",
        "/trace voyages — noter ou non vols, bateaux, zeppelins et pierre de foyer",
        "/trace maitres — noter ou non les visites au maître de classe",
        "/trace journal [id] — journal complet (butin, PNJ, cibles, vols…) à copier pour le site ; off | on",
        "/trace butin — butin relevé dans les donjons et raids, à copier pour le site",
        "/trace rxp — guides de RXPGuides lus tels quels, suivis par classe dans TaverneRoutes : lire | tout | liste | export | suivi | suivre | auto | oublier",
        "/trace butin off | on | oublier — arrêter, reprendre ou vider le relevé du butin",
        "/trace boutons — afficher / masquer les icônes de la minicarte",
        "/trace reset — replacer les icônes autour de la minicarte",
    }
end

SLASH_TAVERNETRACE1 = "/trace"
SLASH_TAVERNETRACE2 = "/tavernetrace"

SlashCmdList.TAVERNETRACE = function(input)
    local cmd, arg = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()

    if cmd == "" or cmd == "aide" or cmd == "help" then
        TT:Print("TaverneTrace " .. TT.version .. " — enregistreur de routes pour TaverneRoutes")
        for _, line in ipairs(helpLines()) do TT:Print("  " .. line) end
    elseif cmd == "start" or cmd == "demarrer" or cmd == "démarrer" then
        TT:Start()
    elseif cmd == "stop" or cmd == "arreter" or cmd == "arrêter" then
        local a = (arg or ""):lower()
        TT:Stop(a == "charger" or a == "load" or a == "suivre")
    elseif cmd == "toggle" or cmd == "basculer" then
        TT:Toggle()
    elseif cmd == "etape" or cmd == "étape" or cmd == "step" then
        TT:ManualStep(arg)
    elseif cmd == "erreurs" or cmd == "errors" then
        TT:ListeErreursJeu(arg)
    elseif cmd == "oublis" or cmd == "oubli" then
        TT:RattraperOublis()
    elseif cmd == "achat" or cmd == "hv" then
        TT:NoterAchatHV(tonumber(arg))
    elseif cmd == "note" then
        TT:Note(arg)
    elseif cmd == "notes" then
        TT:ListeNotes(arg)
    elseif cmd == "annuler" or cmd == "undo" then
        TT:CancelLast()
    elseif cmd == "retirer" or cmd == "enlever" then
        TT:RetirerEtapes(arg)
    elseif cmd == "remettre" then
        TT:RemettreEtapes()
    elseif cmd == "abandonner" or cmd == "discard" then
        TT:Discard()
    elseif cmd == "liste" or cmd == "list" then
        TT:ListRoutes(arg)
    elseif cmd == "routes" or cmd == "mesroutes" then
        if TT.OuvrirRoutes then TT:OuvrirRoutes(arg) else TT:ListRoutes(arg) end
    elseif cmd == "diag" or cmd == "diagnostic" then
        TT:Diag()
    elseif cmd == "recuperer" or cmd == "récupérer" or cmd == "restore" then
        TT:Recuperer()
    elseif cmd == "site" then
        TT:ExportSite(arg)
    elseif cmd == "nommer" then
        if arg == "non" or arg == "off" then TT.db.nommer = false
        elseif arg == "oui" or arg == "on" then TT.db.nommer = nil
        else TT.db.nommer = (TT.db.nommer == false) and nil or false end
        TT:Print(TT.db.nommer == false and "Nom proposé à l'arrêt : non (/trace nommer oui pour le rétablir)."
            or "À l'arrêt, la route proposera son nom : Entrée pour le garder, ou tape le tien.")
    elseif cmd == "renommer" or cmd == "rename" then
        TT:RenommerRoute(arg)
    elseif cmd == "charger" or cmd == "load" then
        TT:LoadRoute(arg ~= "" and arg or nil)
    elseif cmd == "export" or cmd == "exporter" then
        TT:Export(arg ~= "" and arg or nil)
    elseif cmd == "quetes" or cmd == "quêtes" then
        if TT.ListerQuetesClasse then TT:ListerQuetesClasse() end
    elseif cmd == "classes" then
        TT:BilanClasses(arg ~= "" and arg or nil)
    elseif cmd == "couverture" then
        TT:Couverture(arg)
    elseif cmd == "feuille" then
        if TT.OuvrirFeuille then TT:OuvrirFeuille() else TT:FeuilleDansLeChat() end
    elseif cmd == "partie" then
        TT:ChargerPartie(arg)
    elseif cmd == "chapitres" then
        local a = (arg or ""):lower()
        if a == "non" or a == "off" then TT.db.chapitres = false elseif a == "oui" or a == "on" then TT.db.chapitres = nil end
        TT:RechainerEtNommer()
        TT:Print(TT.db.chapitres == false and "TaverneRoutes reçoit les routes entières." or "TaverneRoutes reçoit un chapitre par zone traversée.")
    elseif cmd == "grouper" then
        if arg == "non" or arg == "off" then TT.db.grouper = false else TT.db.grouper = nil end
        TT:ReproposerTout()
        TT:Print(TT.db.grouper == false and "Routes lues partie par partie dans TaverneRoutes (/trace grouper oui pour les regrouper)."
            or "Chaque route en plusieurs parties est lue d'un seul tenant dans TaverneRoutes (/trace grouper non pour revenir aux parties).")
    elseif cmd == "rassembler" then
        local refs = {}
        for x in (arg or ""):gmatch("%S+") do refs[#refs + 1] = x end
        TT:Rassembler(refs)
    elseif cmd == "propositions" or cmd == "proposer" then
        if TT.OuvrirPropositions and not (arg or ""):find("chat") then TT:OuvrirPropositions() else TT:PropositionsDansLeChat() end
    elseif cmd == "separer" or cmd == "séparer" then
        TT:Separer(arg)
    elseif cmd == "vider" then
        TT:Vider(arg)
    elseif cmd == "supprimer" or cmd == "delete" then
        TT:DeleteRoute(arg ~= "" and arg or nil)
    elseif cmd == "statut" or cmd == "status" then
        TT:Status()
    elseif cmd == "niveaux" or cmd == "levels" then
        TT.db.levels = not TT.db.levels
        TT:Print("Montées de niveau : " .. (TT.db.levels and "enregistrées" or "ignorées") .. ".")
    elseif cmd == "messages" or cmd == "discret" then
        TT.db.messages = not (TT.db.messages ~= false)
        TT:Print("Étapes dans la discussion : " .. (TT.db.messages and "affichées" or "masquées (enregistrement silencieux)") .. ".")
    elseif cmd == "voyages" or cmd == "travel" then
        TT.db.voyages = not (TT.db.voyages ~= false)
        TT:Print("Vols, bateaux, zeppelins et pierre de foyer : " .. (TT.db.voyages and "notés" or "ignorés") .. ".")
    elseif cmd == "maitres" or cmd == "maîtres" or cmd == "trainers" then
        TT.db.maitres = not (TT.db.maitres ~= false)
        TT:Print("Visites au maître de classe : " .. (TT.db.maitres and "notées" or "ignorées") .. ".")
    elseif cmd == "journal" or cmd == "log" then
        TT:Journal(arg)
    elseif cmd == "butin" or cmd == "loot" then
        TT:Butin(arg)
    elseif cmd == "rxp" or cmd == "restedxp" then
        TT:RestedXP(arg)
    elseif cmd == "boutons" or cmd == "icons" then
        TT:ToggleButtons()
    elseif cmd == "reset" then
        TT:ResetButtons()
    else
        TT:Print("Commande inconnue. /trace aide")
    end
end

---------------------------------------------------------------------------
-- Événements du jeu
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
TT.frame = frame

local SORTS_FOYER = { [8690] = true, [556] = true }             -- pierre de foyer, rappel astral
local SORTS_TELEPORT = {                                         -- téléportations et portails de mage, druide
    [3561] = true, [3562] = true, [3563] = true, [3565] = true, [3566] = true, [3567] = true,
    [10059] = true, [11416] = true, [11417] = true, [11418] = true, [11419] = true, [11420] = true,
    [18960] = true,                                              -- Téléportation : Reflet-de-Lune (druide)
}

-- Fonction pure (1.10.12, 11/12/2026 : « Téléportation : Reflet-de-Lune » du druide notée « Embarquer pour
-- Reflet-de-Lune (bateau ou zeppelin), au quai de Forgefer ») : la sorte d'un sort lancé, par son identifiant
-- ou par son nom, Forever pouvant renuméroter les sorts. Rend "foyer", "teleport" ou nil.
function TT.SorteSaut(id, nom)
    if SORTS_FOYER[id] then return "foyer" end
    if SORTS_TELEPORT[id] then return "teleport" end
    if type(nom) ~= "string" then return nil end
    local n = nom:lower()
    if n == "pierre de foyer" or n == "hearthstone" or n == "rappel astral" or n == "astral recall" then return "foyer" end
    if n:find("^téléportation") or n:find("^teleport") or n:find("^portail") or n:find("^portal") then return "teleport" end
    return nil
end

-- État du suivi, propre à la session (rien n'est gardé entre deux connexions)
local suivi = {
    progres = {},      -- [quête] = { points = { { map, x, y } }, faits = nombre d'objectifs déjà avancés }
    retire = {},       -- [quête] = moment du retrait du journal (abandon ou rendu)
    rendu = {},        -- [quête] = moment du rendu
    foyer = 0,         -- dernier lancement de la pierre de foyer
    teleport = 0,      -- dernière téléportation
    lieuFoyer = nil,   -- lieu de la pierre de foyer connu
    instance = nil,    -- continent courant (4e valeur de UnitPosition)
    quai = nil,        -- dernière position où le joueur est resté immobile (embarcadère)
    immobile = 0,
    dernier = nil,
    vol = nil,         -- vol en cours : { nom, map }
    maitre = {},       -- [niveau] = vrai : visite au maître déjà notée à ce niveau
}

-- Identifiant de quête des événements : selon les versions du client, QUEST_ACCEPTED donne
-- (index du journal, identifiant) ou (identifiant) seul. On garde l'identifiant, vérifié dans le journal.
local function QuestIdFrom(a1, a2)
    local a, b = tonumber(a1), tonumber(a2)
    if b and b > 0 then return b end
    if a and a > 0 then
        -- un petit nombre peut être un index du journal : on vérifie qu'une quête porte bien cet identifiant
        if C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(a) then return a end
        if a > 40 then return a end
        if GetQuestLogTitle then
            local _, _, _, _, _, _, _, id = GetQuestLogTitle(a)
            if id and id > 0 then return id end
        end
        return a
    end
end
TT.QuestIdFrom = QuestIdFrom

-- Quêtes du journal : identifiant → { complete, objectifs avancés }
local function LireJournal()
    local out = {}
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        for i = 1, (C_QuestLog.GetNumQuestLogEntries() or 0) do
            local info = C_QuestLog.GetInfo(i)
            if info and info.questID and info.questID > 0 and not info.isHeader then
                local id, faits, total = info.questID, 0, 0
                local objs = C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(id) or {}
                local detail = {}
                for j, o in ipairs(objs) do
                    total = total + 1
                    faits = faits + (o.numFulfilled or (o.finished and 1 or 0))
                    detail[j] = { text = o.text, type = o.type, numFulfilled = o.numFulfilled or (o.finished and 1 or 0),
                        numRequired = o.numRequired, finished = o.finished and true or false }
                end
                local complete = C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) or false
                out[id] = { complete = complete, faits = faits, total = total, objs = detail }
            end
        end
        return out
    end
    if GetNumQuestLogEntries and GetQuestLogTitle then
        for i = 1, (GetNumQuestLogEntries() or 0) do
            local _, _, _, isHeader, _, isComplete, _, id = GetQuestLogTitle(i)
            if not isHeader and id and id > 0 then
                local faits, total = 0, (GetNumQuestLeaderBoards and GetNumQuestLeaderBoards(i)) or 0
                for j = 1, total do
                    local texte, _, fini = GetQuestLogLeaderBoard(j, i)
                    local n = texte and tonumber(texte:match("(%d+)%s*/%s*%d+"))
                    faits = faits + (n or (fini and 1 or 0))
                end
                out[id] = { complete = isComplete == 1 or isComplete == true, faits = faits, total = total }
            end
        end
    end
    return out
end

-- Centre du secteur où les objectifs ont avancé (sur la carte la plus présente)
local function Secteur(points)
    if not points or #points == 0 then return nil end
    local parCarte = {}
    for _, p in ipairs(points) do parCarte[p[1]] = (parCarte[p[1]] or 0) + 1 end
    local carte, n = nil, 0
    for m, k in pairs(parCarte) do if k > n then carte, n = m, k end end
    local sx, sy, k = 0, 0, 0
    for _, p in ipairs(points) do
        if p[1] == carte then sx, sy, k = sx + p[2], sy + p[3], k + 1 end
    end
    return carte, math.floor(sx / k * 10 + 0.5) / 10, math.floor(sy / k * 10 + 0.5) / 10
end

-- Une quête dont tous les objectifs sont faits : étape « faire » au secteur des objectifs
local function NoterFaite(qid)
    -- objectifs notés un par un (tuer, récolter) : on complète ceux restés sans étape (quête rendue dans la foulée),
    -- sans étape « faire » en plus
    if TT.rec.objSteps and TT.rec.objSteps[qid] then
        local seen = TT.rec.seen and TT.rec.seen.obj or {}
        for rang in pairs(TT.rec.objectifs and TT.rec.objectifs[qid] or {}) do
            if not seen[qid .. "-" .. rang] and TT.EtapeObjectif then TT:EtapeObjectif(qid, rang) end
        end
        return
    end
    local p = suivi.progres[qid]
    local map, x, y = Secteur(p and p.points)
    if not map then map, x, y = Position("player") end
    local name = QuestName(qid)
    if name then TT.rec.quests[qid] = name end
    addStep({ complete = { qid }, map = map, at = map and { x, y } or nil })
end

local journal = {}
local function SuivreJournal()
    if not (TT.recording and TT.rec) then journal = LireJournal() return end
    local avant, maintenant = journal, LireJournal()
    for id, q in pairs(maintenant) do
        local a = avant[id]
        -- chaque objectif qui avance : ce qui l'a fait avancer (Journal.lua), et une étape quand il est fini
        if a and q.objs and TT.ObjectifAvance then
            for j, o in ipairs(q.objs) do
                local ao = a.objs and a.objs[j]
                if ao and (o.numFulfilled > ao.numFulfilled or (o.finished and not ao.finished)) then
                    pcall(TT.ObjectifAvance, TT, id, j, o, ao)
                end
            end
        end
        -- objectif avancé sous l'eau : noté pour la note automatique de son étape
        if a and q.objs and TT.SousEau() then
            for j, o in ipairs(q.objs) do
                local ao = a.objs and a.objs[j]
                if ao and (o.numFulfilled > ao.numFulfilled or (o.finished and not ao.finished)) then
                    local map, x, y = Position("player")
                    local nom = o.text and (o.text:match("^(.-)%s*:%s*%d+%s*/%s*%d+") or o.text) or nil
                    sousEau[id] = sousEau[id] or {}
                    sousEau[id][j] = { map, x, y, nom }
                end
            end
        end
        -- un objectif a avancé : on note où
        if a and q.faits > a.faits then
            local map, x, y = Position("player")
            if map then
                suivi.progres[id] = suivi.progres[id] or { points = {} }
                local pts = suivi.progres[id].points
                pts[#pts + 1] = { map, x, y }
                if #pts > 40 then table.remove(pts, 1) end
            end
        end
        -- la quête vient d'être terminée (et elle avait des objectifs) : étape « faire »
        if q.complete and q.total > 0 and not (a and a.complete) and a then NoterFaite(id) end
    end
    journal = maintenant
end

-- Quête retirée du journal sans être rendue : abandon. Ses étapes sortent de la route,
-- et la reprendre plus tard la note de nouveau.
local function OublierQuete(qid)
    local rec = TT.rec
    if not rec then return end
    local retirees = 0
    for i = #rec.steps, 1, -1 do
        local st = rec.steps[i]
        for _, k in ipairs({ "accept", "complete", "turnin" }) do
            if st[k] and st[k][1] == qid then
                table.remove(rec.steps, i)
                retirees = retirees + 1
                break
            end
        end
    end
    suivi.progres[qid] = nil
    rebuildSeen(rec)
    rec.updated = time()
    TT.db.current = rec
    if TT.RefreshButtons then TT:RefreshButtons() end
    if retirees > 0 and TT.db.messages ~= false then
        TT:Print(("Quête abandonnée : %s, retirée de la route."):format(QuestName(qid) or ("quête " .. qid)))
    end
end

local function NomZone()
    return (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or nil
end

-- Vol pris chez un maître de vol : étape au maître de vol, avec la destination
local function NoterVol(slot)
    if not (TT.recording and TT.rec) or TT.db.voyages == false then return end
    local dest = TaxiNodeName and TaxiNodeName(slot)
    if dest then dest = dest:gsub(",.*$", "") end
    local map, x, y = Position("player")
    local _, noeud = TT.InfosVol and TT.InfosVol(slot)
    addStep({ map = map, at = map and { x, y } or nil, npc = NpcName(), fly = noeud and noeud.id,
        text = dest and ("Prendre le vol pour " .. dest) or "Prendre le vol" })
    suivi.vol = { nom = dest, map = map }
end
if hooksecurefunc and TakeTaxiNode then hooksecurefunc("TakeTaxiNode", NoterVol) end

-- Achats propres à une classe (1.10.3, élargi en 1.10.4) : un achat chez un marchand pendant un enregistrement devient
-- une étape réservée à la classe jouée (`class`), donc retirée des copies des autres classes par l'adaptation.
--   * chasseur : flèches, balles, carquois et gibernes (classes d'objet 6 et 11) ;
--   * toutes classes : composants de sorts (classe d'objet 5, ou divers / réactif 15-1 : Poudre des arcanes, Rune de
--     téléportation, Ankh, Bougie sacrée, Symbole de divinité, Pierre infernale, Poudre aveuglante…) ;
--   * voleur : fioles des poisons (`FIOLES_VOLEUR`, rangées dans les produits d'artisanat, d'où la liste).
-- Une étape par marchand et par sorte d'achat : les objets achetés pendant la même visite s'ajoutent à son texte
-- (« Mage : achète Poudre des arcanes, Rune de téléportation chez … »). L'arrêt chez le marchand ne compte pas comme
-- une attente sur un quai (07/12/2026 : faux « Embarquer » noté chez un marchand de flèches de Hurlevent).
local MUNITIONS = { [6] = true, [11] = true } -- classes d'objet : projectile, carquois et giberne
local FIOLES_VOLEUR = { [3371] = true, [3372] = true, [8925] = true, [18256] = true } -- fiole vide, plombée, de cristal, imprégnée
local function SorteAchat(classe, id, classeObjet, sousClasse)
    if classe == "HUNTER" and MUNITIONS[classeObjet] then return "munitions" end
    if classeObjet == 5 or (classeObjet == 15 and sousClasse == 1) then return "composants" end
    if classe == "ROGUE" and FIOLES_VOLEUR[id] then return "poisons" end
end
TT.SorteAchat = SorteAchat
local function ListeObjets(noms)
    if #noms <= 3 then return table.concat(noms, ", ") end
    return table.concat(noms, ", ", 1, 3) .. "…"
end
local function NoterAchatClasse(index)
    if not (TT.recording and TT.rec) then return end
    local nomClasse, classe = UnitClass("player")
    local lien = GetMerchantItemLink and GetMerchantItemLink(index)
    if not (lien and classe) then return end
    local ok, id, _, _, _, _, classeObjet, sousClasse = pcall(GetItemInfoInstant, lien)
    if not ok then return end
    local sorte = SorteAchat(classe, id, classeObjet, sousClasse)
    if not sorte then return end
    local nomObjet = GetMerchantItemInfo and GetMerchantItemInfo(index) or (lien:match("%[(.-)%]")) or "?"
    local npc = NpcName()
    local t = GetTime and GetTime() or 0
    suivi.quai = nil
    suivi.achats = suivi.achats or {}
    local cle = sorte .. "|" .. tostring(npc)
    local d = suivi.achats[cle]
    local chez = tostring(npc or "le marchand")
    if d and t - d.t < 300 then
        d.t = t
        if sorte == "munitions" or d.vus[nomObjet] then return end
        d.vus[nomObjet] = true
        d.noms[#d.noms + 1] = nomObjet
        d.step.objets = d.step.objets or {}
        d.step.objets[#d.step.objets + 1] = id
        d.step.text = ("%s : achète %s chez %s"):format(nomClasse, ListeObjets(d.noms), chez)
        TT.db.current = TT.rec
        return
    end
    local texte
    if sorte == "munitions" then
        local quoi = (classeObjet == 11 and "un carquois") or (sousClasse == 3 and "des balles") or "des flèches"
        texte = ("Chasseur : achète %s chez %s"):format(quoi, chez)
    else
        texte = ("%s : achète %s chez %s"):format(nomClasse, nomObjet, chez)
    end
    local map, x, y = Position("player")
    local step = { map = map, at = map and { x, y } or nil, npc = npc, class = classe, achat = sorte,
        objets = { id }, text = texte }
    suivi.achats[cle] = { t = t, step = step, noms = { nomObjet }, vus = { [nomObjet] = true } }
    addStep(step)
end
TT.NoterAchatClasse = NoterAchatClasse
if hooksecurefunc and BuyMerchantItem then hooksecurefunc("BuyMerchantItem", function(i) pcall(NoterAchatClasse, i) end) end

-- 1.10.15 (19/12/2026, demande de Jobwow) : les apprentissages du familier du chasseur ne sont jamais notés.
-- La fenêtre « Dressage des bêtes » déclenche la même fenêtre de maître que le maître de classe, sans PNJ (le nom
-- noté était celui de la cible : « Ours des chardons », un maître de vol, le maître des druides d'Auberdine…) ;
-- le maître des familiers, lui, a un PNJ, reconnu à son titre.

-- Fonction pure : titre du PNJ et type de créature → vrai pour un maître des familiers ou une bête.
function TT.EstDressage(titre, typeCreature)
    local t = tostring(titre or ""):lower()
    if t:find("famili", 1, true) or t:find("pet trainer", 1, true) or t:find("dresseu", 1, true) then return true end
    local c = tostring(typeCreature or ""):lower()
    return c == "b\195\170te" or c == "bete" or c == "beast"
end

local bulleTitre
local function TitrePnj(unite)
    local ok, texte = pcall(function()
        if not (UnitExists and UnitExists(unite)) then return "" end
        bulleTitre = bulleTitre or CreateFrame("GameTooltip", "TaverneTraceBulleTitre", nil, "GameTooltipTemplate")
        bulleTitre:SetOwner(WorldFrame or UIParent, "ANCHOR_NONE")
        bulleTitre:SetUnit(unite)
        local ligne = _G["TaverneTraceBulleTitreTextLeft2"]
        local t = ligne and ligne:GetText() or ""
        bulleTitre:Hide()
        return t
    end)
    return ok and tostring(texte or "") or ""
end

-- Fenêtre de maître ouverte pour le familier du chasseur (dressage des bêtes ou maître des familiers) ?
function TT.DressageEnCours()
    local _, classe = UnitClass("player")
    if classe ~= "HUNTER" then return false end
    if not (UnitExists and UnitExists("npc")) then return true end
    return TT.EstDressage(TitrePnj("npc"), UnitCreatureType and UnitCreatureType("npc"))
end

-- Étapes d'apprentissage du familier déjà enregistrées (relevées le 19/12/2026 dans la sauvegarde : heure de
-- l'étape), retirées une fois au chargement.
TT.DRESSAGES_RELEVES = {
    [1797690801] = true, [1797678845] = true, [1797681810] = true, [1797682327] = true, [1797683101] = true,
    [1796578249] = true, [1797637952] = true, [1797691419] = true, [1797692637] = true, [1797674716] = true,
}

-- Fonction pure : vrai pour une étape d'apprentissage du familier (étape de maître, sans quête, d'un chasseur).
function TT.EtapeDressage(st, classeRoute, releves)
    if type(st) ~= "table" or not st.manual then return false end
    if st.accept or st.turnin or st.complete then return false end
    if (st.class or classeRoute) ~= "HUNTER" then return false end
    local texte = tostring(st.text or "")
    if texte:sub(1, 17) ~= "Ma\195\174tre de classe" then return false end
    if releves and st.t and releves[st.t] then return true end
    local bas = texte:lower()
    return bas:find("familier", 1, true) ~= nil or bas:find(" pet ", 1, true) ~= nil
end

-- Fonction pure : retire d'une route ses étapes d'apprentissage du familier ; renvoie le nombre retiré.
function TT.RetirerDressage(rec, releves)
    if type(rec) ~= "table" or type(rec.steps) ~= "table" then return 0 end
    local gardees, retirees = {}, {}
    for _, st in ipairs(rec.steps) do
        if TT.EtapeDressage(st, rec.classe, releves) then retirees[#retirees + 1] = st else gardees[#gardees + 1] = st end
    end
    if #retirees == 0 then return 0 end
    rec.steps = gardees
    rec.dressagesRetires = rec.dressagesRetires or {}
    for _, st in ipairs(retirees) do table.insert(rec.dressagesRetires, st) end
    return #retirees
end

-- Maître de classe : une visite par niveau
local function NoterMaitre()
    if not (TT.recording and TT.rec) or TT.db.maitres == false then return end
    if IsTradeskillTrainer and IsTradeskillTrainer() then return end
    if TT.DressageEnCours() then return end
    local _, classe = UnitClass("player")
    local nom = NpcName()
    local niveau = UnitLevel("player") or 1
    if suivi.maitre[niveau] then return end
    suivi.maitre[niveau] = true
    local map, x, y = Position("player")
    addStep({ manual = true, class = classe, npc = nom, map = map, at = map and { x, y } or nil,
        text = ("Maître de classe (niveau %d) : apprends tes nouveaux sorts."):format(niveau) })
end

-- Pierre de foyer liée chez un aubergiste
local function SuivreFoyer()
    if not GetBindLocation then return end
    local lieu = GetBindLocation()
    if lieu and suivi.lieuFoyer and lieu ~= suivi.lieuFoyer and TT.recording and TT.rec and TT.db.voyages ~= false then
        local map, x, y = Position("player")
        addStep({ bind = { lieu }, npc = NpcName(), map = map, at = map and { x, y } or nil })
    end
    suivi.lieuFoyer = lieu or suivi.lieuFoyer
end

-- Tram des profondeurs (carte 369, entre Hurlevent et Forgefer) : une étape « Prendre le tram » à l'entrée côté départ,
-- notée en sortant du tram, avec la ville d'arrivée (1.10.2 ; avant, « Embarquer pour Tram des profondeurs (bateau ou
-- zeppelin) » ou « Embarquer pour Hurlevent, au quai de Hurlevent »)
local TRAM = 369
TT.TRAM = TRAM

-- Changement de continent sans pierre, sans téléportation ni donjon : bateau ou zeppelin.
-- L'étape se place à l'embarcadère, là où le joueur a attendu.
local function SuivreContinent()
    if not UnitPosition then return end
    local y, x, _, instance = UnitPosition("player")
    if not instance then return end
    local t = GetTime and GetTime() or 0
    if instance ~= TRAM then
        local map, px, py = Position("player")
        if map then suivi.dehors = { map = map, x = px, y = py, zone = NomZone() } end
    end
    -- entrée dans le tram : on retient d'où l'on part ; sortie : l'étape, avec la ville d'arrivée
    if instance == TRAM and suivi.instance and suivi.instance ~= TRAM then
        suivi.tram = suivi.dehors
        suivi.instance = instance
        return
    end
    if suivi.instance == TRAM and instance ~= TRAM then
        suivi.instance = instance
        local d = suivi.tram
        suivi.tram, suivi.quai = nil, nil
        if d and TT.recording and TT.rec and TT.db.voyages ~= false then
            local arrivee = NomZone()
            addStep({ map = d.map, at = { d.x, d.y }, voyage = "tram",
                text = ("Prendre le tram des profondeurs pour %s, à %s"):format(tostring(arrivee or "l'autre ville"), tostring(d.zone or "l'entrée du tram")) })
        end
        return
    end
    -- immobilité : au moins 8 s au même endroit, hors vol et hors combat
    if y and x then
        local d = suivi.dernier
        if d and math.abs(d[1] - y) < 1.5 and math.abs(d[2] - x) < 1.5 then
            if t - suivi.immobile >= 8 and not (UnitOnTaxi and UnitOnTaxi("player")) then
                local map, px, py = Position("player")
                if map then suivi.quai = { map = map, x = px, y = py, zone = NomZone(), t = t } end
            end
        else
            suivi.immobile = t
        end
        suivi.dernier = { y, x }
    end
    local avant = suivi.instance
    suivi.instance = instance
    if not avant or avant == instance then return end
    if not (TT.recording and TT.rec) or TT.db.voyages == false then return end
    if IsInInstance and IsInInstance() then return end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end
    if t - suivi.foyer < 60 or t - suivi.teleport < 60 then return end
    local quai = suivi.quai
    if not quai or t - quai.t > 600 then return end
    local arrivee = NomZone()
    addStep({ map = quai.map, at = { quai.x, quai.y },
        text = arrivee and ("Embarquer pour " .. arrivee .. " (bateau ou zeppelin), au quai de " .. tostring(quai.zone or "départ"))
            or "Embarquer (bateau ou zeppelin)" })
    suivi.quai = nil
end

-- Routes déjà enregistrées : étapes de voyage mal nommées par les versions d'avant (tram pris pour un bateau,
-- arrivée égale au départ). Corrigées une fois, dans la route elle-même ; rend le nombre d'étapes corrigées.
-- destinations d'un sort de classe (une téléportation notée comme un bateau par les versions d'avant la 1.10.12)
local TELEPORTS_CLASSE = {
    ["Reflet-de-Lune"] = { classe = "DRUID", nom = "Druide", sort = "Téléportation : Reflet-de-Lune" },
    ["Moonglade"] = { classe = "DRUID", nom = "Druid", sort = "Teleport: Moonglade" },
}
local AUTRE_VILLE = { ["Forgefer"] = "Hurlevent", ["Hurlevent"] = "Forgefer", ["Ironforge"] = "Stormwind", ["Stormwind"] = "Ironforge" }
function TT.CorrigerVoyages(g)
    local n = 0
    local steps = g and g.steps
    if type(steps) ~= "table" then return n end
    for i, s in ipairs(steps) do
        local t = type(s) == "table" and s.text
        local arr, dep
        if type(t) == "string" then arr, dep = t:match("^Embarquer pour (.-) %(bateau ou zeppelin%), au quai de (.+)$") end
        local tp = arr and TELEPORTS_CLASSE[arr]
        if tp then
            -- 11/12/2026 : « Téléportation : Reflet-de-Lune » du druide notée comme un bateau au départ de Forgefer
            s.text = ("%s : lance « %s » (sort de classe, ni vol, ni bateau, ni zeppelin)"):format(tp.nom, tp.sort)
            s.teleport, s.class, s.depart, s.destNom = tp.sort, tp.classe, s.map, arr
            s.map, s.at = nil, nil
            n = n + 1
            arr = nil
        end
        if arr then
            local tram = arr:find("Tram des profondeurs", 1, true) or arr:find("Deeprun Tram", 1, true)
            if tram or (arr == dep and AUTRE_VILLE[dep]) then
                -- le point noté est l'endroit où l'on attendait 8 s avant d'entrer dans le tram (07/12/2026 : un
                -- marchand de flèches du chasseur à Hurlevent 59, 69) : l'étape sort des chapitres, l'étape de quête
                -- suivante guide jusqu'au tram
                s.text = ("Prendre le tram des profondeurs pour %s, à %s"):format(AUTRE_VILLE[dep] or "l'autre ville", dep)
                s.voyage, s.retire = "tram", true
                n = n + 1
            elseif arr == dep then
                -- destination : la première carte suivante qui n'est plus celle du quai
                local dest
                for j = i + 1, math.min(#steps, i + 20) do
                    local m = type(steps[j]) == "table" and steps[j].map
                    if m and m ~= s.map then dest = TT.NomCarte and TT.NomCarte(m) or nil break end
                end
                if dest and dest ~= dep then
                    s.text = ("Embarquer pour %s (bateau ou zeppelin), au quai de %s"):format(dest, dep)
                    n = n + 1
                end
            end
        end
    end
    return n
end

local function SortLance(unite, sort)
    if unite ~= "player" then return end
    local t = GetTime and GetTime() or 0
    local nom = sort and GetSpellInfo and GetSpellInfo(sort) or nil
    local sorte = TT.SorteSaut(sort, nom)
    if not sorte then return end
    local noter = TT.recording and TT.rec and TT.db.voyages ~= false
    local map, x, y = Position("player")
    if sorte == "teleport" then
        suivi.teleport = t
        if not noter then return end
        -- sort de classe : réservé à la classe jouée ; pas de point (on le lance où l'on veut), la carte de départ
        -- reste notée à part. TaverneRoutes la tient pour faite à l'arrivée (destMap, noté au chargement)
        local classeNom, classe = UnitClass("player")
        local step = { teleport = nom or tostring(sort), sort = sort, class = classe, depart = map,
            text = ("%s : lance « %s » (sort de classe, ni vol, ni bateau, ni zeppelin)"):format(classeNom or "Classe", nom or tostring(sort)) }
        addStep(step)
        suivi.saut = { step = step, t = t }
        return
    end
    suivi.foyer = t
    if not noter then return end
    local lieu = GetBindLocation and GetBindLocation()
    local step = { hearth = true, map = map, at = map and { x, y } or nil,
        text = lieu and ("Pierre de foyer vers " .. lieu) or "Pierre de foyer" }
    addStep(step)
    suivi.saut = { step = step, t = t }
end

-- Arrivée après une pierre de foyer ou une téléportation : la carte d'arrivée, pour que TaverneRoutes valide l'étape
local function ArriveeSaut()
    local s = suivi.saut
    if not s then return end
    local t = GetTime and GetTime() or 0
    if t - s.t > 60 then suivi.saut = nil return end
    local map = Position("player")
    if not map or map == s.step.depart or (s.step.map and map == s.step.map and t - s.t < 12) then return end
    s.step.destMap = map
    s.step.destNom = NomZone()
    if TT.rec then TT.db.current = TT.rec end
    suivi.saut = nil
end

for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD",
    "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED",
    "TRAINER_SHOW", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_CONTROL_GAINED", "MIRROR_TIMER_START", "MIRROR_TIMER_STOP",
    "ZONE_CHANGED_NEW_AREA",
}) do
    pcall(frame.RegisterEvent, frame, event)
end

local ecoule = 0
frame:SetScript("OnUpdate", function(self, dt)
    ecoule = ecoule + (dt or 0)
    if ecoule < 1 then return end
    ecoule = 0
    pcall(SuivreContinent)
    pcall(SuivreFoyer)
end)

frame:SetScript("OnEvent", TT.Protege("Core", function(self, event, arg1, arg2, arg3)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        TaverneTraceDB = TaverneTraceDB or {}
        applyDefaults(TaverneTraceDB, DEFAULTS)
        TT.db = TaverneTraceDB
        -- erreurs survenues avant le chargement de la sauvegarde : versées dans le relevé
        for i = #TT.erreursTampon, 1, -1 do
            local e = TT.erreursTampon[i]
            local r = TT.RangerErreur(ListeErreurs(), e.msg, e.pile, e.der)
            r.n = (r.n or 1) + (e.n or 1) - 1
        end
        TT.erreursTampon = {}
        -- 1.10.15 : apprentissages du familier déjà enregistrés, retirés une fois (routes, archives, séance en cours)
        if not TT.db.dressageRetire then
            local n = 0
            local function marcher(t, prof)
                if type(t) ~= "table" or prof > 3 then return end
                if type(t.steps) == "table" then n = n + TT.RetirerDressage(t, TT.DRESSAGES_RELEVES) return end
                for _, v in pairs(t) do marcher(v, prof + 1) end
            end
            marcher(TT.db.routes, 0); marcher(TT.db.archives, 0); marcher(TT.db.current, 0)
            TT.db.dressageRetire = true
            TT.dressagesRetires = n
        end
        -- 1.11.0 : niveau précis de chaque étape et étapes d'expérience des routes déjà enregistrées, une fois
        if not TT.db.niveauxCompletes and TT.CompleterRoutes then
            local ok, a, b = pcall(TT.CompleterRoutes, TT)
            TT.db.niveauxCompletes = true
            TT.farmsAjoutes = ok and b or nil
        end
        -- 1.11.0 : objectifs faits en fond dans les routes déjà enregistrées, repérés une fois d'après les journaux
        if not TT.db.fondMarque and TT.MarquerFondRoutes then
            local ok, n = pcall(TT.MarquerFondRoutes, TT)
            TT.db.fondMarque = true
            TT.fondsMarques = ok and n or nil
        end
        -- rappel à la connexion : seulement les erreurs survenues depuis le chargement précédent
        TT.erreursDepuis = TT.db.chargeLe
        TT.db.chargeLe = time and time() or 0
        TT.rec = TT.db.current
        if TT.rec and type(TT.rec.steps) ~= "table" then
            TT.rec = nil
            TT.db.current = nil
        end
        -- les routes sauvegardées sont proposées dès le chargement de TaverneRoutes, sous un nom lisible
        pcall(TT.RenommerAnciennes, TT)
        TT:ReproposerTout()
        return
    end

    if event == "PLAYER_LOGIN" then
        -- erreurs Lua de la session précédente : un rappel, une fois
        if (TT.dressagesRetires or 0) > 0 then
            TT:Print(("%d étape(s) d'apprentissage du familier retirée(s) de tes routes de chasseur ; elles ne seront plus notées."):format(TT.dressagesRetires))
            TT.dressagesRetires = nil
        end
        if (TT.fondsMarques or 0) > 0 then
            TT:Print(("%d objectif(s) faits en fond repérés dans tes routes : TaverneRoutes les affichera « En fond »."):format(TT.fondsMarques))
            TT.fondsMarques = nil
        end
        if (TT.farmsAjoutes or 0) > 0 then
            TT:Print(("%d étape(s) d'expérience ajoutée(s) à tes routes, là où tu avais tué des monstres hors quête."):format(TT.farmsAjoutes))
            TT.farmsAjoutes = nil
        end
        local total, bilan = TT.BilanErreurs(TT.erreursDepuis and TT.db and TT.db.erreursJeu, TT.erreursDepuis)
        if total > 0 then
            TT:Print(("%d erreur(s) Lua relevée(s) depuis la dernière connexion : %s. /trace erreurs pour le détail."):format(total, bilan))
        end
        if TT.rec and #(TT.rec.steps or {}) > 0 then
            TT:Print(("Enregistrement en pause retrouvé (%d étapes) : /trace start pour reprendre, /trace stop pour l'enregistrer, /trace abandonner pour l'oublier."):format(#TT.rec.steps))
        end
        if TT.BuildMinimapButtons then TT:BuildMinimapButtons() end
        -- classe et race du personnage sont sûres ici : les routes sont reproposées, adaptées à sa classe
        TT:ReproposerTout()
        suivi.lieuFoyer = GetBindLocation and GetBindLocation() or nil
        journal = LireJournal()
        return
    end

    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        if event == "PLAYER_ENTERING_WORLD" then journal = LireJournal() end
        if C_Timer and C_Timer.After then C_Timer.After(1, function() pcall(ArriveeSaut) end) else pcall(ArriveeSaut) end
        return
    end

    if event == "MIRROR_TIMER_START" or event == "MIRROR_TIMER_STOP" then
        if arg1 == "BREATH" then TT.SouffleChange(event == "MIRROR_TIMER_START") end
        return
    end

    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        SortLance(arg1, tonumber(arg3))
        return
    end

    if event == "QUEST_LOG_UPDATE" or event == "UNIT_QUEST_LOG_CHANGED" then
        if event == "UNIT_QUEST_LOG_CHANGED" and arg1 ~= "player" then return end
        pcall(SuivreJournal)
        return
    end

    if not TT.recording or not TT.rec then
        -- hors enregistrement : noter la quête prise ou rendue, et le dire dans le bandeau
        if event == "QUEST_TURNED_IN" then
            pcall(NoterHors, "turnin", tonumber(arg1))
        elseif event == "QUEST_ACCEPTED" then
            pcall(NoterHors, "accept", QuestIdFrom(arg1, arg2) or (GetQuestID and GetQuestID()))
        end
        return
    end

    if event == "QUEST_ACCEPTED" then
        local qid = QuestIdFrom(arg1, arg2) or (GetQuestID and GetQuestID())
        if not qid or qid == 0 then return end
        suivi.retire[qid] = nil
        local name = QuestName(qid)
        if name then TT.rec.quests[qid] = name end
        local map, x, y = Position("npc")
        if not map then map, x, y = Position("player") end
        local action, pid, pnom
        if TT.ActionPnj then action, pid, pnom = TT.ActionPnj() end
        local texte
        if action == "parler" and pnom then texte = "Parler à " .. pnom .. " pour prendre la quête"
        elseif action == "cliquer" and pnom then texte = "Cliquer sur " .. pnom .. " pour prendre la quête"
        elseif action == "objet" then texte = "Utiliser " .. (pnom or "l'objet") .. " : il commence la quête" end
        if pid and action ~= "objet" and TT.LieuDe then
            local lm, lx, ly = TT:LieuDe(action == "cliquer" and "o" or "p", pid, map)
            if lm then map, x, y = lm, lx, ly end
        end
        addStep({ accept = { qid }, action = action, npc = action ~= "objet" and (pnom or NpcName()) or nil,
            npcid = action ~= "objet" and pid or nil, use = action == "objet" and pid or nil, text = texte,
            map = map, at = map and { x, y } or nil })
        if TT.Noter then TT:Noter("prendre", { q = qid, action = action, pnj = pid, pnjnom = pnom, nom = name }) end
        journal = LireJournal()

    elseif event == "QUEST_TURNED_IN" then
        local qid = tonumber(arg1)
        if not qid or qid == 0 then return end
        suivi.rendu[qid] = GetTime and GetTime() or 0
        local name = QuestName(qid)
        if name then TT.rec.quests[qid] = name end
        -- objectifs finis sans que le journal l'ait signalé (quête rendue dans la foulée) : « faire » d'abord
        local q = journal[qid]
        if q and q.total > 0 and suivi.progres[qid] and not (TT.rec.seen.complete and TT.rec.seen.complete[qid]) then NoterFaite(qid) end
        local map, x, y = Position("npc")
        if not map then map, x, y = Position("player") end
        local action, pid, pnom
        if TT.ActionPnj then action, pid, pnom = TT.ActionPnj() end
        if action == "objet" then action, pid, pnom = nil, nil, nil end
        local texte
        if action == "parler" and pnom then texte = "Parler à " .. pnom .. " pour rendre la quête"
        elseif action == "cliquer" and pnom then texte = "Cliquer sur " .. pnom .. " pour rendre la quête" end
        if pid and TT.LieuDe then
            local lm, lx, ly = TT:LieuDe(action == "cliquer" and "o" or "p", pid, map)
            if lm then map, x, y = lm, lx, ly end
        end
        addStep({ turnin = { qid }, action = action, npc = pnom or NpcName(), npcid = pid, text = texte,
            map = map, at = map and { x, y } or nil })
        if TT.Noter then TT:Noter("rendre", { q = qid, action = action, pnj = pid, pnjnom = pnom, nom = name, xp = tonumber(arg2), argent = tonumber(arg3) }) end
        suivi.progres[qid] = nil

    elseif event == "QUEST_REMOVED" then
        local qid = tonumber(arg1)
        if not qid or qid == 0 then return end
        -- le rendu arrive parfois juste après le retrait : on attend un instant avant de conclure à un abandon
        local function verifier()
            local r = suivi.rendu[qid]
            if r and (GetTime() - r) < 5 then return end
            if TT.recording and TT.rec then
                if TT.Noter then TT:Noter("abandon", { q = qid }) end
                OublierQuete(qid)
            end
        end
        if C_Timer and C_Timer.After then C_Timer.After(1, verifier) else verifier() end

    elseif event == "TRAINER_SHOW" then
        NoterMaitre()

    elseif event == "PLAYER_CONTROL_GAINED" then
        -- fin d'un vol : rien à noter, l'étape a été posée au départ
        suivi.vol = nil

    elseif event == "PLAYER_LEVEL_UP" then
        if TT.db.levels == false then return end
        local level = tonumber(arg1) or ((UnitLevel("player") or 0) + 1)
        if level > (TT.rec.maxLevel or 0) then TT.rec.maxLevel = level end
        addStep({ level = level, text = "Atteindre le niveau " .. level })
    end
end))
