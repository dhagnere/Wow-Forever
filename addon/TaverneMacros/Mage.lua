--[[----------------------------------------------------------------------------
    TaverneMacros 2.8.0 (26/12/2026) : macros du mage, Feu en PvE (« PvE … »), Givre en PvP (« PvP … ») et farm de
    zone en Givre (« AoE … »).

      /tm mage            macros communes + jeu de la spécialisation active (Givre tant qu'aucun talent ne tranche)
      /tm mage feu        macros communes + jeu Feu (PvE)
      /tm mage givre      macros communes + jeu Givre (PvP)
      /tm mage aoe        macros communes + jeu de farm de zone, dans l'onglet général (à demander : l'addon ne peut
                          pas distinguer ce build de celui du PvP, tous deux en Givre)
      /tm mage tout       les trois jeux : Feu et Givre tiennent ensemble dans les 18 places du personnage
      /tm mage retirer    supprime ces macros, et elles seules

    Rien n'est créé avant la première commande. Ensuite, une macro arrive quand son sort est appris, hors combat, et
    le jeu de l'autre spécialisation s'ajoute quand on l'active : aucune macro n'est retirée au passage, les barres
    restent en place. Une macro supprimée à la main n'est pas recréée d'office.

    Les macros communes (« M … ») vont dans l'onglet général : 120 places, partagées entre les personnages.
    La raciale, le burst et les téléportations suivent la race et la faction du personnage.
------------------------------------------------------------------------------]]
local _, ns = ...
local TM = _G.TaverneMacros
if not (TM and ns.MACROS and ns.MACROS.MAGE) then return end

local QUESTION = 134400
local E = ns.Equipement
local SORTS = {
    ["Ice Lance"] = { 1312002, "Javelot de glace" },
    ["Conjure Mana Citrine"] = { 10053, "Invocation d'une citrine de mana" },
    ["Conjure Mana Ruby"] = { 10054, "Invocation d'un rubis de mana" },
}
for cle, s in pairs(SORTS) do ns.SORTS[cle] = ns.SORTS[cle] or s end

local function ConnuId(id)
    return (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) or false
end

local function Connu(cle)
    if not cle then return true end
    local s = ns.SORTS[cle]
    if not s then return false end
    if ConnuId(s[1]) then return true end
    -- recherche par nom : ne répond que pour un sort du grimoire
    local nom = TM.Corps("{" .. cle .. "}")
    if GetSpellInfo then return GetSpellInfo(nom) ~= nil end
    return C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(nom) ~= nil or false
end

-- le dernier palier dont tous les sorts sont connus (à défaut, le premier)
local function Paliers(liste)
    return function()
        local choisi = liste[1]
        for _, modele in ipairs(liste) do
            local ok = true
            for cle in modele:gmatch("{([^}]+)}") do if not Connu(cle) then ok = false break end end
            if ok then choisi = modele end
        end
        return TM.Corps(choisi)
    end
end

local function Rang(n) return ("(%s %d)"):format(RANK or "Rang", n) end

-- ---------------------------------------------------------------------------
-- Race : raciale de défense, sa variante sous Maj, et raciale de burst
-- ---------------------------------------------------------------------------
local RACES = {
    Scourge = { sort = "Will of the Forsaken", maj = "Cannibalize" },
    Gnome = { sort = "Escape Artist", maj = "Eureka!", burst = "Eureka!" },
    Orc = { sort = "Shatter Curse", maj = "Blood Fury", burst = "Blood Fury" },
    Troll = { sort = "Rapid Regeneration", maj = "Berserking", burst = "Berserking" },
    Human = { sort = "Will to Survive", maj = "Perception" },
}
local function Race() return RACES[select(2, UnitRace("player")) or ""] or {} end

local function Burst(cle)
    return function()
        local r = Race().burst
        return TM.Corps("#showtooltip {" .. cle .. "}\n/use 13\n/use 14\n" .. (r and "/cast {" .. r .. "}\n" or "") .. "/cast {" .. cle .. "}")
    end
end

