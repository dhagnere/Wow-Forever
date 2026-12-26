--[[----------------------------------------------------------------------------
    TaverneMacros 2.10.0 (26/12/2026) : macros du chasseur Maîtrise des bêtes, tenues à part des macros générales.

      /tm chasseur             macros communes + jeu de montée
      /tm chasseur pve         macros communes + jeu PvE
      /tm chasseur pvp         macros communes + jeu PvP
      /tm chasseur seul        ne garde que celles-ci : supprime les macros de chasseur générales créées par l'addon
      /tm chasseur retirer     supprime ces macros, et elles seules (« retirer montee », « pve », « pvp »
                               ou « communes » n'en supprime qu'un jeu)
      /tm nourriture <nom>     l'aliment que « +C Nourrir » donne au familier

    Repères : tous les noms commencent par « + », que la liste du jeu, triée par nom, place en tête.
      « +C … » communes · « +M … » montée · « +E … » PvE · « +P … » PvP
    Les communes ne s'appellent pas « + … » comme celles du paladin : l'onglet général est partagé par tous les
    personnages du compte, et « + Raciale », « + Focus » ou « + Mana » y seraient écrasées d'un personnage à l'autre.

    Rien n'est créé avant la première commande. Ensuite, une macro arrive quand son sort est appris, hors combat, et
    s'enrichit avec les sorts suivants. Une macro supprimée à la main n'est pas recréée d'office.
    Les jeux vont dans l'onglet du personnage (18 places), les communes dans l'onglet général (120 places, partagées).
    PvE (7) et PvP (11) remplissent exactement les 18 places : retirer la montée avant.
------------------------------------------------------------------------------]]
local _, ns = ...
local TM = _G.TaverneMacros
if not (TM and ns.MACROS and ns.MACROS.HUNTER) then return end

local QUESTION = 134400
local VERT = "|cffaad372"
local E = ns.Equipement
ns.SORTS["Summon Hawk"] = ns.SORTS["Summon Hawk"] or { 1293241, "Invocation de faucon" }

local function ConnuId(id)
    return (IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id)) or false
end
local function Connu(cle)
    local s = ns.SORTS[cle]
    if not s then return false end
    if ConnuId(s[1]) then return true end
    -- recherche par nom : ne répond que pour un sort du grimoire
    local nom = TM.Corps("{" .. cle .. "}")
    if GetSpellInfo then return GetSpellInfo(nom) ~= nil end
    return C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(nom) ~= nil or false
end

