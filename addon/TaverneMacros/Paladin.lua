--[[----------------------------------------------------------------------------
    TaverneMacros 2.9.0 (26/12/2026) : macros du paladin Shockadin, tenues à part des macros de paladin générales.

      /tm paladin              macros communes + jeu de montée (31/0/20)
      /tm paladin pve          macros communes + jeu PvE (23/0/28)
      /tm paladin pvp          macros communes + jeu PvP (21/0/30)
      /tm paladin seul         ne garde que le Shockadin : supprime les macros de paladin générales créées par l'addon
      /tm paladin retirer      supprime les macros du Shockadin, et elles seules (« retirer montee », « pve », « pvp »
                               ou « communes » n'en supprime qu'un jeu)

    Repères : tous les noms commencent par « + », que la liste du jeu, triée par nom, place en tête.
      « + … » communes · « +M … » montée · « +E … » PvE · « +P … » PvP

    Rien n'est créé avant la première commande. Ensuite, une macro arrive quand son sort est appris, hors combat, et
    s'enrichit avec les sorts suivants. Une macro supprimée à la main n'est pas recréée d'office.
    Les jeux vont dans l'onglet du personnage (18 places), les communes dans l'onglet général (120 places, partagées).
------------------------------------------------------------------------------]]
local _, ns = ...
local TM = _G.TaverneMacros
if not (TM and ns.MACROS and ns.MACROS.PALADIN) then return end

local QUESTION = 134400
local ROSE = "|cfff58cba"
local E = ns.Equipement
local SORTS = {
    ["Divine Favor"] = { 20216, "Faveur divine" },
    ["Oath of Light"] = { 1328548, "Serment de lumière" },
    ["Light's Vigil"] = { 1310911, "Vigile de Lumière" },
    ["Voice of Truth"] = { 1310897, "Voix de la vérité" },
    ["Holy Wrath"] = { 2812, "Colère divine" },
}
for cle, s in pairs(SORTS) do ns.SORTS[cle] = ns.SORTS[cle] or s end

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

local function Rang(n) return ("(%s %d)"):format(RANK or "Rang", n) end