-- ---------------------------------------------------------------------------
-- Les macros. sort : celui qui doit être appris pour que la macro soit créée
-- ---------------------------------------------------------------------------
ns.MACROS_MAGE_FEU = {
    { nom = "PvE Boule", sort = "Fireball", modele = "#showtooltip\n/cast [mod:shift] {Pyroblast}; {Fireball}", aide = "PvE Feu : Boule de feu · Maj : Explosion pyrotechnique (à 3 charges de Réchauffement)" },
    { nom = "PvE Burst", sort = "Combustion", construire = Burst("Combustion"), aide = "PvE Feu : bijoux, raciale de burst et Combustion, à 5 charges de vulnérabilité" },
    { nom = "PvE Brûlure", sort = "Scorch", construire = function() return TM.Corps("#showtooltip {Scorch}\n/cast [mod:shift] {Scorch}" .. Rang(1) .. "; {Scorch}") end, aide = "PvE Feu : Brûlure · Maj : rang 1, pour économiser le mana" },
    { nom = "PvE Trait", sort = "Fire Blast", modele = "#showtooltip {Fire Blast}\n/cast [@mouseover,harm,nodead][] {Fire Blast}", aide = "PvE Feu : Trait de feu sur l'ennemi survolé, sinon votre cible" },
    { nom = "PvE Zone", sort = "Flamestrike", aide = "PvE Feu : Blizzard sous le curseur · Maj : Choc de flammes", construire = Paliers({
        "#showtooltip\n/cast [@cursor] {Flamestrike}",
        "#showtooltip\n/cast [mod:shift,@cursor] {Flamestrike}; [@cursor] {Blizzard}",
    }) },
    { nom = "PvE Vague", sort = "Blast Wave", modele = "#showtooltip\n/cast [mod:shift] {Cone of Cold}; {Blast Wave}", aide = "PvE Feu : Vague explosive · Maj : Cône de froid" },
    { nom = "PvE Mouton", sort = "Polymorph", modele = "#showtooltip {Polymorph}\n/focus [@focus,noexists][@focus,dead] target\n/cast [@focus,harm,nodead][] {Polymorph}", aide = "PvE : votre cible devient la focalisation, puis Métamorphose dessus sans quitter le boss" },
}

ns.MACROS_MAGE_GIVRE = {
    { nom = "PvP Éclair", sort = "Frostbolt", construire = function() return TM.Corps("#showtooltip {Frostbolt}\n/cast [mod:shift] {Frostbolt}" .. Rang(1) .. "; {Frostbolt}") end, aide = "PvP Givre : Eclair de givre · Maj : rang 1, juste pour ralentir" },
    { nom = "PvP Burst", sort = "Frostbolt", construire = Burst("Frostbolt"), aide = "PvP Givre : bijoux, raciale de burst et Eclair de givre sur cible gelée, puis Javelot de glace" },
    { nom = "PvP Javelot", sort = "Ice Lance", modele = "#showtooltip {Ice Lance}\n/cancelaura {Ice Block}\n/cast {Ice Lance}", aide = "PvP Givre : Javelot de glace, sort aussi du Bloc de glace" },
    { nom = "PvP Nova", sort = "Frost Nova", modele = "#showtooltip\n/stopcasting\n/cast [mod:shift] {Cone of Cold}; {Frost Nova}", aide = "PvP Givre : Nova de givre immédiate · Maj : Cône de froid" },
    { nom = "PvP Mouton", sort = "Polymorph", construire = function()
        -- rang 2 pas encore appris : une séquence resterait bloquée dessus
        if not ConnuId(12824) then return TM.Corps("#showtooltip {Polymorph}\n/cast [@focus,harm,nodead][] {Polymorph}") end
        return TM.Corps("#showtooltip {Polymorph}\n/castsequence [@focus,harm,nodead][] reset=15 {Polymorph}" .. Rang(1) .. ", {Polymorph}" .. Rang(2))
    end, aide = "PvP : Métamorphose rang 1 puis 2 sur la focalisation, sinon votre cible" },
    { nom = "PvP Bloc", sort = "Ice Block", modele = "#showtooltip {Ice Block}\n/cancelaura [mod:shift] {Ice Block}\n/stopmacro [mod:shift]\n/stopcasting\n/cast {Ice Block}", aide = "PvP Givre : Bloc de glace immédiat · Maj : en sortir" },
    { nom = "PvP Barrière", sort = "Mana Shield", aide = "PvP Givre : Barrière de glace · Maj : Bouclier de mana", construire = Paliers({
        "#showtooltip\n/stopcasting\n/cast {Mana Shield}",
        "#showtooltip\n/stopcasting\n/cast [mod:shift] {Mana Shield}; {Ice Barrier}",
    }) },
    { nom = "PvP Reset", sort = "Cold Snap", modele = "#showtooltip {Cold Snap}\n/stopcasting\n/cast {Cold Snap}", aide = "PvP Givre : Morsure du froid, pour un second Bloc de glace" },
    { nom = "PvP Raciale", sort = function() return Race().sort end, construire = function()
        local r = Race()
        if not r.sort then return "#showtooltip" end
        return TM.Corps("#showtooltip\n/stopcasting\n/cast [mod:shift] {" .. r.maj .. "}; {" .. r.sort .. "}")
    end, aide = "PvP : votre raciale de défense · Maj : l'autre raciale active" },
    { nom = "PvP Détection", sort = "Arcane Explosion", construire = function() return TM.Corps("#showtooltip {Arcane Explosion}\n/cast {Arcane Explosion}" .. Rang(1)) end, aide = "PvP : Explosion des arcanes rang 1, contre le camouflage" },
    { nom = "PvP Cible", modele = "/cleartarget [dead]\n/targetenemyplayer", aide = "PvP : cible le joueur ennemi le plus proche" },
}

