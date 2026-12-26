--[[----------------------------------------------------------------------------
    TaverneMacros 2.6.0 (22/12/2026) : macros du prêtre, Ombre (« O … ») et leveling (« L … »).

      /tm leveling            crée (ou met à jour) les macros de leveling
      /tm ombre               crée (ou met à jour) les macros Ombre
      /tm leveling retirer    supprime uniquement les macros de leveling (de même : /tm ombre retirer)

    Une macro n'est créée que lorsque son sort est appris : les 18 places ne servent pas à des sorts à venir. Les
    suivantes arrivent seules, hors combat, après le passage chez le maître. Une macro supprimée à la main n'est pas
    recréée d'office. Ni les macros du joueur, ni les barres d'action ne sont touchées.

    /startattack : sur les sorts offensifs, avec [harm,nodead] pour ne pas accrocher un ennemi non ciblé. Absent de
    la baguette (il l'arrêterait), des soins, de la forme et de la fuite (un coup romprait la peur).
------------------------------------------------------------------------------]]
local _, ns = ...
local TM = _G.TaverneMacros
if not (TM and ns.MACROS and ns.MACROS.PRIEST) then return end

local QUESTION = 134400
local SORTS = {
    ["Shadow Word: Death"] = { 1309595, "Mot de l'ombre : Mort" },
    ["Shadowform"] = { 15473, "Forme d'Ombre" },
    ["Silence"] = { 15487, "Silence" },
}
for cle, s in pairs(SORTS) do ns.SORTS[cle] = ns.SORTS[cle] or s end

local function Connu(cle)
    local s = ns.SORTS[cle]
    if not s then return false end
    if IsPlayerSpell and IsPlayerSpell(s[1]) then return true end
    if IsSpellKnown and IsSpellKnown(s[1]) then return true end
    -- recherche par nom : ne répond que pour un sort du grimoire (utile si l'identifiant du rang 1 a été remplacé)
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

local ATTAQUE = "#showtooltip\n/startattack [harm,nodead]\n"
local SUITE = ATTAQUE .. "/castsequence [nochanneling] reset=target/combat "
local SOI = "[mod:shift,@player] {Renew}; [@mouseover,help,nodead][help,nodead][@player] "

-- sort : celui qui doit être appris pour que la macro soit créée
ns.MACROS_LEVELING = {
    { nom = "L Combat", sort = "Smite", aide = "Leveling : la rotation à marteler, elle suit vos sorts (Châtiment, puis Attaque mentale, puis Fouet mental)", construire = Paliers({
        ATTAQUE .. "/cast {Smite}",
        SUITE .. "{Smite}, {Shadow Word: Pain}, {Smite}, {Smite}, {Smite}, {Smite}",
        SUITE .. "{Mind Blast}, {Shadow Word: Pain}, {Smite}, {Smite}, {Smite}, {Mind Blast}, {Smite}, {Smite}",
        SUITE .. "{Mind Blast}, {Shadow Word: Pain}, {Mind Flay}, {Mind Flay}, {Mind Blast}, {Mind Flay}, {Mind Flay}",
    }) },
    { nom = "L Baguette", sort = "Shoot", modele = "#showtooltip\n/cast [nochanneling] !{Shoot}", aide = "Leveling : baguette pour finir sans mana, un second appui ne l'arrête pas" },
    { nom = "L Bouclier", sort = "Power Word: Shield", modele = "#showtooltip\n/cast [mod:shift,@mouseover,help,nodead][mod:shift,help,nodead][@player] {Power Word: Shield}", aide = "Leveling : Bouclier sur vous · Maj : sur l'allié survolé ou ciblé" },
    { nom = "L Suivant", sort = "Shadow Word: Pain", modele = "#showtooltip\n/targetenemy [noharm][dead]\n/startattack [harm,nodead]\n/cast {Shadow Word: Pain}", aide = "Leveling : prend l'ennemi suivant si vous n'en avez plus, puis Mot de l'ombre : Douleur" },
    { nom = "L Fuite", sort = "Fade", aide = "Leveling : arrête l'attaque, puis Cri psychique · Maj : Oubli", construire = Paliers({
        "#showtooltip\n/stopattack\n/stopcasting\n/cast {Fade}",
        "#showtooltip\n/stopattack\n/stopcasting\n/cast [mod:shift] {Fade}; {Psychic Scream}",
    }) },
    { nom = "L Buffs", sort = "Power Word: Fortitude", aide = "Leveling : vos améliorations sur vous, un appui par sort", construire = Paliers({
        "#showtooltip\n/cast [@player] {Power Word: Fortitude}",
        "#showtooltip\n/castsequence [@player] reset=15 {Power Word: Fortitude}, {Inner Fire}",
        "#showtooltip\n/castsequence [@player] reset=15 {Power Word: Fortitude}, {Inner Fire}, {Divine Spirit}",
    }) },
}

ns.MACROS_OMBRE = {
    { nom = "O Douleur", sort = "Shadow Word: Pain", modele = ATTAQUE .. "/cast [@mouseover,harm,nodead][] {Shadow Word: Pain}", aide = "Ombre : Mot de l'ombre : Douleur (ennemi survolé, sinon votre cible)" },
    { nom = "O Mental", sort = "Mind Blast", modele = ATTAQUE .. "/cast {Mind Blast}", aide = "Ombre : Attaque mentale" },
    { nom = "O Fouet", sort = "Mind Flay", modele = ATTAQUE .. "/cast [nochanneling:{Mind Flay}] {Mind Flay}", aide = "Ombre : Fouet mental, sans couper la canalisation en cours" },
    { nom = "O Peste", sort = "Devouring Plague", modele = ATTAQUE .. "/cast [mod:shift] {Vampiric Embrace}; {Devouring Plague}", aide = "Ombre : Peste dévorante · Maj : Étreinte vampirique" },
    { nom = "O Mort", sort = "Shadow Word: Death", modele = ATTAQUE .. "/cast {Shadow Word: Death}", aide = "Ombre : Mot de l'ombre : Mort (vous blesse si la cible survit)" },
    { nom = "O Châtiment", sort = "Smite", modele = ATTAQUE .. "/cast [mod:shift] {Holy Fire}; {Smite}", aide = "Avant la Forme d'Ombre : Châtiment · Maj : Flammes sacrées" },
    { nom = "O Silence", sort = "Silence", modele = "#showtooltip\n/stopcasting\n/startattack [harm,nodead]\n/cast [@focus,harm,nodead][] {Silence}", aide = "Ombre : Silence immédiat (focalisation, sinon votre cible)" },
    { nom = "O Forme", sort = "Shadowform", modele = "#showtooltip {Shadowform}\n/cast [noform] {Shadowform}", aide = "Ombre : Forme d'Ombre, sans en sortir par un second appui" },
    { nom = "O Soin", sort = "Lesser Heal", aide = "quitte la Forme d'Ombre, puis Soins inférieurs ou rapides (survol, cible, vous) · Maj : Rénovation sur vous", construire = Paliers({
        "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] {Lesser Heal}",
        "#showtooltip\n/cast " .. SOI .. "{Lesser Heal}",
        "#showtooltip\n/cast " .. SOI .. "{Flash Heal}",
        "#showtooltip\n/cancelaura {Shadowform}\n/cast " .. SOI .. "{Flash Heal}",
    }) },
}

-- dans l'ordre de priorité quand les places manquent
local GROUPES = {
    { cle = "leveling", titre = "leveling", macros = ns.MACROS_LEVELING },
    { cle = "ombre", titre = "Ombre", macros = ns.MACROS_OMBRE },
}
do
    local i = 0
    for _, g in ipairs(GROUPES) do
        for _, m in ipairs(g.macros) do i = i + 1 table.insert(ns.MACROS.PRIEST, i, m) end
    end
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe3c27aTaverneMacros|r : " .. tostring(msg))
end

local function Index(nom)
    local i = GetMacroIndexByName(nom)
    return i and i > 0 and i or nil
end

local function Libres()
    local _, n = GetNumMacros()
    return (MAX_CHARACTER_MACROS or 18) - (n or 0)
end

-- réglages ; db.groupes[cle] = false après « retirer »
local function DB()
    TaverneMacrosDB = type(TaverneMacrosDB) == "table" and TaverneMacrosDB or {}
    local db = TaverneMacrosDB
    db.creees = db.creees or {}
    if not db.groupes then
        db.groupes = {}
        -- 2.5.0 : macros Ombre déjà retirées par le joueur
        if db.ombre and db.choix and db.choix["O Douleur"] == false then db.groupes.ombre = false end
        db.ombre = nil
    end
    return db
end

local function Pret()
    if select(2, UnitClass("player")) ~= "PRIEST" then Print("ces macros sont réservées au prêtre.") return false end
    if InCombatLockdown and InCombatLockdown() then Print("impossible en combat : réessayez après.") return false end
    return true
end

-- place occupée par une macro de l'addon dont le sort n'est pas appris (2.5.0 les créait toutes)
local function LibererUne()
    local db = DB()
    for _, g in ipairs(GROUPES) do
        for _, m in ipairs(g.macros) do
            local i = db.creees[m.nom] and not Connu(m.sort) and Index(m.nom)
            if i then
                DeleteMacro(i)
                db.creees[m.nom] = nil
                return true
            end
        end
    end
end

local refusDits = false
local function Installer(g, demande)
    local db = DB()
    local crees, maj, refus, tiennes, attente = {}, 0, {}, {}, {}
    for _, m in ipairs(g.macros) do
        local index = Index(m.nom)
        if index and not db.creees[m.nom] then
            tiennes[#tiennes + 1] = m.nom
        elseif index then
            if demande then
                EditMacro(index, m.nom, QUESTION, TM.CorpsDe(m))
                TM.Choisir(m, true)
                maj = maj + 1
            end
        elseif not Connu(m.sort) then
            attente[#attente + 1] = m.nom
        elseif demande or not db.creees[m.nom] then
            if (Libres() > 0 or LibererUne()) and CreateMacro(m.nom, QUESTION, TM.CorpsDe(m), true) then
                db.creees[m.nom] = true
                TM.Choisir(m, true)
                crees[#crees + 1] = m.nom
            else
                refus[#refus + 1] = m.nom
            end
        end
    end
    if #crees > 0 then
        Print(("macros %s créées : %s. Échap > Macros, onglet du personnage, pour les glisser sur vos barres."):format(g.titre, table.concat(crees, ", ")))
    end
    if demande then
        if maj > 0 then Print(("macros %s : %d mise(s) à jour."):format(g.titre, maj)) end
        if #tiennes > 0 then Print("laissées telles quelles, car à vous : " .. table.concat(tiennes, ", ") .. ".") end
        if #attente > 0 then Print("créées dès que leur sort sera appris : " .. table.concat(attente, ", ") .. ".") end
    end
    if #refus > 0 and (demande or not refusDits) then
        refusDits = true
        Print("plus de place pour : " .. table.concat(refus, ", ") .. ". Libérez des places, puis /tm " .. g.cle .. ".")
        if ns.DirePlaces then ns.DirePlaces() end
    end
end

local function Retirer(g)
    local db, n = DB(), 0
    for _, m in ipairs(g.macros) do
        if db.creees[m.nom] then
            local index = Index(m.nom)
            if index then DeleteMacro(index) n = n + 1 end
            db.creees[m.nom] = nil
        end
        TM.Choisir(m, false)
    end
    db.groupes[g.cle] = false
    Print(("%d macro(s) %s supprimée(s). /tm %s les recrée."):format(n, g.titre, g.cle))
end

local ALIAS = { ombre = 2, shadow = 2, leveling = 1, levelling = 1, pex = 1 }
-- pour le carnet (Carnet.lua)
ns.JEUX_CLASSE = ns.JEUX_CLASSE or {}
ns.JEUX_CLASSE.PRIEST = {
    jeux = { leveling = GROUPES[1], ombre = GROUPES[2] },
    pour = function(mode) return mode.cle:find("ombre") and { "leveling", "ombre" } or {} end,
    prete = function(m) return Connu(m.sort) end,
    oublier = function(cle) DB().groupes[cle] = false end,
}

local suite = SlashCmdList.TAVERNEMACROS
SlashCmdList.TAVERNEMACROS = function(msg, ...)
    local cmd, reste = tostring(msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    local g = GROUPES[ALIAS[cmd] or 0]
    if not g then return suite(msg, ...) end
    if not Pret() then return end
    if reste == "retirer" or reste == "remove" then
        Retirer(g)
    else
        DB().groupes[g.cle] = nil
        Installer(g, true)
    end
end

-- à la connexion, puis à chaque sort appris : crée ce qui manque, hors combat (sinon à la fin du combat)
local f = CreateFrame("Frame")
local pret, prevue, enAttente = false, false, false
local function Verifier()
    prevue = false
    if InCombatLockdown and InCombatLockdown() then enAttente = true return end
    enAttente = false
    for _, g in ipairs(GROUPES) do
        if DB().groupes[g.cle] ~= false then Installer(g, false) end
    end
end
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("SPELLS_CHANGED")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, ev)
    if select(2, UnitClass("player")) ~= "PRIEST" then return end
    if ev == "PLAYER_LOGIN" then pret = true elseif not pret then return end
    if ev == "PLAYER_REGEN_ENABLED" and not enAttente then return end
    if prevue then return end
    prevue = true
    C_Timer.After(ev == "PLAYER_LOGIN" and 5 or 2, Verifier)
end)