local AMI = "[@mouseover,help,nodead][help,nodead][@player]"
local MAJ_AMI = "[mod:shift,@mouseover,help,nodead][mod:shift,help,nodead][mod:shift,@player]"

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
-- Les macros. sorts : au moins un doit être connu pour que la macro soit créée (tous, avec « tous »)
-- ---------------------------------------------------------------------------
ns.MACROS_SHOCKADIN_MONTEE = {
    { nom = "+M Sceau", sorts = { "Seal of Righteousness" }, construire = function()
        -- l'appui simple prend Sceau d'autorité dès qu'il est appris, Sceau de piété avant
        return Lance("#showtooltip", { { "[mod:shift]", "Seal of Wisdom" }, { "[mod:ctrl]", "Seal of the Crusader" },
            { "", Connu("Seal of Command") and "Seal of Command" or "Seal of Righteousness" } })()
    end, aide = "Sceau d'autorité si vous l'avez, sinon de piété · Maj : de sagesse · Ctrl : du Croisé" },
    { nom = "+M Horion", sorts = { "Holy Shock" }, modele = "#showtooltip {Holy Shock}\n/cast [mod:shift,@player][@mouseover,help,nodead][harm,nodead][@player] {Holy Shock}", aide = "Horion sacré : frappe l'ennemi ciblé, soigne l'allié survolé, sinon vous · Maj : vous soigner en plein combat" },
    { nom = "+M Exorcisme", sorts = { "Exorcism" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Consecration" }, { "", "Exorcism" } }), aide = "Exorcisme (morts-vivants et démons) · Maj : Consécration" },
    { nom = "+M Marteau", sorts = { "Hammer of Justice" }, modele = "#showtooltip\n/cast [mod:shift,@player] {Holy Light}; {Hammer of Justice}", aide = "Marteau de la justice, puis Maj : Lumière sacrée sur vous pendant l'étourdissement" },
    { nom = "+M Urgence", tous = true, sorts = { "Divine Favor", "Holy Shock" }, modele = "#showtooltip {Divine Favor}\n/cast {Divine Favor}\n/cast " .. AMI .. " {Holy Shock}", aide = "Faveur divine et Horion sacré : soin critique garanti sur l'allié, sinon sur vous" },
    { nom = "+M Donjon", sorts = { "Oath of Light", "Light's Vigil" }, construire = function()
        if not Connu("Light's Vigil") then return TM.Corps("#showtooltip\n/cast [@mouseover,help,nodead][] {Oath of Light}") end
        return TM.Corps("#showtooltip\n/cast [mod:shift,@mouseover,help,nodead][mod:shift] {Oath of Light}; [@mouseover,help,nodead][] {Light's Vigil}")
    end, aide = "Serment de lumière sur le tank, puis, dès qu'elle est apprise, Vigile de Lumière · Maj : Serment" },
}

ns.MACROS_SHOCKADIN_PVE = {
    { nom = "+E Ouverture", tous = true, sorts = { "Divine Favor", "Holy Shock" }, modele = "#showtooltip {Holy Shock}\n/startattack\n/use 13\n/use 14\n/cast {Divine Favor}\n/cast [harm,nodead] {Holy Shock}", aide = "bijoux, Faveur divine et Horion sacré critique sur l'ennemi" },
    { nom = "+E Horion", sorts = { "Holy Shock" }, modele = "#showtooltip {Holy Shock}\n/cast [mod:shift,@mouseover,help,nodead][mod:shift,@player][harm,nodead] {Holy Shock}", aide = "Horion sacré sur l'ennemi · Maj : soigne l'allié survolé, sinon vous" },
    { nom = "+E Sceaux", sorts = { "Seal of Righteousness" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Seal of Command" }, { "[mod:ctrl]", "Seal of the Crusader" }, { "[mod:alt]", "Seal of Wisdom" }, { "", "Seal of Righteousness" } }), aide = "Sceau de piété · Maj : d'autorité · Ctrl : du Croisé · Alt : de sagesse" },
    { nom = "+E Consécration", sorts = { "Consecration" }, construire = function() return TM.Corps("#showtooltip {Consecration}\n/cast [mod:shift] {Consecration}" .. Rang(1) .. "; {Consecration}") end, aide = "Consécration · Maj : rang 1, pour économiser la mana" },
    { nom = "+E Exorcisme", sorts = { "Exorcism" }, construire = Lance("#showtooltip", { { "[mod:shift]", "Holy Wrath" }, { "", "Exorcism" } }), aide = "Exorcisme · Maj : Colère divine sur tout le paquet (morts-vivants et démons)" },
    { nom = "+E Courroux", sorts = { "Hammer of Wrath" }, modele = "#showtooltip {Hammer of Wrath}\n/startattack\n/cast {Hammer of Wrath}", aide = "Marteau de courroux sous 20 % de vie, juste après un coup d'arme" },
}

--- Le jeu d'armes mémorisé (/tm armes 1 et 2) avec ou sans bouclier en main gauche.
local function JeuArmes(bouclier)
    for n = 1, 2 do
        local j = E and E.Jeu and E.Jeu(n)
        if j and (j[17] ~= nil) == bouclier then return j end
    end
end
local function Armes(bouclier, aura)
    return function()
        local l, j = { "#showtooltip {" .. aura .. "}" }, JeuArmes(bouclier) or {}
        for _, s in ipairs({ 16, 17 }) do if j[s] then l[#l + 1] = ("/equipslot %d item:%d"):format(s, j[s]) end end
        l[#l + 1] = "/cast {" .. aura .. "}"
        return TM.Corps(table.concat(l, "\n"))
    end
end

ns.MACROS_SHOCKADIN_PVP = {
    { nom = "+P Prépa", tous = true, sorts = { "Divine Favor", "Seal of Command" }, modele = "#showtooltip {Seal of Command}\n/cast {Divine Favor}\n/cast {Seal of Command}", aide = "avant d'engager : Faveur divine et Sceau d'autorité" },
    { nom = "+P Marteau", sorts = { "Hammer of Justice" }, modele = "#showtooltip {Hammer of Justice}\n/stopcasting\n/cast [mod:shift,@focus,harm,nodead][] {Hammer of Justice}", aide = "Marteau de la justice sur la cible · Maj : sur la focalisation" },
    { nom = "+P Burst", tous = true, sorts = { "Judgement", "Holy Shock" }, modele = "#showtooltip {Holy Shock}\n/startattack\n/use 13\n/use 14\n/cast {Judgement}\n/cast [harm,nodead] {Holy Shock}", aide = "bijoux, Jugement et Horion sacré, sur une cible étourdie" },
    { nom = "+P Horion", sorts = { "Holy Shock" }, modele = "#showtooltip {Holy Shock}\n/cast [mod:shift,harm,nodead][@mouseover,help,nodead][@player] {Holy Shock}", aide = "Horion sacré en soin : allié survolé, sinon vous · Maj : sur l'ennemi" },
    { nom = "+P Repentir", sorts = { "Repentance" }, modele = "#showtooltip {Repentance}\n/cast [mod:shift,@focus,harm,nodead][] {Repentance}", aide = "Repentir sur la cible · Maj : sur la focalisation" },
    { nom = "+P Courroux", sorts = { "Hammer of Wrath" }, modele = "#showtooltip {Hammer of Wrath}\n/startattack\n/cast {Hammer of Wrath}", aide = "Marteau de courroux, pour achever sous 20 % de vie" },
    { nom = "+P Voix", sorts = { "Voice of Truth" }, modele = "#showtooltip {Voice of Truth}\n/stopcasting\n/cast {Voice of Truth}", aide = "Voix de la vérité : 6 s sans silence ni interruption" },
    { nom = "+P Deux mains", si = function() return JeuArmes(false) end, manque = "/tm armes 1, arme à deux mains en main", sorts = { "Retribution Aura" }, construire = Armes(false, "Retribution Aura"), aide = "votre arme à deux mains (/tm armes) et Aura de vindicte" },
    { nom = "+P Bouclier", si = function() return JeuArmes(true) end, manque = "/tm armes 2, arme et bouclier en main", sorts = { "Devotion Aura" }, construire = Armes(true, "Devotion Aura"), aide = "votre arme à une main et bouclier (/tm armes) et Aura de dévotion" },
    { nom = "+P Détection", sorts = { "Consecration" }, construire = function() return TM.Corps("#showtooltip {Consecration}\n/cast {Consecration}" .. Rang(1)) end, aide = "Consécration rang 1, contre le camouflage" },
    { nom = "+P Cible", modele = "/cleartarget [dead]\n/targetenemyplayer", aide = "cible le joueur ennemi le plus proche" },
}

ns.MACROS_SHOCKADIN_COMMUNES = {
    { nom = "+ Frappe", sorts = { "Holy Strike" }, modele = "#showtooltip {Holy Strike}\n/startattack\n/cast [nomod] {Judgement}\n/cast {Holy Strike}" },
    { nom = "+ Soin", sorts = { "Holy Light" }, construire = Lance("#showtooltip", { { MAJ_AMI, "Flash of Light" }, { AMI, "Holy Light" } }) },
    { nom = "+ Epuration", sorts = { "Purify", "Cleanse" }, construire = function() return TM.Corps("#showtooltip\n/cast " .. AMI .. (Connu("Cleanse") and " {Cleanse}" or " {Purify}")) end },
    { nom = "+ Imposition", sorts = { "Lay on Hands" }, modele = "#showtooltip {Lay on Hands}\n/stopcasting\n/cast [mod:shift,@player]" .. AMI .. " {Lay on Hands}" },
    { nom = "+ Bouclier", sorts = { "Divine Protection", "Divine Shield" }, construire = function()
        if not Connu("Divine Shield") then return TM.Corps("#showtooltip\n/stopcasting\n/cast {Divine Protection}") end
        return TM.Corps("#showtooltip\n/stopcasting\n/cast [mod:shift] {Divine Protection}; {Divine Shield}")
    end },
    { nom = "+ Retrait", sorts = { "Divine Protection" }, modele = "/cancelaura {Divine Shield}\n/cancelaura {Divine Protection}\n/cancelaura {Blessing of Protection}" },
    { nom = "+ Protection", sorts = { "Blessing of Protection" }, construire = Lance("#showtooltip", { { "[mod:shift,@mouseover,help,nodead][mod:shift,help,nodead]", "Blessing of Sacrifice" }, { "[@mouseover,help,nodead][help,nodead]", "Blessing of Protection" } }) },
    { nom = "+ Liberté", sorts = { "Blessing of Freedom" }, modele = "#showtooltip {Blessing of Freedom}\n/cast [mod:shift,@player]" .. AMI .. " {Blessing of Freedom}" },
    { nom = "+ Bénédiction", sorts = { "Blessing of Might" }, construire = Lance("#showtooltip", { { "[mod:shift,@mouseover,help][mod:shift,@player]", "Blessing of Wisdom" }, { "[mod:ctrl,@mouseover,help][mod:ctrl,@player]", "Blessing of Kings" }, { "[@mouseover,help][@player]", "Blessing of Might" } }) },
    { nom = "+ Aura", sorts = { "Devotion Aura" }, construire = function()
        local base = Connu("Retribution Aura") and "Retribution Aura" or "Devotion Aura"
        return Lance("#showtooltip", { { "[mod:shift]", "Concentration Aura" }, { "[mod:ctrl]", "Devotion Aura" }, { "", base } })()
    end },
    { nom = "+ Raciale", si = function() return select(2, UnitRace("player")) == "Scourge" end, sorts = { "Will of the Forsaken" }, modele = "#showtooltip\n/cast [mod:shift] {Cannibalize}; {Will of the Forsaken}" },
    { nom = "+ Renvoi", sorts = { "Turn Undead" }, modele = "#showtooltip {Turn Undead}\n/focus [@focus,noexists][@focus,dead] target\n/cast [@focus,harm,nodead][] {Turn Undead}" },
    { nom = "+ Focus", modele = "/clearfocus [mod:shift]\n/stopmacro [mod:shift]\n/focus [@mouseover,exists] mouseover; target" },
    -- la meilleure potion des sacs, tenue à jour ; créée quand il y en a une
    { nom = "+ Mana", si = function() return E.Mana():find("^#showtooltip") end, manque = "une potion de mana dans vos sacs", construire = function() return E.Mana() end },
}

local JEUX = {
    montee = { titre = "Montée", macros = ns.MACROS_SHOCKADIN_MONTEE, perso = true },
    pve = { titre = "PvE", macros = ns.MACROS_SHOCKADIN_PVE, perso = true },
    pvp = { titre = "PvP", macros = ns.MACROS_SHOCKADIN_PVP, perso = true },
    communes = { titre = "communes", macros = ns.MACROS_SHOCKADIN_COMMUNES, perso = false },
}
local ORDRE = { "montee", "pve", "pvp" }

local ANCIENNES = {} -- macros de paladin générales, celles que « seul » écarte
for _, m in ipairs(ns.MACROS.PALADIN) do ANCIENNES[#ANCIENNES + 1] = m end
do -- les trois jeux s'affichent dans la fenêtre /tm, en tête, sous leur propre titre
    local i = 0
    for _, cle in ipairs(ORDRE) do
        for _, m in ipairs(JEUX[cle].macros) do
            i = i + 1
            m.vedette = "Shockadin " .. JEUX[cle].titre
            table.insert(ns.MACROS.PALADIN, i, m)
        end
    end
end

-- ---------------------------------------------------------------------------
-- Installation
-- ---------------------------------------------------------------------------
local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage(ROSE .. "Shockadin|r : " .. tostring(msg)) end
local function EstPaladin() return select(2, UnitClass("player")) == "PALADIN" end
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
    db.shockadin = db.shockadin or {}
    return db, db.shockadin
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
        -- onglet général : déjà créée depuis un autre paladin du compte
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
        Print(("%s%s|r, onglet %s : %s."):format(ROSE, jeu.titre, jeu.perso and "du personnage" or "général", table.concat(crees, ", ")))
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
            Print("« /tm paladin seul » retire les anciennes macros de paladin, « /tm paladin retirer montee » celles de la montée.")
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

--- Les anciennes macros de l'addon encore là : celles du paladin, et les deux générales qui font double emploi.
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
    if #noms == 0 then Print("aucune ancienne macro de paladin à retirer.")
    else Print(("%d ancienne(s) macro(s) retirée(s) : %s. Vos propres macros n'ont pas bougé."):format(#noms, table.concat(noms, ", "))) end
end

local AIDE = "/tm paladin (montée), /tm paladin pve, /tm paladin pvp, /tm paladin seul ou /tm paladin retirer."
-- pour le carnet (Carnet.lua)
ns.JEUX_CLASSE = ns.JEUX_CLASSE or {}
ns.JEUX_CLASSE.PALADIN = { jeux = JEUX, prete = Prete, oublier = function(cle)
    local _, r = DB()
    if cle == "communes" then r.sansCommunes = true else r[cle] = nil end
    if r.dernier == cle then r.dernier = nil end
end }

local suite = SlashCmdList.TAVERNEMACROS
SlashCmdList.TAVERNEMACROS = function(msg, ...)
    local cmd, reste = tostring(msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    reste = reste:gsub("é", "e"):gsub("É", "e")
    if cmd ~= "paladin" and cmd ~= "shockadin" then
        -- « /tm retirer » supprime tout : ne rien recréer derrière
        if EstPaladin() and (cmd == "retirer" or cmd == "remove") and not (InCombatLockdown and InCombatLockdown()) then
            local _, r = DB()
            r.actif = false
        end
        return suite(msg, ...)
    end
    if not EstPaladin() then Print("ces macros sont réservées au paladin.") return end
    if InCombatLockdown and InCombatLockdown() then Print("impossible en combat : réessayez après.") return end
    local _, r = DB()
    local verbe, quoi = reste:match("^(%S*)%s*(%S*)")
    if verbe == "retirer" or verbe == "remove" then
        if quoi == "" then
            local n = 0
            for cle in pairs(JEUX) do n = n + RetirerJeu(cle) end
            r.actif, r.sansCommunes = false, nil
            Print(("%d macro(s) supprimée(s). /tm paladin les recrée."):format(n))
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
    Print("Échap > Macros : elles sont en tête de liste. " .. ROSE .. "+|r communes, " .. ROSE .. "+M|r montée, " .. ROSE .. "+E|r PvE, " .. ROSE .. "+P|r PvP.")
    local restantes = AnciennesPresentes()
    if #restantes > 0 then
        Print(("%d ancienne(s) macro(s) de paladin encore là. « /tm paladin seul » les retire, sans toucher aux vôtres."):format(#restantes))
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
        Print("vos macros sont prêtes : tapez /tm paladin pour les créer.")
    end
end
for _, ev in ipairs({ "PLAYER_LOGIN", "SPELLS_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED" }) do f:RegisterEvent(ev) end
f:SetScript("OnEvent", function(_, ev)
    if not EstPaladin() then return end
    if ev == "PLAYER_LOGIN" then pret = true elseif not pret then return end
    if ev == "PLAYER_REGEN_ENABLED" and not enAttente then return end
    if prevue then return end
    prevue = true
    C_Timer.After(ev == "PLAYER_LOGIN" and 5 or 2, Verifier)
end)