-- farm de zone : onglet général, les 18 places du personnage sont prises par les deux autres jeux
ns.MACROS_MAGE_AOE = {
    { nom = "AoE Blizzard", sort = "Blizzard", construire = function() return TM.Corps("#showtooltip {Blizzard}\n/cast [mod:shift,@cursor] {Blizzard}" .. Rang(1) .. "; [@cursor] {Blizzard}") end },
    { nom = "AoE Nova", sort = "Frost Nova", modele = "#showtooltip\n/stopcasting\n/cast [mod:shift] {Cone of Cold}; {Frost Nova}" },
    { nom = "AoE Choc", sort = "Flamestrike", construire = function() return TM.Corps("#showtooltip {Flamestrike}\n/cast [mod:shift,@cursor] {Flamestrike}" .. Rang(1) .. "; [@cursor] {Flamestrike}") end },
    { nom = "AoE Explosion", sort = "Arcane Explosion", construire = function() return TM.Corps("#showtooltip {Arcane Explosion}\n/cast [mod:shift] {Arcane Explosion}" .. Rang(1) .. "; {Arcane Explosion}") end },
    { nom = "AoE Barrière", sort = "Frost Armor", construire = Paliers({
        "#showtooltip\n/cast {Frost Armor}",
        "#showtooltip\n/cast {Ice Armor}",
        "#showtooltip\n/cast [mod:shift] {Ice Armor}; {Ice Barrier}",
    }) },
    { nom = "AoE Bloc", sort = "Ice Block", modele = "#showtooltip {Ice Block}\n/stopcasting\n/cast {Ice Block}" },
    { nom = "AoE Sortie", sort = "Blink", modele = "#showtooltip {Blink}\n/stopcasting\n/cancelaura {Ice Block}\n/cast {Blink}" },
    { nom = "AoE Reset", sort = "Cold Snap", modele = "#showtooltip {Cold Snap}\n/stopcasting\n/cast {Cold Snap}" },
    { nom = "AoE Mouton", sort = "Polymorph", modele = "#showtooltip {Polymorph}\n/cast [@mouseover,harm,nodead][] {Polymorph}" },
}

local function PierreConnue()
    for _, cle in ipairs({ "Conjure Mana Ruby", "Conjure Mana Citrine", "Conjure Mana Jade", "Conjure Mana Agate" }) do
        if Connu(cle) then return cle end
    end
end

