--[[----------------------------------------------------------------------------
    TaverneMacros — les macros de votre classe, créées en un clic.

      /tm                    ouvre le carnet de la classe et de la race (Carnet.lua) : macros, talents, sorts
      /tm choix              ouvre l'ancienne fenêtre à cases à cocher
      /tm installer          crée (ou met à jour) les macros choisies, retire les macros de l'addon décochées
      /tm installer tout     coche et installe toutes les macros de la classe (dans la limite des places)
      /tm liste              affiche les macros de la classe, cochées ou non, et leurs touches
      /tm ajouter <nom>      coche une macro (sans l'installer)
      /tm enlever <nom>      décoche une macro
      /tm defaut             revient au choix de base
      /tm nourriture <nom>   chasseur : nourriture utilisée par la macro « Nourrir »
      /tm armes 1 | 2        mémorise les armes portées comme jeu 1 ou 2 (macros « Armes », « Tank/DPS », « Pêche »)
      /tm monture <lien>     monture de la macro « Monture » (Maj + clic sur l'objet ou le sort)
      /tm retirer            supprime toutes les macros créées par l'addon
      /tm touches            pose Taper (E), Ouvrir (A), Groupe (R) et Sauver (F) sur vos touches (druide)
      /tm touches retirer    remet ce qu'il y avait sur ces touches
      /tm paladin            macros du paladin Shockadin (Paladin.lua) ; /tm paladin pve, pvp, seul, retirer
      /tm chasseur           macros du chasseur Maîtrise des bêtes (Chasseur.lua) ; /tm chasseur pve, pvp, seul, retirer
      /tm places             qui occupe les 18 places de macros du personnage
      /tm alerte <n>|non     signal de vie basse (voile rouge) sous n % de vie, 35 par défaut

    Chaque classe a ses macros de base (cochées d'office) et des macros au choix (Macros.lua). S'y ajoutent
    la macro raciale du personnage (cochée d'office) et des macros communes à toutes les classes (au choix :
    pierre de foyer, potion, bandage, cible, assistance, crâne).
    Le personnage n'a que 18 places de macros : la fenêtre compte celles qui restent.
    Les noms des sorts viennent du jeu (GetSpellInfo, d'après leur identifiant) : les macros
    marchent avec un client français comme anglais. Une macro dont le sort n'est pas encore
    appris s'installe quand même : elle servira dès que le sort sera connu.
    L'addon ne joue pas à votre place : une macro ne lance qu'un sort par appui.
------------------------------------------------------------------------------]]

local ADDON, ns = ...
local QUESTION = 134400          -- icône « ? » : remplacée par celle du sort grâce à #showtooltip

local NOMS_CLASSES = {
    WARRIOR = "guerrier", PALADIN = "paladin", HUNTER = "chasseur", ROGUE = "voleur", PRIEST = "prêtre",
    SHAMAN = "chaman", MAGE = "mage", WARLOCK = "démoniste", DRUID = "druide",
}

local function Nom(cle)
    local s = ns.SORTS[cle]
    if not s then return cle end
    local nom = GetSpellInfo and GetSpellInfo(s[1])
    if (not nom or nom == "") and C_Spell and C_Spell.GetSpellName then
        nom = C_Spell.GetSpellName(s[1])
    end
    return (nom and nom ~= "") and nom or s[2]
end

-- remplace {Nom anglais} par le nom du sort dans la langue du client
local function Corps(modele)
    return (modele:gsub("{([^}]+)}", Nom))
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(("|cffe3c27a%s|r : %s"):format(ADDON, tostring(msg)))
end

local function DB()
    if type(TaverneMacrosDB) ~= "table" then TaverneMacrosDB = {} end
    TaverneMacrosDB.creees = TaverneMacrosDB.creees or {}
    return TaverneMacrosDB
end

local function Connu(id)
    if not id then return false end
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    return IsSpellKnown and IsSpellKnown(id) or false
end

--- Vrai si le personnage connaît l'un des sorts cités par la macro (pour reconnaître sa race).
local function SortConnu(m)
    for cle in m.modele:gmatch("{([^}]+)}") do
        local s = ns.SORTS[cle]
        if s and Connu(s[1]) then return true end
    end
    return false
end

--- Macros raciales du personnage : d'après la race du jeu, sinon (race inconnue de la table, comme une
--- race propre à Forever) d'après la capacité raciale que le personnage connaît.
local function Raciales()
    local races = ns.MACROS_RACES or {}
    local race = UnitRace and select(2, UnitRace("player"))
    if race and races[race] then return races[race] end
    for _, liste in pairs(races) do
        if liste[1] and SortConnu(liste[1]) then return liste end
    end
    return {}
end

--- Macros du personnage : celles de sa classe (l'autre faction écartée), sa macro raciale, puis les communes.
local function Classe()
    local classe = select(2, UnitClass("player"))
    local toutes = ns.MACROS[classe or ""]
    if not toutes then return classe, nil end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local out = {}
    for _, m in ipairs(toutes) do
        if not m.faction or not faction or m.faction == faction then out[#out + 1] = m end
    end
    for _, m in ipairs(Raciales()) do m.genre = "raciale"; out[#out + 1] = m end
    for _, m in ipairs(ns.MACROS_COMMUNES or {}) do m.genre = "commune"; out[#out + 1] = m end
    for _, m in ipairs(ns.MACROS_EQUIPEMENT or {}) do
        if not m.classes or m.classes[classe or ""] then m.genre = "équipement"; out[#out + 1] = m end
    end
    return classe, out
end

--- Choix du personnage : { [nom] = true/false } ; sans choix enregistré, les macros de base.
-- macros de base que les touches de jeu remplacent (2.4.1) : plus installées tant que les touches sont posées
local SUPPLANTEES = {
    DRUID = { ["Colère"] = true, ["Soins"] = true, ["Félin"] = true, ["Ours"] = true, ["Humanoïde"] = true,
        ["Épines"] = true, ["Racines"] = true, ["Rôder"] = true, ["Lambeau"] = true, ["Griffure"] = true,
        ["Morsure"] = true, ["Balayage"] = true, ["Rétablissement"] = true, ["Traquenard"] = true },
}
ns.SUPPLANTEES = SUPPLANTEES

local function Supplantee(m)
    local db = DB()
    if not db.touches then return false end
    local liste = SUPPLANTEES[db.touches.classe or select(2, UnitClass("player")) or ""]
    return liste and liste[m.nom] == true or false
end

local function Choisie(m)
    if Supplantee(m) then return false end
    local choix = DB().choix
    if choix and choix[m.nom] ~= nil then return choix[m.nom] end
    return m.base == true
end

local function Choisir(m, oui)
    DB().choix = DB().choix or {}
    DB().choix[m.nom] = oui and true or false
end

local function Trouver(macros, nom)
    nom = tostring(nom or ""):lower()
    for _, m in ipairs(macros or {}) do
        if m.nom:lower() == nom then return m end
    end
    for _, m in ipairs(macros or {}) do
        if m.nom:lower():find(nom, 1, true) then return m end
    end
end

local function CorpsDe(m)
    local corps
    if m.construire then
        -- macro d'équipement : écrite d'après les armes mémorisées et les sacs du personnage
        local ok, texte = pcall(m.construire)
        corps = (ok and type(texte) == "string") and texte or '/run print("TaverneMacros : macro à refaire, /tm installer")'
    else
        corps = Corps(m.modele)
    end
    if m.nom == "Nourrir" and DB().nourriture and DB().nourriture ~= "" then
        corps = corps .. "\n/use " .. DB().nourriture
    end
    return corps:sub(1, 255)
end

local function PlacesLibres()
    local _, parPerso = GetNumMacros()
    local max = MAX_CHARACTER_MACROS or 18
    return max - (parPerso or 0)
end

local Fenetre -- rafraîchie après une installation
local MettreAJour -- défini plus bas

local function Installer(tout)
    local classe, macros = Classe()
    if not macros then Print("pas de macros prévues pour cette classe.") return end
    if InCombatLockdown and InCombatLockdown() then Print("impossible en combat : réessayez après.") return end
    if tout then for _, m in ipairs(macros) do Choisir(m, true) end end
    -- d'abord retirer les macros de l'addon décochées : elles libèrent des places
    local retirees = 0
    for _, m in ipairs(macros) do
        if not Choisie(m) and DB().creees[m.nom] then
            local index = GetMacroIndexByName(m.nom)
            if index and index > 0 then DeleteMacro(index) retirees = retirees + 1 end
            DB().creees[m.nom] = nil
        end
    end
    local crees, maj, refus = 0, 0, {}
    for _, m in ipairs(macros) do
        if Choisie(m) then
            local corps = CorpsDe(m)
            local index = GetMacroIndexByName(m.nom)
            if index and index > 0 then
                EditMacro(index, m.nom, QUESTION, corps)
                maj = maj + 1
                DB().creees[m.nom] = true
            elseif PlacesLibres() > 0 then
                local ok = CreateMacro(m.nom, QUESTION, corps, true)
                if ok then
                    crees = crees + 1
                    DB().creees[m.nom] = true
                else
                    refus[#refus + 1] = m.nom
                end
            else
                refus[#refus + 1] = m.nom
            end
        end
    end
    Print(("macros du %s : %d créée(s), %d mise(s) à jour, %d retirée(s). Échap > Macros, onglet du personnage, pour les glisser sur vos barres."):format(
        NOMS_CLASSES[classe] or classe, crees, maj, retirees))
    if #refus > 0 then
        Print("plus de place pour : " .. table.concat(refus, ", ") .. ".")
        if ns.DirePlaces then ns.DirePlaces() end
    end
    -- touches posées : une macro de touche qui manque est refaite (les places viennent d'être libérées)
    if DB().touches and ns.InstallerTouches and ns.TOUCHES[classe or ""] then
        for _, t in ipairs(ns.TOUCHES[classe]) do
            local i = GetMacroIndexByName(t.nom)
            if not i or i == 0 then ns.InstallerTouches() break end
        end
    end
    if Fenetre and Fenetre:IsShown() then Fenetre:Rafraichir() end
end

-- Macros d'équipement installées : réécrites quand ce qu'elles utilisent change (sacs, équipement, sorts), hors
-- combat seulement (le jeu interdit de modifier une macro en combat : on attend la fin du combat).
local enAttente, prevue = false, false
MettreAJour = function(dire)
    if InCombatLockdown and InCombatLockdown() then enAttente = true return end
    enAttente = false
    local _, macros = Classe()
    local n = 0
    for _, m in ipairs(macros or {}) do
        if m.construire and DB().creees[m.nom] then
            local index = GetMacroIndexByName(m.nom)
            if index and index > 0 then
                local corps = CorpsDe(m)
                local actuel = GetMacroInfo and select(3, GetMacroInfo(index))
                if corps ~= actuel then EditMacro(index, m.nom, QUESTION, corps) n = n + 1 end
            end
        end
    end
    if dire and n > 0 then Print(("%d macro(s) d'équipement mise(s) à jour."):format(n)) end
    if ns.MajTouches then pcall(ns.MajTouches) end
end

local veille = CreateFrame and CreateFrame("Frame")
if veille then
    for _, ev in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "SPELLS_CHANGED", "PLAYER_REGEN_ENABLED", "GET_ITEM_INFO_RECEIVED" }) do
        pcall(veille.RegisterEvent, veille, ev)
    end
    veille:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_REGEN_ENABLED" and not enAttente then return end
        if prevue then return end
        prevue = true
        -- regroupe les changements d'une seconde (un pillage remplit les sacs en plusieurs fois)
        local function faire() prevue = false pcall(MettreAJour) end
        if C_Timer and C_Timer.After then C_Timer.After(1, faire) else faire() end
    end)
end

local function Retirer()
    if InCombatLockdown and InCombatLockdown() then Print("impossible en combat : réessayez après.") return end
    local n = 0
    for nom in pairs(DB().creees) do
        local index = GetMacroIndexByName(nom)
        if index and index > 0 then
            DeleteMacro(index)
            n = n + 1
        end
    end
    wipe(DB().creees)
    Print(("%d macro(s) supprimée(s)."):format(n))
    if Fenetre and Fenetre:IsShown() then Fenetre:Rafraichir() end
end

local function Liste()
    local classe, macros = Classe()
    if not macros then Print("pas de macros prévues pour cette classe.") return end
    Print(("macros du %s ([x] cochée, /tm pour choisir, /tm installer pour créer) :"):format(NOMS_CLASSES[classe] or classe))
    for _, m in ipairs(macros) do
        DEFAULT_CHAT_FRAME:AddMessage(("  %s |cffe3c27a%s|r — %s"):format(Choisie(m) and "[x]" or "[  ]", m.nom, m.aide))
    end
    if classe == "HUNTER" and DB().nourriture then
        DEFAULT_CHAT_FRAME:AddMessage("  Nourriture : " .. DB().nourriture)
    end
end

-- ---------------------------------------------------------------------------
-- Fenêtre de choix
-- ---------------------------------------------------------------------------

local function CreerFenetre()
    local f = CreateFrame("Frame", "TaverneMacrosFenetre", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(460, 540)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("DIALOG")
    tinsert(UISpecialFrames, "TaverneMacrosFenetre") -- Échap la ferme

    f.titre = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.titre:SetPoint("TOP", 0, -6)

    f.compte = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.compte:SetPoint("TOPLEFT", 14, -32)
    f.compte:SetPoint("TOPRIGHT", -14, -32)
    f.compte:SetJustifyH("LEFT")

    local defil = CreateFrame("ScrollFrame", "TaverneMacrosDefil", f, "UIPanelScrollFrameTemplate")
    defil:SetPoint("TOPLEFT", 10, -52)
    defil:SetPoint("BOTTOMRIGHT", -30, 46)
    local contenu = CreateFrame("Frame", nil, defil)
    contenu:SetSize(410, 10)
    defil:SetScrollChild(contenu)
    f.contenu, f.cases = contenu, {}

    local function Bouton(texte, largeur, x, action)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(largeur, 24)
        b:SetPoint("BOTTOMLEFT", x, 12)
        b:SetText(texte)
        b:SetScript("OnClick", action)
        return b
    end
    Bouton("Installer la sélection", 160, 12, function() Installer(false) end)
    Bouton("Choix de base", 120, 178, function()
        DB().choix = nil
        f:Rafraichir()
    end)
    Bouton("Tout cocher", 110, 304, function()
        local _, macros = Classe()
        for _, m in ipairs(macros or {}) do Choisir(m, true) end
        f:Rafraichir()
    end)

    function f:Rafraichir()
        local classe, macros = Classe()
        macros = macros or {}
        self.titre:SetText(("TaverneMacros — %s"):format(NOMS_CLASSES[classe or ""] or tostring(classe)))
        local cochees, nouvelles = 0, 0
        for _, m in ipairs(macros) do
            if Choisie(m) then
                cochees = cochees + 1
                local index = GetMacroIndexByName(m.nom)
                if not (index and index > 0) then nouvelles = nouvelles + 1 end
            end
        end
        local libres = PlacesLibres()
        local couleur = nouvelles > libres and "|cffff6060" or "|cff80ff80"
        self.compte:SetText(("%d macro(s) cochée(s) sur %d · %s%d place(s) libre(s)|r pour %d à créer"):format(
            cochees, #macros, couleur, libres, nouvelles))
        local y = 0
        for i, m in ipairs(macros) do
            local c = self.cases[i]
            if not c then
                c = CreateFrame("CheckButton", nil, self.contenu, "UICheckButtonTemplate")
                c:SetSize(24, 24)
                c.libelle = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                c.libelle:SetPoint("TOPLEFT", c, "TOPRIGHT", 2, -2)
                c.libelle:SetWidth(370)
                c.libelle:SetJustifyH("LEFT")
                c.aide = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                c.aide:SetPoint("TOPLEFT", c.libelle, "BOTTOMLEFT", 0, -2)
                c.aide:SetWidth(370)
                c.aide:SetJustifyH("LEFT")
                c:SetScript("OnClick", function(btn)
                    Choisir(btn.macro, btn:GetChecked())
                    self:Rafraichir()
                end)
                c:SetScript("OnEnter", function(btn)
                    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
                    GameTooltip:AddLine(btn.macro.nom, 1, 0.82, 0.48)
                    GameTooltip:AddLine(CorpsDe(btn.macro), 1, 1, 1, true)
                    GameTooltip:Show()
                end)
                c:SetScript("OnLeave", function() GameTooltip:Hide() end)
                self.cases[i] = c
            end
            c.macro = m
            c:SetChecked(Choisie(m))
            local index = GetMacroIndexByName(m.nom)
            local etat = (index and index > 0) and " |cff80ff80(installée)|r" or ""
            local genre = m.genre == "raciale" and " |cffaaaaaa· raciale|r" or m.genre == "commune" and " |cffaaaaaa· toutes classes|r"
                or m.genre == "équipement" and " |cffaaaaaa· équipement et sacs|r" or ""
            -- vedette : macros tenues à part (Shockadin, chasseur), à la teinte de leur classe et sous leur propre étiquette
            if m.vedette then c.libelle:SetText((m.teinte or "|cfff58cba") .. m.nom .. " · " .. m.vedette .. "|r" .. etat)
            else c.libelle:SetText(m.nom .. genre .. (m.base and "" or " |cffaaaaaa· au choix|r") .. etat) end
            c.aide:SetText(m.aide)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", 4, -y)
            c:Show()
            y = y + 22 + math.max(14, c.aide:GetStringHeight()) + 8
        end
        for i = #macros + 1, #self.cases do self.cases[i]:Hide() end
        self.contenu:SetHeight(math.max(10, y))
    end

    f:SetScript("OnShow", function(self) self:Rafraichir() end)
    return f
end

local function Ouvrir()
    if not ns.MACROS[select(2, UnitClass("player")) or ""] then Print("pas de macros prévues pour cette classe.") return end
    Fenetre = Fenetre or CreerFenetre()
    if Fenetre:IsShown() then Fenetre:Hide() else Fenetre:Show() end
end

--[[----------------------------------------------------------------------------
    Touches de jeu (2.4.0, 12/12/2026, à la demande de Jobwow) : une touche par intention, sur les touches de jeu
    habituelles. E « Taper » (toute la rotation), A « Ouvrir » (premier coup), R « Groupe » (plusieurs monstres),
    F « Sauver » (soin sur soi). Chaque macro suit le niveau : on prend le palier le plus haut dont tous les sorts
    sont appris (un sort pas encore appris chez le maître bloquerait une séquence). Les macros sont posées dans la
    case de barre reliée à la touche, et, pour le druide, dans les barres de ses formes (félin, félin camouflé, ours,
    sélénien), qui remplacent la barre principale. Ce qui était dans ces cases est gardé et revient par
    /tm touches retirer. Rien n'est joué à la place du joueur : une macro ne lance qu'un sort par appui.
------------------------------------------------------------------------------]]
ns.TOUCHES = {
    DRUID = {
        { touche = "E", nom = "Taper", aide = "toute la rotation, à marteler", paliers = {
            { 1, "#showtooltip\n/startattack\n/castsequence reset=target/combat {Moonfire}, {Wrath}, {Wrath}, {Wrath}" },
            { 20, "#showtooltip\n/startattack\n/cast !{Cat Form}\n/castsequence reset=target/combat {Claw}, {Claw}, {Claw}, {Rip}" },
            { 24, "#showtooltip\n/startattack\n/cast !{Cat Form}\n/castsequence reset=target/combat {Rake}, {Claw}, {Claw}, {Ferocious Bite}" },
        } },
        { touche = "A", nom = "Ouvrir", aide = "premier coup (Rôder, puis attaque dans le dos)", paliers = {
            { 1, "#showtooltip\n/startattack\n/cast {Moonfire}" },
            { 18, "#showtooltip\n/startattack\n/cast {Faerie Fire}" },
            { 20, "#showtooltip\n/cast !{Cat Form}\n/cast [nostealth] {Prowl}\n/cast [stealth] {Shred}" },
            { 32, "#showtooltip\n/cast !{Cat Form}\n/cast [nostealth] {Prowl}\n/cast [stealth] {Ravage}" },
        } },
        { touche = "R", nom = "Groupe", aide = "forme d'ours, puis Balayage · Maj : Rugissement démoralisant", paliers = {
            { 10, "#showtooltip\n/startattack\n/cast !{Bear Form}\n/cast [mod:shift] {Demoralizing Roar}; {Maul}" },
            { 16, "#showtooltip\n/startattack\n/cast !{Bear Form}\n/cast [mod:shift] {Demoralizing Roar}; {Swipe}" },
        } },
        { touche = "F", nom = "Sauver", aide = "sortir de forme et se soigner", paliers = {
            { 1, "#showtooltip\n/cancelform [form]\n/cast [@player] {Healing Touch}" },
            { 4, "#showtooltip\n/cancelform [form]\n/castsequence [@player] reset=combat/30 {Healing Touch}, {Rejuvenation}" },
            { 12, "#showtooltip\n/cancelform [form]\n/castsequence [@player] reset=combat/30 {Regrowth}, {Rejuvenation}" },
        } },
    },
}

-- Fonction pure : le palier à prendre (le plus haut dont le niveau est atteint et dont tous les sorts sont connus)
function ns.PalierTouche(paliers, niveau, connu)
    local choisi = paliers[1]
    for _, p in ipairs(paliers) do
        if p[1] <= (niveau or 1) then
            local ok = true
            for cle in p[2]:gmatch("{([^}]+)}") do
                local s = ns.SORTS[cle]
                if not (s and connu(s[1])) then ok = false break end
            end
            if ok then choisi = p end
        end
    end
    return choisi
end

-- Fonction pure : les cases de barre d'une commande de raccourci (« ACTIONBUTTON3 », « MULTIACTIONBAR1BUTTON5 »).
-- Barre principale : la page 1 et, pour le druide, les barres de ses formes (73-84 félin, 85-96 félin camouflé,
-- 97-108 ours, 109-120 sélénien).
local BARRES_MULTI = { [1] = 60, [2] = 48, [3] = 24, [4] = 36 }
function ns.CasesDeTouche(action, classe)
    if type(action) ~= "string" or action == "" then return nil end
    local n = tonumber(action:match("^ACTIONBUTTON(%d+)$"))
    if n then
        local out = { n }
        if classe == "DRUID" then for _, d in ipairs({ 72, 84, 96, 108 }) do out[#out + 1] = d + n end end
        return out
    end
    local barre, b = action:match("^MULTIACTIONBAR(%d)BUTTON(%d+)$")
    local base = BARRES_MULTI[tonumber(barre or 0) or 0]
    if base then return { base + tonumber(b) } end
    return nil
end

local function DBT()
    local db = DB()
    db.touches = db.touches or { sauve = {} }
    db.touches.sauve = db.touches.sauve or {}
    return db.touches
end

local function CorpsTouche(t)
    local p = ns.PalierTouche(t.paliers, UnitLevel and UnitLevel("player") or 1, Connu)
    return Corps(p[2]):sub(1, 255)
end

local function NomAction(a)
    if not a then return nil end
    if a[1] == "spell" then return GetSpellInfo and GetSpellInfo(a[2]) end
    if a[1] == "macro" then return GetMacroInfo and GetMacroInfo(a[2]) end
    if a[1] == "item" then return GetItemInfo and GetItemInfo(a[2]) end
end

-- qui occupe les places de macros du personnage : celles de l'addon et les tiennes
function ns.DirePlaces()
    local max = MAX_CHARACTER_MACROS or 18
    local premier = (MAX_ACCOUNT_MACROS or 120) + 1
    local _, n = GetNumMacros()
    local tiennes, addon = {}, 0
    for i = premier, premier + (n or 0) - 1 do
        local nom = GetMacroInfo(i)
        if nom then
            if DB().creees[nom] then addon = addon + 1 else tiennes[#tiennes + 1] = nom end
        end
    end
    Print(("%d place(s) sur %d prises : %d par l'addon, %d par tes macros (%s)."):format(n or 0, max, addon, #tiennes,
        #tiennes > 0 and table.concat(tiennes, ", ") or "aucune"))
end

local function InstallerTouches()
    if InCombatLockdown and InCombatLockdown() then Print("impossible en combat : réessayez après.") return end
    local classe = select(2, UnitClass("player"))
    local liste = ns.TOUCHES[classe or ""]
    if not liste then Print("pas encore de touches prévues pour cette classe (druide pour l'instant).") return end
    local T = DBT()
    T.classe = classe
    DB().touchesNon = nil
    -- d'abord libérer les places des macros de l'addon que les touches remplacent (Félin, Ours, Colère…)
    local liberees = {}
    for nom in pairs(SUPPLANTEES[classe] or {}) do
        if DB().creees[nom] then
            local index = GetMacroIndexByName(nom)
            if index and index > 0 then DeleteMacro(index) liberees[#liberees + 1] = nom end
            DB().creees[nom] = nil
        end
    end
    table.sort(liberees)
    if #liberees > 0 then Print("remplacées par les touches : " .. table.concat(liberees, ", ") .. ".") end
    local lignes = {}
    local manque = 0
    for _, t in ipairs(liste) do
        local corps = CorpsTouche(t)
        local index = GetMacroIndexByName(t.nom)
        if index and index > 0 then
            EditMacro(index, t.nom, QUESTION, corps)
        elseif PlacesLibres() > 0 then
            index = CreateMacro(t.nom, QUESTION, corps, true)
        end
        if not index or index == 0 then
            manque = manque + 1
            lignes[#lignes + 1] = ("%s : plus de place de macro pour « %s »"):format(t.touche, t.nom)
        else
            DB().creees[t.nom] = true
            local cases = ns.CasesDeTouche(GetBindingAction and GetBindingAction(t.touche), classe)
            if not cases then
                lignes[#lignes + 1] = ("%s : la touche n'est pas reliée à une case de barre (« %s » créée, à glisser à la main)"):format(t.touche, t.nom)
            else
                local avant
                for _, slot in ipairs(cases) do
                    local ty, id, sub = GetActionInfo(slot)
                    if not (ty == "macro" and id == index) then
                        if T.sauve[slot] == nil then T.sauve[slot] = ty and { ty, id, sub } or false end
                        if slot == cases[1] then avant = NomAction(ty and { ty, id }) end
                        ClearCursor()
                        PickupMacro(index)
                        PlaceAction(slot)
                        ClearCursor()
                    end
                end
                lignes[#lignes + 1] = ("%s : %s (%s)%s"):format(t.touche, t.nom, t.aide, avant and (" — remplace " .. avant) or "")
            end
        end
    end
    for _, l in ipairs(lignes) do Print(l) end
    if manque > 0 then
        if ns.DirePlaces then ns.DirePlaces() end
        Print(("libère %d place(s) (Échap > Macros, onglet du personnage), puis /tm touches."):format(manque))
    else
        Print("touches posées. /tm touches retirer remet ce qu'il y avait avant.")
    end
end

ns.InstallerTouches = InstallerTouches

local function RetirerTouches()
    if InCombatLockdown and InCombatLockdown() then Print("impossible en combat : réessayez après.") return end
    local T = DB().touches
    local n = 0
    for slot, a in pairs((T and T.sauve) or {}) do
        ClearCursor()
        if a == false then
            PickupAction(slot)
        else
            if a[1] == "spell" and PickupSpell then PickupSpell(a[2])
            elseif a[1] == "macro" and PickupMacro then PickupMacro(a[2])
            elseif a[1] == "item" and PickupItem then PickupItem(a[2]) end
            PlaceAction(slot)
        end
        ClearCursor()
        n = n + 1
    end
    for _, liste in pairs(ns.TOUCHES) do
        for _, t in ipairs(liste) do
            local index = GetMacroIndexByName(t.nom)
            if index and index > 0 and DB().creees[t.nom] then DeleteMacro(index) DB().creees[t.nom] = nil end
        end
    end
    DB().touches = nil
    DB().touchesNon = true
    Print(("touches retirées : %d case(s) remise(s) comme avant."):format(n))
end

-- macros des touches mises à jour quand le niveau ou les sorts changent (Griffure au 24, Ravage au 32…)
function ns.MajTouches(dire)
    local T = DB().touches
    local classe = select(2, UnitClass("player"))
    local liste = T and ns.TOUCHES[classe or ""]
    if not liste then return end
    for _, t in ipairs(liste) do
        local index = GetMacroIndexByName(t.nom)
        if index and index > 0 then
            local corps = CorpsTouche(t)
            local actuel = GetMacroInfo and select(3, GetMacroInfo(index))
            if corps ~= actuel then
                EditMacro(index, t.nom, QUESTION, corps)
                if dire ~= false then Print(("touche %s : « %s » passe au niveau supérieur."):format(t.touche, t.nom)) end
            end
        end
    end
end

-- Signal de vie basse : le voile rouge du jeu pulse sous le seuil (35 % par défaut, /tm alerte <n>|non).
-- 2.4.2 (19/12/2026) : en combat, Forever rend la vie du joueur « secrète » aux addons (ni calcul ni comparaison
-- possibles : 4 678 erreurs « attempt to perform arithmetic on a secret number value » relevées par TaverneTrace).
-- Le calcul passe donc par pcall ; valeur illisible, le voile suit une courbe du jeu (C_CurveUtil + UnitHealthPercent,
-- que les textures acceptent même secrètes) quand le client la fournit, sinon il reste éteint, sans erreur.

-- Fonction pure : vrai sous le seuil, faux au-dessus, nil quand la vie n'est pas lisible (valeur secrète).
function ns.EtatVoile(vie, max, seuil, mort)
    if seuil == false or mort then return false end
    if issecretvalue and (issecretvalue(vie) or issecretvalue(max)) then return nil end
    local ok, bas = pcall(function() return max > 0 and (vie / max) * 100 < seuil end)
    if not ok then return nil end
    return bas and true or false
end

-- Courbe « part de vie → opacité » : 1 sous le seuil, 0 au-dessus ; nil si le client ne la fournit pas.
function ns.CourbeVoile(seuil)
    if not (C_CurveUtil and C_CurveUtil.CreateCurve and UnitHealthPercent) then return nil end
    local ok, c = pcall(function()
        local c = C_CurveUtil.CreateCurve()
        if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then c:SetType(Enum.LuaCurveType.Step) end
        local s = math.max(0.01, math.min(0.99, seuil / 100))
        c:AddPoint(0, 1); c:AddPoint(s, 1); c:AddPoint(s + 0.001, 0); c:AddPoint(1, 0)
        return c
    end)
    return ok and c or nil
end

local voile
local function Alerte()
    if voile or not CreateFrame then return end
    voile = CreateFrame("Frame", nil, UIParent)
    voile:SetAllPoints(UIParent)
    voile:SetFrameStrata("BACKGROUND")
    local tx = voile:CreateTexture(nil, "BACKGROUND")
    tx:SetAllPoints(voile)
    tx:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    tx:SetBlendMode("ADD")
    tx:SetVertexColor(1, 0.1, 0.1)
    voile:SetAlpha(0)
    local t, verif = 0, 0
    local bas, courbe, seuilCourbe, parCourbe = false, nil, nil, false
    voile:SetScript("OnUpdate", function(_, dt)
        verif = verif + dt
        if verif > 0.2 then
            verif = 0
            local seuil = DB().alerte
            if seuil == nil then seuil = 35 end
            local mort = UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")
            local etat = ns.EtatVoile(UnitHealth("player"), UnitHealthMax("player") or 0, seuil, mort)
            if etat == nil then
                -- vie secrète (combat) : la courbe du jeu règle l'opacité de la texture, le cadre garde la pulsation
                if seuilCourbe ~= seuil then courbe, seuilCourbe = ns.CourbeVoile(seuil), seuil end
                local ok = courbe and pcall(function() tx:SetAlpha(UnitHealthPercent("player", false, courbe)) end)
                parCourbe = ok and true or false
                bas = parCourbe
            else
                if parCourbe then tx:SetAlpha(1); parCourbe = false end
                bas = etat
            end
        end
        if bas then
            t = t + dt
            voile:SetAlpha(0.45 + 0.4 * math.sin(t * 6))
        elseif voile:GetAlpha() > 0 then
            t = 0
            voile:SetAlpha(0)
        end
    end)
end

local mise = CreateFrame and CreateFrame("Frame")
if mise then
    mise:RegisterEvent("PLAYER_LOGIN")
    mise:RegisterEvent("PLAYER_LEVEL_UP")
    mise:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_LOGIN" then
            pcall(Alerte)
            -- première fois : les touches sont posées d'office pour une classe prévue (sauf après /tm touches retirer)
            local classe = select(2, UnitClass("player"))
            if ns.TOUCHES[classe or ""] and not DB().touches and not DB().touchesNon then
                local function faire() if not InCombatLockdown() then pcall(InstallerTouches) end end
                if C_Timer and C_Timer.After then C_Timer.After(5, faire) else faire() end
            end
        else
            local function faire() if not InCombatLockdown() then pcall(ns.MajTouches) end end
            if C_Timer and C_Timer.After then C_Timer.After(2, faire) else faire() end
        end
    end)
end


SLASH_TAVERNEMACROS1 = "/tm"
SLASH_TAVERNEMACROS2 = "/taverne-macros"
SlashCmdList.TAVERNEMACROS = function(msg)
    local brut = tostring(msg or ""):match("^%s*(.-)%s*$") or ""
    local cmd, reste = brut:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "installer" or cmd == "install" then
        Installer(reste:lower() == "tout" or reste:lower() == "all")
    elseif cmd == "retirer" or cmd == "remove" then
        Retirer()
    elseif cmd == "liste" or cmd == "list" then
        Liste()
    elseif cmd == "ajouter" or cmd == "enlever" or cmd == "add" or cmd == "del" then
        local _, macros = Classe()
        local m = Trouver(macros, reste)
        if not m then Print(("macro introuvable : « %s » (/tm liste)."):format(reste)) return end
        Choisir(m, cmd == "ajouter" or cmd == "add")
        Print(("« %s » %s. /tm installer pour appliquer."):format(m.nom, (cmd == "ajouter" or cmd == "add") and "cochée" or "décochée"))
    elseif cmd == "defaut" or cmd == "défaut" or cmd == "reset" then
        DB().choix = nil
        Print("retour au choix de base. /tm installer pour appliquer.")
    elseif cmd == "armes" or cmd == "weapons" then
        local E = ns.Equipement
        local n = tonumber(reste)
        if n == 1 or n == 2 then
            local ok, jeu = E.Memoriser(n)
            if not ok then Print(jeu .. " : équipez d'abord ce jeu d'armes.") return end
            Print(("jeu d'armes %d : %s."):format(n, E.NomsJeu(jeu)))
            MettreAJour(true)
        else
            Print("jeu 1 : " .. E.NomsJeu(E.Jeu(1)) .. " · jeu 2 : " .. E.NomsJeu(E.Jeu(2))
                .. ". Équipez un jeu puis /tm armes 1 (ou 2) pour le mémoriser.")
        end
    elseif cmd == "monture" or cmd == "mount" then
        if ns.Equipement.ChoisirMonture(reste) then
            Print(DB().monture and "monture retenue pour la macro « Monture »." or "monture oubliée : la macro prendra celle des sacs.")
            MettreAJour(true)
        else
            Print("tapez /tm monture puis Maj + clic sur la monture (dans un sac ou le grimoire) avant Entrée.")
        end
    elseif cmd == "places" or cmd == "slots" then
        ns.DirePlaces()
    elseif cmd == "touches" or cmd == "keys" then
        if reste:lower() == "retirer" or reste:lower() == "remove" then RetirerTouches() else InstallerTouches() end
    elseif cmd == "alerte" or cmd == "alert" then
        local r = reste:lower()
        local n = tonumber(r)
        if r == "non" or r == "off" then DB().alerte = false
        elseif n and n > 0 and n < 100 then DB().alerte = n
        else DB().alerte = nil end
        Print(DB().alerte == false and "signal de vie basse coupé."
            or ("signal de vie basse sous %d %% de vie."):format(DB().alerte or 35))
    elseif cmd == "nourriture" or cmd == "food" then
        DB().nourriture = (reste ~= "" and reste) or nil
        Print(DB().nourriture and ("nourriture : " .. DB().nourriture .. ". Relancez /tm installer pour mettre la macro à jour.") or "nourriture retirée de la macro.")
    else
        Ouvrir()
    end
end

-- API pour les tests
_G.TaverneMacros = { InstallerTouches = InstallerTouches, RetirerTouches = RetirerTouches, Corps = Corps, CorpsDe = CorpsDe, Installer = Installer, Retirer = Retirer, Choisie = Choisie,
    Choisir = Choisir, Classe = Classe, Raciales = Raciales, MettreAJour = function(...) return MettreAJour(...) end, ns = ns }
