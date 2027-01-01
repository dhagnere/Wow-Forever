--[[----------------------------------------------------------------------------
    TaverneMacros 3.0.0 (26/12/2026) : le carnet ; 3.1.0 (01/01/2027) : page Rotation (Rotations.lua). Il s'ouvre à la page de la classe et de la race du personnage.

      /tm                    ouvre ou ferme le carnet
      /tm macros, talents, combat, rotation, lieux, adversaires, sorts, equipement, race      ouvre à cette page
      /tm choix              l'ancienne fenêtre à cases à cocher
      /tm bouton             montre ou cache le bouton de la minicarte

    Macros : un bouton crée tout ce qui est prêt et le range dans les cases vides des barres affichées ; les suivantes
    s'y posent au fil des niveaux, si la case est cochée. Aucun sort, aucune macro du joueur n'est déplacé. Une macro
    enlevée d'une barre à la main n'y revient pas d'office. L'icône d'une macro créée se glisse aussi à la main. Les textes viennent toujours de Macros.lua, Mage.lua, Paladin.lua, etc.
    Talents : l'arbre du personnage comparé au modèle. Les points ne sont placés qu'au clic, hors combat, par les
    fonctions du jeu (C_Traits). Rien n'est placé tout seul.
    Contenu des pages : CarnetData.lua. Images : site de la Taverne Éternelle, © Blizzard Entertainment.
------------------------------------------------------------------------------]]
local ADDON, ns = ...
local TM = _G.TaverneMacros
if not (TM and ns.CARNET) then return end

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local QUESTION = 134400
local CINZEL, CORPS = MEDIA .. "Cinzel-Bold.ttf", STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local LARGEUR, HAUTEUR, BANNIERE, MENU, PIED = 920, 660, 150, 168, 28
local W = 700 -- largeur utile d'une page

local C = {
    fond = { 0.169, 0.114, 0.078 }, nuit = { 0.125, 0.082, 0.055 }, surface = { 0.212, 0.149, 0.102 }, vif = { 0.29, 0.196, 0.118 },
    lumiere = { 0.878, 0.635, 0.231 }, clair = { 0.925, 0.722, 0.353 }, parchemin = { 0.953, 0.902, 0.784 }, doux = { 0.78, 0.70, 0.57 },
    bord = { 0.353, 0.255, 0.192 }, bordVif = { 0.604, 0.416, 0.133 }, vert = { 0.60, 0.80, 0.44 }, rouge = { 0.90, 0.42, 0.33 }, encre = { 0.169, 0.110, 0.055 },
}
local NOMS_CLASSES = {
    WARRIOR = { "du guerrier", "de la guerrière", "guerrier" }, PALADIN = { "du paladin", "de la paladine", "paladin" },
    HUNTER = { "du chasseur", "de la chasseresse", "chasseur" }, ROGUE = { "du voleur", "de la voleuse", "voleur" },
    PRIEST = { "du prêtre", "de la prêtresse", "pretre" }, SHAMAN = { "du chaman", "de la chamane", "chaman" },
    MAGE = { "du mage", "de la mage", "mage" }, WARLOCK = { "du démoniste", "de la démoniste", "demoniste" },
    DRUID = { "du druide", "de la druidesse", "druide" },
}
local IMAGES_RACES = { Human = "humain", Dwarf = "nain", NightElf = "elfe-de-la-nuit", Gnome = "gnome", Orc = "orc", Scourge = "mort-vivant",
    Tauren = "tauren", Troll = "troll", Skyborne = "skyborne" }

-- ---------------------------------------------------------------------------
-- Personnage et réglages
-- ---------------------------------------------------------------------------
local function LaClasse() return select(2, UnitClass("player")) or "" end
local function LaRace() return select(2, UnitRace("player")) or "" end
local function Niveau() return UnitLevel("player") or 1 end
local function EnCombat() return InCombatLockdown and InCombatLockdown() and true or false end

local function DB()
    if type(TaverneMacrosDB) ~= "table" then TaverneMacrosDB = {} end
    local db = TaverneMacrosDB
    db.creees = db.creees or {}
    db.carnet = db.carnet or {}
    db.carnet.coches = db.carnet.coches or {}
    db.carnet.objectifs = db.carnet.objectifs or {}
    return db, db.carnet
end