ns.MACROS_MAGE_COMMUNES = {
    { nom = "M Contresort", sort = "Counterspell", modele = "#showtooltip {Counterspell}\n/stopcasting\n/cast [nomod,@focus,harm,nodead][] {Counterspell}" },
    { nom = "M Transfert", sort = "Blink", modele = "#showtooltip {Blink}\n/stopcasting\n/cast {Blink}" },
    { nom = "M Focus", modele = "/clearfocus [mod:shift]\n/stopmacro [mod:shift]\n/focus [@mouseover,exists] mouseover; target" },
    { nom = "M Malédiction", sort = "Remove Lesser Curse", modele = "#showtooltip {Remove Lesser Curse}\n/cast [@mouseover,help,nodead][help,nodead][@player] {Remove Lesser Curse}" },
    { nom = "M Intelligence", sort = "Arcane Intellect", construire = Paliers({
        "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Arcane Intellect}",
        "#showtooltip\n/cast [mod:shift] {Arcane Brilliance}; [@mouseover,help,nodead][help,nodead][@player] {Arcane Intellect}",
    }) },
    { nom = "M Armure", sort = "Frost Armor", construire = Paliers({
        "#showtooltip\n/cast {Frost Armor}",
        "#showtooltip\n/cast {Ice Armor}",
        "#showtooltip\n/cast [mod:shift] {Ice Armor}; {Mage Armor}",
    }) },
    { nom = "M Gardien", sort = "Fire Ward", modele = "#showtooltip\n/cast [mod:shift] {Frost Ward}; {Fire Ward}" },
    { nom = "M Évocation", sort = "Evocation", modele = "#showtooltip {Evocation}\n/cast [nochanneling:{Evocation}] {Evocation}" },
    { nom = "M Baguette", sort = "Shoot", modele = "#showtooltip {Shoot}\n/cast !{Shoot}" },
    { nom = "M Invocations", sort = "Conjure Water", construire = function()
        local p = PierreConnue()
        return TM.Corps("#showtooltip\n/cast [mod:shift] {Conjure Food}; " .. (p and "[mod:ctrl] {" .. p .. "}; " or "") .. "{Conjure Water}")
    end },
    -- boisson et nourriture ensemble, d'après les sacs
    { nom = "M Repas", construire = function()
        local corps = E.Repas()
        local boire, manger = corps:match("%[mod:shift%] item:(%d+); item:(%d+)")
        if boire then return ("#showtooltip item:%s\n/use item:%s\n/use item:%s"):format(boire, boire, manger) end
        return corps
    end },
    { nom = "M Mana", sort = "Conjure Mana Agate", construire = function() return E.Mana() end },
    { nom = "M Téléport H", faction = "Horde", sort = "Teleport: Orgrimmar", modele = "#showtooltip\n/cast [mod:shift] {Teleport: Undercity}; [mod:ctrl] {Teleport: Thunder Bluff}; {Teleport: Orgrimmar}" },
    { nom = "M Téléport A", faction = "Alliance", sort = "Teleport: Stormwind", modele = "#showtooltip\n/cast [mod:shift] {Teleport: Ironforge}; [mod:ctrl] {Teleport: Darnassus}; {Teleport: Stormwind}" },
}

local JEUX = {
    feu = { titre = "PvE Feu", macros = ns.MACROS_MAGE_FEU, perso = true },
    givre = { titre = "PvP Givre", macros = ns.MACROS_MAGE_GIVRE, perso = true },
    aoe = { titre = "farm de zone", macros = ns.MACROS_MAGE_AOE, perso = false },
    communes = { titre = "communes", macros = ns.MACROS_MAGE_COMMUNES, perso = false },
}
do -- les deux jeux s'affichent dans la fenêtre /tm, en tête
    local i = 0
    for _, cle in ipairs({ "feu", "givre" }) do
        for _, m in ipairs(JEUX[cle].macros) do i = i + 1 table.insert(ns.MACROS.MAGE, i, m) end
    end
end

-- ---------------------------------------------------------------------------
-- Installation
-- ---------------------------------------------------------------------------
local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffe3c27aTaverneMacros|r : " .. tostring(msg)) end

