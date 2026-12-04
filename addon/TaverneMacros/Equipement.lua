-- TaverneMacros : macros d'équipement et de sacs, écrites pour chaque personnage d'après ce qu'il porte et ce qu'il a
-- dans ses sacs (armes mémorisées, poisons, nourriture, mana, canne à pêche, monture). Les objets sont désignés par
-- leur identifiant (item:12345) et les types par leur nom dans la langue du client, lus dans le jeu : rien n'est
-- deviné, rien ne dépend d'une liste d'identifiants (Forever en a renuméroté une partie).
-- Une macro installée se met à jour seule quand les sacs, l'équipement ou les sorts changent, hors combat.
-- Fichier à part : scripts/addon-macros.py du site réécrit Macros.lua, jamais celui-ci.
local _, ns = ...
local unpack = unpack or table.unpack

local E = {}
ns.Equipement = E

-- ---------------------------------------------------------------------------
-- Lecture du jeu (prudente : chaque appel peut manquer selon la version du client)
-- ---------------------------------------------------------------------------

local function InfosObjet(id)
    if not id then return nil end
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not f then return nil end
    local nom, _, _, _, niveauMin, _, sousType, _, _, _, _, classe, sousClasse = f(id)
    if not nom then return nil end
    return { id = id, nom = nom, niveau = niveauMin or 0, sousType = sousType, classe = classe, sousClasse = sousClasse }
end