local Fen -- la fenêtre
local Rafraichir
local function Dire(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe0a23bCarnet|r : " .. tostring(msg))
    if Fen then Fen.message:SetText(tostring(msg)) end
end

local function Carnet() return ns.CARNET[LaClasse()] end

--- Le mode affiché : celui que le joueur a choisi, sinon la montée avant le niveau 60, le PvE ensuite.
local function Mode()
    local c = Carnet()
    local _, r = DB()
    for _, m in ipairs(c.modes) do if m.cle == r.mode then return m end end
    local defaut = LaClasse() == "MAGE" and Niveau() < 60 and "aoe" or (Niveau() >= 60 and "pve") or nil
    for _, m in ipairs(c.modes) do if m.cle == defaut then return m end end
    return c.modes[1]
end

-- ---------------------------------------------------------------------------
-- Sorts
-- ---------------------------------------------------------------------------
local function ConnuId(id)
    return (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) or false
end
local function Connu(cle)
    local s = ns.SORTS[cle]
    if not s then return false end
    if ConnuId(s[1]) then return true end
    local nom = TM.Corps("{" .. cle .. "}")
    if GetSpellInfo then return GetSpellInfo(nom) ~= nil end
    return C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(nom) ~= nil or false
end
local function Texture(id)
    local t = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
    if not t and GetSpellTexture then t = GetSpellTexture(id) end
    return t or QUESTION
end
local function NomSort(id, secours)
    local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
    if (not n or n == "") and GetSpellInfo then n = GetSpellInfo(id) end
    return n and n ~= "" and n or secours
end

--- Les sorts du maître pour ce personnage : à apprendre maintenant, à venir, et combien sont déjà sus.
local function SortsDuMaitre()
    local race = select(3, UnitRace("player"))
    local bit = type(race) == "number" and race >= 1 and race <= 30 and 2 ^ (race - 1) or nil
    local lignes, rangSu = {}, {}
    for _, s in ipairs(ns.CARNET_SORTS[LaClasse()] or {}) do
        local pour = s[4] == 0 or not bit or math.floor(s[4] / bit) % 2 == 1
        if pour and (s[5] == 0 or ConnuId(s[5])) then
            local nom = NomSort(s[3], s[6])
            if nom then
                local su = ConnuId(s[3])
                if su then rangSu[nom] = math.max(rangSu[nom] or 0, s[2]) end
                lignes[#lignes + 1] = { niveau = s[1], rang = s[2], id = s[3], nom = nom, su = su }
            end
        end
    end
    local maintenant, apres, sus, niveau = {}, {}, 0, Niveau()
    for _, l in ipairs(lignes) do
        -- un rang supérieur remplace les précédents
        if l.su or (rangSu[l.nom] and l.rang > 0 and rangSu[l.nom] >= l.rang) then sus = sus + 1
        elseif l.niveau <= niveau then maintenant[#maintenant + 1] = l
        else apres[#apres + 1] = l end
    end
    return maintenant, apres, sus, #lignes
end

-- ---------------------------------------------------------------------------
-- Macros
-- ---------------------------------------------------------------------------
local function Index(nom)
    local i = GetMacroIndexByName(nom)
    return i and i > 0 and i or nil
end
local function Libres(perso)
    local general, n = GetNumMacros()
    if perso then return (MAX_CHARACTER_MACROS or 18) - (n or 0) end
    return (MAX_ACCOUNT_MACROS or 120) - (general or 0)
end

--- Macro générale : prête si l'un de ses sorts est connu, ou si elle n'en cite aucun.
local function PreteGenerale(m)
    if m.construire or not m.modele then return true end
    local cite = false
    for cle in m.modele:gmatch("{([^}]+)}") do
        cite = true
        if Connu(cle) then return true end
    end
    return not cite
end

--- Les listes de macros à montrer pour le mode : { titre, texte, macros, perso, prete, jeu }
local function Listes(mode)
    local out = {}
    local module = (ns.JEUX_CLASSE or {})[LaClasse()]
    local dansModule = {}
    if module then
        for _, j in pairs(module.jeux) do for _, m in ipairs(j.macros) do dansModule[m] = true end end
        for _, cle in ipairs(module.pour and module.pour(mode) or { mode.jeu, "communes" }) do
            local j = module.jeux[cle]
            if j then
                out[#out + 1] = { titre = cle == "communes" and "Communes à tous les modes" or mode.titre or j.titre, jeu = cle,
                    texte = cle == "communes" and "Dans l'onglet général : elles restent en place quand vous changez de spécialisation." or mode.intro,
                    macros = j.macros, perso = j.perso ~= false, prete = module.prete, filtre = module.filtre }
            end
        end
    end
    local _, toutes = TM.Classe()
    local classe, utiles = {}, {}
    for _, m in ipairs(toutes or {}) do
        if not dansModule[m] then
            if not m.genre then classe[#classe + 1] = m
            elseif m.genre == "raciale" then
                if not (module and module.jeux.communes) then classe[#classe + 1] = m end
            else utiles[#utiles + 1] = m end
        end
    end
    if not (module and module.jeux.communes) and #classe > 0 then
        out[#out + 1] = { titre = "Les macros de la classe", texte = "Dans l'onglet du personnage, qui n'en tient que 18. Le bouton du haut crée celles de base, à mesure que vous apprenez leurs sorts.",
            macros = classe, perso = true, prete = PreteGenerale, generale = true }
    end
    out[#out + 1] = { titre = "Pratiques, au choix", texte = "Dans l'onglet du personnage. À prendre s'il vous reste des cases.",
        macros = utiles, perso = true, prete = PreteGenerale, generale = true }
    return out
end

--- creee, vous (une macro du joueur porte ce nom), prete, ou attente (avec la raison)
local function Etat(m, l)
    if Index(m.nom) then
        if DB().creees[m.nom] or l.perso == false then return "creee" end
        return "vous"
    end
    local ok, manque = l.prete(m)
    if ok then return "prete" end
    local info = Carnet().macros[m.nom]
    if manque and manque ~= "" then return "attente", "Il manque " .. manque end
    if info and info[3] > Niveau() then return "attente", "Niveau " .. info[3] end
    return "attente", "Sort à apprendre"
end

local function Creer(m, l)
    if EnCombat() then Dire("impossible en combat, réessayez juste après.") return end
    if Index(m.nom) then return end
    if Libres(l.perso) <= 0 then
        Dire(l.perso and "vos 18 cases de personnage sont prises. Retirez une macro, puis recommencez." or "l'onglet général est plein.")
        return
    end
    if CreateMacro(m.nom, QUESTION, TM.CorpsDe(m), l.perso and true or false) then
        DB().creees[m.nom] = true
        if l.perso then TM.Choisir(m, true) end
        Dire(("« %s » est créée. « Poser » la range sur une barre, ou glissez son icône."):format(m.nom))
    else
        Dire(("le jeu a refusé de créer « %s »."):format(m.nom))
    end
    Rafraichir()
end

local function Supprimer(m, l, muet)
    if EnCombat() then Dire("impossible en combat, réessayez juste après.") return false end
    local index = DB().creees[m.nom] and Index(m.nom)
    if not index then return false end
    DeleteMacro(index)
    -- le nom reste noté pour les macros suivies par un module : il ne la recrée pas d'office
    if l.generale then DB().creees[m.nom] = nil end
    if l.perso then TM.Choisir(m, false) end
    if not muet then Dire(("« %s » est retirée."):format(m.nom)) Rafraichir() end
    return true
end

--- Classes sans module : les macros de base dont un sort est appris (une macro retirée à la main n'y revient pas).
local function CreerGenerales(mode)
    local n = 0
    for _, l in ipairs(Listes(mode)) do
        if l.generale and not l.titre:find("^Pratiques") then
            for _, m in ipairs(l.macros) do
                if TM.Choisie(m) and not Index(m.nom) and not DB().creees[m.nom] and l.prete(m) and Libres(true) > 0
                    and CreateMacro(m.nom, QUESTION, TM.CorpsDe(m), true) then
                    DB().creees[m.nom] = true
                    n = n + 1
                end
            end
        end
    end
    return n
end

--- Tout créer : la commande du module de la classe, sinon les macros de base.
local function CreerTout()
    if EnCombat() then Dire("impossible en combat, réessayez juste après.") return end
    local mode = Mode()
    local avant = {}
    for _, l in ipairs(Listes(mode)) do for _, m in ipairs(l.macros) do if Index(m.nom) then avant[m.nom] = true end end end
    if mode.cmd then for cmd in mode.cmd:gmatch("[^|]+") do SlashCmdList.TAVERNEMACROS(cmd) end else
        -- macros de base effacées à la main puis redemandées : le nom noté ne doit pas les retenir
        for _, l in ipairs(Listes(mode)) do if l.generale then for _, m in ipairs(l.macros) do if not Index(m.nom) then DB().creees[m.nom] = nil end end end end
        CreerGenerales(mode)
        DB().carnet.creer = true
    end
    local n = 0
    for _, l in ipairs(Listes(mode)) do for _, m in ipairs(l.macros) do if not avant[m.nom] and Index(m.nom) then n = n + 1 avant[m.nom] = true end end end
    if Fen then
        Fen.message:SetText(n == 0 and "Aucune macro de plus à créer pour l'instant." or n == 1 and "Une macro créée." or n .. " macros créées.")
    end
    Rafraichir()
end

local function RetirerListe(l)
    if EnCombat() then Dire("impossible en combat, réessayez juste après.") return end
    local n = 0
    for _, m in ipairs(l.macros) do if Supprimer(m, l, true) then n = n + 1 end end
    -- le module ne doit pas les recréer au prochain sort appris
    if l.generale then DB().carnet.creer = nil end
    local module = ns.JEUX_CLASSE and ns.JEUX_CLASSE[LaClasse()]
    if module and module.oublier and l.jeu then module.oublier(l.jeu) end
    for _, m in ipairs(l.macros) do DB().creees[m.nom] = nil end
    Dire(n == 0 and "aucune macro à retirer ici." or n == 1 and "une macro retirée." or n .. " macros retirées.")
    Rafraichir()
end

local function Prendre(m)
    local i = Index(m.nom)
    if not i then return end
    if EnCombat() then Dire("les barres sont verrouillées en combat.") return end
    PickupMacro(i)
end

local function IconeMacro(m)
    local cle = m.modele and m.modele:match("^#showtooltip {([^}]+)}") or m.sorts and m.sorts[1] or type(m.sort) == "string" and m.sort
        or m.modele and m.modele:match("{([^}]+)}")
    if type(m.sort) == "function" then cle = m.sort() or cle end
    local s = cle and ns.SORTS[cle]
    if s then return Texture(s[1]) end
    local corps = TM.CorpsDe(m)
    local objet = tonumber(corps:match("item:(%d+)") or "")
    if objet then
        local t = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(objet) or GetItemIcon and GetItemIcon(objet)
        if t then return t end
    end
    return QUESTION
end

--- Une macro commune créée à l'unité suit elle aussi les sorts et les sacs.
local function MettreAJour()
    if EnCombat() then return end
    for _, j in pairs(((ns.JEUX_CLASSE or {})[LaClasse()] or { jeux = {} }).jeux) do
        for _, m in ipairs(j.macros) do
            local i = m.construire and DB().creees[m.nom] and Index(m.nom)
            if i then
                local ok, corps = pcall(TM.CorpsDe, m)
                if ok and corps ~= select(3, GetMacroInfo(i)) and ns.JEUX_CLASSE[LaClasse()].prete(m) then EditMacro(i, m.nom, QUESTION, corps) end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Barres d'action : les macros créées vont dans les cases vides, et là seulement
-- ---------------------------------------------------------------------------
-- barres du jeu, dans l'ordre où elles se remplissent : cadre à voir à l'écran, première case
local BARRES = { { nil, 1 }, { "MultiBarBottomLeft", 61 }, { "MultiBarBottomRight", 49 }, { "MultiBarRight", 25 }, { "MultiBarLeft", 37 },
    { "MultiBar5", 145 }, { "MultiBar6", 157 }, { "MultiBar7", 169 } }
-- la barre principale change avec la posture ou le camouflage : la macro est posée sur chacune
local POSTURES = { WARRIOR = { 73, 85, 97 }, ROGUE = { 73 } }

local function NomDansCase(case)
    local genre, id = GetActionInfo(case)
    if genre ~= "macro" then return nil end
    local nom = GetActionText and GetActionText(case)
    if nom and nom ~= "" then return nom end
    return type(id) == "number" and id > 0 and GetMacroInfo(id) or nil
end
local function Vide(case) return GetActionInfo(case) == nil end

--- Les cases à remplir en priorité : { case, cases jumelles des postures } ; et les macros déjà posées, par nom.
local function Cases()
    local vides, posees = {}, {}
    for _, b in ipairs(BARRES) do
        local cadre = b[1] and _G[b[1]]
        if not b[1] or (cadre and cadre.IsShown and cadre:IsShown()) then
            for i = 0, 11 do
                local case, jumelles = b[2] + i, {}
                if not b[1] then for _, d in ipairs(POSTURES[LaClasse()] or {}) do jumelles[#jumelles + 1] = d + i end end
                local libre = Vide(case)
                local nom = NomDansCase(case)
                if nom then posees[nom] = true end
                for _, j in ipairs(jumelles) do
                    if not Vide(j) then libre = false end
                    nom = NomDansCase(j)
                    if nom then posees[nom] = true end
                end
                if libre then vides[#vides + 1] = { case, jumelles } end
            end
        end
    end
    return vides, posees
end

--- Les macros du mode à poser : créées, pas encore sur une barre visible, les plus utiles d'abord.
local function APoser(mode, posees, seulementNouvelles)
    local _, r = DB()
    local out, vu = {}, {}
    for _, l in ipairs(Listes(mode)) do
        if not l.titre:find("^Pratiques") then
            for _, m in ipairs(l.macros) do
                if not vu[m.nom] and (l.prete(m)) and not posees[m.nom] and DB().creees[m.nom] and Index(m.nom) and not (seulementNouvelles and r.posees and r.posees[m.nom]) then
                    vu[m.nom] = true
                    out[#out + 1] = m
                end
            end
        end
    end
    return out
end

local function PoserUne(m, place)
    local _, r = DB()
    r.posees, r.cases = r.posees or {}, r.cases or {}
    local cases = { place[1] }
    for _, j in ipairs(place[2]) do cases[#cases + 1] = j end
    for _, case in ipairs(cases) do
        ClearCursor()
        PickupMacro(Index(m.nom))
        PlaceAction(case)
        ClearCursor()
        r.cases[case] = m.nom
    end
    r.posees[m.nom] = true
end

local function Poser(muet, une)
    if EnCombat() then if not muet then Dire("les barres sont verrouillées en combat.") end return 0 end
    local vides, posees = Cases()
    local liste = une and { une } or APoser(Mode(), posees, muet)
    local n = 0
    for _, m in ipairs(liste) do
        if not vides[n + 1] then break end
        n = n + 1
        PoserUne(m, vides[n])
    end
    local reste = #liste - n
    if n > 0 or not muet then
        local t = n == 0 and (#liste == 0 and "tout est déjà sur vos barres." or "vos barres affichées sont pleines.") or n == 1 and ("« %s » est sur votre barre."):format(liste[1].nom) or n > 1 and n .. " macros posées sur vos barres." or ""
        if reste > 0 and not muet then
            t = t .. (" Il manque %d case%s vide%s : affichez une barre de plus dans les options du jeu, ou libérez-en."):format(reste, reste > 1 and "s" or "", reste > 1 and "s" or "")
        end
        if t ~= "" then Dire(t) end
    end
    return n
end

--- Vide les cases remplies par le carnet, si elles contiennent toujours la même macro.
local function RetirerDesBarres()
    if EnCombat() then Dire("les barres sont verrouillées en combat.") return end
    local _, r = DB()
    local noms, n = {}, 0
    for case, nom in pairs(r.cases or {}) do
        if NomDansCase(case) == nom then
            ClearCursor()
            PickupAction(case)
            ClearCursor()
            if not noms[nom] then noms[nom] = true n = n + 1 end
        end
    end
    r.cases, r.posees, r.suivre = nil, nil, nil
    Dire(n == 0 and "le carnet n'a rien à retirer de vos barres." or n == 1 and "une macro retirée de vos barres. Elle existe toujours." or n .. " macros retirées de vos barres. Elles existent toujours.")
    Rafraichir()
end

--- Le bouton principal : créer ce qui est prêt, puis poser. Les macros des niveaux suivants se poseront aussi.
local function CreerEtPoser()
    if EnCombat() then Dire("impossible en combat, réessayez juste après.") return end
    local _, r = DB()
    CreerTout()
    r.suivre = true
    Poser(false)
    Rafraichir()
end

-- ---------------------------------------------------------------------------
-- Talents (C_Traits)
-- ---------------------------------------------------------------------------
local function Config()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetNodeInfo) then return nil end
    local ok, cfg = pcall(C_ClassTalents.GetActiveConfigID)
    return ok and cfg or nil
end

local function Talent(id)
    for i, a in ipairs(Carnet().arbres) do
        for _, t in ipairs(a.t) do if t[1] == id then return t, i end end
    end
end

--- Rangs réels, points par arbre, points libres ; nil si le jeu ne répond pas encore.
local function Talents()
    local cfg = Config()
    if not cfg then return nil end
    local e = { cfg = cfg, rangs = {}, arbre = { 0, 0, 0 }, total = 0, libres = 0 }
    local vu = false
    for i, a in ipairs(Carnet().arbres) do
        for _, t in ipairs(a.t) do
            local ok, info = pcall(C_Traits.GetNodeInfo, cfg, t[1])
            if ok and info and info.ID and info.ID ~= 0 then
                vu = true
                local r = info.currentRank or info.activeRank or info.ranksPurchased or 0
                e.rangs[t[1]] = r
                e.arbre[i], e.total = e.arbre[i] + r, e.total + r
            end
        end
    end
    if not vu then return nil end
    local ok, l = pcall(C_Traits.GetTreeCurrencyInfo, cfg, Carnet().arbres[1].arbre, false)
    if ok and type(l) == "table" and l[1] and l[1].quantity then e.libres = l[1].quantity
    else e.libres = math.max(0, Niveau() - 9 - e.total) end
    return e
end

--- Ce qui reste à placer, dans l'ordre du modèle ; les rangs prévus ; les talents pris en dehors.
local function Plan(mode, e)
    local p = { suite = {}, prevus = {}, dehors = {} }
    for k, id in ipairs(mode.ordre) do
        p.prevus[id] = (p.prevus[id] or 0) + 1
        if (e and e.rangs[id] or 0) < p.prevus[id] then p.suite[#p.suite + 1] = { id = id, rang = p.prevus[id], niveau = 9 + k } end
    end
    for id, r in pairs(e and e.rangs or {}) do if r > (p.prevus[id] or 0) then p.dehors[#p.dehors + 1] = id end end
    return p
end

--- La suite regroupée : { id, nombre, rang atteint, premier niveau, dernier niveau }
local function Grouper(suite)
    local out = {}
    for _, s in ipairs(suite) do
        local d = out[#out]
        if d and d.id == s.id then d.n, d.rang, d.fin = d.n + 1, s.rang, s.niveau
        else out[#out + 1] = { id = s.id, n = 1, rang = s.rang, debut = s.niveau, fin = s.niveau } end
    end
    return out
end

local function VerifierPlacement(attendu, essai)
    local e = Talents()
    local prepares = e and C_Traits.ConfigHasStagedChanges and select(2, pcall(C_Traits.ConfigHasStagedChanges, e.cfg)) == true
    if prepares and essai == 1 then C_Timer.After(6, function() VerifierPlacement(attendu, 2) end) return end
    if prepares or not e or e.total < attendu then
        Dire("le jeu n'a pas validé les points. Ouvrez la fenêtre des talents : s'ils y sont en attente, validez-les là.")
    else
        Dire(e.libres > 0 and ("points placés. Il en reste %d."):format(e.libres) or "points placés.")
    end
    Rafraichir()
end

local function Placer(combien)
    if EnCombat() then Dire("les talents ne se placent pas en combat.") return end
    local e = Talents()
    if not e then Dire("le jeu n'a pas encore chargé vos talents, réessayez dans un instant.") return end
    if e.libres <= 0 then Dire("aucun point à placer.") return end
    local plan = Plan(Mode(), e)
    local n, bloque = 0, nil
    for k = 1, math.min(combien, e.libres, #plan.suite) do
        local ok, res = pcall(C_Traits.PurchaseRank, e.cfg, plan.suite[k].id)
        if not ok or res == false then bloque = plan.suite[k].id break end
        n = n + 1
    end
    if n > 0 then
        local ok, res = pcall(C_Traits.CommitConfig, e.cfg)
        if (not ok or res == false) and C_ClassTalents.CommitConfig then pcall(C_ClassTalents.CommitConfig) end
        C_Timer.After(1.5, function() VerifierPlacement(e.total + n, 1) end)
    end
    if bloque then
        Dire(("le jeu refuse « %s » : des points pris hors du modèle décalent sans doute un palier."):format(Talent(bloque)[6]))
    elseif n == 0 then Dire("le modèle est complet.") end
    Rafraichir()
end

-- ---------------------------------------------------------------------------
-- Dessin : tout est posé à la main dans la page, et repris d'un affichage à l'autre
-- ---------------------------------------------------------------------------
local function Trait(parent, couleur, couche, alpha)
    local t = parent:CreateTexture(nil, couche or "BACKGROUND")
    t:SetColorTexture(couleur[1], couleur[2], couleur[3], alpha or 1)
    return t
end
local function Cadre(parent, fond, bord, epais)
    local f = { fond = Trait(parent, fond, "BACKGROUND"), bords = {} }
    f.fond:SetAllPoints(parent)
    local e = epais or 1
    for i = 1, 4 do f.bords[i] = Trait(parent, bord, "BORDER") end
    local h, b, g, d = f.bords[1], f.bords[2], f.bords[3], f.bords[4]
    h:SetPoint("TOPLEFT") h:SetPoint("TOPRIGHT") h:SetHeight(e)
    b:SetPoint("BOTTOMLEFT") b:SetPoint("BOTTOMRIGHT") b:SetHeight(e)
    g:SetPoint("TOPLEFT") g:SetPoint("BOTTOMLEFT") g:SetWidth(e)
    d:SetPoint("TOPRIGHT") d:SetPoint("BOTTOMRIGHT") d:SetWidth(e)
    function f:Teindre(cf, cb)
        self.fond:SetColorTexture(cf[1], cf[2], cf[3], cf[4] or 1)
        for _, t in ipairs(self.bords) do t:SetColorTexture(cb[1], cb[2], cb[3], 1) end
    end
    return f
end
local STYLES = { titre = { CINZEL, 20, "clair" }, sous = { CINZEL, 14, "clair" }, nom = { CORPS, 14, "clair" }, corps = { CORPS, 13, "parchemin" }, petit = { CORPS, 12, "doux" }, mini = { CORPS, 11, "doux" } }
local function Police(fs, style, couleur)
    local s = STYLES[style] or STYLES.corps
    if fs:SetFont(s[1], s[2], "") == false then fs:SetFont(CORPS, s[2], "") end
    local c = C[couleur or s[3]]
    fs:SetTextColor(c[1], c[2], c[3])
end
local function Bulle(cadre, titre, texte, gros)
    GameTooltip:SetOwner(cadre, "ANCHOR_RIGHT")
    GameTooltip:AddLine(titre, C.clair[1], C.clair[2], C.clair[3])
    if texte then GameTooltip:AddLine(texte, 1, 1, 1, not gros) end
    GameTooltip:Show()
end
local function FinBulle() GameTooltip:Hide() end

local GENRES = { fort = { C.lumiere, C.bordVif, "encre" }, simple = { C.vif, C.bordVif, "clair" }, muet = { C.surface, C.bord, "doux" } }
local function FaireBouton(parent)
    local b = CreateFrame("Button", nil, parent)
    b.cadre = Cadre(b, C.vif, C.bordVif)
    b.texte = b:CreateFontString(nil, "OVERLAY")
    Police(b.texte, "corps")
    b.texte:SetPoint("LEFT", 6, 0)
    b.texte:SetPoint("RIGHT", -6, 0)
    b.texte:SetJustifyH("CENTER")
    b.texte:SetWordWrap(false)
    b.lueur = Trait(b, { 1, 1, 1 }, "ARTWORK", 0.12)
    b.lueur:SetAllPoints(b)
    b.lueur:Hide()
    b:SetScript("OnEnter", function(self)
        if self.action then self.lueur:Show() end
        if self.aide then Bulle(self, self.texte:GetText() or "", self.aide) end
    end)
    b:SetScript("OnLeave", function(self) self.lueur:Hide() FinBulle() end)
    b:SetScript("OnClick", function(self) if self.action then self.action() end end)
    function b:Regler(texte, genre, action, aide)
        local g = GENRES[genre or "simple"]
        self.cadre:Teindre(g[1], g[2])
        Police(self.texte, "corps", g[3])
        self.texte:SetText(texte)
        self.action, self.aide = action, aide
        self.lueur:Hide()
    end
    return b
end

local P = { stocks = {} } -- la page en cours
local FABRIQUES = {
    texte = function(p) return p:CreateFontString(nil, "OVERLAY") end,
    rect = function(p) return p:CreateTexture(nil, "BACKGROUND") end,
    icone = function(p) return p:CreateTexture(nil, "ARTWORK") end,
    bouton = FaireBouton,
    zone = function(p)
        local z = CreateFrame("Button", nil, p)
        z:RegisterForDrag("LeftButton")
        z.lueur = Trait(z, { 1, 1, 1 }, "ARTWORK", 0.10)
        z.lueur:SetAllPoints(z)
        z:SetScript("OnEnter", function(self) if self.clic then self.lueur:Show() end if self.entrer then self.entrer(self) end end)
        z:SetScript("OnLeave", function(self) self.lueur:Hide() FinBulle() end)
        z:SetScript("OnClick", function(self) if self.clic then self.clic(self) end end)
        z:SetScript("OnDragStart", function(self) if self.glisser then self.glisser(self) end end)
        return z
    end,
    saisie = function(p)
        local s = CreateFrame("EditBox", nil, p)
        s.cadre = Cadre(s, C.nuit, C.bord)
        s:SetAutoFocus(false)
        s:SetFont(CORPS, 12, "")
        s:SetTextInsets(6, 6, 0, 0)
        s:SetMaxLetters(80)
        s:SetScript("OnEscapePressed", function(self) self.annule = true self:ClearFocus() end)
        s:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        s:SetScript("OnEditFocusGained", function(self) Fen.saisie = self self:SetTextColor(C.parchemin[1], C.parchemin[2], C.parchemin[3]) end)
        s:SetScript("OnEditFocusLost", function(self)
            Fen.saisie = nil
            if self.annule then self.annule = nil elseif self.garder then self.garder(self:GetText()) end
            Rafraichir()
        end)
        return s
    end,
}
function P:Prendre(genre)
    local st = self.stocks[genre] or { n = 0 }
    self.stocks[genre] = st
    st.n = st.n + 1
    if not st[st.n] then st[st.n] = FABRIQUES[genre](self.cadre) end
    local o = st[st.n]
    o:ClearAllPoints()
    o:Show()
    return o
end
function P:Vider()
    for _, st in pairs(self.stocks) do
        for i = 1, st.n do st[i]:Hide() end
        st.n = 0
    end
end
function P:Texte(texte, x, y, l, style, couleur, justif)
    local t = self:Prendre("texte")
    Police(t, style, couleur)
    t:SetPoint("TOPLEFT", self.cadre, "TOPLEFT", x, -y)
    t:SetWidth(l)
    t:SetJustifyH(justif or "LEFT")
    t:SetJustifyV("TOP")
    t:SetWordWrap(true)
    t:SetSpacing(2)
    t:SetText(texte)
    return math.ceil(t:GetStringHeight()), t
end
-- plans, du fond vers le dessus : dans une même couche, le jeu ne garantit pas l'ordre des textures
local PLANS = { { "BACKGROUND", 1 }, { "BACKGROUND", 2 }, { "BACKGROUND", 3 }, { "BACKGROUND", 4 }, { "BORDER", 0 }, { "BORDER", 1 }, { "ARTWORK", 3 } }
local FOND, FILET, LIEN, HALO, TOUR, CREUX, PLAQUE = 1, 2, 3, 4, 5, 6, 7
function P:Rect(x, y, l, h, couleur, plan)
    local r = self:Prendre("rect")
    r:SetDrawLayer(PLANS[plan][1], PLANS[plan][2])
    r:SetColorTexture(couleur[1], couleur[2], couleur[3], 1)
    r:SetPoint("TOPLEFT", self.cadre, "TOPLEFT", x, -y)
    r:SetSize(l, math.max(1, h))
    return r
end
function P:Carte(x, y, l, h, fond, bord)
    self:Rect(x, y, l, h, fond or C.surface, FOND)
    bord = bord or C.bord
    self:Rect(x, y, l, 1, bord, FILET)
    self:Rect(x, y + h - 1, l, 1, bord, FILET)
    self:Rect(x, y, 1, h, bord, FILET)
    self:Rect(x + l - 1, y, 1, h, bord, FILET)
end
function P:Icone(tex, x, y, t, bord, eteinte)
    self:Rect(x - 2, y - 2, t + 4, t + 4, bord or C.bordVif, TOUR)
    local i = self:Prendre("icone")
    i:SetTexture(tex)
    i:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    i:SetDesaturated(eteinte and true or false)
    i:SetAlpha(eteinte and 0.45 or 1)
    i:SetPoint("TOPLEFT", self.cadre, "TOPLEFT", x, -y)
    i:SetSize(t, t)
    if eteinte then self:Rect(x, y, t, t, C.nuit, CREUX) end
    return i
end
function P:Bouton(texte, x, y, l, genre, action, aide)
    local b = self:Prendre("bouton")
    b:SetPoint("TOPLEFT", self.cadre, "TOPLEFT", x, -y)
    b:SetSize(l, 26)
    b:Regler(texte, genre, action, aide)
    return b
end
function P:Zone(x, y, l, h, z)
    local f = self:Prendre("zone")
    f:SetPoint("TOPLEFT", self.cadre, "TOPLEFT", x, -y)
    f:SetSize(l, h)
    f.lueur:Hide()
    f.entrer, f.clic, f.glisser = z.entrer, z.clic, z.glisser
    return f
end
function P:Titre(texte, y, intro)
    y = y + self:Texte(texte, 0, y, W, "titre") + 6
    if intro and intro ~= "" then y = y + self:Texte(intro, 0, y, W, "corps", "doux") + 6 end
    return y + 6
end

local function BulleSort(id) return function(z)
    GameTooltip:SetOwner(z, "ANCHOR_RIGHT")
    if GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(id) else GameTooltip:AddLine(NomSort(id) or "", 1, 1, 1) end
    GameTooltip:Show()
end end

-- ---------------------------------------------------------------------------
-- Pages
-- ---------------------------------------------------------------------------
local PAGES = {}
local Aller

local function NomTalent(id) local t = Talent(id) return NomSort(t[5], t[6]) end
local function Intervalle(a, b) return a == b and tostring(a) or a .. " à " .. b end

--- « Aspects mortels 5/5, puis Feu focalisé 1/2 »
local function PhraseSuite(suite, combien)
    local bouts = {}
    for k = 1, math.min(combien, #suite) do bouts[k] = suite[k] end
    local l = {}
    for _, g in ipairs(Grouper(bouts)) do l[#l + 1] = ("%s %d/%d"):format(NomTalent(g.id), g.rang, Talent(g.id)[4]) end
    return table.concat(l, ", puis ")
end

local function Compter(mode)
    local pretes, faites, attente, noms, vu = 0, 0, 0, {}, {}
    for _, l in ipairs(Listes(mode)) do
        if not (l.generale and l.titre:find("^Pratiques")) then
            for _, m in ipairs(l.macros) do
                if not vu[m.nom] and not (l.filtre and not l.filtre(m)) and (not l.generale or TM.Choisie(m)) then
                    vu[m.nom] = true
                    local e = Etat(m, l)
                    if e == "prete" then pretes = pretes + 1 noms[#noms + 1] = m.nom
                    elseif e == "attente" then attente = attente + 1 else faites = faites + 1 end
                end
            end
        end
    end
    return pretes, faites, attente, noms
end

--- Une carte de la première page : titre, texte, boutons à droite.
local function CarteTache(p, y, icone, titre, texte, boutons)
    local x, l = 64, W - 64 - 190
    local h1 = p:Texte(titre, x, y + 12, l, "sous")
    local h2 = p:Texte(texte, x, y + 16 + h1, l, "corps")
    local h = math.max(64, 16 + h1 + h2 + 14, #boutons * 32 + 18)
    p:Carte(0, y, W, h)
    p:Icone(icone, 14, y + 14, 34)
    for i, b in ipairs(boutons) do p:Bouton(b[1], W - 180, y + 12 + (i - 1) * 32, 168, b[2], b[3], b[4]) end
    return y + h + 10
end

-- ---------------------------------------------------------------------------
-- Rotation conseillée (Rotations.lua), selon la spécialisation et le niveau
-- ---------------------------------------------------------------------------
local function Normal(n) return (tostring(n or ""):gsub("\194\160", " ")) end
local INDEX_SORTS = {}
--- Sorts de la classe par nom : identifiants du maître, niveau d'apprentissage, talent de l'arbre.
local function IndexSorts(classe)
    if INDEX_SORTS[classe] then return INDEX_SORTS[classe] end
    local ix = {}
    for _, s in ipairs(ns.CARNET_SORTS[classe] or {}) do
        if s[6] then
            local n = Normal(s[6])
            local e = ix[n] or { ids = {}, niveau = 99, rang = 99 }
            e.ids[#e.ids + 1] = s[3]
            if s[1] < e.niveau then e.niveau, e.rang = s[1], s[2] end
            ix[n] = e
        end
    end
    for i, a in ipairs((ns.CARNET[classe] or {}).arbres or {}) do
        for _, t in ipairs(a.t) do
            local n = Normal(t[6])
            local e = ix[n] or { ids = {} }
            e.talent, e.arbre = t, i
            ix[n] = e
        end
    end
    -- un sort du maître vu d'abord à son rang 2 est un sort de départ
    for _, e in pairs(ix) do if e.rang and e.rang > 1 and not e.talent then e.niveau = 1 end end
    INDEX_SORTS[classe] = ix
    return ix
end

--- Arbre le plus rempli d'une répartition « 31/0/20 ».
local function ArbrePrincipal(split)
    local best, bestN, i = 1, -1, 0
    for n in tostring(split or ""):gmatch("%d+") do
        i = i + 1
        if tonumber(n) > bestN then best, bestN = i, tonumber(n) end
    end
    return best
end

--- Spécialisations de la classe, et celle à montrer : choisie à la main, sinon celle du mode du carnet.
local function Rotations()
    local liste = ns.ROTATIONS and ns.ROTATIONS[LaClasse()]
    if not liste then return nil end
    return liste
end
local function SpecDuMode(mode)
    local liste = Rotations()
    if not liste then return nil end
    local force = ns.ROTATIONS_MODES and ns.ROTATIONS_MODES[LaClasse()] and ns.ROTATIONS_MODES[LaClasse()][mode.cle]
    if force then for _, r in ipairs(liste) do if r.cle == force then return r end end end
    local arbre = ArbrePrincipal(mode.split)
    for _, r in ipairs(liste) do if r.arbre == arbre and not r.parMode then return r end end
    return liste[1]
end
local function SpecRotation()
    local liste = Rotations()
    if not liste then return nil end
    local choix = DB().carnet.rotation
    if choix then for _, r in ipairs(liste) do if r.cle == choix then return r, true end end end
    return SpecDuMode(Mode()), false
end

--- Une étape : icône, nom, niveau d'apprentissage et état (« su », « maitre », « talent », « plus tard »).
local function EtapeRotation(spec, e)
    local ix = IndexSorts(LaClasse())
    local info = ix[Normal(e[1])] or { ids = {} }
    local id, su, tl, ml = info.ids[1], false, nil, nil
    -- sort du maître : son premier niveau ; talent : le niveau où le modèle du carnet qui joue cette spécialisation
    -- le place, sinon le premier niveau de son palier. Un sort à la fois talent et appris chez le maître (Contre-attaque,
    -- rangs supérieurs de Frappe mortelle) prend le plus tôt des deux.
    if #info.ids > 0 then
        ml = info.niveau or 1
        for _, x in ipairs(info.ids) do if ConnuId(x) then su, id = true, x end end
    end
    if info.talent then
        id = su and id or info.talent[5]
        for _, m in ipairs(Carnet().modes) do
            if SpecDuMode(m) == spec and m.ordre then
                for k, n in ipairs(m.ordre) do if n == info.talent[1] then tl = 9 + k break end end
            end
            if tl then break end
        end
        tl = tl or (10 + 5 * (info.talent[2] - 1))
        local t = Talents()
        su = su or (t and (t.rangs[info.talent[1]] or 0) > 0) or ConnuId(info.talent[5])
    end
    -- rang 1 d'un sort de départ (absent de la liste du maître) : le grimoire le connaît sous son nom
    local local_ = id and NomSort(id, e[1]) or e[1]
    if not su and GetSpellInfo and GetSpellInfo(local_) then su = true end
    local niveau = e[3] or math.min(tl or 99, ml or 99)
    if niveau == 99 then niveau = 1 end
    local etat = su and "su" or niveau > Niveau() and "plus tard" or (tl and tl <= Niveau()) and "talent" or "maitre"
    return { nom = local_, id = id, texte = e[2], niveau = niveau, etat = etat }
end

--- Le palier du niveau donné : le dernier dont le niveau est atteint.
local function PalierAu(spec, niveau)
    local rang = 1
    for i, p in ipairs(spec.paliers) do if p[1] <= niveau then rang = i end end
    return rang
end

local vuPalier -- palier affiché à la main, oublié en changeant de spécialisation
function PAGES.rotation(p)
    local spec, choisie = SpecRotation()
    local niveau = Niveau()
    local actuel = PalierAu(spec, niveau)
    local rang = vuPalier and spec.paliers[vuPalier] and vuPalier or actuel
    local pal = spec.paliers[rang]
    local y = p:Titre("Rotation : " .. spec.nom, 0, rang == actuel and ("Au niveau %d, dans l'ordre des priorités. Elle change d'elle-même quand vous montez de niveau."):format(niveau)
        or ("Palier du niveau %d. Vous êtes niveau %d."):format(pal[1], niveau))
    -- spécialisations
    local x = 0
    for _, r in ipairs(Rotations()) do
        local l = math.max(96, math.min(170, 24 + 7 * #r.nom))
        if x + l > W then x, y = 0, y + 34 end
        p:Bouton(r.nom, x, y, l, r == spec and "fort" or "simple", function() DB().carnet.rotation = r.cle vuPalier = nil Rafraichir(true) end,
            r == SpecDuMode(Mode()) and "La spécialisation du mode « " .. Mode().nom .. " »." or nil)
        x = x + l + 8
    end
    if choisie then
        if x + 150 > W then x, y = 0, y + 34 end
        p:Bouton("Selon le mode", x, y, 150, "muet", function() DB().carnet.rotation = nil vuPalier = nil Rafraichir(true) end, "Revenir à la spécialisation du mode choisi en haut.")
    end
    y = y + 40
    -- paliers
    x = 0
    for i, q in ipairs(spec.paliers) do
        local l = 92
        if x + l > W then x, y = 0, y + 32 end
        p:Bouton((i == actuel and "• " or "") .. "Niveau " .. q[1], x, y, l, i == rang and "fort" or "simple", function() vuPalier = i ~= actuel and i or nil Rafraichir() end, q[2])
        x = x + l + 6
    end
    y = y + 44
    y = y + p:Texte(pal[2], 0, y, W, "sous") + 10
    local ETAT = { su = { "Appris", "vert" }, maitre = { "Chez le maître", "clair" }, talent = { "Talent à placer", "clair" } }
    for i, e in ipairs(pal[3]) do
        local et = EtapeRotation(spec, e)
        local eteinte = et.etat == "plus tard"
        local h1 = p:Texte(et.nom, 96, y + 9, W - 96 - 150, "nom", eteinte and "doux" or "clair")
        local h2 = p:Texte(et.texte, 96, y + 12 + h1, W - 96 - 150, "petit", eteinte and "doux" or "parchemin")
        local haut = math.max(54, 12 + h1 + h2 + 11)
        p:Carte(0, y, W, haut, eteinte and C.nuit or C.surface)
        p:Texte(tostring(i), 0, y + 14, 40, "sous", eteinte and "doux" or "lumiere", "CENTER")
        p:Icone(et.id and Texture(et.id) or QUESTION, 46, y + 11, 32, et.etat == "su" and C.vert or C.bordVif, eteinte)
        if et.id then p:Zone(46, y + 11, 32, 32, { entrer = BulleSort(et.id) }) end
        local st = ETAT[et.etat] or { "Au niveau " .. et.niveau, "doux" }
        p:Texte(st[1], W - 146, y + 18, 136, "petit", st[2], "CENTER")
        y = y + haut + 6
    end
    if pal[4] then y = y + 6 + p:Texte(pal[4], 0, y + 6, W, "petit") + 6 end
    -- la suite
    local suivant = spec.paliers[rang + 1]
    if suivant then
        local deja, neufs = {}, {}
        for _, e in ipairs(pal[3]) do deja[Normal(e[1])] = true end
        for _, e in ipairs(suivant[3]) do if not deja[Normal(e[1])] then neufs[#neufs + 1] = EtapeRotation(spec, e).nom end end
        y = y + 14
        y = y + p:Texte(("Au niveau %d : %s"):format(suivant[1], suivant[2]), 0, y, W, "sous") + 6
        y = y + p:Texte(#neufs > 0 and "Nouveau dans la rotation : " .. table.concat(neufs, ", ") .. "." or "Les mêmes sorts, dans un autre ordre.", 0, y, W, "corps") + 6
    end
    y = y + 8
    y = y + p:Texte("Une priorité, pas une suite à taper à l'aveugle : le sort du haut qui est prêt passe d'abord. Le carnet ne lance rien à votre place.", 0, y, W, "petit") + 4
    return y
end

--- Pour la première page : le palier du moment en une ligne.
local function RotationDuMoment()
    local spec = SpecRotation()
    if not spec then return nil end
    local pal = spec.paliers[PalierAu(spec, Niveau())]
    local noms = {}
    for i, e in ipairs(pal[3]) do
        if i > 4 then break end
        noms[#noms + 1] = EtapeRotation(spec, e).nom
    end
    return spec, pal, noms
end

function PAGES.maintenant(p)
    local mode, niveau, c = Mode(), Niveau(), Carnet()
    local y = p:Titre("À faire au niveau " .. niveau, 0)
    -- talents
    local e = Talents()
    local plan = Plan(mode, e)
    local g = plan.suite[1]
    if not e then
        y = CarteTache(p, y, "Interface\\Icons\\INV_Misc_Book_09", "Talents", "Le jeu n'a pas encore chargé vos talents.", { { "Voir l'arbre", "simple", function() Aller("talents") end } })
    elseif e.libres > 0 and g then
        y = CarteTache(p, y, Texture(Talent(g.id)[5]), e.libres == 1 and "Un point de talent à placer" or e.libres .. " points de talent à placer",
            PhraseSuite(plan.suite, e.libres) .. ".",
            { { e.libres == 1 and "Placer ce point" or "Placer mes " .. e.libres .. " points", "fort", function() Placer(e.libres) end, "Dans l'ordre du modèle affiché : " .. mode.nom .. ", " .. mode.split .. "." },
                { "Voir l'arbre", "simple", function() Aller("talents") end } })
    elseif g then
        y = CarteTache(p, y, Texture(Talent(g.id)[5]), niveau < 10 and "Premier talent au niveau 10" or "Talents à jour",
            ("Le prochain : %s %d/%d."):format(NomTalent(g.id), g.rang, Talent(g.id)[4]), { { "Voir l'arbre", "simple", function() Aller("talents") end } })
    else
        y = CarteTache(p, y, "Interface\\Icons\\INV_Misc_Book_09", "Talents au complet", "Les 51 points du modèle " .. mode.split .. " sont placés.", { { "Voir l'arbre", "simple", function() Aller("talents") end } })
    end
    -- macros
    local pretes, faites, attente, noms = Compter(mode)
    if pretes > 0 then
        y = CarteTache(p, y, "Interface\\Icons\\INV_Scroll_03", pretes == 1 and "Une macro prête à créer" or pretes .. " macros prêtes à créer", table.concat(noms, ", ") .. ".",
            { { "Créer et poser", "fort", CreerEtPoser, "Crée toutes celles dont vous avez déjà le sort, puis les range dans les cases vides de vos barres." }, { "Voir les macros", "simple", function() Aller("macros") end } })
    elseif #APoser(mode, select(2, Cases())) > 0 then
        local l = {}
        for _, m in ipairs(APoser(mode, select(2, Cases()))) do l[#l + 1] = m.nom end
        y = CarteTache(p, y, "Interface\\Icons\\INV_Scroll_03", #l == 1 and "Une macro à poser sur vos barres" or #l .. " macros à poser sur vos barres", table.concat(l, ", ") .. ".",
            { { "Poser", "fort", CreerEtPoser, "Dans les cases vides seulement. Vos sorts et vos macros ne bougent pas." }, { "Voir les macros", "simple", function() Aller("macros") end } })
    else
        y = CarteTache(p, y, "Interface\\Icons\\INV_Scroll_03", "Macros à jour", ("%d en place.%s"):format(faites, attente > 0 and (" %d arriveront avec leurs sorts."):format(attente) or ""),
            { { "Voir les macros", "simple", function() Aller("macros") end } })
    end
    -- sorts
    local aApprendre, apres = SortsDuMaitre()
    if #aApprendre > 0 then
        local l = {}
        for i = 1, math.min(6, #aApprendre) do l[i] = aApprendre[i].nom .. (aApprendre[i].rang > 1 and " (rang " .. aApprendre[i].rang .. ")" or "") end
        y = CarteTache(p, y, Texture(aApprendre[1].id), #aApprendre == 1 and "Un sort vous attend chez le maître" or #aApprendre .. " sorts vous attendent chez le maître",
            table.concat(l, ", ") .. (#aApprendre > 6 and ("… et %d de plus."):format(#aApprendre - 6) or "."), { { "Voir la liste", "simple", function() Aller("sorts") end } })
    elseif apres[1] then
        local l = {}
        for _, s in ipairs(apres) do if s.niveau == apres[1].niveau then l[#l + 1] = s.nom end end
        y = CarteTache(p, y, Texture(apres[1].id), "Prochain passage chez le maître : niveau " .. apres[1].niveau, table.concat(l, ", ") .. ".", { { "Voir la liste", "simple", function() Aller("sorts") end } })
    end
    -- rotation du moment
    local rs, rp, rn = RotationDuMoment()
    if rs then
        local e1 = EtapeRotation(rs, rp[3][1])
        y = CarteTache(p, y, e1.id and Texture(e1.id) or QUESTION, ("Rotation %s : %s"):format(rs.nom, rp[2]), table.concat(rn, " › ") .. ".",
            { { "Voir la rotation", "simple", function() Aller("rotation") end } })
    end
    -- lieux, familier, arme du moment
    for _, b in ipairs(c.blocs or {}) do
        for _, r in ipairs(b[2]) do
            if niveau >= r[1] and niveau <= r[2] and mode.cle == c.lieuxMode then
                y = CarteTache(p, y, "Interface\\Icons\\" .. b[3], r[3], r[4], { { "Voir la page", "simple", function() Aller("lieux") end } })
                break
            end
        end
    end
    -- la suite du modèle
    if g then
        y = y + 8
        y = y + p:Texte("La suite de vos talents", 0, y, W, "sous") + 8
        for i, s in ipairs(Grouper(plan.suite)) do
            if i > 6 then break end
            local t = Talent(s.id)
            p:Icone(Texture(t[5]), 2, y + 2, 22)
            p:Zone(0, y, 26, 26, { entrer = BulleSort(t[5]) })
            p:Texte("Niveau " .. Intervalle(s.debut, s.fin), 36, y + 6, 120, "petit")
            p:Texte(("%s  |cffc7b391%d/%d|r"):format(NomTalent(s.id), s.rang, t[4]), 160, y + 5, W - 160, "corps")
            y = y + 32
        end
    end
    return y
end

function PAGES.macros(p)
    local mode = Mode()
    local pretes = Compter(mode)
    local _, r = DB()
    local vides, posees = Cases()
    local aPoser = APoser(mode, posees)
    local y = p:Titre("Macros", 0, "Un clic crée vos macros et les range dans les cases vides de vos barres. Vos sorts et vos propres macros ne bougent pas.")
    if pretes > 0 then
        p:Bouton("Créer et poser sur les barres (" .. pretes .. ")", 0, y, 270, "fort", CreerEtPoser)
        p:Bouton("Créer sans poser", 280, y, 150, "simple", CreerTout)
    elseif #aPoser > 0 then
        p:Bouton("Poser sur les barres (" .. #aPoser .. ")", 0, y, 270, "fort", CreerEtPoser)
    else
        p:Bouton("Tout est créé et posé", 0, y, 270, "muet")
    end
    if r.cases and next(r.cases) then p:Bouton("Annuler la pose", W - 150, y, 150, "muet", RetirerDesBarres, "Vide les cases que le carnet a remplies. Les macros restent dans la liste du jeu.") end
    y = y + 38
    local suit = r.suivre and true or false
    p:Rect(2, y + 1, 16, 16, suit and C.vert or C.bordVif, TOUR)
    p:Rect(4, y + 3, 12, 12, suit and C.vert or C.nuit, CREUX)
    p:Texte("Poser aussi les prochaines, dès que vous apprenez leur sort", 30, y + 1, W - 30, "corps")
    p:Zone(0, y - 3, 460, 24, { clic = function() r.suivre = not suit or nil Rafraichir() end })
    y = y + 26
    local prises = (MAX_CHARACTER_MACROS or 18) - Libres(true)
    y = y + p:Texte(("Macros du personnage : %d sur %d. Cases vides sur les barres affichées : %d."):format(prises, MAX_CHARACTER_MACROS or 18, #vides), 0, y, W, "petit", prises >= 18 and "rouge" or "doux") + 16
    for _, l in ipairs(Listes(mode)) do
        local faites = 0
        for _, m in ipairs(l.macros) do if Index(m.nom) and DB().creees[m.nom] then faites = faites + 1 end end
        local h = p:Texte(l.titre, 0, y, W - 170, "sous")
        if faites > 0 then p:Bouton("Retirer ces macros", W - 160, y - 4, 160, "muet", function() RetirerListe(l) end, "Supprime les macros de cette liste créées par l'addon. Les vôtres restent.") end
        y = y + math.max(h, faites > 0 and 22 or 0) + 4
        if l.texte then y = y + p:Texte(l.texte, 0, y, W, "petit") + 8 end
        for _, m in ipairs(l.macros) do
            if not (l.filtre and not l.filtre(m)) then
                local info = Carnet().macros[m.nom]
                local etat, raison = Etat(m, l)
                local eteinte = etat == "attente"
                local titre = info and info[1] or m.nom
                local usage = info and info[2] or (m.aide and (m.aide:sub(1, 1):upper() .. m.aide:sub(2) .. "."):gsub("^é", "É") or "")
                local largeur = W - 60 - 176
                local h1 = p:Texte(titre .. (info and "  |cffa08f73" .. m.nom .. "|r" or ""), 58, y + 9, largeur, "nom", eteinte and "doux" or "clair")
                local h2 = p:Texte(usage, 58, y + 12 + h1, largeur, "petit", eteinte and "doux" or "parchemin")
                local haut = math.max(56, 12 + h1 + h2 + 11)
                p:Carte(0, y, W, haut, eteinte and C.nuit or C.surface)
                p:Icone(IconeMacro(m), 12, y + 11, 32, etat == "creee" and C.vert or C.bordVif, eteinte)
                p:Zone(10, y + 9, 36, 36, {
                    entrer = function(z) Bulle(z, m.nom, TM.CorpsDe(m) .. (etat == "creee" and "\n\n|cff99cc70Glissez l'icône sur une barre.|r" or ""), true) end,
                    clic = etat == "creee" and function() Prendre(m) end or nil, glisser = function() Prendre(m) end })
                if etat == "prete" then p:Bouton("Créer", W - 128, y + 14, 116, "fort", function() Creer(m, l) end)
                elseif etat == "creee" and DB().creees[m.nom] then
                    if posees[m.nom] then p:Texte("Sur la barre", W - 160, y + 20, 76, "mini", "vert", "CENTER")
                    else p:Bouton("Poser", W - 160, y + 14, 70, "simple", function() Poser(false, m) Rafraichir() end, "Dans la première case vide de vos barres.") end
                    p:Bouton("Retirer", W - 84, y + 14, 74, "muet", function() Supprimer(m, l) end, "Supprime la macro.")
                else p:Texte(etat == "vous" and "Une macro à vous porte ce nom" or etat == "creee" and "En place" or raison, W - 140, y + 14, 128, "petit", etat == "creee" and "vert" or "doux", "CENTER") end
                y = y + haut + 6
            end
        end
        y = y + 16
    end
    return y
end

local CASE, ICONE = 54, 36
function PAGES.talents(p)
    local mode, c = Mode(), Carnet()
    local e = Talents()
    local plan = Plan(mode, e)
    local y = p:Titre(mode.talents or ("Talents : " .. mode.nom .. ", " .. mode.split), 0, mode.tintro or mode.resume)
    local suivant = plan.suite[1]
    if not e then
        y = y + p:Texte("Le jeu n'a pas encore chargé vos talents : voici le modèle seul.", 0, y, W, "corps", "rouge") + 10
    elseif e.libres > 0 and suivant then
        p:Bouton(e.libres == 1 and "Placer mon point" or "Placer mes " .. e.libres .. " points", 0, y, 200, "fort", function() Placer(e.libres) end, PhraseSuite(plan.suite, e.libres) .. ".")
        if e.libres > 1 then p:Bouton("Un seul point", 210, y, 130, "simple", function() Placer(1) end, PhraseSuite(plan.suite, 1) .. ".") end
        p:Texte("Ensuite, revenir en arrière se paie chez le maître.", e.libres > 1 and 352 or 212, y + 6, 340, "petit")
        y = y + 40
    else
        y = y + p:Texte(not suivant and "Modèle complet." or Niveau() < 10 and "Votre premier point arrive au niveau 10." or "Aucun point à placer pour l'instant.", 0, y, W, "corps", "vert") + 10
    end
    if #plan.dehors > 0 then
        local l = {}
        for _, id in ipairs(plan.dehors) do l[#l + 1] = NomTalent(id) end
        table.sort(l)
        y = y + p:Texte("Pris en dehors du modèle, bord rouge : " .. table.concat(l, ", ") .. ".", 0, y, W, "petit", "rouge") + 10
    end
    local tr = _G.TaverneRoutes
    if mode.tr and type(tr) == "table" and tr.SetTalentBuild and tr.GetTalentBuild then
        local ok, b = pcall(tr.GetTalentBuild, tr)
        if ok and b and b.id ~= mode.tr then
            p:Bouton("Suivre aussi ce modèle dans TaverneRoutes", 0, y, 330, "simple", function() pcall(tr.SetTalentBuild, tr, mode.tr) Dire("TaverneRoutes suit maintenant le même modèle.") Rafraichir() end,
                "TaverneRoutes conseille pour l'instant « " .. tostring(b.name) .. " ».")
            y = y + 38
        end
    end
    -- les trois arbres
    local lc = 228
    local bas = 0
    for i, a in ipairs(c.arbres) do for _, t in ipairs(a.t) do bas = math.max(bas, t[2]) end end
    local haut = 40 + bas * CASE + 8
    for i, a in ipairs(c.arbres) do
        local x = (i - 1) * (lc + 8)
        local prevus = 0
        for _, t in ipairs(a.t) do prevus = prevus + (plan.prevus[t[1]] or 0) end
        p:Carte(x, y, lc, haut, C.nuit)
        p:Texte(a.nom, x + 10, y + 11, 150, "sous")
        p:Texte((e and e.arbre[i] or 0) .. " / " .. prevus, x + lc - 74, y + 13, 64, "petit", prevus > 0 and "clair" or "doux", "RIGHT")
        local pos = {}
        for _, t in ipairs(a.t) do pos[t[1]] = { x + 9 + (t[3] - 1) * CASE + (CASE - ICONE) / 2 - 2, y + 40 + (t[2] - 1) * CASE + 4 } end
        for _, t in ipairs(a.t) do -- traits de prérequis, sous les icônes
            local de, vers = t[7] and pos[t[7]], pos[t[1]]
            if de then
                local cx1, cy1, cx2, cy2 = de[1] + ICONE / 2, de[2] + ICONE / 2, vers[1] + ICONE / 2, vers[2] + ICONE / 2
                local col = (e and e.rangs[t[7]] or 0) > 0 and C.lumiere or C.bord
                if cx1 ~= cx2 then p:Rect(math.min(cx1, cx2) - 1, cy1 - 1, math.abs(cx2 - cx1) + 2, 3, col, LIEN) end
                if cy1 ~= cy2 then p:Rect(cx2 - 1, cy1, 3, cy2 - cy1, col, LIEN) end
            end
        end
        for _, t in ipairs(a.t) do
            local id, q = t[1], pos[t[1]]
            local r, v = e and e.rangs[id] or 0, plan.prevus[id] or 0
            local prochain = suivant and suivant.id == id
            local bord = prochain and C.clair or r > v and C.rouge or v > 0 and r >= v and C.vert or v > 0 and C.bordVif or C.bord
            if prochain then p:Rect(q[1] - 5, q[2] - 5, ICONE + 10, ICONE + 10, C.lumiere, HALO) end
            p:Icone(Texture(t[5]), q[1], q[2], ICONE, bord, v == 0 and r == 0)
            if v > 0 or r > 0 then
                p:Rect(q[1] + 10, q[2] + ICONE - 5, 30, 14, C.nuit, PLAQUE)
                p:Texte(r .. "/" .. (v > 0 and v or t[4]), q[1] + 8, q[2] + ICONE - 4, 34, "mini", r > v and "rouge" or v > 0 and r >= v and "vert" or "parchemin", "CENTER")
            end
            p:Zone(q[1], q[2], ICONE, ICONE, { entrer = BulleSort(t[5]), clic = prochain and e and e.libres > 0 and function() Placer(1) end or nil })
        end
    end
    y = y + haut + 8
    y = y + p:Texte("Sous chaque icône : vos points sur ceux du modèle. Vert, c'est fait. Or, c'est le prochain" .. (e and e.libres > 0 and " : un clic sur l'icône le place aussi." or "."), 0, y, W, "petit") + 18
    if suivant then
        y = y + p:Texte("L'ordre des points", 0, y, W, "sous") + 8
        for i, s in ipairs(Grouper(plan.suite)) do
            local t = Talent(s.id)
            local col = (i - 1) % 2
            local x = col * (W / 2 + 4)
            p:Icone(Texture(t[5]), x + 2, y + 2, 22)
            p:Zone(x, y, 26, 26, { entrer = BulleSort(t[5]) })
            p:Texte(Intervalle(s.debut, s.fin), x + 34, y + 6, 52, "petit")
            p:Texte(("%s  |cffc7b391%d/%d|r"):format(NomTalent(s.id), s.rang, t[4]), x + 88, y + 5, W / 2 - 92, "corps")
            if col == 1 then y = y + 31 end
        end
        if #Grouper(plan.suite) % 2 == 1 then y = y + 31 end
        y = y + 10
    end
    if mode.tnote and mode.tnote ~= "" then y = y + p:Texte(mode.tnote, 0, y, W, "petit") + 6 end
    return y
end

local function Puces(p, y, titre, liste, couleur)
    y = y + p:Texte(titre, 0, y, W, "sous") + 8
    for _, t in ipairs(liste) do
        p:Rect(4, y + 5, 6, 6, C[couleur], TOUR)
        y = y + p:Texte(t, 22, y, W - 22, "corps") + 8
    end
    return y + 12
end

function PAGES.combat(p)
    local mode = Mode()
    if not mode.deroule then
        local y = p:Titre(mode.nom, 0, mode.resume)
        y = y + p:Texte(mode.conseil or "", 0, y, W, "corps") + 20
        if mode.pour and #mode.pour > 0 then y = Puces(p, y, "Ce que ça vous donne", mode.pour, "vert") end
        if mode.contre and #mode.contre > 0 then y = Puces(p, y, "Ce que ça coûte", mode.contre, "rouge") end
        return y
    end
    local y = p:Titre(mode.combat, 0)
    for i, t in ipairs(mode.deroule) do
        local h = p:Texte(t, 48, y + 10, W - 62, "corps")
        p:Carte(0, y, W, h + 20)
        p:Texte(tostring(i), 0, y + 8, 44, "sous", "lumiere", "CENTER")
        y = y + h + 26
    end
    y = y + 14
    y = y + p:Texte("Avant d'y aller", 0, y, W, "sous") + 8
    local coches = DB().carnet.coches
    for i, t in ipairs(mode.prep) do
        local cle = mode.cle .. "." .. i
        local fait = coches[cle]
        p:Rect(2, y + 1, 16, 16, fait and C.vert or C.bordVif, TOUR)
        p:Rect(4, y + 3, 12, 12, fait and C.vert or C.nuit, CREUX)
        local h = p:Texte(t, 30, y + 1, W - 30, "corps", fait and "doux" or "parchemin")
        p:Zone(0, y - 3, W, h + 8, { clic = function() coches[cle] = not fait or nil Rafraichir() end })
        y = y + h + 11
    end
    return y
end

function PAGES.lieux(p)
    local c, niveau = Carnet(), Niveau()
    local y = 0
    for _, b in ipairs(c.blocs) do
        y = p:Titre(b[1], y)
        for _, r in ipairs(b[2]) do
            local ici, passe = niveau >= r[1] and niveau <= r[2], niveau > r[2]
            local h1 = p:Texte(r[3], 100, y + 10, W - 116, "nom", passe and "doux" or "clair")
            local h2 = p:Texte(r[4], 100, y + 14 + h1, W - 116, "corps", passe and "doux" or "parchemin")
            local h = h1 + h2 + 26
            p:Carte(0, y, W, h, ici and C.vif or passe and C.nuit or C.surface, ici and C.lumiere or C.bord)
            p:Texte(Intervalle(r[1], r[2]), 0, y + 10, 92, "sous", ici and "clair" or "doux", "CENTER")
            if ici then p:Texte("en ce moment", 0, y + 30, 92, "mini", "clair", "CENTER") end
            y = y + h + 6
        end
        y = y + 18
    end
    return y
end

function PAGES.adversaires(p)
    local y = p:Titre("Face à chaque classe", 0, "Au niveau 60, avec le modèle PvP. Verdicts de ConquestCapped.")
    for _, f in ipairs(Carnet().face) do
        local coul = f[2] == "Avantage" and "vert" or f[2] == "Difficile" and "rouge" or "clair"
        local h = p:Texte(f[3], 170, y + 11, W - 186, "corps")
        h = math.max(h + 22, 54)
        p:Carte(0, y, W, h)
        p:Rect(0, y, 4, h, C[coul], LIEN)
        p:Texte(f[1], 16, y + 10, 150, "sous")
        p:Texte(f[2], 16, y + 30, 150, "petit", coul)
        y = y + h + 6
    end
    return y
end

function PAGES.sorts(p)
    local maintenant, apres, sus, total = SortsDuMaitre()
    local y = p:Titre("Sorts du maître", 0, ("Vous en connaissez %d sur %d, rangs compris. La liste se met à jour toute seule."):format(sus, total))
    local function Grille(liste, eteint)
        for i, s in ipairs(liste) do
            local col = (i - 1) % 2
            local x = col * (W / 2 + 4)
            p:Icone(Texture(s.id), x + 2, y + 2, 26, eteint and C.bord or C.lumiere)
            p:Texte(s.nom, x + 38, y + 1, W / 2 - 42, "corps", eteint and "doux" or "parchemin")
            p:Texte((s.rang > 1 and "rang " .. s.rang .. ", " or "") .. "niveau " .. s.niveau, x + 38, y + 17, W / 2 - 42, "mini")
            p:Zone(x, y, W / 2 - 6, 32, { entrer = BulleSort(s.id) })
            if col == 1 then y = y + 38 end
        end
        if #liste % 2 == 1 then y = y + 38 end
    end
    if #maintenant > 0 then
        y = y + p:Texte("À apprendre maintenant", 0, y, W, "sous") + 10
        Grille(maintenant)
    else
        y = y + p:Texte("Rien à apprendre à votre niveau.", 0, y, W, "corps", "vert") + 6
    end
    y = y + 16
    local fait, i = 0, 1
    while apres[i] and fait < 6 do
        local n, l = apres[i].niveau, {}
        while apres[i] and apres[i].niveau == n do l[#l + 1] = apres[i] i = i + 1 end
        y = y + p:Texte("Niveau " .. n, 0, y, W, "sous") + 8
        Grille(l, true)
        y = y + 12
        fait = fait + 1
    end
    y = y + p:Texte("Quelques sorts passent par une quête ou un tome : le maître ne les propose pas.", 0, y, W, "petit") + 4
    return y
end

local EMPLACEMENTS = { tete = 1, cou = 2, epaules = 3, torse = 5, taille = 6, jambes = 7, pieds = 8, poignets = 9, mains = 10, an1 = 11, an2 = 12, bij1 = 13, bij2 = 14,
    dos = 15, arme = 16, main2 = 17, dist = 18, rel = 18, bag = 18 }
local EQUIP = { { "arme", "Arme" }, { "main2", "Main gauche" }, { "dist", "Distance, baguette ou relique" }, { "tete", "Tête" }, { "cou", "Cou" }, { "epaules", "Épaules" }, { "dos", "Dos" },
    { "torse", "Torse" }, { "poignets", "Poignets" }, { "mains", "Mains" }, { "taille", "Taille" }, { "jambes", "Jambes" }, { "pieds", "Pieds" }, { "an1", "Anneau 1" }, { "an2", "Anneau 2" },
    { "bij1", "Bijou 1 (emplacement 13)" }, { "bij2", "Bijou 2 (emplacement 14)" } }
function PAGES.equipement(p)
    local mode, c = Mode(), Carnet()
    local y = p:Titre(mode.equip or "Équipement", 0, mode.eintro or "À gauche, ce que vous portez. À droite, notez la pièce que vous visez.")
    local _, r = DB()
    r.objectifs[mode.cle] = r.objectifs[mode.cle] or {}
    local obj = r.objectifs[mode.cle]
    p:Texte("Porté", 40, y, 200, "petit")
    p:Texte("Objectif", 380, y, 200, "petit")
    y = y + 20
    for _, g in ipairs(c.equip or EQUIP) do
        local place = EMPLACEMENTS[g[1]]
        local lien = place and GetInventoryItemLink and GetInventoryItemLink("player", place)
        local tex = place and GetInventoryItemTexture and GetInventoryItemTexture("player", place)
        p:Icone(tex or QUESTION, 2, y + 3, 28, C.bord, not tex)
        p:Texte(g[2], 40, y + 1, 320, "mini")
        p:Texte(lien and lien:gsub("[%[%]]", "") or not place and "À regarder dans vos sacs" or "Vide", 40, y + 16, 330, "corps", lien and "parchemin" or "doux")
        if lien then p:Zone(0, y, 370, 34, { entrer = function(z) GameTooltip:SetOwner(z, "ANCHOR_RIGHT") GameTooltip:SetInventoryItem("player", place) GameTooltip:Show() end }) end
        local s = p:Prendre("saisie")
        s:SetPoint("TOPLEFT", p.cadre, "TOPLEFT", 380, -(y + 4))
        s:SetSize(W - 380, 26)
        local defaut = mode.cle == "pve" and g[3] or ""
        local coul = obj[g[1]] and C.parchemin or C.doux
        s.garder = nil
        s:SetText(obj[g[1]] or defaut)
        s:SetCursorPosition(0)
        s:SetTextColor(coul[1], coul[2], coul[3])
        s.garder = function(t)
            t = (t or ""):match("^%s*(.-)%s*$")
            obj[g[1]] = t ~= "" and t ~= defaut and t or nil
        end
        y = y + 40
    end
    return y
end

function PAGES.race(p)
    local c, race = Carnet(), LaRace()
    local nomRace = UnitRace("player") or race
    local y
    if c.race == race and c.raceTexte then
        y = p:Titre(c.raceTexte[1], 0, c.raceTexte[2])
        local icones = {}
        for _, x in ipairs(ns.CARNET_RACES[race] or {}) do icones[x[1]] = x end
        for _, l in ipairs(c.raceTexte[3]) do
            local x = icones[l[1]]
            local h1 = p:Texte(l[1], 62, y + 11, W - 78, "nom")
            local h2 = p:Texte(l[2], 62, y + 15 + h1, W - 78, "corps")
            local h = math.max(60, h1 + h2 + 27)
            p:Carte(0, y, W, h)
            p:Icone(x and x[2] or QUESTION, 13, y + 13, 34)
            y = y + h + 6
        end
        return y
    end
    local liste = ns.CARNET_RACES[race]
    y = p:Titre("Votre race : " .. nomRace, 0, liste and "Ses capacités, d'après les fichiers du jeu. Celles qui se déclenchent ont leur macro, « Raciale »." or "Le carnet ne connaît pas encore cette race.")
    for _, x in ipairs(liste or {}) do
        local texte
        for _, v in ipairs(x[5]) do
            local pour = #v[1] == 0
            for _, k in ipairs(v[1]) do if k == LaClasse() then pour = true end end
            if pour and not (texte and #v[1] == 0) then texte = v[2] end
        end
        if texte then
            local h1 = p:Texte(x[1] .. "  |cffa08f73" .. (x[3] and "passive" or x[4]:lower()) .. "|r", 62, y + 11, W - 78, "nom")
            local h2 = p:Texte(texte, 62, y + 15 + h1, W - 78, "corps")
            local h = math.max(60, h1 + h2 + 27)
            p:Carte(0, y, W, h)
            p:Icone(x[2], 13, y + 13, 34)
            y = y + h + 6
        end
    end
    return y
end

local SOMMAIRE = {
    { "maintenant", "En ce moment" }, { "macros", "Macros" }, { "talents", "Talents" }, { "combat", "Combat" }, { "rotation", "Rotation", function() return ns.ROTATIONS and ns.ROTATIONS[LaClasse()] end }, { "lieux", "Lieux", function(c) return c.blocs end, function(c) return c.lieux end },
    { "adversaires", "Adversaires", function(c) return c.face end }, { "sorts", "Sorts" }, { "equipement", "Équipement" }, { "race", "Race" },
}

-- ---------------------------------------------------------------------------
-- La fenêtre
-- ---------------------------------------------------------------------------
local function Dessiner(haut)
    local c, mode, _, r = Carnet(), Mode(), DB()
    local classe, race, femme = LaClasse(), LaRace(), UnitSex and UnitSex("player") == 3
    local page = r.page or "maintenant"
    for _, s in ipairs(SOMMAIRE) do if s[1] == page and s[3] and not s[3](c) then page = "maintenant" end end
    -- bannière
    Fen.heros:SetTexture(MEDIA .. mode.fond)
    Fen.titre:SetText("Carnet " .. NOMS_CLASSES[classe][femme and 2 or 1])
    Fen.sous:SetText(("%s, %s de niveau %d"):format(UnitName("player") or "", tostring(UnitRace("player") or ""):lower(), Niveau()))
    local img = IMAGES_RACES[race]
    Fen.portrait:SetTexture(img and MEDIA .. "race-" .. img .. (femme and "-femme" or "-homme") or MEDIA .. "logo")
    Fen.blason:SetTexture(MEDIA .. "classe-" .. NOMS_CLASSES[classe][3])
    local x = 0
    for i, b in ipairs(Fen.modes) do
        local m = c.modes[i]
        b:SetShown(m ~= nil)
        if m then
            b:Regler(m.nom, m == mode and "fort" or "simple", function() r.mode = m.cle Rafraichir(true) end, m.resume and m.nom .. ", " .. m.sorte .. " (" .. m.split .. ")" or "Talents " .. m.split)
            b:SetWidth(math.max(110, math.min(220, b.texte:GetStringWidth() + 32)))
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", Fen.bandeau, "BOTTOMLEFT", 188 + x, 14)
            x = x + b:GetWidth() + 8
        end
    end
    -- sommaire
    local y = 14
    for i, s in ipairs(SOMMAIRE) do
        local b = Fen.menu[i]
        local la = not s[3] or s[3](c)
        b:SetShown(la and true or false)
        if la then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", Fen, "TOPLEFT", 12, -(BANNIERE + 2 + y))
            local ici = s[1] == page
            b.fond:SetShown(ici)
            b.barre:SetShown(ici)
            Police(b.texte, "sous", ici and "clair" or "doux")
            b.texte:SetText(s[4] and s[4](c) or s[2])
            y = y + 36
        end
    end
    -- page
    P:Vider()
    local h = PAGES[page](P)
    P.cadre:SetHeight(math.max(10, h + 20))
    local vue = Fen.defil:GetHeight()
    local max = math.max(0, h + 20 - vue)
    Fen.barre:SetMinMaxValues(0, max)
    Fen.barre:SetShown(max > 1)
    local pos = haut and 0 or math.min(Fen.barre:GetValue() or 0, max)
    Fen.barre:SetValue(pos)
    Fen.defil:SetVerticalScroll(pos)
end

Rafraichir = function(haut)
    if not (Fen and Fen:IsShown()) or Fen.saisie then return end
    Dessiner(haut)
end

Aller = function(page)
    DB().carnet.page = page
    if Fen then Fen.message:SetText("") end
    Rafraichir(true)
end

local function Fabriquer()
    local f = CreateFrame("Frame", "TaverneMacrosCarnet", UIParent)
    Fen = f
    f:Hide()
    f:SetSize(LARGEUR, HAUTEUR)
    local _, r = DB()
    if r.x and r.y then f:SetPoint("CENTER", UIParent, "CENTER", r.x, r.y) else f:SetPoint("CENTER") end
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    tinsert(UISpecialFrames, "TaverneMacrosCarnet") -- Échap le ferme
    Cadre(f, C.nuit, C.bordVif, 2)

    local bandeau = CreateFrame("Frame", nil, f)
    f.bandeau = bandeau
    bandeau:SetPoint("TOPLEFT", 2, -2)
    bandeau:SetSize(LARGEUR - 4, BANNIERE)
    bandeau:EnableMouse(true)
    bandeau:RegisterForDrag("LeftButton")
    bandeau:SetScript("OnDragStart", function() f:StartMoving() end)
    bandeau:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local x, y = f:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if x and ux then DB().carnet.x, DB().carnet.y = x - ux, y - uy end
    end)
    f.heros = bandeau:CreateTexture(nil, "BACKGROUND")
    f.heros:SetAllPoints(bandeau)
    local ombre = bandeau:CreateTexture(nil, "BORDER")
    ombre:SetTexture(MEDIA .. "degrade")
    ombre:SetVertexColor(0.10, 0.06, 0.04, 0.94)
    ombre:SetPoint("TOPLEFT")
    ombre:SetSize(720, BANNIERE)
    local filet = Trait(bandeau, C.bordVif, "ARTWORK")
    filet:SetPoint("BOTTOMLEFT")
    filet:SetPoint("BOTTOMRIGHT")
    filet:SetHeight(2)
    local function Vignette(x, y, t)
        local b = Trait(bandeau, C.lumiere, "ARTWORK")
        b:SetPoint("TOPLEFT", x - 2, -(y - 2))
        b:SetSize(t + 4, t + 4)
        local i = bandeau:CreateTexture(nil, "OVERLAY")
        i:SetPoint("TOPLEFT", x, -y)
        i:SetSize(t, t)
        return i
    end
    f.portrait = Vignette(22, 24, 96)
    f.blason = Vignette(126, 24, 44)
    f.titre = bandeau:CreateFontString(nil, "OVERLAY")
    f.titre:SetPoint("TOPLEFT", 188, -22)
    if f.titre:SetFont(CINZEL, 28, "") == false then f.titre:SetFont(CORPS, 26, "") end
    f.titre:SetTextColor(C.parchemin[1], C.parchemin[2], C.parchemin[3])
    f.sous = bandeau:CreateFontString(nil, "OVERLAY")
    f.sous:SetPoint("TOPLEFT", 189, -60)
    Police(f.sous, "corps", "parchemin")
    f.modes = {}
    for i = 1, 3 do
        f.modes[i] = FaireBouton(bandeau)
        f.modes[i]:SetSize(120, 30)
    end
    local x = FaireBouton(bandeau)
    x:SetSize(28, 28)
    x:SetPoint("TOPRIGHT", -10, -10)
    x:Regler("X", "simple", function() f:Hide() end)

    local cote = Trait(f, C.fond, "BACKGROUND")
    cote:SetDrawLayer("BACKGROUND", 1)
    cote:SetPoint("TOPLEFT", 2, -(BANNIERE + 2))
    cote:SetSize(MENU, HAUTEUR - BANNIERE - 4)
    f.menu = {}
    for i, s in ipairs(SOMMAIRE) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(MENU - 10, 34)
        b.fond = Trait(b, C.vif, "BACKGROUND")
        b.fond:SetAllPoints(b)
        b.barre = Trait(b, C.lumiere, "ARTWORK")
        b.barre:SetPoint("TOPLEFT")
        b.barre:SetPoint("BOTTOMLEFT")
        b.barre:SetWidth(3)
        b.texte = b:CreateFontString(nil, "OVERLAY")
        b.texte:SetPoint("LEFT", 14, 0)
        b.texte:SetPoint("RIGHT", -2, 0)
        b.texte:SetJustifyH("LEFT")
        b.texte:SetWordWrap(false)
        b:SetScript("OnEnter", function(self) self.texte:SetTextColor(C.clair[1], C.clair[2], C.clair[3]) end)
        b:SetScript("OnLeave", function(self) if not self.barre:IsShown() then self.texte:SetTextColor(C.doux[1], C.doux[2], C.doux[3]) end end)
        b:SetScript("OnClick", function() Aller(s[1]) end)
        f.menu[i] = b
    end

    local defil = CreateFrame("ScrollFrame", nil, f)
    f.defil = defil
    defil:SetPoint("TOPLEFT", MENU + 18, -(BANNIERE + 18))
    defil:SetSize(W, HAUTEUR - BANNIERE - 18 - PIED - 6)
    P.cadre = CreateFrame("Frame", nil, defil)
    P.cadre:SetSize(W, 10)
    defil:SetScrollChild(P.cadre)
    local barre = CreateFrame("Slider", nil, f)
    f.barre = barre
    barre:SetOrientation("VERTICAL")
    barre:SetPoint("TOPRIGHT", -9, -(BANNIERE + 18))
    barre:SetSize(10, HAUTEUR - BANNIERE - 18 - PIED - 6)
    local rail = Trait(barre, C.surface, "BACKGROUND")
    rail:SetAllPoints(barre)
    local curseur = barre:CreateTexture(nil, "ARTWORK")
    curseur:SetColorTexture(C.bordVif[1], C.bordVif[2], C.bordVif[3], 1)
    curseur:SetSize(10, 56)
    barre:SetThumbTexture(curseur)
    barre:SetMinMaxValues(0, 0)
    barre:SetValueStep(1)
    barre:SetValue(0)
    barre:SetScript("OnValueChanged", function(_, v) defil:SetVerticalScroll(v) end)
    defil:EnableMouseWheel(true)
    defil:SetScript("OnMouseWheel", function(_, d)
        local mini, maxi = barre:GetMinMaxValues()
        barre:SetValue(math.max(mini, math.min(maxi, barre:GetValue() - d * 60)))
    end)

    f.message = f:CreateFontString(nil, "OVERLAY")
    Police(f.message, "petit", "clair")
    f.message:SetPoint("BOTTOMLEFT", MENU + 18, 9)
    f.message:SetWidth(W)
    f.message:SetJustifyH("LEFT")
    f.message:SetWordWrap(false)
    f:SetScript("OnShow", function()
        Dessiner(true)
        -- à la toute première ouverture, les polices finissent de se charger : les hauteurs sont reprises
        C_Timer.After(0.1, function() Rafraichir() end)
    end)
end

local function Ouvrir(page)
    if not Carnet() then Dire("pas de carnet pour cette classe.") return end
    if not Fen then Fabriquer() end
    if page then
        DB().carnet.page = page
        if Fen:IsShown() then Rafraichir(true) else Fen:Show() end
    elseif Fen:IsShown() then Fen:Hide() else Fen:Show() end
end

-- ---------------------------------------------------------------------------
-- Bouton de la minicarte
-- ---------------------------------------------------------------------------
local bouton
--- Un angle où aucun autre bouton de la minicarte ne se trouve, en partant de la gauche.
local function AngleLibre()
    local mx, my = Minimap:GetCenter()
    local rayon = (Minimap:GetWidth() or 140) / 2 + 6
    local pris = {}
    for _, b in ipairs({ Minimap:GetChildren() }) do
        local l = b ~= bouton and b:IsShown() and b:GetWidth() or 0
        if l >= 16 and l <= 60 then
            local x, y = b:GetCenter()
            if x and mx then pris[#pris + 1] = { x - mx, y - my } end
        end
    end
    for k = 0, 35 do
        local a = 200 + (k % 2 == 0 and 1 or -1) * math.ceil(k / 2) * 10
        local x, y, libre = math.cos(math.rad(a)) * rayon, math.sin(math.rad(a)) * rayon, true
        for _, q in ipairs(pris) do if (q[1] - x) ^ 2 + (q[2] - y) ^ 2 < 34 ^ 2 then libre = false break end end
        if libre then return a end
    end
    return 200
end
local function PlacerBouton()
    DB().carnet.angle = DB().carnet.angle or AngleLibre()
    local a = math.rad(DB().carnet.angle)
    local rayon = (Minimap:GetWidth() or 140) / 2 + 6
    bouton:ClearAllPoints()
    bouton:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * rayon, math.sin(a) * rayon)
end
local function BoutonMinicarte()
    if not Minimap then return end
    if not bouton then
        bouton = CreateFrame("Button", "TaverneMacrosBouton", Minimap)
        bouton:SetSize(32, 32)
        bouton:SetFrameStrata("MEDIUM")
        bouton:SetFrameLevel(8)
        local logo = bouton:CreateTexture(nil, "BACKGROUND")
        logo:SetTexture(MEDIA .. "logo")
        logo:SetSize(20, 20)
        logo:SetPoint("CENTER")
        local tour = bouton:CreateTexture(nil, "OVERLAY")
        tour:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        tour:SetSize(54, 54)
        tour:SetPoint("TOPLEFT")
        bouton:RegisterForClicks("LeftButtonUp")
        bouton:RegisterForDrag("LeftButton")
        bouton:SetScript("OnClick", function() Ouvrir() end)
        bouton:SetScript("OnEnter", function(self) Bulle(self, "Carnet de la Taverne", "Clic : ouvrir le carnet de votre personnage.\nGlisser : déplacer ce bouton.\n/tm bouton : le cacher.", true) end)
        bouton:SetScript("OnLeave", FinBulle)
        bouton:SetScript("OnDragStart", function(self)
            self:SetScript("OnUpdate", function()
                local mx, my = Minimap:GetCenter()
                local e = Minimap:GetEffectiveScale()
                local cx, cy = GetCursorPosition()
                DB().carnet.angle = math.deg(math.atan2(cy / e - my, cx / e - mx))
                PlacerBouton()
            end)
        end)
        bouton:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    end
    PlacerBouton()
    bouton:SetShown(not DB().carnet.sansBouton)
end
_G.TaverneMacros_Compartiment = function() Ouvrir() end -- menu des addons du jeu, s'il existe

-- ---------------------------------------------------------------------------
-- Commandes et événements
-- ---------------------------------------------------------------------------
local VERS = { carnet = "maintenant", maintenant = "maintenant", macros = "macros", talents = "talents", talent = "talents", combat = "combat", rotation = "rotation", lieux = "lieux", adversaires = "adversaires",
    sorts = "sorts", equipement = "equipement", ["équipement"] = "equipement", race = "race" }
local suite = SlashCmdList.TAVERNEMACROS
SlashCmdList.TAVERNEMACROS = function(msg, ...)
    local cmd = tostring(msg or ""):lower():match("^%s*(.-)%s*$")
    if cmd == "" then Ouvrir()
    elseif VERS[cmd] then Ouvrir(VERS[cmd])
    elseif cmd == "bouton" then
        local _, r = DB()
        r.sansBouton = not r.sansBouton or nil
        BoutonMinicarte()
        Dire(r.sansBouton and "bouton caché. /tm bouton le remet." or "bouton affiché près de la minicarte.")
    else
        local a = suite(msg, ...)
        Rafraichir()
        return a
    end
end

--- Au passage de niveau : ce que le carnet peut faire tout de suite. TaverneRoutes prévient déjà pour les talents.
local function Annoncer()
    local e = Talents()
    if not (e and e.libres > 0) or type(_G.TaverneRoutes) == "table" then return end
    local suite2 = Plan(Mode(), e).suite
    if suite2[1] then Dire(("%s à placer : %s. « /tm talents » s'en charge."):format(e.libres == 1 and "un point de talent" or e.libres .. " points de talent", PhraseSuite(suite2, e.libres))) end
end

local f = CreateFrame("Frame")
local prevu, pret = false, false
for _, ev in ipairs({ "PLAYER_LOGIN", "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "UPDATE_MACROS", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_ENABLED", "CHARACTER_POINTS_CHANGED",
    "TRAIT_CONFIG_UPDATED", "TRAIT_TREE_CURRENCY_INFO_UPDATED", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" }) do pcall(f.RegisterEvent, f, ev) end
f:SetScript("OnEvent", function(_, ev)
    if ev == "PLAYER_LOGIN" then
        pret = true
        C_Timer.After(3, BoutonMinicarte) -- après les autres addons, pour prendre une place libre
        local _, r = DB()
        if not r.dit and Carnet() then
            r.dit = true
            C_Timer.After(6, function() Dire("votre carnet est prêt. Tapez /tm, ou cliquez sur le logo de la Taverne près de la minicarte.") end)
        end
        return
    end
    if not pret or not Carnet() then return end
    if ev == "PLAYER_LEVEL_UP" then C_Timer.After(2, Annoncer) end
    if prevu then return end
    prevu = true
    -- après les modules, qui créent leurs macros 2 s après un sort appris
    C_Timer.After(0.3, function()
        prevu = false
        if ev == "SPELLS_CHANGED" or ev == "BAG_UPDATE_DELAYED" or ev == "PLAYER_REGEN_ENABLED" then pcall(MettreAJour) end
        if DB().carnet.creer and not Mode().cmd and not EnCombat() then pcall(CreerGenerales, Mode()) end
        if DB().carnet.suivre then pcall(Poser, true) end
        Rafraichir()
    end)
end)

ns.Carnet = { Ouvrir = Ouvrir, Aller = function(p) Aller(p) end, Mode = Mode, Listes = Listes, Etat = Etat, Creer = Creer, Supprimer = Supprimer, CreerTout = CreerTout, RetirerListe = RetirerListe,
    Talents = Talents, Plan = Plan, Placer = Placer, SortsDuMaitre = SortsDuMaitre, CreerEtPoser = CreerEtPoser, RetirerDesBarres = RetirerDesBarres, Poser = Poser, Cases = Cases, PAGES = PAGES,
    Rotation = { Spec = SpecRotation, SpecDuMode = SpecDuMode, PalierAu = PalierAu, Etape = EtapeRotation, DuMoment = RotationDuMoment } }