local function EstMage() return select(2, UnitClass("player")) == "MAGE" end

local function Index(nom)
    local i = GetMacroIndexByName(nom)
    return i and i > 0 and i or nil
end

local function Libres(perso)
    local general, n = GetNumMacros()
    if perso then return (MAX_CHARACTER_MACROS or 18) - (n or 0) end
    return (MAX_ACCOUNT_MACROS or 120) - (general or 0)
end

local function DB()
    TaverneMacrosDB = type(TaverneMacrosDB) == "table" and TaverneMacrosDB or {}
    local db = TaverneMacrosDB
    db.creees = db.creees or {}
    db.mage = db.mage or {}
    return db, db.mage
end

--- Spécialisation active, d'après les sorts de talent connus. Givre à égalité : c'est la voie du leveling.
local function Specialisation()
    local function compte(liste) local n = 0 for _, c in ipairs(liste) do if Connu(c) then n = n + 1 end end return n end
    local feu = compte({ "Pyroblast", "Blast Wave", "Combustion" })
    local givre = compte({ "Cold Snap", "Ice Block", "Ice Barrier" })
    return feu > givre and "feu" or "givre"
end
ns.SpecialisationMage = Specialisation

local function Prevue(m)
    if m.faction and m.faction ~= UnitFactionGroup("player") then return false end
    return true
end
local function Appris(m)
    if type(m.sort) == "function" then
        local cle = m.sort()
        return cle ~= nil and Connu(cle)
    end
    return Connu(m.sort)
end