local function ClasseObjet(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if f and id then
        local _, _, sousType, _, _, classe, sousClasse = f(id)
        if classe then return classe, sousClasse, sousType end
    end
    local i = InfosObjet(id)
    if i then return i.classe, i.sousClasse, i.sousType end
end

local function SortObjet(id)
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not (f and id) then return nil end
    return f(id)
end

local function Porte(slot)
    return GetInventoryItemID and GetInventoryItemID("player", slot) or nil
end

local function NbEmplacements(sac)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(sac) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(sac) or 0
end

local function ObjetSac(sac, place)
    if C_Container and C_Container.GetContainerItemID then return C_Container.GetContainerItemID(sac, place) end
    return GetContainerItemID and GetContainerItemID(sac, place) or nil
end

--- Objets des sacs (une entrée par identifiant), avec leurs informations.
local function ObjetsDesSacs()
    local vus, out = {}, {}
    for sac = 0, (NUM_BAG_SLOTS or 4) do
        for place = 1, NbEmplacements(sac) do
            local id = ObjetSac(sac, place)
            if id and not vus[id] then
                vus[id] = true
                local i = InfosObjet(id)
                if i then out[#out + 1] = i end
            end
        end
    end
    return out
end

--- Le meilleur objet des sacs qui répond au filtre : niveau requis le plus haut, puis identifiant le plus haut.
local function Meilleur(objets, filtre)
    local best
    for _, o in ipairs(objets) do
        if filtre(o) and (not best or o.niveau > best.niveau or (o.niveau == best.niveau and o.id > best.id)) then best = o end
    end
    return best
end

local function Commence(nom, ...)
    nom = (nom or ""):lower()
    for i = 1, select("#", ...) do
        if nom:find(select(i, ...), 1, true) == 1 then return true end
    end
    return false
end

local function Contient(nom, ...)
    nom = (nom or ""):lower()
    for i = 1, select("#", ...) do
        if nom:find(select(i, ...), 1, true) then return true end
    end
    return false
end

local function NomSort(id, secours)
    local nom = GetSpellInfo and GetSpellInfo(id)
    if (not nom or nom == "") and C_Spell and C_Spell.GetSpellName then nom = C_Spell.GetSpellName(id) end
    return (nom and nom ~= "") and nom or secours
end

local function Connu(id)
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    return IsSpellKnown and IsSpellKnown(id) or false
end

local function DB()
    if type(TaverneMacrosDB) ~= "table" then TaverneMacrosDB = {} end
    return TaverneMacrosDB
end

--- Macro qui ne fait qu'expliquer ce qui manque (elle se remplit seule dès que c'est réglé).
local function Manque(texte)
    return ('/run print("|cffe3c27aTaverneMacros|r : %s")'):format(texte:gsub('"', "'"))
end

-- ---------------------------------------------------------------------------
-- Jeux d'armes mémorisés : /tm armes 1 et /tm armes 2
-- ---------------------------------------------------------------------------

local SLOTS = { 16, 17 } -- main droite, main gauche (arme ou bouclier)

function E.Memoriser(n)
    local jeu = { [16] = Porte(16), [17] = Porte(17) }
    if not jeu[16] then return false, "aucune arme en main droite" end
    DB().armes = DB().armes or {}
    DB().armes[n] = jeu
    return true, jeu
end

function E.Jeu(n) return DB().armes and DB().armes[n] end

local function NomsJeu(jeu)
    local t = {}
    for _, s in ipairs(SLOTS) do
        local i = jeu and jeu[s] and InfosObjet(jeu[s])
        if i then t[#t + 1] = i.nom end
    end
    return #t > 0 and table.concat(t, " + ") or "rien"
end
E.NomsJeu = NomsJeu

local function TypesJeu(jeu)
    local t = {}
    for _, s in ipairs(SLOTS) do
        local _, _, sousType = ClasseObjet(jeu[s])
        if sousType then t[sousType] = true end
    end
    return t
end

--- Type d'arme porté par un seul des deux jeux : la macro sait ainsi lequel est en main.
--- Rend le type et le jeu qui le porte (1 ou 2), ou nil si les deux jeux ont les mêmes types.
--- La main gauche passe d'abord : bouclier, arme secondaire.
local function TypeDistinctif(j1, j2)
    local t1, t2 = TypesJeu(j1), TypesJeu(j2)
    for _, s in ipairs({ 17, 16 }) do
        local _, _, st = ClasseObjet(j2[s])
        if st and not t1[st] then return st, 2 end
    end
    for _, s in ipairs({ 17, 16 }) do
        local _, _, st = ClasseObjet(j1[s])
        if st and not t2[st] then return st, 1 end
    end
end

--- Lignes /equipslot : « quand cond est vraie, mettre le jeu A, sinon le jeu B », emplacement par emplacement.
local function LignesBascule(cond, versA, versB)
    local l = {}
    for _, s in ipairs(SLOTS) do
        local a, b = versA[s], versB[s]
        if a and b then l[#l + 1] = ("/equipslot [%s] %d item:%d; %d item:%d"):format(cond, s, a, s, b)
        elseif a then l[#l + 1] = ("/equipslot [%s] %d item:%d"):format(cond, s, a)
        elseif b then l[#l + 1] = ("/equipslot [no%s] %d item:%d"):format(cond, s, b) end
    end
    return l
end

function E.Armes()
    local j1, j2 = E.Jeu(1), E.Jeu(2)
    if not (j1 and j2) then return Manque("mémorisez vos deux jeux d'armes : équipez le premier, /tm armes 1 ; puis le second, /tm armes 2.") end
    local t, porteur = TypeDistinctif(j1, j2)
    local l = { "#showtooltip item:" .. (j2[16] or j1[16]) }
    if t then
        -- le type distinctif est porté : on bascule vers l'autre jeu
        local cond = "equipped:" .. t
        local versA, versB = porteur == 2 and j1 or j2, porteur == 2 and j2 or j1
        for _, x in ipairs(LignesBascule(cond, versA, versB)) do l[#l + 1] = x end
    else
        -- mêmes types d'armes dans les deux jeux : un appui met le jeu 1, Maj + appui le jeu 2
        for _, x in ipairs(LignesBascule("mod:shift", j2, j1)) do l[#l + 1] = x end
    end
    return table.concat(l, "\n")
end

-- Guerrier : posture et armes d'un seul appui. Le jeu qui porte un bouclier est celui du tank.
local function EstBouclier(id)
    local classe, sousClasse = ClasseObjet(id)
    return classe == 4 and sousClasse == 6
end

function E.TankDps()
    local j1, j2 = E.Jeu(1), E.Jeu(2)
    if not (j1 and j2) then return Manque("mémorisez vos armes : le jeu avec bouclier et l'autre (/tm armes 1, /tm armes 2).") end
    local tank, dps
    if EstBouclier(j1[17]) then tank, dps = j1, j2 elseif EstBouclier(j2[17]) then tank, dps = j2, j1 end
    if not tank then return Manque("aucun des deux jeux d'armes ne porte de bouclier : mémorisez-en un avec bouclier.") end
    local _, _, bouclier = ClasseObjet(tank[17])
    local cond = "equipped:" .. bouclier
    local defensive = NomSort(71, "Posture défensive")
    local attaque = Connu(2458) and NomSort(2458, "Posture berserker") or NomSort(2457, "Posture de combat")
    local l = { "#showtooltip", ("/cast [%s] %s; %s"):format(cond, attaque, defensive) }
    for _, x in ipairs(LignesBascule(cond, dps, tank)) do l[#l + 1] = x end
    return table.concat(l, "\n")
end

-- ---------------------------------------------------------------------------
-- Sacs : poisons, repas, mana, pêche, monture
-- ---------------------------------------------------------------------------

local POISONS = {
    instant = { "poison instantané", "instant poison" },
    mortel = { "poison mortel", "deadly poison" },
    affaiblissant = { "poison affaiblissant", "crippling poison" },
    esprit = { "poison de distraction mentale", "mind-numbing poison" },
    douloureux = { "poison douloureux", "wound poison" },
}

local function MeilleurPoison(objets, sorte)
    return Meilleur(objets, function(o) return Commence(o.nom, unpack(POISONS[sorte])) end)
end

--- Poison sur une arme (16 main droite, 17 main gauche) : appui instantané, Maj mortel, Ctrl affaiblissant,
--- Alt distraction mentale (douloureux à défaut). Le jeu demande de confirmer s'il remplace un poison déjà posé.
function E.Poison(slot)
    local objets = ObjetsDesSacs()
    local choix = {
        { "mod:shift", MeilleurPoison(objets, "mortel") },
        { "mod:ctrl", MeilleurPoison(objets, "affaiblissant") },
        { "mod:alt", MeilleurPoison(objets, "esprit") or MeilleurPoison(objets, "douloureux") },
    }
    local defaut = MeilleurPoison(objets, "instant") or MeilleurPoison(objets, "mortel")
    local parts = {}
    for _, c in ipairs(choix) do
        if c[2] and not (defaut and c[2].id == defaut.id) then parts[#parts + 1] = ("[%s] item:%d"):format(c[1], c[2].id) end
    end
    if defaut then parts[#parts + 1] = "item:" .. defaut.id end
    if #parts == 0 then return Manque("aucun poison dans vos sacs : la macro se remplira dès que vous en aurez.") end
    return ("#showtooltip\n/use %s\n/use %d"):format(table.concat(parts, "; "), slot)
end

local function SortDe(o)
    return (SortObjet(o.id) or ""):lower()
end

--- Repas : la meilleure nourriture (appui) ou boisson (Maj) des sacs, l'invoquée d'abord.
function E.Repas()
    local objets = ObjetsDesSacs()
    local function choisir(motsSort)
        local function ok(o) return Commence(SortDe(o), unpack(motsSort)) end
        return Meilleur(objets, function(o) return ok(o) and Contient(o.nom, "invoqu", "conjured") end) or Meilleur(objets, ok)
    end
    local manger = choisir({ "nourriture", "food", "rafraîchissement", "refreshment" })
    local boire = choisir({ "boisson", "drink", "rafraîchissement", "refreshment" })
    if not (manger or boire) then return Manque("ni nourriture ni boisson dans vos sacs.") end
    local parts = {}
    if boire then parts[#parts + 1] = (manger and "[mod:shift] " or "") .. "item:" .. boire.id end
    if manger then parts[#parts + 1] = "item:" .. manger.id end
    return "#showtooltip\n/use " .. table.concat(parts, "; ")
end

--- Mana : la meilleure potion de mana (appui) et la pierre de mana du mage (Maj), sans les huiles d'arme.
function E.Mana()
    local objets = ObjetsDesSacs()
    local function mana(o) return o.classe == 0 and Contient(o.nom, "mana") and not Contient(o.nom, "huile", "oil") and SortObjet(o.id) end
    local pierre = Meilleur(objets, function(o) return mana(o) and Contient(o.nom, "agate", "jade", "citrine", "rubis", "ruby") end)
    local potion = Meilleur(objets, function(o) return mana(o) and Contient(o.nom, "potion") end)
    if not (pierre or potion) then return Manque("aucune potion ni pierre de mana dans vos sacs.") end
    if pierre and potion then return ("#showtooltip\n/use [mod:shift] item:%d; item:%d"):format(pierre.id, potion.id) end
    return "#showtooltip\n/use item:" .. (potion or pierre).id
end

--- Pêche : un appui équipe la canne, le suivant pêche ; Maj remet le jeu d'armes 1.
function E.Peche()
    local canne
    if Porte(16) and select(1, ClasseObjet(Porte(16))) == 2 and select(2, ClasseObjet(Porte(16))) == 20 then canne = Porte(16) end
    if not canne then
        local o = Meilleur(ObjetsDesSacs(), function(o) return o.classe == 2 and o.sousClasse == 20 end)
        canne = o and o.id
    end
    if not canne then return Manque("aucune canne à pêche dans vos sacs ni en main.") end
    local _, _, typeCanne = ClasseObjet(canne)
    local peche = NomSort(7620, GetLocale and GetLocale():sub(1, 2) == "fr" and "Pêche" or "Fishing")
    local l = { "#showtooltip " .. peche }
    local j1 = E.Jeu(1)
    if j1 then
        for _, s in ipairs(SLOTS) do
            if j1[s] then l[#l + 1] = ("/equipslot [mod:shift] %d item:%d"):format(s, j1[s]) end
        end
    end
    l[#l + 1] = ("/equip [nomod,noequipped:%s] item:%d"):format(typeCanne, canne)
    l[#l + 1] = ("/cast [nomod,equipped:%s] %s"):format(typeCanne, peche)
    return table.concat(l, "\n")
end

--- Monture : celle choisie par /tm monture (objet ou sort), sinon la première monture des sacs ; descend si monté.
function E.Monture()
    local m = DB().monture
    local ligne
    if m and m.sort then
        ligne = "/cast [nomounted,outdoors] " .. NomSort(m.sort, m.nom or "")
    elseif m and m.objet then
        ligne = "/use [nomounted,outdoors] item:" .. m.objet
    else
        local o = Meilleur(ObjetsDesSacs(), function(o) return o.classe == 15 and o.sousClasse == 5 end)
        if o then ligne = "/use [nomounted,outdoors] item:" .. o.id end
    end
    if not ligne then return Manque("choisissez votre monture : /tm monture puis Maj + clic sur la monture (sac ou grimoire).") end
    return "#showtooltip\n/dismount [mounted]\n" .. ligne
end

--- /tm monture <lien d'objet ou de sort> : retient la monture du personnage.
function E.ChoisirMonture(texte)
    texte = texte or ""
    local objet = tonumber(texte:match("item:(%d+)"))
    local sort = tonumber(texte:match("spell:(%d+)"))
    if objet then DB().monture = { objet = objet }
    elseif sort then DB().monture = { sort = sort, nom = texte:match("%[(.-)%]") }
    elseif texte == "" then DB().monture = nil
    else return false end
    return true
end

-- ---------------------------------------------------------------------------
-- Les macros : `construire` écrit le corps au moment de l'installation et à chaque mise à jour
-- ---------------------------------------------------------------------------

ns.MACROS_EQUIPEMENT = {
    { nom = "Armes", construire = E.Armes, aide = "bascule entre vos deux jeux d'armes, mémorisés par /tm armes 1 et /tm armes 2 (arme à deux mains, une main et bouclier, deux armes…)" },
    { nom = "Tank/DPS", construire = E.TankDps, classes = { WARRIOR = true }, aide = "posture défensive et jeu avec bouclier, ou posture d'attaque et l'autre jeu, d'un seul appui" },
    { nom = "Poison MD", construire = function() return E.Poison(16) end, classes = { ROGUE = true }, aide = "poison sur la main droite : instantané · Maj : mortel · Ctrl : affaiblissant · Alt : distraction mentale" },
    { nom = "Poison MG", construire = function() return E.Poison(17) end, classes = { ROGUE = true }, aide = "poison sur la main gauche : instantané · Maj : mortel · Ctrl : affaiblissant · Alt : distraction mentale" },
    { nom = "Repas", construire = E.Repas, aide = "la meilleure nourriture de vos sacs, l'invoquée d'abord · Maj : la meilleure boisson" },
    { nom = "Mana", construire = E.Mana, classes = { PALADIN = true, HUNTER = true, PRIEST = true, SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true }, aide = "la meilleure potion de mana de vos sacs · Maj : votre pierre de mana" },
    { nom = "Pêche", construire = E.Peche, aide = "équipe votre canne, puis pêche · Maj : remet votre jeu d'armes 1" },
    { nom = "Monture", construire = E.Monture, aide = "monte ou descend (votre monture : /tm monture et Maj + clic dessus, sinon celle des sacs)" },
    { nom = "Bijoux", modele = "#showtooltip\n/use [mod:shift] 14; 13", aide = "utilise votre premier bijou · Maj : le second" },
}
for _, m in ipairs(ns.MACROS_EQUIPEMENT) do m.modele = m.modele or "" end