--- Une ligne /cast faite des seules branches dont le sort est connu ; sans aucune, celle du premier choix.
-- branches : { condition, sort } ; la dernière est le sort de l'appui simple.
local function Lance(debut, branches)
    return function()
        local l = {}
        for i, b in ipairs(branches) do
            if Connu(b[2]) then
                -- appui simple pas encore appris : la variante sous Maj ou Ctrl reste sous sa touche
                l[#l + 1] = (b[1] ~= "" and b[1] .. " " or "") .. "{" .. b[2] .. "}"
            end
        end
        if #l == 0 then local b = branches[#branches] l[1] = (b[1] ~= "" and b[1] .. " " or "") .. "{" .. b[2] .. "}" end
        return TM.Corps(debut .. "\n/cast " .. table.concat(l, "; "))
    end
end

-- ---------------------------------------------------------------------------
-- Les macros. sorts : au moins un doit être connu pour que la macro soit créée
-- ---------------------------------------------------------------------------
local AUTO = "/cast !{Auto Shot}"   -- le « ! » évite d'arrêter le tir en réappuyant

--- Visée et Flèches multiples (une seule recharge pour les deux), puis le tir automatique.
local function Visee()
    return Lance("#showtooltip", { { "[mod:shift]", "Multi-Shot" }, { "", "Aimed Shot" } })() .. "\n" .. TM.Corps(AUTO)
end

--- Bijoux, raciale, Courroux bestial et Tir rapide : seulement ce qui est appris.
local function Burst()
    local l = { "#showtooltip {Bestial Wrath}", "/petattack", "/use 13", "/use 14" }
    for _, cle in ipairs({ "Blood Fury", "Bestial Wrath", "Rapid Fire" }) do
        if Connu(cle) then l[#l + 1] = "/cast {" .. cle .. "}" end
    end
    return TM.Corps(table.concat(l, "\n"))
end

ns.MACROS_CHASSEUR_MONTEE = {
    { nom = "+M Ouverture", sorts = { "Auto Shot" }, modele = "#showtooltip {Auto Shot}\n/petattack\n" .. AUTO, aide = "envoie le familier et lance le tir automatique" },
    { nom = "+M Faucon", sorts = { "Arcane Shot", "Summon Hawk" }, construire = function()
        -- les deux partagent 6 s de recharge : le faucon d'abord dès qu'il est appris, Maj garde Tir des arcanes
        return TM.Corps("#showtooltip {Arcane Shot}\n/petattack\n" .. AUTO
            .. (Connu("Summon Hawk") and "\n/cast [nomod] {Summon Hawk}" or "") .. "\n/cast {Arcane Shot}")
    end, aide = "Tir des arcanes, puis un faucon dès qu'il est appris · Maj : toujours Tir des arcanes" },
    { nom = "+M Morsure", sorts = { "Serpent Sting" }, construire = Lance("#showtooltip\n/petattack", { { "[mod:shift]", "Hunter's Mark" }, { "", "Serpent Sting" } }), aide = "Morsure de serpent · Maj : Marque du chasseur" },
    { nom = "+M Mêlée", sorts = { "Raptor Strike" }, construire = function()
        local ailes, mangouste = Connu("Wing Clip"), Connu("Mongoose Bite")
        local l = { "#showtooltip {Raptor Strike}", "/startattack" }
        if ailes or mangouste then
            l[#l + 1] = "/cast " .. (ailes and "[mod:shift] {Wing Clip}" or "") .. (ailes and mangouste and "; " or "") .. (mangouste and "{Mongoose Bite}" or "")
        end
        l[#l + 1] = "/cast " .. (ailes and "[nomod] " or "") .. "{Raptor Strike}"
        return TM.Corps(table.concat(l, "\n"))
    end, aide = "Morsure de la mangouste après une esquive, sinon Attaque du raptor · Maj : Coupure d'ailes" },
    { nom = "+M Piège", sorts = { "Immolation Trap" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Freezing Trap" }, { "", "Immolation Trap" } }), aide = "Piège d'Immolation à vos pieds · Maj : Piège givrant" },
    { nom = "+M Visée", sorts = { "Multi-Shot", "Aimed Shot" }, construire = Visee, aide = "Visée · Maj : Flèches multiples" },
}

ns.MACROS_CHASSEUR_PVE = {
    { nom = "+E Burst", sorts = { "Bestial Wrath" }, construire = Burst, aide = "bijoux, raciale, Courroux bestial et Tir rapide" },
    { nom = "+E Faucon", sorts = { "Summon Hawk" }, construire = Lance("#showtooltip {Summon Hawk}\n/petattack\n" .. AUTO, { { "[mod:shift]", "Arcane Shot" }, { "", "Summon Hawk" } }), aide = "Invocation de faucon, deux en permanence · Maj : Tir des arcanes" },
    { nom = "+E Visée", sorts = { "Multi-Shot", "Aimed Shot" }, construire = Visee, aide = "Visée · Maj : Flèches multiples, dès deux cibles" },
    { nom = "+E Zone", sorts = { "Explosive Trap" }, construire = Lance("#showtooltip", { { "[mod:shift,@cursor]", "Volley" }, { "", "Explosive Trap" } }), aide = "Piège explosif à vos pieds · Maj : Salve sous le curseur" },
    { nom = "+E Pull", sorts = { "Hunter's Mark" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Trueshot Aura" }, { "", "Hunter's Mark" } }), aide = "Marque du chasseur, sans envoyer le familier · Maj : Aura de précision" },
    { nom = "+E Givrant", sorts = { "Freezing Trap" }, construire = Lance("#showtooltip\n/stopcasting", { { "[mod:shift]", "Disengage" }, { "", "Freezing Trap" } }), aide = "Piège givrant · Maj : Désengagement" },
    { nom = "+E Calme", sorts = { "Tranquilizing Shot" }, modele = "#showtooltip {Tranquilizing Shot}\n/cast [@mouseover,harm,nodead][] {Tranquilizing Shot}", aide = "Tir tranquillisant sur la cible survolée, sinon la vôtre" },
}

ns.MACROS_CHASSEUR_PVP = {
    { nom = "+P Burst", sorts = { "Bestial Wrath" }, construire = Burst, aide = "bijoux, raciale, Courroux bestial et Tir rapide : effacez la ligne de l'insigne PvP" },
    { nom = "+P Intimider", sorts = { "Intimidation" }, modele = "#showtooltip {Intimidation}\n/petattack\n/cast {Intimidation}", aide = "Intimidation : le familier étourdit sa cible" },
    { nom = "+P Faucon", sorts = { "Summon Hawk" }, construire = Lance("#showtooltip\n/petattack", { { "[mod:shift]", "Arcane Shot" }, { "", "Summon Hawk" } }), aide = "Invocation de faucon, même à bout portant · Maj : Tir des arcanes" },
    { nom = "+P Choc", sorts = { "Concussive Shot" }, modele = "#showtooltip {Concussive Shot}\n/cast [@mouseover,harm,nodead][] {Concussive Shot}", aide = "Trait de choc sur l'ennemi survolé, sinon la cible" },
    { nom = "+P Ailes", sorts = { "Wing Clip" }, modele = "#showtooltip {Wing Clip}\n/startattack\n/cast {Wing Clip}", aide = "Coupure d'ailes au contact" },
    { nom = "+P Vipère", sorts = { "Viper Sting" }, modele = "#showtooltip {Viper Sting}\n/cast [mod:shift,@focus,harm,nodead][] {Viper Sting}", aide = "Morsure de vipère sur la cible · Maj : sur la focalisation" },
    { nom = "+P Piqûre", sorts = { "Serpent Sting" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Scorpid Sting" }, { "", "Serpent Sting" } }), aide = "Morsure de serpent · Maj : Piqûre de scorpide" },
    { nom = "+P Piège", sorts = { "Freezing Trap" }, construire = Lance("#showtooltip\n/stopcasting", { { "[mod:shift]", "Frost Trap" }, { "", "Freezing Trap" } }), aide = "Piège givrant · Maj : Piège de givre" },
    { nom = "+P Fusée", sorts = { "Flare" }, modele = "#showtooltip {Flare}\n/cast [mod:shift,@player][@cursor] {Flare}", aide = "Fusée éclairante sous le curseur · Maj : sur vous" },
    { nom = "+P Effrayer", sorts = { "Scare Beast" }, modele = "#showtooltip {Scare Beast}\n/cast [mod:shift,@focus,harm,nodead][] {Scare Beast}", aide = "Effrayer une bête sur la cible · Maj : sur la focalisation" },
    { nom = "+P Cible", modele = "/cleartarget [dead]\n/targetenemyplayer", aide = "cible le joueur ennemi le plus proche" },
}

ns.MACROS_CHASSEUR_COMMUNES = {
    { nom = "+C Familier", sorts = { "Call Pet" }, construire = Lance("#showtooltip", { { "[mod:alt]", "Revive Pet" }, { "[nopet]", "Call Pet" }, { "[@pet,dead]", "Revive Pet" }, { "", "Mend Pet" } }) },
    { nom = "+C Attaque", sorts = { "Call Pet" }, modele = "/petattack [@mouseover,harm,nodead][]" },
    { nom = "+C Rappel", sorts = { "Call Pet" }, modele = "/petfollow\n/petpassive [mod:shift]\n/petdefensive [mod:ctrl]" },
    { nom = "+C Nourrir", sorts = { "Feed Pet" }, construire = function()
        local n = type(TaverneMacrosDB) == "table" and TaverneMacrosDB.nourriture
        return TM.Corps("#showtooltip {Feed Pet}\n/cast {Feed Pet}") .. ((n and n ~= "") and "\n/use " .. n or "")
    end },
    { nom = "+C Feindre", sorts = { "Feign Death" }, modele = "#showtooltip {Feign Death}\n/stopcasting\n/stopattack\n/petfollow\n/cast {Feign Death}" },
    { nom = "+C Aspect", sorts = { "Aspect of the Monkey", "Aspect of the Hawk" }, construire = function()
        local l = { "#showtooltip" }
        for _, cle in ipairs({ "Aspect of the Cheetah", "Aspect of the Pack" }) do
            if Connu(cle) then l[#l + 1] = "/cancelaura {" .. cle .. "}" end
        end
        local faucon, singe = Connu("Aspect of the Hawk"), Connu("Aspect of the Monkey")
        -- avant le faucon (niveau 10), le singe est sur l'appui simple
        l[#l + 1] = "/cast " .. (faucon and ((singe and "[mod:shift] {Aspect of the Monkey}; " or "") .. "!{Aspect of the Hawk}") or "!{Aspect of the Monkey}")
        return TM.Corps(table.concat(l, "\n"))
    end },
    { nom = "+C Voyage", sorts = { "Aspect of the Cheetah" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Aspect of the Pack" }, { "", "Aspect of the Cheetah" } }) },
    { nom = "+C Raciale", si = function() return select(2, UnitRace("player")) == "Orc" end, sorts = { "Blood Fury" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Shatter Curse" }, { "", "Blood Fury" } }) },
    { nom = "+C Pistage", sorts = { "Track Beasts" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Track Humanoids" }, { "[mod:ctrl]", "Track Hidden" }, { "", "Track Beasts" } }) },
    { nom = "+C Dompter", sorts = { "Tame Beast" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Beast Lore" }, { "", "Tame Beast" } }) },
    { nom = "+C Focus", modele = "/clearfocus [mod:shift]\n/stopmacro [mod:shift]\n/focus [@mouseover,exists] mouseover; target" },
    -- la meilleure potion des sacs, tenue à jour ; créée quand il y en a une
    { nom = "+C Mana", si = function() return E.Mana():find("^#showtooltip") end, manque = "une potion de mana dans vos sacs", construire = function() return E.Mana() end },
}

local JEUX = {
    montee = { titre = "Montée", macros = ns.MACROS_CHASSEUR_MONTEE, perso = true },
    pve = { titre = "PvE", macros = ns.MACROS_CHASSEUR_PVE, perso = true },
    pvp = { titre = "PvP", macros = ns.MACROS_CHASSEUR_PVP, perso = true },
    communes = { titre = "communes", macros = ns.MACROS_CHASSEUR_COMMUNES, perso = false },
}
local ORDRE = { "montee", "pve", "pvp" }

local ANCIENNES = {} -- macros de chasseur générales, celles que « seul » écarte
for _, m in ipairs(ns.MACROS.HUNTER) do ANCIENNES[#ANCIENNES + 1] = m end
do -- les trois jeux s'affichent dans la fenêtre /tm, en tête, sous leur propre titre
    local i = 0
    for _, cle in ipairs(ORDRE) do
        for _, m in ipairs(JEUX[cle].macros) do
            i = i + 1
            m.vedette, m.teinte = "Chasseur " .. JEUX[cle].titre, VERT
            table.insert(ns.MACROS.HUNTER, i, m)
        end
    end
end

-- ---------------------------------------------------------------------------
-- Installation
-- ---------------------------------------------------------------------------
local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage(VERT .. "Chasseur|r : " .. tostring(msg)) end
local function EstChasseur() return select(2, UnitClass("player")) == "HUNTER" end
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
    db.chasseur = db.chasseur or {}
    return db, db.chasseur
end

--- Vrai si la macro peut être créée ; sinon la raison à dire, quand il y en a une.
local function Prete(m)
    if m.sorts then
        local n = 0
        for _, cle in ipairs(m.sorts) do if Connu(cle) then n = n + 1 end end
        if n == 0 or (m.tous and n < #m.sorts) then return false end
    end
    if m.si and not m.si() then return false, m.manque or "" end
    return true
end

local refusDits = false
local function Installer(jeu, demande)
    local db = DB()
    local crees, maj, refus, tiennes, attente, manques = {}, 0, {}, {}, {}, {}
    for _, m in ipairs(jeu.macros) do
        local index = Index(m.nom)
        -- onglet général : déjà créée depuis un autre chasseur du compte
        if index and not jeu.perso then db.creees[m.nom] = true end
        if index and not db.creees[m.nom] then
            tiennes[#tiennes + 1] = m.nom
        else
            local ok, manque = Prete(m)
            if index then
                -- condition perdue (plus de potion en sac) : la macro garde son dernier texte
                if ok then
                    local corps = TM.CorpsDe(m)
                    if corps ~= select(3, GetMacroInfo(index)) then
                        EditMacro(index, m.nom, QUESTION, corps)
                        maj = maj + 1
                    end
                end
                if demande and jeu.perso then TM.Choisir(m, true) end
            elseif not ok then
                if manque == nil then attente[#attente + 1] = m.nom
                elseif manque ~= "" then manques[#manques + 1] = ("%s (%s)"):format(m.nom, manque) end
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
        Print(("%s%s|r, onglet %s : %s."):format(VERT, jeu.titre, jeu.perso and "du personnage" or "général", table.concat(crees, ", ")))
    end
    if demande then
        if #crees == 0 and maj == 0 and #refus == 0 then Print(("%s : tout est à jour."):format(jeu.titre)) end
        if maj > 0 then Print(("%s : %d mise(s) à jour."):format(jeu.titre, maj)) end
        if #tiennes > 0 then Print("laissées telles quelles, car à vous : " .. table.concat(tiennes, ", ") .. ".") end
        if #attente > 0 then Print("créées dès que leur sort sera appris : " .. table.concat(attente, ", ") .. ".") end
        if #manques > 0 then Print("il manque : " .. table.concat(manques, " ; ") .. ".") end
    end
    if #refus > 0 and (demande or not refusDits) then
        refusDits = true
        Print("plus de place pour : " .. table.concat(refus, ", ") .. ".")
        if jeu.perso then
            if ns.DirePlaces then ns.DirePlaces() end
            Print("« /tm chasseur seul » retire les anciennes macros de chasseur, « /tm chasseur retirer montee » celles de la montée.")
        end
    end
end

local function Passer(demande)
    local _, r = DB()
    -- le jeu demandé en dernier d'abord, au cas où les places manquent
    if r.dernier and r[r.dernier] then Installer(JEUX[r.dernier], demande) end
    for _, cle in ipairs(ORDRE) do
        if r[cle] and cle ~= r.dernier then Installer(JEUX[cle], false) end
    end
    if not r.sansCommunes then Installer(JEUX.communes, demande) end
end

local function Effacer(m)
    local db = DB()
    local n = 0
    if db.creees[m.nom] then
        local index = Index(m.nom)
        if index then DeleteMacro(index) n = 1 end
        db.creees[m.nom] = nil
    end
    return n
end

local function RetirerJeu(cle)
    local _, r = DB()
    local n = 0
    for _, m in ipairs(JEUX[cle].macros) do
        n = n + Effacer(m)
        if JEUX[cle].perso then TM.Choisir(m, false) end
    end
    if cle == "communes" then r.sansCommunes = true else r[cle] = nil end
    if r.dernier == cle then r.dernier = nil end
    return n
end

--- Les anciennes macros de l'addon encore là : celles du chasseur, et les deux générales qui font double emploi.
local function AnciennesPresentes()
    local db = DB()
    local out = {}
    for _, m in ipairs(ANCIENNES) do if db.creees[m.nom] and Index(m.nom) then out[#out + 1] = m end end
    for _, nom in ipairs({ "Raciale", "Mana" }) do
        if db.creees[nom] and Index(nom) then out[#out + 1] = { nom = nom } end
    end
    return out
end

local function Seul()
    local noms = {}
    for _, m in ipairs(AnciennesPresentes()) do if Effacer(m) > 0 then noms[#noms + 1] = m.nom end end
    for _, m in ipairs(ANCIENNES) do TM.Choisir(m, false) end
    TM.Choisir({ nom = "Raciale" }, false)
    TM.Choisir({ nom = "Mana" }, false)
    if #noms == 0 then Print("aucune ancienne macro de chasseur à retirer.")
    else Print(("%d ancienne(s) macro(s) retirée(s) : %s. Vos propres macros n'ont pas bougé."):format(#noms, table.concat(noms, ", "))) end
end

local AIDE = "/tm chasseur (montée), /tm chasseur pve, /tm chasseur pvp, /tm chasseur seul ou /tm chasseur retirer."
-- pour le carnet (Carnet.lua)
ns.JEUX_CLASSE = ns.JEUX_CLASSE or {}
ns.JEUX_CLASSE.HUNTER = { jeux = JEUX, prete = Prete, oublier = function(cle)
    local _, r = DB()
    if cle == "communes" then r.sansCommunes = true else r[cle] = nil end
    if r.dernier == cle then r.dernier = nil end
end }

local suite = SlashCmdList.TAVERNEMACROS
SlashCmdList.TAVERNEMACROS = function(msg, ...)
    local cmd, reste = tostring(msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    reste = reste:gsub("é", "e"):gsub("É", "e")
    if cmd ~= "chasseur" and cmd ~= "hunter" then
        -- « /tm retirer » supprime tout : ne rien recréer derrière
        if EstChasseur() and (cmd == "retirer" or cmd == "remove") and not (InCombatLockdown and InCombatLockdown()) then
            local _, r = DB()
            r.actif = false
        end
        if EstChasseur() and (cmd == "nourriture" or cmd == "food") then
            suite(msg, ...)
            local _, r = DB()
            if r.actif and not (InCombatLockdown and InCombatLockdown()) then Passer(false) Print("« +C Nourrir » est à jour.") end
            return
        end
        return suite(msg, ...)
    end
    if not EstChasseur() then Print("ces macros sont réservées au chasseur.") return end
    if InCombatLockdown and InCombatLockdown() then Print("impossible en combat : réessayez après.") return end
    local _, r = DB()
    local verbe, quoi = reste:match("^(%S*)%s*(%S*)")
    if verbe == "retirer" or verbe == "remove" then
        if quoi == "" then
            local n = 0
            for cle in pairs(JEUX) do n = n + RetirerJeu(cle) end
            r.actif, r.sansCommunes = false, nil
            Print(("%d macro(s) supprimée(s). /tm chasseur les recrée."):format(n))
        elseif JEUX[quoi] then
            Print(("%s : %d macro(s) supprimée(s)."):format(JEUX[quoi].titre, RetirerJeu(quoi)))
        else Print(AIDE) end
        return
    end
    if verbe == "seul" then
        Seul()
        if not r.actif then r.montee, r.dernier = true, "montee" end
    elseif verbe == "" or (JEUX[verbe] and verbe ~= "communes") then
        local cle = verbe == "" and "montee" or verbe
        r[cle], r.dernier = true, cle
    else Print(AIDE) return end
    r.actif, r.sansCommunes = true, nil
    Passer(true)
    Print("Échap > Macros : elles sont en tête de liste. " .. VERT .. "+C|r communes, " .. VERT .. "+M|r montée, " .. VERT .. "+E|r PvE, " .. VERT .. "+P|r PvP.")
    local restantes = AnciennesPresentes()
    if #restantes > 0 then
        Print(("%d ancienne(s) macro(s) de chasseur encore là. « /tm chasseur seul » les retire, sans toucher aux vôtres."):format(#restantes))
    end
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
        Print("vos macros sont prêtes : tapez /tm chasseur pour les créer.")
    end
end
for _, ev in ipairs({ "PLAYER_LOGIN", "SPELLS_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED" }) do f:RegisterEvent(ev) end
f:SetScript("OnEvent", function(_, ev)
    if not EstChasseur() then return end
    if ev == "PLAYER_LOGIN" then pret = true elseif not pret then return end
    if ev == "PLAYER_REGEN_ENABLED" and not enAttente then return end
    if prevue then return end
    prevue = true
    C_Timer.After(ev == "PLAYER_LOGIN" and 5 or 2, Verifier)
end)
