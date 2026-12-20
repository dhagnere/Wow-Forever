-- TaverneRoutes - Guidage : transforme chaque étape en consignes claires
-- (quoi faire, sur qui, où, à qui rendre ensuite, ce qu'on peut finir sur le chemin)
local _, PK = ...
local L, LF = PK.L, PK.LF

local C_ACT, C_DONE, C_TODO, C_DIM, C_HOW, C_WAY =
    "|cffffd100", "|cff40ff40", "|cffffffff", "|cff9a9a9a", "|cffc8c8ff", "|cff7fd4ff"

local function join(list, sep)
    return table.concat(list, sep or ", ")
end

-- noms venant des données (monstres, objets, PNJ) : traduits à l'affichage
local function joinL(list)
    local out = {}
    for i, name in ipairs(list) do out[i] = L(name) end
    return table.concat(out, ", ")
end

-- « Tuer : Vermine kobold » / « Poussière d'or sur : Mineur kobold, Tunnelier kobold »
function PK:HowLines(q)
    local out = {}
    for _, h in ipairs(self.questHow and self.questHow[q] or {}) do
        local kind, item, names = h[1], h[2], h[3] or {}
        if kind == "kill" and #names > 0 then
            out[#out + 1] = LF("Tuer : %s", joinL(names))
        elseif kind == "loot" then
            out[#out + 1] = LF("%s sur : %s", item and L(item) or L("Objet"), joinL(names))
        elseif kind == "ground" then
            out[#out + 1] = LF("%s : à ramasser au sol (%s)", item and L(item) or L("Objet"), joinL(names))
        elseif kind == "use" and #names > 0 then
            out[#out + 1] = LF("Utiliser : %s", joinL(names))
        elseif kind == "item" and item then
            out[#out + 1] = LF("Récupérer : %s", L(item))
        elseif kind == "explore" then
            out[#out + 1] = L("Explorer l'endroit indiqué par la flèche")
        end
    end
    return out
end

local function shorten(text, n)
    if not text or #text <= n then return text end
    local cut = text:sub(1, n)
    cut = cut:gsub("[^%s]*$", "")
    return cut .. "…"
end

-- Prochaine étape où une de ces quêtes est rendue (pour annoncer « ensuite, rends à … »)
function PK:NextTurnIn(quests, fromIndex)
    local g = self.currentGuide
    if not g then return nil end
    local want = {}
    for _, q in ipairs(quests) do want[q] = true end
    for i = fromIndex + 1, #g.steps do
        local s = g.steps[i]
        if self:IsStepApplicable(s) then
            for _, q in ipairs(s.turnin or {}) do
                if want[q] then return s, i end
            end
        end
    end
end

---------------------------------------------------------------------------
-- Sur le chemin : quêtes en cours dont la zone est proche du trajet
---------------------------------------------------------------------------
local function worldOf(map, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local cont, pos = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x / 100, y / 100))
    if cont and pos then
        local wx, wy = pos:GetXY()
        return cont, wx, wy
    end
end

local function distToSegment(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local t = len2 > 0 and math.max(0, math.min(1, ((px - ax) * dx + (py - ay) * dy) / len2)) or 0
    local cx, cy = ax + t * dx, ay + t * dy
    return math.sqrt((px - cx) ^ 2 + (py - cy) ^ 2)
end

-- renvoie { { q = id, title = nom }, ... } (3 au plus)
function PK:OnTheWay(step)
    if not self.questArea then return {} end
    local cont, px, py = self:GetPlayerWorldPos()
    local target = self:GetTarget()
    if not cont or not target or target.cont ~= cont then return {} end
    local here = {}
    for _, q in ipairs(step.complete or {}) do here[q] = true end
    for _, q in ipairs(step.accept or {}) do here[q] = true end
    local found = {}
    for q, entry in pairs(self.questLog) do
        local area = self.questArea[q]
        if area and not entry.complete and not here[q] then
            local c, ax, ay = worldOf(area[1], area[2], area[3])
            if c == cont then
                local d
                if step.complete then
                    -- étape de combat : autres quêtes dans le même coin
                    d = math.sqrt((ax - target.wx) ^ 2 + (ay - target.wy) ^ 2)
                else
                    d = distToSegment(ax, ay, px, py, target.wx, target.wy)
                end
                if d < 220 then found[#found + 1] = { q = q, title = entry.title, d = d } end
            end
        end
    end
    table.sort(found, function(a, b) return a.d < b.d end)
    while #found > 3 do table.remove(found) end
    return found
end

---------------------------------------------------------------------------
-- Vue d'une étape, organisée pour la lecture :
--   action (grande ligne) / où / alertes / quêtes et objectifs / pied (ensuite, sur le chemin)
---------------------------------------------------------------------------
local ICON = {
    accept = "Interface\\GossipFrame\\AvailableQuestIcon",
    turnin = "Interface\\GossipFrame\\ActiveQuestIcon",
    fight = "Interface\\CURSOR\\Attack",
    hearth = "Interface\\Icons\\INV_Misc_Rune_01",
    death = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
    go = "Interface\\Icons\\Ability_Tracking",
    level = "Interface\\GossipFrame\\TrainerGossipIcon",
    map = "Interface\\Icons\\INV_Misc_Map_01",
    skull = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
    warn = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew",
    ok = "Interface\\RaidFrame\\ReadyCheck-Ready",
    todo = "Interface\\RaidFrame\\ReadyCheck-Waiting",
    group = "Interface\\GroupFrame\\UI-Group-LeaderIcon",
    note = "Interface\\Icons\\INV_Misc_Note_01",
    achat = "Interface\\Icons\\INV_Misc_Coin_01",
    teleport = "Interface\\Icons\\Spell_Arcane_TeleportMoonglade",
}
local function icon(name, size) return "|T" .. ICON[name] .. ":" .. (size or 14) .. "|t" end
PK.Icon = icon

-- « Vermine kobold tuée : 4/10 » -> « 4/10 Vermine kobold tuée » coloré selon l'avancement
local function formatObjective(text, done)
    local label, have, need = (text or ""):match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)$")
    if not label then return (done and C_DONE or C_TODO) .. text .. "|r" end
    have, need = tonumber(have), tonumber(need)
    local r = need > 0 and have / need or 1
    local col = done and C_DONE or (r >= 0.5 and "|cffffd100" or "|cffff8060")
    return string.format("%s%d/%d|r  %s%s|r", col, have, need, done and C_DONE or C_TODO, label)
end

-- Quêtes du journal prévues plus loin dont les cibles sont près des objectifs en cours (1.6.9) : à faire ensemble,
-- pour éviter un aller-retour. Rend une liste { q, cible } (deux au plus).
PK.DISTANCE_VOISINS = 12 -- en % de la carte
function PK:ObjectifsVoisins(step, index, pq)
    local S = self.Secteurs
    local g = self.currentGuide
    if not (type(S) == "table" and S.Candidats and g and g.steps and index) then return {} end
    local function liste(x) return type(x) == "table" and x or (x and { x } or {}) end
    local siens, ref = {}, {}
    for _, q in ipairs(liste(step.complete)) do siens[q] = true; ref[#ref + 1] = q end
    for _, q in ipairs(liste(step.turnin)) do siens[q] = true end
    if pq then siens[pq] = true; ref[#ref + 1] = pq end
    if #ref == 0 then return {} end
    local ok, mes = pcall(S.Candidats, ref)
    if not (ok and mes) then return {} end
    local out, vus = {}, {}
    for k = index + 1, math.min(#g.steps, index + 20) do
        local s = g.steps[k]
        for _, q in ipairs(liste(s.complete)) do
            if not siens[q] and not vus[q] and self:IsInLog(q) and not self:IsObjectivesDone(q) then
                vus[q] = true
                local ok2, eux = pcall(S.Candidats, { q })
                local meilleur, cible
                for _, a in ipairs(ok2 and eux or {}) do
                    for _, b in ipairs(mes) do
                        if a.map and a.map == b.map and a.x and b.x then
                            local d = math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
                            if not meilleur or d < meilleur then meilleur, cible = d, a.nom end
                        end
                    end
                end
                if meilleur and meilleur <= self.DISTANCE_VOISINS then
                    out[#out + 1] = { q = q, cible = cible and L(cible) }
                    if #out >= 2 then return out end
                end
            end
        end
    end
    return out
end

-- Étapes de fond (1.7.0) : un objectif que la route jouée a fait avancer pendant plusieurs autres étapes (TaverneTrace
-- 1.11.0, `fondDepuis` : heure de sa première avancée). Dès que l'étape en cours a été jouée après ce début, l'objectif
-- s'affiche « En fond » avec son décompte, la flèche restant sur l'étape en cours. Fonction pure : `steps`, rang de
-- l'étape en cours, `active(step, q, obj)` (quête dans le journal, objectif pas fini). Rend { { k, q, obj } }.
PK.FOND_PORTEE = 60 -- étapes regardées après l'étape en cours
PK.FOND_MAX = 3
function PK.EtapesDeFond(steps, index, active)
    if not (type(steps) == "table" and index) then return {} end
    -- heure de l'étape en cours, sinon de la précédente qui en a une (étape ajoutée par l'adaptation à la classe)
    local ref
    for i = math.min(index, #steps), 1, -1 do
        local t = steps[i] and steps[i].t
        if type(t) == "number" then ref = t break end
    end
    if not ref then return {} end
    local out, vus = {}, {}
    for k = index + 1, math.min(#steps, index + PK.FOND_PORTEE) do
        local s = steps[k]
        local q = type(s.complete) == "table" and s.complete[1] or s.complete
        if q and s.obj and type(s.fondDepuis) == "number" and s.fondDepuis <= ref
            and not (type(s.t) == "number" and s.t <= ref) then
            local cle = q .. ":" .. s.obj
            if not vus[cle] and (not active or active(s, q, s.obj, k)) then
                vus[cle] = true
                out[#out + 1] = { k = k, q = q, obj = s.obj }
                if #out >= PK.FOND_MAX then break end
            end
        end
    end
    return out
end

-- Expérience qui manque entre deux niveaux précis (table de Classic, comme TaverneTrace)
PK.XP_NIVEAU = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000,
    17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, 50800, 54500, 58600,
    62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500, 123200, 129100, 135100,
    141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800 }
function PK.XPManquante(de, a)
    if type(de) ~= "number" or type(a) ~= "number" or a <= de then return 0 end
    local total, n = 0, math.floor(de)
    local part = de - n
    while n < a do
        local max = PK.XP_NIVEAU[n]
        if not max then break end
        local fin = math.min(1, a - n)
        if fin > part then total = total + (fin - part) * max end
        n, part = n + 1, 0
    end
    return math.floor(total + 0.5)
end

-- Niveau prévu par la route à une étape : celui noté à l'étape, sinon à la précédente qui en a un
function PK.NiveauPrevu(steps, index)
    for i = math.min(index or 0, #(steps or {})), 1, -1 do
        local nv = steps[i] and steps[i].nv
        if type(nv) == "number" then return nv end
    end
    return nil
end

PK.RETARD_ALERTE = 0.6 -- niveau de retard sur la route
PK.AVANCE_ALERTE = 1.5 -- niveaux d'avance

-- Fonction pure : conseil d'après l'écart entre le joueur et la route. `suite` : { nom, niveau } du chapitre conseillé
-- quand le joueur a le niveau d'y passer. Rend le texte, ou nil.
function PK.TexteEcart(joueur, prevu, suite)
    if type(joueur) ~= "number" or type(prevu) ~= "number" then return nil end
    local e = joueur - prevu
    if e <= -PK.RETARD_ALERTE then
        return LF("Retard sur la route : niveau %s ici quand elle a été jouée, tu es %s. Tue ce qui croise ton chemin ; une quête difficile peut attendre.",
            PK.NiveauTexte(prevu), PK.NiveauTexte(joueur)), "warn"
    end
    if e >= PK.AVANCE_ALERTE then
        local t = LF("Avance sur la route : tu es %s, elle était à %s ici. Les quêtes grises sont facultatives.",
            PK.NiveauTexte(joueur), PK.NiveauTexte(prevu))
        if suite then t = t .. " " .. LF("Le chapitre « %s » commence au niveau %d : /tr chapitre pour y passer.", suite.nom, suite.niveau) end
        return t, "xp"
    end
end

-- Chapitre conseillé au joueur en avance : le dernier de la suite du guide qui commence à son niveau ou en dessous
function PK:ChapitreConseille()
    local g = self.currentGuide
    if not g then return nil end
    local lvl = UnitLevel and UnitLevel("player") or 1
    local choix, id, vus = nil, g.next, {}
    while id and self.guides[id] and not vus[id] do
        vus[id] = true
        local n = self.guides[id]
        if (n.minLevel or 99) > lvl then break end
        choix = n
        id = n.next
    end
    return choix
end

function PK:ConseilNiveau(step, index)
    local g = self.currentGuide
    if not (g and g.steps) or step.xp then return nil end
    local prevu = PK.NiveauPrevu(g.steps, index)
    if not prevu then return nil end
    local joueur = self:NiveauJoueur()
    local suite
    if joueur - prevu >= PK.AVANCE_ALERTE then
        local c = self:ChapitreConseille()
        if c then suite = { nom = L((c.chapitre and c.chapitre.nom) or c.name or c.id), niveau = c.minLevel or 1, id = c.id } end
    end
    return PK.TexteEcart(joueur, prevu, suite)
end

function PK:PasserAuChapitre()
    local c = self:ChapitreConseille()
    if not c then
        self:Print(L("Pas de chapitre suivant à ton niveau dans cette route."))
        return
    end
    self.char.manualGuide = true
    self:LoadGuide(c.id, "auto")
    self:Print(LF("Chapitre « %s » chargé.", L((c.chapitre and c.chapitre.nom) or c.name or c.id)))
end

function PK:EtapesDeFondJoueur(index)
    local g = self.currentGuide
    if not (g and g.steps) then return {} end
    return PK.EtapesDeFond(g.steps, index, function(s, q, obj, k)
        if self.char and self.char.skipped and self.char.skipped[k] then return false end
        if self.IsOwnStep and not self:IsOwnStep(s) then return false end
        return self:IsInLog(q) and not self:IsObjectiveDone(q, obj)
    end)
end

-- Quêtes à prendre plus loin dans la route dont le donneur est là, à côté du joueur (1.6.16, 08/12/2026 : « La créature
-- marine échouée » à Sombrivage 36, 71, prévue deux étapes plus loin, au retour du sud) : à prendre tout de suite, l'étape
-- prévue se passera d'elle-même. Rend { { q, npc, k } } (deux au plus).
PK.DISTANCE_PASSAGE = 3 -- en % de la carte
function PK:PrisesAuPassage(index)
    local g = self.currentGuide
    if not (g and g.steps and index and C_Map and C_Map.GetBestMapForUnit) then return {} end
    local map = C_Map.GetBestMapForUnit("player")
    local p = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not p then return {} end
    local px, py = p:GetXY()
    if not px or (px == 0 and py == 0) then return {} end
    px, py = px * 100, py * 100
    local W = self.worldQuests or {}
    local function pret(q)
        local e = W[q]
        if not e then return true end
        for _, r in ipairs(e[5] or {}) do if not self:IsTurnedIn(r) then return false end end
        local une = e[6] or {}
        if #une > 0 then
            local ok = false
            for _, r in ipairs(une) do if self:IsTurnedIn(r) then ok = true break end end
            if not ok then return false end
        end
        local lvl = UnitLevel and UnitLevel("player") or 1
        return (e[2] or 1) <= lvl
    end
    local out, vus = {}, {}
    for k = index + 1, math.min(#g.steps, index + 15) do
        local s = g.steps[k]
        if s.accept and s.at and (s.map or g.map) == map and (not self.IsOwnStep or self:IsOwnStep(s)) then
            if s._decor == nil and self.CorrigerDecor then pcall(self.CorrigerDecor, self, s) end
            local d = math.sqrt((s.at[1] - px) ^ 2 + (s.at[2] - py) ^ 2)
            if d <= self.DISTANCE_PASSAGE then
                for _, q in ipairs(type(s.accept) == "table" and s.accept or { s.accept }) do
                    if not vus[q] and not self:IsAccepted(q) and pret(q) then
                        vus[q] = true
                        out[#out + 1] = { q = q, npc = s.npc and L(s.npc), k = k }
                        if #out >= 2 then return out end
                    end
                end
            end
        end
    end
    return out
end

function PK:BuildStepView(step, index)
    -- chaînes (chat, tests) + données structurées (fenêtre) : alertItems, questItems
    local v = { alerts = {}, quests = {}, footer = {}, alertItems = {}, questItems = {}, upcoming = {} }
    -- quêtes prises ou rendues sur un objet du décor (Arrow.lua) : tout le guide, pour la ligne « Ensuite » aussi
    if self.CorrigerDecorGuide then pcall(self.CorrigerDecorGuide, self) end
    if step._decor == nil and self.CorrigerDecor then pcall(self.CorrigerDecor, self, step) end
    local npc = step.npc and L(step.npc)
    local function alert(text, kind, plain)
        v.alerts[#v.alerts + 1] = text
        v.alertItems[#v.alertItems + 1] = { kind = kind or "info", text = plain or text }
    end
    local function quest(text) v.quests[#v.quests + 1] = text end
    local function qitem(t) v.questItems[#v.questItems + 1] = t; return t end

    -- 1. action
    local n = 0
    local function act(kind, iconName, text)
        v.kind, v.icon, v.actionText = kind, ICON[iconName], text
        v.action = icon(iconName, 18) .. " " .. text
    end
    if step.deathskip then
        act("deathskip", "death", L("Meurs ici"))
    elseif step.bind then
        act("hearth", "hearth", npc and LF("Lier la pierre de foyer : %s", npc) or L("Lier la pierre de foyer"))
    elseif step.hearth then
        -- 1.6.19 : où elle ramène, dit dans l'action même (retour à l'auberge du joueur), pour ne jamais la
        -- confondre avec un vol, un bateau ou un zeppelin
        local lieu = (GetBindLocation and GetBindLocation())
            or (type(step.text) == "string" and step.text:match("^Pierre de foyer vers (.+)$"))
        act("hearth", "hearth", lieu and LF("Pierre de foyer : retour à l'auberge de %s", L(lieu)) or L("Utiliser la pierre de foyer"))
    elseif step.teleport then
        -- sort de classe (Téléportation : Reflet-de-Lune du druide, téléportations du mage) : réservé à la classe
        act("hearth", "teleport", LF("Lance « %s »", L(step.teleport)))
        local t = L("Sort de classe : ni vol, ni bateau, ni zeppelin. Lance-le où tu veux.")
        alert(icon("note", 14) .. " |cffe8c890" .. t .. "|r", "info", t)
    elseif step.turnin or step.accept then
        -- une ligne par quête, nommée comme dans l'onglet Quêtes (1.6.0) : « Rendre : Menace intérieure »,
        -- « Prendre : Kobolds… » ; le PNJ passe sur la ligne du lieu (v.npc)
        local function liste(x) return type(x) == "table" and x or (x and { x } or {}) end
        local rendre, prendre = liste(step.turnin), liste(step.accept)
        v.lignes = {}
        -- fait (1.6.3) : rendue, ou prise (ou déjà rendue) ; la carte affiche en rouge ce qui reste, en vert ce qui est fait
        local function rendue(q) return self.IsTurnedIn and self:IsTurnedIn(q) or false end
        local function prise(q) return rendue(q) or (self.IsAccepted and self:IsAccepted(q)) or false end
        for _, q in ipairs(rendre) do v.lignes[#v.lignes + 1] = { kind = "turnin", icon = ICON.turnin, text = LF("Rendre : %s", self:GetQuestName(q)), fait = rendue(q) } end
        for _, q in ipairs(prendre) do v.lignes[#v.lignes + 1] = { kind = "accept", icon = ICON.accept, text = LF("Prendre : %s", self:GetQuestName(q)), fait = prise(q) } end
        v.npc = npc
        v.fait = #v.lignes > 0
        for _, l in ipairs(v.lignes) do if not l.fait then v.fait = false end end
        local premier = #rendre > 0 and "turnin" or "accept"
        if #v.lignes == 0 then
            act(premier, premier, npc and LF("Parler à %s", npc) or L("Parler à ce PNJ"))
        else
            local textes = {}
            for _, l in ipairs(v.lignes) do textes[#textes + 1] = l.text end
            act(premier, premier, table.concat(textes, " · "))
            if #v.lignes == 1 then v.lignes = nil end
        end
        n = #prendre
    elseif step.block and step.dungeon then
        act("fight", "group", LF("Donjon : %s", self:DungeonName(step.dungeon)))
    elseif step.complete then
        -- le nom de la quête en titre (« Objectifs à faire » seulement si l'étape n'en cite aucune)
        local qs = type(step.complete) == "table" and step.complete or { step.complete }
        if #qs == 0 then
            act("fight", "fight", L("Objectifs à faire"))
        elseif #qs == 1 then
            act("fight", "fight", self:GetQuestName(qs[1]))
        elseif #qs == 2 then
            act("fight", "fight", self:GetQuestName(qs[1]) .. " · " .. self:GetQuestName(qs[2]))
        else
            act("fight", "fight", LF("%s (+%d)", self:GetQuestName(qs[1]), #qs - 1))
        end
        -- 1.6.4 : « faire » en orange tant que les objectifs ne sont pas finis, en vert ensuite
        if #qs > 0 then
            v.fait = true
            for _, q in ipairs(qs) do
                if step.obj and self.IsObjectiveDone then
                    if not self:IsObjectiveDone(q, step.obj) then v.fait = false end
                elseif not (self.IsObjectivesDone and self:IsObjectivesDone(q)) then v.fait = false end
            end
        end
    elseif step.achat == "hv" and self.LignesAchatHV then
        -- achat à l'hôtel des ventes (1.6.18) : une ligne par objet, orange tant qu'il en manque, vert ensuite
        v.lignes = {}
        for _, l in ipairs(self:LignesAchatHV(step)) do
            local t = LF("%d/%d %s", l.a, l.n, L(l.nom))
            if l.q then t = t .. " " .. LF("(pour « %s »)", self:GetQuestName(l.q)) end
            v.lignes[#v.lignes + 1] = { kind = "achat", icon = ICON.achat, text = t, fait = l.fait }
        end
        v.npc = npc
        v.fait = true
        for _, l in ipairs(v.lignes) do if not l.fait then v.fait = false end end
        act("achat", "achat", L("Hôtel des ventes (facultatif)"))
        local t = L("Facultatif : achète ce qui te sert, puis referme l'hôtel des ventes pour passer à la suite. Rien à acheter : passe l'étape.")
        alert(icon("note", 14) .. " |cffe8c890" .. t .. "|r", "info", t)
    elseif step.xp then
        -- étape d'expérience (TaverneTrace 1.11.0) : monstres tués ici, hors quête, quand la route a été jouée
        act("level", "level", LF("Monte au niveau %s ici", PK.NiveauTexte(step.xp)))
        local noms = step.farm and step.farm.noms
        if type(noms) == "table" and #noms > 0 then
            local l = {}
            for i, nom in ipairs(noms) do l[i] = L(nom) end
            v.cible = table.concat(l, ", ")
        end
    elseif step.level then
        act("level", "level", LF("Monter niveau %d", step.level))
    elseif step.at then
        act("go", "go", L("Aller à destination"))
    else
        act("go", "go", L("À faire"))
    end

    -- 2. où (une étape « faire » sans point prend le secteur de son objectif : PositionEtape d'Arrow.lua)
    local pmap, px, py, _, cible
    if self.PositionEtape then pmap, px, py, _, cible = self:PositionEtape(step) end
    v.cible = cible or v.cible -- objet ou créature visé (étape « faire », monstres d'une étape d'expérience), en rouge sur la ligne du lieu
    if not px and step.at then pmap, px, py = step.map or (self.currentGuide and self.currentGuide.map), step.at[1], step.at[2] end
    if px then
        local map = pmap
        local zone = (self.profMapNames and map and self.profMapNames[map] and L(self.profMapNames[map])) or ""
        local dist = self.GetTargetVector and self:GetTargetVector()
        v.where = string.format("%s %s%s%.0f, %.0f%s", icon("map", 13), zone, zone ~= "" and "  " or "",
            px, py, dist and string.format("  ·  %d m", math.floor(dist)) or "")
        v.whereZone, v.whereX, v.whereY, v.dist = zone, px, py, dist
    end
    v.note = step.text and L(step.text)
    if v.note and step.mapfix and PK.MapFixText then v.note = PK:MapFixText(step, v.note) end
    -- maître de classe : les sorts que tu vas apprendre
    if self.IsTrainerStep and self:IsTrainerStep(step) and (not step.class or step.class == select(2, UnitClass("player"))) then
        local t = self:TrainerSpellsText()
        if t then v.note = (v.note and (v.note .. "\n") or "") .. t end
    end
    if step.deathskip then
        local mins = self.ResSicknessMinutes and self:ResSicknessMinutes() or 0
        local cost = mins == 0 and L("pas de Mal de la résurrection à ton niveau")
            or LF("Mal de la résurrection %d min et -25 %% de durabilité : rends tes quêtes pendant ce temps", mins)
        v.note = LF("Raccourci : meurs (chute, monstres plus forts), libère ton esprit et ressuscite auprès du gardien des âmes. Tu réapparais à côté de la prochaine étape, environ %d m de trajet en moins (%s).", step.deathskip, cost)
    end

    -- 3. alertes
    if step.danger then
        local danger = L(step.danger)
        alert(icon("skull", 14) .. " |cffff4040" .. danger .. "|r", "danger", danger)
    end
    -- remarque écrite en jeu à cette étape par celui qui a joué la route (/trace note de TaverneTrace)
    if type(step.note) == "string" and step.note ~= "" and not (self.db and self.db.notesRoute == false) then
        local t = LF("Conseil de la route : %s", step.note)
        alert(icon("note", 14) .. " |cffe8c890" .. t .. "|r", "note", t)
    end
    -- achats propres à la classe : réserve basse à l'étape d'achat, ou marchand bientôt sur la route (Trainer.lua)
    if step.achat and self.ReserveAchat then
        local reste, seuil, nom = self:ReserveAchat(step)
        if reste and reste < seuil then
            local t = LF("Il te reste %d %s : achète-en ici.", reste, nom)
            alert(icon("warn", 14) .. " |cffffd100" .. t .. "|r", "warn", t)
        end
    elseif index and self.ProchainAchat then
        local i, s, reste, nom = self:ProchainAchat(index + 1, 25)
        if i then
            local t = s.npc and LF("Il te reste %d %s : %s est sur ta route (étape %d).", reste, nom, L(s.npc), i)
                or LF("Il te reste %d %s : le marchand est sur ta route (étape %d).", reste, nom, i)
            alert(icon("note", 14) .. " |cffe8c890" .. t .. "|r", "info", t)
        end
    end
    -- dernière étape d'un chapitre du guide de 1 à 60 : où mène la suite
    local g = self.currentGuide
    local suite
    if g and g.chapitre and g.next and index and g.steps then
        local derniere = true
        for k = index + 1, #g.steps do
            if self:IsStepApplicable(g.steps[k]) then derniere = false break end
        end
        suite = derniere and self.guides and self.guides[g.next]
        if suite then
            local t = LF("Chapitre suivant : %s", L((suite.chapitre and suite.chapitre.nom) or suite.name or g.next))
            alert(icon("ok", 14) .. " |cff66dd66" .. t .. "|r", "ok", t)
            -- autre région : pierre de foyer ou trajet (tram, zeppelin, bateau) jusqu'au chapitre suivant
            local v2 = self.ConseilVoyage and self:ConseilVoyage(suite, step)
            if v2 then alert(icon("map", 14) .. " |cffffd100" .. v2 .. "|r", "warn", v2) end
        end
    end
    -- étape d'un chapitre dans une autre région que celle où l'on se trouve (arrivée, retour après un foyer)
    if g and g.chapitre and not suite and step.map and self.ConseilVoyage then
        local v3 = self:ConseilVoyage({ chapitre = g.chapitre, name = g.name, id = g.id, steps = { step } }, nil)
        if v3 then alert(icon("map", 14) .. " |cffffd100" .. v3 .. "|r", "warn", v3) end
    end
    local pq, parea
    if self.PendingObjective then pq, parea = self:PendingObjective(step) end
    if pq then
        local t = LF("Objectifs de « %s » pas finis : fais-les d'abord (%.0f, %.0f), la flèche t'y emmène.",
            self:GetQuestName(pq), parea[2], parea[3])
        -- décompte de ce qui reste (« reste : 5 Viande de condor, 2 Œuf de busard »)
        local reste = {}
        for _, obj in ipairs(self:GetObjectives(pq) or {}) do
            local label, have, need = (obj.text or ""):match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
            if not obj.done and have and tonumber(need) > tonumber(have) then
                reste[#reste + 1] = string.format("%d %s", tonumber(need) - tonumber(have), label)
            elseif not obj.done and not have and obj.text then
                reste[#reste + 1] = obj.text
            end
        end
        if #reste > 0 then t = t .. " " .. LF("Reste : %s.", table.concat(reste, ", ")) end
        alert(icon("warn", 14) .. " |cffffd100" .. t .. "|r", "warn", t)
    end
    -- avance ou retard sur la route jouée (1.7.0) : niveau du joueur comparé à celui de l'enregistrement à cette étape
    if self.ConseilNiveau then
        local ok, t, genre = pcall(self.ConseilNiveau, self, step, index)
        if ok and t then alert(icon("level", 14) .. " |cff9fd0ff" .. t .. "|r", genre or "xp", t) end
    end
    -- quête grise pour le joueur : facultative (prise ou rendue, elle ne rapporte presque plus rien)
    if step.accept and not step.turnin and self.worldQuests then
        local gris = PK.NiveauGris(UnitLevel and UnitLevel("player") or 1)
        local noms = {}
        for _, q in ipairs(type(step.accept) == "table" and step.accept or { step.accept }) do
            local e = self.worldQuests[q]
            if e and e[1] and e[1] > 0 and e[1] <= gris and not self:IsAccepted(q) then noms[#noms + 1] = self:GetQuestName(q) end
        end
        if #noms > 0 then
            local t = LF("Grise pour toi : « %s ». Facultative : tu peux passer l'étape (>).", table.concat(noms, " », « "))
            alert(icon("note", 14) .. " |cffa0a0a0" .. t .. "|r", "info", t)
        end
    end
    -- objectifs faits en fond pendant cette partie de la route (1.7.0) : décompte, la flèche reste sur l'étape
    local enFond = {}
    if self.EtapesDeFondJoueur then
        local ok, liste = pcall(self.EtapesDeFondJoueur, self, index)
        for _, f in ipairs(ok and liste or {}) do
            enFond[f.q] = true
            local o = (self:GetObjectives(f.q) or {})[f.obj]
            local texte = o and o.text and o.text ~= "" and o.text or self:GetQuestName(f.q)
            local label, have, need = texte:match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
            local plain = label and string.format("%s/%s %s", have, need, label) or texte
            local t = LF("En fond : %s (« %s »), prévu à l'étape %d. Fais-le en même temps.", plain, self:GetQuestName(f.q), f.k)
            alert(icon("todo", 14) .. " |cffffa040" .. t .. "|r", "fond", t)
        end
    end
    -- quêtes déjà prises plus loin dans la route, dont les cibles sont à côté : à faire dans la foulée
    if (pq or step.complete) and self.ObjectifsVoisins then
        for _, vo in ipairs(self:ObjectifsVoisins(step, index, pq)) do
            if not enFond[vo.q] then
                local t = vo.cible and LF("Fais aussi « %s » au passage : ses cibles (%s) sont à côté des tiennes.", self:GetQuestName(vo.q), vo.cible)
                    or LF("Fais aussi « %s » au passage : ses cibles sont à côté des tiennes.", self:GetQuestName(vo.q))
                alert(icon("go", 14) .. " |cff80c0ff" .. t .. "|r", "info", t)
            end
        end
    end
    -- quête prévue plus loin, à prendre ici : son donneur est à côté du joueur
    if self.PrisesAuPassage then
        local actuelles = {}
        for _, q in ipairs(type(step.accept) == "table" and step.accept or {}) do actuelles[q] = true end
        local ok, liste = pcall(self.PrisesAuPassage, self, index)
        for _, ap in ipairs(ok and liste or {}) do
            if not actuelles[ap.q] then
                local t = ap.npc and LF("Au passage : « %s » se prend ici (%s), prévue à l'étape %d. Prends-la maintenant.", self:GetQuestName(ap.q), ap.npc, ap.k)
                    or LF("Au passage : « %s » se prend ici, prévue à l'étape %d. Prends-la maintenant.", self:GetQuestName(ap.q), ap.k)
                alert(icon("go", 14) .. " |cff80c0ff" .. t .. "|r", "info", t)
            end
        end
    end
    -- zone d'un objectif pas fini d'une quête que la route fait plus loin : à ramasser au passage (1.6.17)
    if self.ObjectifsAuPassage and self.Secteurs then
        local sauf = {}
        for _, champ in ipairs({ "accept", "complete", "turnin" }) do
            for _, q in ipairs(type(step[champ]) == "table" and step[champ] or {}) do sauf[#sauf + 1] = q end
        end
        for q in pairs(enFond) do sauf[#sauf + 1] = q end
        local ok, liste = pcall(self.ObjectifsAuPassage, self, index, sauf)
        for i, ap in ipairs(ok and liste or {}) do
            if i > 2 then break end
            local nom = self.Secteurs.Nom(ap.secteur)
            local t = nom and nom ~= "" and LF("Au passage : tu es dans une zone de %s pour « %s », prévue à l'étape %d. Profites-en.", nom, self:GetQuestName(ap.q), ap.k)
                or LF("Au passage : tu es dans une zone d'objectif de « %s », prévue à l'étape %d. Profites-en.", self:GetQuestName(ap.q), ap.k)
            alert(icon("go", 14) .. " |cff80c0ff" .. t .. "|r", "info", t)
        end
    end
    -- sorts en attente sans maître de ta classe sur ce continent : après un niveau pair (3 min), à la dernière étape d'un
    -- chapitre, à la première, et sur une pierre de foyer ou un voyage
    if self.ConseilMaitre and (suite or index == 1 or step.hearth or step.kind == "voyage"
        or (self.rappelMaitre and GetTime and GetTime() - self.rappelMaitre < 180)) then
        local ok, cm = pcall(self.ConseilMaitre, self)
        if ok and cm then alert(icon("warn", 14) .. " |cffffd100" .. cm .. "|r", "warn", cm) end
    end
    -- quête prise pour un donjon : rappeler qu'il faut un groupe (le joueur peut être seul avec l'option forcée)
    if step.dungeon and not step.block and (step.accept or step.complete) and not (self.currentGuide and self.currentGuide.kind == "dungeon")
        and (self.GroupSize and self:GroupSize() or 1) < 3 then
        alert(L("Quête de donjon, prévue en groupe : |cffffff00/tr donjon passer|r si tu ne le fais pas."), "group")
    end
    if step.block and step.dungeon and self.DungeonBlockLines then
        self:DungeonBlockLines(step, function(t, done, info)
            if done == false then alert(icon("warn", 14) .. " |cffffd100" .. t .. "|r", "warn", t)
            else alert(t, "group") end
        end)
    end
    local lvl = UnitLevel("player") or 1
    for _, q in ipairs(step.accept or {}) do
        local req = self.questReq and self.questReq[q]
        if req and req > lvl and not self:IsAccepted(q) then
            local t = LF("Niveau %d requis pour « %s » (tu es %d) : tue des monstres autour, ou > pour passer.",
                req, self:GetQuestName(q), lvl)
            alert(icon("warn", 14) .. " |cffff8040" .. t .. "|r", "warn", t)
        end
    end
    local mate = self.IsCompanionStep and self:IsCompanionStep(step)
    if mate then
        local t = LF("Pour %s (%s) : accompagne-le, ou > pour passer.",
            mate.name or "?", string.lower(L(self.CLASS_FR[mate.class] or mate.class or "")))
        alert(icon("group", 14) .. " |cff80c0ff" .. t .. "|r", "info", t)
    end
    if step.group then
        local t = LF("Quête de groupe (%d joueurs ou plus, dont un tank ou un soigneur)", step.group)
        alert(icon("group", 14) .. " |cffc080ff" .. t .. "|r", "group", t)
    end
    if step.hearth then
        -- 1.6.10 : la pierre du joueur, pas celle de qui a joué la route (lieu, trajet à faire en arrivant)
        local cf = self.ConseilFoyer and self:ConseilFoyer(step, index)
        if cf and cf.texte then v.note = cf.texte end
        local cd = self:GetHearthCooldown()
        if cf and cf.inutile then
            alert(icon("warn", 14) .. " |cffffd100" .. cf.conseil .. "|r", "warn", cf.conseil)
        elseif cd <= 0 then
            alert(icon("ok", 14) .. " " .. C_DONE .. L("Pierre de foyer prête") .. "|r", "ok", L("Pierre de foyer prête"))
            if cf and cf.conseil then alert(icon("map", 14) .. " |cffffd100" .. cf.conseil .. "|r", "warn", cf.conseil) end
        else
            local t = LF("Pierre de foyer dans %d min : fais la route à pied", math.ceil(cd / 60))
            -- sans attendre la pierre : le trajet depuis la région où l'on est jusqu'à l'étape suivante
            local vers = self.CarteSuivante and self:CarteSuivante(index)
            local trajet = vers and self.TrajetVers and self:TrajetVers(vers)
            if trajet then t = LF("Pierre de foyer dans %d min : sans attendre, %s.", math.ceil(cd / 60), trajet) end
            alert(icon("warn", 14) .. " |cffff4040" .. t .. "|r", "danger", t)
        end
    end

    if self.DeathSkipAdvice and not step.deathskip then
        local ds = self:DeathSkipAdvice()
        if ds then alert(icon("warn", 14) .. " |cffc8a8ff" .. ds .. "|r", "info", ds) end
    end

    -- 4. quêtes
    local function check(done) return icon(done and "ok" or "todo", 14) .. " " end
    -- chaque ligne dit son état en clair : à rendre / rendue, à prendre / prise, à faire / finie
    local function state(done, todoWord, doneWord)
        return done and ("|cff40ff40" .. LF("%s :", doneWord) .. "|r ") or ("|cffffd100" .. LF("%s :", todoWord) .. "|r ")
    end
    -- objectifs du journal d'une quête, avec leur décompte (« 3/8 Viande de condor »)
    local function remplirObjectifs(it, objs)
        it.objs = it.objs or {}
        local th, tn = 0, 0
        for _, obj in ipairs(objs) do
            local label, have, need = (obj.text or ""):match("^(.-)%s*:%s*(%d+)%s*/%s*(%d+)%s*$")
            it.objs[#it.objs + 1] = { text = label or obj.text, have = tonumber(have), need = tonumber(need), done = obj.done }
            if have then th, tn = th + math.min(tonumber(have), tonumber(need)), tn + tonumber(need) end
        end
        if tn > 0 then it.have, it.need = th, tn end
    end
    for _, q in ipairs(step.turnin or {}) do
        local done = self:IsTurnedIn(q)
        -- 1.6.8 : quête à rendre dont les objectifs ne sont pas finis : « À finir » et les objectifs avec leur décompte
        local afinir = not done and self:IsInLog(q) and not self:IsObjectivesDone(q)
        local objs = afinir and (self:GetObjectives(q) or {}) or {}
        local etat = done and L("Rendue") or (afinir and L("À finir") or L("À rendre"))
        quest(check(done) .. state(done, afinir and L("À finir") or L("À rendre"), L("Rendue")) .. (done and C_DIM or C_TODO) .. self:GetQuestName(q) .. "|r")
        local it = qitem({ q = q, done = done, state = etat, name = self:GetQuestName(q), kind = "turnin", subs = {} })
        if afinir then
            remplirObjectifs(it, objs)
            for _, obj in ipairs(objs) do quest("      " .. formatObjective(obj.text, obj.done)) end
            for _, how in ipairs(self.HowLines and self:HowLines(q) or {}) do
                quest("      |cff8f9ac8" .. how .. "|r")
                it.subs[#it.subs + 1] = how
            end
        end
    end
    for _, q in ipairs(step.accept or {}) do
        local done = self:IsAccepted(q)
        quest(check(done) .. state(done, L("À prendre"), L("Prise")) .. (done and C_DIM or C_TODO) .. self:GetQuestName(q) .. "|r")
        local it = qitem({ q = q, done = done, state = done and L("Prise") or L("À prendre"), name = self:GetQuestName(q), kind = "accept", subs = {} })
        local goal = self.questGoal and self.questGoal[q] and L(self.questGoal[q])
        if goal and not done and n <= 2 then
            quest("      " .. C_DIM .. shorten(goal, 80) .. "|r")
            it.subs[1] = shorten(goal, 110)
        end
    end
    for _, q in ipairs(step.complete or {}) do
        local done = self:IsObjectivesDone(q)
        local objs = (not done) and (self:GetObjectives(q) or {}) or {}
        local it = qitem({ q = q, done = done, state = done and L("Finie") or L("À faire"), name = self:GetQuestName(q), kind = "complete",
                           objs = {}, subs = {} })
        remplirObjectifs(it, objs)
        if #objs == 1 then
            -- un seul objectif : décompte sur la même ligne que la quête
            local have, need = (objs[1].text or ""):match("(%d+)%s*/%s*(%d+)%s*$")
            local count = have and string.format("%s%s/%s|r", (tonumber(have) / math.max(1, tonumber(need)) >= 0.5) and "|cffffd100" or "|cffff8060", have, need)
            quest(check(done) .. state(done, L("À faire"), L("Finie")) .. C_TODO .. self:GetQuestName(q) .. "|r   " .. (count or formatObjective(objs[1].text, objs[1].done)))
        else
            quest(check(done) .. state(done, L("À faire"), L("Finie")) .. (done and C_DIM or C_TODO) .. self:GetQuestName(q) .. "|r")
            for _, obj in ipairs(objs) do quest("      " .. formatObjective(obj.text, obj.done)) end
        end
        if not done then
            for _, how in ipairs(self:HowLines(q)) do
                quest("      |cff8f9ac8" .. how .. "|r")
                it.subs[#it.subs + 1] = how
            end
        end
    end
    if step.level then
        local ok = lvl >= step.level
        quest(check(ok) .. (ok and C_DONE or C_TODO) .. LF("Niveau %d", step.level) .. "|r" .. (ok and "" or (C_DIM .. LF("  (tu es %d)", lvl) .. "|r")))
        qitem({ done = ok, state = ok and L("Atteint") or LF("Tu es %d", lvl), name = LF("Niveau %d", step.level), kind = "level" })
    end
    if step.xp then
        local nv = self:NiveauJoueur()
        local ok = nv >= step.xp
        local etat = ok and L("Atteint") or LF("Tu es %s", PK.NiveauTexte(nv))
        local manque = PK.XPManquante and PK.XPManquante(nv, step.xp)
        if not ok and manque and manque > 0 then etat = etat .. " · " .. LF("encore %d points d'expérience", manque) end
        quest(check(ok) .. (ok and C_DONE or C_TODO) .. LF("Niveau %s", PK.NiveauTexte(step.xp)) .. "|r  " .. C_DIM .. etat .. "|r")
        qitem({ done = ok, state = etat, name = LF("Niveau %s", PK.NiveauTexte(step.xp)), kind = "level" })
    end
    if step.bind then
        local ok = self:IsBound(step)
        quest(check(ok) .. (ok and C_DONE or C_TODO) .. L("Pierre de foyer liée ici") .. "|r")
        qitem({ done = ok, state = ok and L("Liée") or L("À faire"), name = L("Pierre de foyer liée ici"), kind = "bind" })
    end

    -- 5. pied : course contre le fantôme (1.8.0), ensuite, sur le chemin
    if self.TexteChrono then
        local ok, t = pcall(self.TexteChrono, self)
        if ok and t then v.footer[#v.footer + 1] = t end
    end
    if step.complete then
        local nextStep = self:NextTurnIn(step.complete, index)
        if nextStep and nextStep.npc then v.footer[#v.footer + 1] = LF("Ensuite : rendre à %s", L(nextStep.npc)) end
    end
    local way = self:OnTheWay(step)
    if #way > 0 then
        local names = {}
        for _, w in ipairs(way) do names[#names + 1] = w.title or self:GetQuestName(w.q) end
        v.footer[#v.footer + 1] = step.complete and LF("Dans le coin : %s", table.concat(names, ", "))
            or LF("Sur le chemin : %s", table.concat(names, ", "))
    end
    return v
end

-- Version texte (une ligne par élément), pour le chat et les tests
function PK:DescribeStep(step, index)
    local v = self:BuildStepView(step, index)
    local out = { C_ACT .. v.action .. "|r" }
    if v.where then out[#out + 1] = C_WAY .. v.where .. "|r" end
    if v.note then out[#out + 1] = C_DIM .. v.note .. "|r" end
    for _, a in ipairs(v.alerts) do out[#out + 1] = a end
    for _, q in ipairs(v.quests) do out[#out + 1] = q end
    for _, f in ipairs(v.footer) do out[#out + 1] = C_DIM .. f .. "|r" end
    return out
end

-- Résumé d'une ligne pour l'aperçu des étapes suivantes
function PK:SummarizeStep(step)
    local parts = {}
    if step.deathskip then return L("Meurs ici (raccourci vers le cimetière)") end
    if step.bind then return step.npc and LF("Lier la pierre de foyer (%s)", L(step.npc)) or L("Lier la pierre de foyer") end
    if step.hearth then
        local lieu = type(step.text) == "string" and step.text:match("^Pierre de foyer vers (.+)$")
        return lieu and LF("Pierre de foyer (retour à %s)", L(lieu)) or L("Pierre de foyer")
    end
    if step.teleport then return LF("Lance « %s »", L(step.teleport)) end
    if step.turnin then
        local names = {}
        for _, q in ipairs(step.turnin) do names[#names + 1] = self:GetQuestName(q) end
        parts[#parts + 1] = step.npc and LF("Rendre %s à %s", join(names), L(step.npc)) or LF("Rendre %s", join(names))
    end
    if step.accept then
        local names = {}
        for _, q in ipairs(step.accept) do names[#names + 1] = self:GetQuestName(q) end
        if step.turnin then
            parts[#parts + 1] = LF("prendre %s", join(names))
        elseif step.npc then
            parts[#parts + 1] = LF("Prendre %s chez %s", join(names), L(step.npc))
        else
            parts[#parts + 1] = LF("Prendre %s", join(names))
        end
    end
    if step.complete then
        local names = {}
        for _, q in ipairs(step.complete) do names[#names + 1] = self:GetQuestName(q) end
        parts[#parts + 1] = LF("Faire %s", join(names))
    end
    if step.level then parts[#parts + 1] = LF("Niveau %d", step.level) end
    if step.xp then parts[#parts + 1] = LF("Monter au niveau %s ici", PK.NiveauTexte(step.xp)) end
    if #parts == 0 then
        local t = step.text and L(step.text)
        if t and step.mapfix and PK.MapFixText then t = PK:MapFixText(step, t) end
        return t or L("Aller à destination")
    end
    return table.concat(parts, ", ")
end

-- Icône et couleur d'une étape (aperçu « Ensuite »)
function PK:StepIcon(step)
    if step.bind or step.hearth then return ICON.hearth end
    if step.teleport then return ICON.teleport end
    if step.turnin then return ICON.turnin end
    if step.accept then return ICON.accept end
    if step.complete then return ICON.fight end
    if step.level or step.xp then return ICON.level end
    return ICON.go
end
PK.ICONS = ICON