local refusDits = false
local function Installer(jeu, demande)
    local db = DB()
    local crees, maj, refus, tiennes, attente = {}, 0, {}, {}, {}
    for _, m in ipairs(jeu.macros) do
        if Prevue(m) then
            local index = Index(m.nom)
            -- onglet général : déjà créée depuis un autre mage du compte
            if index and not jeu.perso then db.creees[m.nom] = true end
            if index and not db.creees[m.nom] then
                tiennes[#tiennes + 1] = m.nom
            elseif index then
                local corps = TM.CorpsDe(m)
                if corps ~= select(3, GetMacroInfo(index)) then
                    EditMacro(index, m.nom, QUESTION, corps)
                    maj = maj + 1
                end
                if demande and jeu.perso then TM.Choisir(m, true) end
            elseif not Appris(m) then
                attente[#attente + 1] = m.nom
            elseif demande or not db.creees[m.nom] then
                if Libres(jeu.perso) > 0 and CreateMacro(m.nom, QUESTION, TM.CorpsDe(m), jeu.perso) then
                    db.creees[m.nom] = true
                    if jeu.perso then TM.Choisir(m, true) end
                    crees[#crees + 1] = m.nom
                else
                    refus[#refus + 1] = m.nom
                end
            end
        end
    end
    if #crees > 0 then
        Print(("macros %s créées : %s. Échap > Macros, onglet %s, pour les glisser sur vos barres."):format(jeu.titre, table.concat(crees, ", "), jeu.perso and "du personnage" or "général"))
    end
    if demande then
        if #crees == 0 and maj == 0 and #refus == 0 then Print(("macros %s : tout est à jour."):format(jeu.titre)) end
        if maj > 0 then Print(("macros %s : %d mise(s) à jour."):format(jeu.titre, maj)) end
        if #tiennes > 0 then Print("laissées telles quelles, car à vous : " .. table.concat(tiennes, ", ") .. ".") end
        if #attente > 0 then Print("créées dès que leur sort sera appris : " .. table.concat(attente, ", ") .. ".") end
    end
    if #refus > 0 and (demande or not refusDits) then
        refusDits = true
        Print("plus de place pour : " .. table.concat(refus, ", ") .. ". Libérez des places, puis /tm mage.")
        if jeu.perso and ns.DirePlaces then ns.DirePlaces() end
    end
end

-- r.suivre : « /tm mage » sans précision, le jeu de la spécialisation active s'ajoute de lui-même
-- ordre : la spécialisation active d'abord, au cas où les places manquent
local function Passer(demande)
    local _, r = DB()
    local spe = Specialisation()
    local autre = spe == "feu" and "givre" or "feu"
    if r.suivre then r[spe] = true end
    if r[spe] then Installer(JEUX[spe], demande) end
    if r[autre] then Installer(JEUX[autre], demande) end
    if r.aoe then Installer(JEUX.aoe, demande) end
    if not r.sansCommunes then Installer(JEUX.communes, demande) end
end

local function Retirer()
    local db, r = DB()
    local n = 0
    for _, jeu in pairs(JEUX) do
        for _, m in ipairs(jeu.macros) do
            if db.creees[m.nom] then
                local index = Index(m.nom)
                if index then DeleteMacro(index) n = n + 1 end
                db.creees[m.nom] = nil
            end
            if jeu.perso then TM.Choisir(m, false) end
        end
    end
    r.actif, r.suivre, r.feu, r.givre, r.aoe, r.sansCommunes = false, nil, nil, nil, nil, nil
    Print(("%d macro(s) de mage supprimée(s). /tm mage les recrée."):format(n))
end

-- pour le carnet (Carnet.lua)
ns.JEUX_CLASSE = ns.JEUX_CLASSE or {}
ns.JEUX_CLASSE.MAGE = { jeux = JEUX, prete = Appris, filtre = Prevue, oublier = function(cle)
    local _, r = DB()
    if cle == "communes" then r.sansCommunes = true else r[cle] = nil end
    if r.suivre and cle == Specialisation() then r.suivre = nil end
end }

local suite = SlashCmdList.TAVERNEMACROS
SlashCmdList.TAVERNEMACROS = function(msg, ...)
    local cmd, reste = tostring(msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd ~= "mage" then
        -- « /tm retirer » supprime tout : ne rien recréer derrière
        if EstMage() and (cmd == "retirer" or cmd == "remove") and not (InCombatLockdown and InCombatLockdown()) then
            local _, r = DB()
            r.actif = false
        end
        return suite(msg, ...)
    end
    if not EstMage() then Print("ces macros sont réservées au mage.") return end
    if InCombatLockdown and InCombatLockdown() then Print("impossible en combat : réessayez après.") return end
    if reste == "retirer" or reste == "remove" then Retirer() return end
    if reste ~= "" and reste ~= "feu" and reste ~= "givre" and reste ~= "aoe" and reste ~= "tout" then
        Print("/tm mage, /tm mage feu, /tm mage givre, /tm mage aoe, /tm mage tout ou /tm mage retirer.")
        return
    end
    local _, r = DB()
    r.actif, r.sansCommunes = true, nil
    if reste == "feu" or reste == "tout" then r.feu = true end
    if reste == "givre" or reste == "tout" then r.givre = true end
    if reste == "aoe" or reste == "tout" then r.aoe = true end
    if reste == "" then r.suivre = true Print("jeu retenu : " .. (Specialisation() == "feu" and "Feu (PvE)." or "Givre (PvP).")) end
    Passer(true)
end

-- après la première commande : à la connexion, à chaque sort appris et à chaque changement des sacs, hors combat
local f = CreateFrame("Frame")
local pret, prevue, enAttente = false, false, false
local function Verifier()
    prevue = false
    if InCombatLockdown and InCombatLockdown() then enAttente = true return end
    enAttente = false
    local _, r = DB()
    if r.actif then
        Passer(false)
    elseif r.actif == nil and not r.dit and not ns.Carnet then -- le carnet se présente lui-même
        r.dit = true
        Print("macros de mage prêtes, Feu en PvE et Givre en PvP : tapez /tm mage pour les créer.")
    end
end
for _, ev in ipairs({ "PLAYER_LOGIN", "SPELLS_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED" }) do f:RegisterEvent(ev) end
f:SetScript("OnEvent", function(_, ev)
    if not EstMage() then return end
    if ev == "PLAYER_LOGIN" then pret = true elseif not pret then return end
    if ev == "PLAYER_REGEN_ENABLED" and not enAttente then return end
    if prevue then return end
    prevue = true
    C_Timer.After(ev == "PLAYER_LOGIN" and 5 or 2, Verifier)
end)
