-- TaverneRoutes - Core : namespace, événements, variables sauvegardées, commandes
local ADDON, PK = ...
TaverneRoutes = PK -- global, pour le debug (/dump TaverneRoutes) et les packs de guides externes

PK.version = "1.9.4"
PK.guides = {}
PK.guideOrder = {}

---------------------------------------------------------------------------
-- Langues : le texte source est en français ; PK.TRS[locale][texte français] = traduction.
-- Les fichiers Locales/*.lua remplissent PK.TRS au chargement ; la langue active est choisie au chargement
-- de la base (réglage « Langue », sinon la langue du client ; anglais pour les langues non traduites).
---------------------------------------------------------------------------
PK.TRS = {}
PK.TR = {}
PK.LOCALES = { "frFR", "enUS", "deDE", "esES" }
PK.LOCALE_NAMES = { frFR = "Français", enUS = "English", deDE = "Deutsch", esES = "Español" }
local LOCALE_ALIAS = { enGB = "enUS", esMX = "esES" }
function PK.L(s)
    if s == nil then return s end
    return PK.TR[s] or s
end
-- format traduit : PK.LF("Étape %d / %d", a, b)
function PK.LF(fmt, ...) return string.format(PK.L(fmt), ...) end
local L, LF = PK.L, PK.LF
function PK:ClientLocale()
    local loc = GetLocale and GetLocale() or "frFR"
    return LOCALE_ALIAS[loc] or loc
end
-- Les fichiers de langue s'enregistrent dans PK.LOCALE_PARTS[loc] (fonctions qui remplissent la table) :
-- seule la langue choisie est construite, les autres sont libérées (économie de mémoire).
PK.LOCALE_PARTS = {}
function PK.RegisterLocale(loc, fill)
    local parts = PK.LOCALE_PARTS[loc] or {}
    PK.LOCALE_PARTS[loc] = parts
    parts[#parts + 1] = fill
end
function PK:ApplyLocale()
    local want = self.db and self.db.locale
    if not want or want == "auto" then want = self:ClientLocale() end
    if want ~= "frFR" and not self.TRS[want] and not self.LOCALE_PARTS[want] then want = "enUS" end
    self.locale = want
    local parts = self.LOCALE_PARTS[want]
    if want ~= "frFR" and parts then
        local T = self.TRS[want] or {}
        self.TRS[want] = T
        -- ordre d'enregistrement : les textes (Text_*) avant les noms (Names_*) ; un texte déjà rempli n'est pas écrasé
        for _, fill in ipairs(parts) do fill(T) end
    end
    self.LOCALE_PARTS = {}
    self.TR = want == "frFR" and {} or (self.TRS[want] or {})
end

local DEFAULTS = {
    auto = { accept = true, turnin = true, onlyGuideQuests = true },
    ui = { shown = true, locked = false, scale = 1 },
    arrow = { shown = true, locked = false, scale = 1 },
    arrivalRadius = 8, -- en mètres (yards) : distance pour valider une étape "aller à"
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

-- Mode de jeu : « auto » (le serveur dit s'il est Hardcore), « hardcore » ou « normal »
function PK:IsHardcore()
    local mode = self.db and self.db.mode or "auto"
    if mode == "hardcore" then return true end
    if mode == "normal" then return false end
    if C_GameRules and C_GameRules.IsHardcoreActive then
        local ok, hc = pcall(C_GameRules.IsHardcoreActive)
        if ok then return hc and true or false end
    end
    return true -- par défaut, prudence
end

function PK:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffe0a23bTaverneRoutes|r : " .. tostring(msg))
end

-- Enregistrement d'un guide (appelé par les fichiers du dossier Guides)
function PK:RegisterGuide(guide)
    assert(type(guide) == "table" and guide.id and type(guide.steps) == "table",
        "TaverneRoutes : guide invalide (id et steps obligatoires)")
    if not self.guides[guide.id] then
        table.insert(self.guideOrder, guide.id)
    end
    self.guides[guide.id] = guide
end

-- Petit bus d'événements : plusieurs modules peuvent écouter le même événement
local eventFrame = CreateFrame("Frame")
PK.eventFrame = eventFrame
local handlers = {}

function PK:On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        eventFrame:RegisterEvent(event)
    end
    table.insert(handlers[event], fn)
end

-- Erreurs : affichées dans le chat (une fois chacune) et gardées pour /tr debug, sans bloquer les autres modules
PK.errors = {}
function PK:ReportError(where, err)
    local msg = tostring(err)
    for _, e in ipairs(self.errors) do if e[2] == msg then return end end
    self.errors[#self.errors + 1] = { where, msg }
    if self.db then
        self.db.lastErrors = self.db.lastErrors or {}
        table.insert(self.db.lastErrors, 1, { where, msg, self.version })
        while #self.db.lastErrors > 10 do table.remove(self.db.lastErrors) end
    end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555TaverneRoutes - erreur|r (" .. tostring(where) .. ") : " .. msg)
    end
end
local function trace(e) return tostring(e) .. ((debugstack and ("\n" .. (debugstack(2, 4, 0) or ""))) or "") end
function PK:Safe(where, fn, ...)
    local args, n = { ... }, select("#", ...)
    local res = { xpcall(function() return fn(unpack(args, 1, n)) end, trace) }
    if not res[1] then self:ReportError(where, res[2]); return nil end
    return unpack(res, 2)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if list then
        for i = 1, #list do PK:Safe(event, list[i], event, ...) end
    end
end)

-- Callbacks internes (initialisation des modules à la connexion)
PK.initCallbacks = {}
function PK:OnInit(fn) table.insert(self.initCallbacks, fn) end

PK:On("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    TaverneRoutesDB = TaverneRoutesDB or {}
    TaverneRoutesCharDB = TaverneRoutesCharDB or {}
    applyDefaults(TaverneRoutesDB, DEFAULTS)
    applyDefaults(TaverneRoutesCharDB, { stepIndex = 1, skipped = {}, reached = {} })
    PK.db = TaverneRoutesDB
    PK.char = TaverneRoutesCharDB
    -- 1.6.2 : passage unique à l'habillage épuré, même quand l'ancien habillage et la police classique avaient été
    -- enregistrés (07/12/2026 : la 1.6.0 gardait le journal doré) ; /tr habillage journal le rend
    PK.db.ui = PK.db.ui or {}
    if PK.db.ui.passePro ~= 1 then
        PK.db.ui.skin, PK.db.ui.font, PK.db.ui.passePro = nil, nil, 1
    end
    PK:ApplyLocale()
end)

PK:On("PLAYER_LOGIN", function()
    for i, fn in ipairs(PK.initCallbacks) do PK:Safe("init " .. i, fn) end
    if PK.MissingAPI then PK.db.missingAPI = { version = PK.version, build = GetBuildInfo and select(2, GetBuildInfo()), list = PK:MissingAPI() } end
    PK:Safe("guide", PK.SelectGuideOnLogin, PK)
    -- TaverneTrace repropose ses routes juste après (classe et race connues) : on vérifie alors le guide suivi
    if C_Timer and C_Timer.After then C_Timer.After(2, function() PK:Safe("verif", PK.VerifierGuideSuivi, PK) end) end
    PK:Print(LF("v%s%s chargé. Tape |cffffff00/tr|r pour l'aide.", PK.version, PK.flavor and (" (" .. PK.flavor .. ")") or ""))
    PK:ShowVersionNotes()
    -- WoW Forever : données issues de la bêta, prévenir à chaque connexion jusqu'à la mise à jour de lancement
    if PK.flavor and PK.FOREVER_BETA_DATA then
        PK:Print(L("|cffffd100WoW Forever :|r les statistiques des objets viennent maintenant du jeu de la sortie. Les guides sont encore basés sur la bêta : ils seront mis à jour dès que les données des quêtes de la sortie seront publiées."))
    end
end)
PK.FOREVER_BETA_DATA = false -- données de la sortie (relevé en jeu par TaverneTrace, Questie aca0da1)

-- Une seule fois par nouvelle version : nouveautés et signalement des bugs
function PK:ShowVersionNotes()
    if PK.db.lastVersion ~= PK.version then
        if PK.db.lastVersion then
            PK:Print(LF("Mis à jour en v%s : %s", PK.version, L("Objectifs plus précis : chaque objectif a ses secteurs (monstres qui lâchent l'objet, coffres et plantes, monstres à tuer), lus en jeu dans Questie. La flèche et Shortest Path Forever visent le secteur le plus proche de ce qu'il te reste à faire. /tr secteurs pour les voir.")))
        end
        PK:Print(L("Des mises à jour arrivent régulièrement. Un bug, une étape bizarre ou une idée ? Tape |cffffff00/tr bug|r ou clique sur « Signaler un bug » dans le menu."))
        -- WoW Forever : conseiller Shortest Path Forever pour une flèche qui suit les vrais chemins
        if PK.flavor and C_Timer then
            C_Timer.After(6, function()
                if not (PK.SPFInstalled and PK:SPFInstalled()) then
                    PK:Print(L("|cffffd100Astuce :|r pour une flèche plus précise qui suit les vrais chemins (relief, ponts, grottes, ascenseurs, vols), installe aussi l'addon gratuit |cffffff00Shortest Path Forever|r (CurseForge ou Wago, avec ForeverCore). TaverneRoutes s'y branche tout seul."))
                end
            end)
        end
        PK.db.lastVersion = PK.version
    end
end

-- Commandes : /tr et /taverneroutes
SLASH_TAVERNEROUTES1 = "/tr"
SLASH_TAVERNEROUTES2 = "/taverneroutes"

-- Aide : construite à l'affichage (la langue est choisie après le chargement des fichiers)
-- Aide : commandes rangées par thème, dans l'ordre où on s'en sert (construite à l'affichage,
-- la langue est choisie après le chargement des fichiers). Les lignes gardent leur texte d'origine : leurs
-- traductions (Locales/Text_*.lua) restent valables ; seuls les titres de rubrique sont traduits ici.
local HELP_TITLES = {
    ["Bien démarrer"] = { enUS = "Getting started", deDE = "Erste Schritte", esES = "Primeros pasos" },
    ["Suivre le guide"] = { enUS = "Following the guide", deDE = "Dem Guide folgen", esES = "Seguir la guía" },
    ["Se repérer"] = { enUS = "Finding your way", deDE = "Orientierung", esES = "Orientarse" },
    ["Quêtes et suivi"] = { enUS = "Quests and tracker", deDE = "Quests und Tracker", esES = "Misiones y seguimiento" },
    ["Ton personnage"] = { enUS = "Your character", deDE = "Dein Charakter", esES = "Tu personaje" },
    ["Groupe et donjons"] = { enUS = "Group and dungeons", deDE = "Gruppe und Dungeons", esES = "Grupo y mazmorras" },
    ["Sécurité (Hardcore)"] = { enUS = "Safety (Hardcore)", deDE = "Sicherheit (Hardcore)", esES = "Seguridad (Hardcore)" },
    ["Affichage"] = { enUS = "Display", deDE = "Anzeige", esES = "Visualización" },
    ["Aide et données"] = { enUS = "Help and data", deDE = "Hilfe und Daten", esES = "Ayuda y datos" },
}
local function helpTitle(t)
    local tr = HELP_TITLES[t]
    return (tr and PK.locale and tr[PK.locale]) or t
end

local function helpSections()
    return {
        { title = helpTitle("Bien démarrer"), lines = {
            L("/tr menu         - panneau central : guide, groupe, métiers, réglages, aide (bouton menu, trois traits)"),
            L("/tr show | hide  - afficher / masquer la fenêtre"),
            L("/tr detect       - détecter race, classe et niveau et charger le bon guide"),
            L("/tr guides       - lister les guides disponibles"),
            L("/tr load <id>    - charger un guide"),
            L("/tr reset        - recommencer le guide actuel"),
            L("/tr mode [auto|normal|hardcore] - mode de jeu (auto : détecté sur le serveur)"),
        } },
        { title = helpTitle("Suivre le guide"), lines = {
            L("/tr next | prev  - étape suivante (passer) / précédente"),
            L("/tr auto         - activer / désactiver l'auto-accept et l'auto-rendu"),
            L("/tr compact      - mode compact : l'action seule"),
            L("/tr boutons - boutons d'action de l'étape (objet, cible, butin de quête, foyer) ; cible, butin, reset"),
            L("Manette ou raccourcis : Échap > Raccourcis > AddOns > TaverneRoutes (étape suivante, équiper l'objet proposé…)"),
            L("/tr route [n|auto] - suivre la route d'une autre race de ta faction (seul ou en groupe)"),
            L("/tr routes jouees|toutes - détection automatique : routes jouées seulement, ou tous les guides"),
            L("/tr stats        - temps et XP par étape du guide actuel"),
        } },
        { title = helpTitle("Se repérer"), lines = {
            L("/tr arrow        - afficher / masquer la flèche"),
            L("/tr fleche tomtom | interne | gps | /tr fond nuit | /tr opacite 60 - flèche TomTom ou interne, style, couleur et opacité du fond"),
            L("/tr chemin - flèche par les vrais chemins avec Shortest Path Forever (on, off, go pour reprendre, état)"),
            L("/tr chemin reperes - garder ou effacer la flèche et les repères de TaverneRoutes quand Shortest Path guide"),
            L("/tr secteurs - secteurs des objectifs de l'étape (source, distance) ; on, off"),
            L("/tr repere - repère dans le monde (losange et faisceau sur la destination)"),
            L("/tr pins         - afficher / masquer les repères carte et minimap"),
            L("/tr cherche <texte> - quêtes, PNJ, monstres, objets · /tr va <n> - flèche · /tr rares · /tr persos"),
            L("/tr proches - quêtes et rendus tout près de toi (liste, son) · /tr services - services proches"),
            L("/tr marchand, reparer, auberge, vol, banque, ventes, ecurie - la flèche va au plus proche · /tr ranger - quêtes grises"),
        } },
        { title = helpTitle("Quêtes et suivi"), lines = {
            L("/tr tracker      - afficher / masquer le suivi des quêtes"),
            L("/tr attach       - coller / détacher le suivi des quêtes de la fenêtre du guide"),
            L("/tr onglets      - guide, quêtes et métiers dans une seule fenêtre à onglets (ou fenêtres séparées)"),
            L("/tr monstres - icône de quête sur les barres de nom (infobulle : /tr monstres infobulle)"),
            L("/tr infos - les dernières infos (conseils, quêtes proches…) · /tr infos chat : aussi dans la discussion"),
            L("/tr positions - PNJ déplacés détectés (positions corrigées automatiquement)"),
        } },
        { title = helpTitle("Ton personnage"), lines = {
            L("/tr talents      - modèles de talents conseillés et où placer tes points"),
            L("/tr talents importer <code> - utiliser un code de talents (guide, ami) comme modèle"),
            L("/tr equipement - comparaison d'équipement (infobulle, fenêtre « Équiper ? », récompenses de quête)"),
            L("/tr metiers      - suivi des métiers (add <métier> | del <métier> | auto | conseil)"),
            L("/tr camp - guide des feux de camp (The Great Outdoors, Camping 101 de tes métiers)"),
            L("/tr confort - automatismes : objets gris, réparation, vol conseillé, dialogues, invocations, duels…"),
        } },
        { title = helpTitle("Groupe et donjons"), lines = {
            L("/tr groupe       - onglet Groupe : membres, rôles, route commune"),
            L("/tr mate add <nom> <race> <classe> [rôle] | del <nom> | role <nom> <rôle>"),
            L("/tr role <tank|soigneur|dps> - ton rôle"),
            L("/tr classsteps | groupquests - quêtes de classe des coéquipiers / quêtes de groupe"),
            L("/tr share        - partager à ton duo les quêtes qui lui manquent"),
            L("/tr autoshare    - activer / désactiver le partage automatique"),
            L("/tr watch        - activer / désactiver la surveillance du duo"),
            L("/tr dj - donjons à ton niveau · /tr dj <donjon> - charge son guide (wc, rfk, sm…)"),
            L("/tr donjon - quêtes de donjon (on, off, auto, passer, reprendre) ; /tr lfg - message de recherche de groupe"),
        } },
        { title = helpTitle("Sécurité (Hardcore)"), lines = {
            L("/tr alerts       - activer / désactiver les alertes de danger"),
            L("/tr mort - raccourci par la mort (mode normal) : mourir pour réapparaître près de la destination"),
        } },
        { title = helpTitle("Affichage"), lines = {
            L("/tr options      - réglages (clic droit sur le bouton menu)"),
            L("/tr width 400    - largeur de la fenêtre (ou glisse la poignée en bas à droite)"),
            L("/tr height 220   - hauteur max de l'étape (au-delà : molette pour défiler)"),
            L("/tr scale 0.9    - taille du guide (ou Ctrl + molette sur la fenêtre)"),
            L("/tr trackerscale 0.8 | /tr arrowscale 1.2 - taille du suivi / de la flèche"),
            L("/tr trackerbg    - fond du suivi : toujours visible / seulement au survol"),
            L("/tr trackerwidth 300 - largeur du suivi quand il est détaché"),
            L("/tr font         - police moderne (Arial Narrow) ou classique (Friz)"),
            L("/tr habillage pro|journal|moderne - style des fenêtres (épuré, journal WoW ou plat), après /reload"),
            L("/tr minimap      - afficher / masquer le bouton de la minimap"),
            L("/tr lock         - verrouiller / déverrouiller les fenêtres"),
            L("/tr resetlayout  - remettre tailles et positions par défaut"),
            L("/tr langue <auto|fr|en|de|es> - langue de l'addon (après rechargement de l'interface)"),
        } },
        { title = helpTitle("Aide et données"), lines = {
            L("/tr bug - signaler un bug ou proposer une idée"),
            L("/tr site         - adresse du site à copier"),
            L("/tr collecte - relève les données du jeu (talents, objets, quêtes) pour mettre TaverneRoutes à jour"),
            L("/tr admin        - espace protégé : export des routes pour le site, vérification des bases"),
        } },
    }
end
function PK:HelpSections() return helpSections() end

-- l'essentiel, pour /tr sans argument : le reste est dans /tr aide
local HELP_MORE = "/tr aide - toutes les commandes, rangées par thème (/tr aide chat : dans la discussion)"
HELP_TITLES[HELP_MORE] = {
    enUS = "/tr help - every command, sorted by topic (/tr help chat: in the chat window)",
    deDE = "/tr help - alle Befehle, nach Thema geordnet (/tr help chat: im Chatfenster)",
    esES = "/tr help - todos los comandos, por tema (/tr help chat: en el chat)",
}
local function helpShort()
    local first = helpSections()[1]
    local out = { "|cffe0a23b" .. first.title .. "|r" }
    for _, line in ipairs(first.lines) do out[#out + 1] = "  " .. line end
    out[#out + 1] = helpTitle(HELP_MORE)
    return out
end

local function helpLines()
    local out = {}
    for _, sec in ipairs(helpSections()) do
        out[#out + 1] = "|cffe0a23b" .. sec.title .. "|r"
        for _, line in ipairs(sec.lines) do out[#out + 1] = "  " .. line end
    end
    return out
end

SlashCmdList.TAVERNEROUTES = function(input)
    local cmd, arg = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()

    if cmd == "show" then
        PK.db.ui.shown = true; PK:UpdateUI()
    elseif cmd == "hide" then
        PK.db.ui.shown = false; PK:UpdateUI()
    elseif cmd == "next" then
        PK:SkipStep()
    elseif cmd == "chapitre" or cmd == "chapter" then
        PK:PasserAuChapitre()
    elseif cmd == "prev" then
        PK:PreviousStep()
    elseif cmd == "guides" then
        -- d'abord la route de ta race, puis les autres guides de ta faction (« all » : toutes factions)
        local faction = UnitFactionGroup("player")
        local function line(id)
            local g = PK.guides[id]
            local name = g.name and L(g.name) or id
            if PK.currentGuide == g then
                PK:Print(LF("  %s - %s |cff00ff00(actuel)|r", id, name))
            else
                PK:Print("  " .. id .. " - " .. name)
            end
        end
        local shown = {}
        PK:Print(L("|cffffd100Ta route :|r"))
        for _, id in ipairs(PK:GetRaceChain()) do line(id); shown[id] = true end
        PK:Print(L("|cffffd100Autres guides :|r"))
        local dungeons = {}
        for _, id in ipairs(PK.guideOrder) do
            local g = PK.guides[id]
            if not shown[id] and (arg == "all" or not g.faction or g.faction == faction) then
                if g.kind == "dungeon" then dungeons[#dungeons + 1] = id else line(id) end
            end
        end
        if #dungeons > 0 then
            PK:Print(L("|cffffd100Donjons :|r"))
            for _, id in ipairs(dungeons) do line(id) end
        end
        PK:Print(L("Charger un guide : /tr load <id>"))
    elseif cmd == "metiers" or cmd == "métiers" or cmd == "metier" or cmd == "métier" or cmd == "prof"
        or cmd == "professions" or cmd == "profession" or cmd == "profs" then
        PK:ProfCommand(arg)
    elseif cmd == "admin" then
        if arg == "off" or arg == "verrouiller" or arg == "lock" then
            PK:AdminVerrouiller()
            PK:Print(L("Admin verrouillé."))
        elseif arg ~= "" then
            PK:AdminLogin(arg)
        else
            PK:ToggleHub("admin")
        end
    elseif cmd == "site" or cmd == "www" or cmd == "taverne" then
        PK:ShowSiteLink()
    elseif cmd == "options" or cmd == "config" or cmd == "o" or cmd == "reglages" or cmd == "réglages"
        or cmd == "settings" then
        PK:ToggleOptions()
    elseif cmd == "menu" or cmd == "hub" or cmd == "panneau" or cmd == "panel" then
        PK:ToggleHub()
    elseif cmd == "talents" or cmd == "talent" or cmd == "spe" or cmd == "spé" or cmd == "spec" then
        local sub, rest = (arg or ""):match("^(%S*)%s*(.-)$")
        if sub == "importer" or sub == "import" then
            local code, name = rest:match("^(%S+)%s*(.-)$")
            if code then PK:ImportTalentString(code, name) else PK:Print(L("Usage : /tr talents importer <code> [nom]")) end
        elseif sub == "effacer" or sub == "reset" then
            PK:RemoveImportedBuilds()
        else
            PK:ToggleHub("talents")
        end
    elseif cmd == "aide" or cmd == "help" then
        if arg == "chat" then
            for _, line in ipairs(helpLines()) do PK:Print(line) end
        else
            PK:ToggleHub("help")
        end
    elseif cmd == "font" or cmd == "police" then
        PK.db.ui.font = (PK.S.FontFile() == PK.S.FONT_CLASSIC) and "modern" or "classic"
        PK:ApplyFonts()
        PK:Print(PK.db.ui.font == "classic" and L("Police : classique (Friz Quadrata)") or L("Police : moderne (Arial Narrow)"))
    elseif cmd == "minimap" then
        PK.db.minimap = PK.db.minimap or {}
        PK.db.minimap.hide = not PK.db.minimap.hide
        if PK.UpdateMinimapButton then PK:UpdateMinimapButton() end
    elseif cmd == "compact" then
        PK.db.ui.compact = not PK.db.ui.compact
        PK:UpdateUI()
    elseif cmd == "groupe" or cmd == "group" then
        if PK.ToggleGroupFrame then PK:ToggleGroupFrame() else PK:PrintGroup() end
    elseif cmd == "mate" or cmd == "mates" then
        local sub, rest = (arg or ""):match("^(%S*)%s*(.-)$")
        PK:GroupCommand(sub, rest or "")
    elseif cmd == "route" then
        PK:RouteCommand(arg)
    elseif cmd == "role" or cmd == "rôle" then
        local ok, err = PK:SetRole(UnitName("player"), arg)
        PK:Print(ok and LF("Ton rôle : %s", L(PK.ROLE_FR[PK:GetMyRole()])) or LF("Impossible : %s", L(err)))
    elseif cmd == "classsteps" then
        PK.db.group.classSteps = not PK.db.group.classSteps
        PK:Print(PK.db.group.classSteps and L("Quêtes de classe des coéquipiers : affichées")
            or L("Quêtes de classe des coéquipiers : masquées"))
        PK:Refresh(false)
    elseif cmd == "groupquests" then
        PK.db.group.groupQuests = not PK.db.group.groupQuests
        PK:Print(PK.db.group.groupQuests and L("Quêtes de groupe : activées (3 joueurs dont un tank ou un soigneur)")
            or L("Quêtes de groupe : désactivées"))
        PK:Refresh(false)
    elseif cmd == "mode" then
        local m = (arg or ""):lower()
        if m == "toggle" then m = PK:IsHardcore() and "normal" or "hardcore" end
        if m == "auto" or m == "normal" or m == "hardcore" then
            PK.db.mode = m
            if PK.SyncModeSettings then PK:SyncModeSettings(true) end
            PK:Refresh(false)
        end
        local modeName = PK:IsHardcore() and "Hardcore" or L("normal")
        if (PK.db.mode or "auto") == "auto" then
            PK:Print(LF("Mode : %s (détecté automatiquement)", modeName))
        else
            PK:Print(LF("Mode : %s (choisi à la main ; /tr mode auto pour la détection)", modeName))
        end
    elseif cmd == "detect" or cmd == "detecter" or cmd == "détecter" then
        PK:Safe("detect", PK.ScanQuestLog, PK)
        PK:Safe("detect", PK.AutoSelectGuide, PK)
    elseif cmd == "titres" then
        local a = (arg or ""):lower()
        if a == "non" or a == "off" then PK.db.titresChapitre = false
        elseif a == "oui" or a == "on" then PK.db.titresChapitre = nil
        else PK.db.titresChapitre = PK.db.titresChapitre == false and nil or false end
        PK:Print(PK.db.titresChapitre == false and L("Titres de chapitre masqués (/tr titres oui pour les revoir).")
            or L("Titres de chapitre affichés au début de chaque chapitre."))
    elseif cmd == "etape" or cmd == "étape" or cmd == "elements" or cmd == "éléments" then
        PK:DireElements()
    elseif cmd == "fantome" or cmd == "fantôme" or cmd == "chrono" then
        local a = (arg or ""):lower()
        if a == "zero" or a == "zéro" or a == "reset" then
            local g = PK.currentGuide
            if g and PK.char.chrono then PK.char.chrono[g.id] = nil end
            PK:Print(L("Course contre ton fantôme : repartie de zéro sur ce chapitre."))
        else
            if a == "non" or a == "off" then PK.db.fantomeChrono = false
            elseif a == "oui" or a == "on" then PK.db.fantomeChrono = nil
            else PK.db.fantomeChrono = PK.db.fantomeChrono == false and nil or false end
            PK:Print(PK.db.fantomeChrono == false and L("Course contre ton fantôme : masquée (/tr fantome oui pour la revoir).")
                or L("Course contre ton fantôme : ton temps sur le chapitre comparé à celui de la route enregistrée."))
        end
        if PK.UpdateUI then PK:UpdateUI() end
    elseif cmd == "routes" then
        -- détection automatique : routes jouées seulement (par défaut) ou tous les guides (1.6.1)
        local a = (arg or ""):lower()
        if a == "toutes" or a == "tous" or a == "all" then PK.db.routesJouees = false
        elseif a == "jouees" or a == "jouées" or a == "played" then PK.db.routesJouees = nil
        else PK.db.routesJouees = (PK.db.routesJouees == false) and nil or false end
        PK:Print(PK:RoutesJoueesSeules() and L("Détection automatique : routes jouées seulement (/tr routes toutes pour tous les guides).")
            or L("Détection automatique : tous les guides, intégrés compris (/tr routes jouees pour revenir aux routes jouées)."))
        PK.char.manualGuide = nil
        PK:Safe("detect", PK.AutoSelectGuide, PK)
    elseif cmd == "icone" or cmd == "icône" then
        -- icône de la classe jouée en tête de la fenêtre (1.5.6)
        local a = (arg or ""):lower()
        PK.db.ui = PK.db.ui or {}
        if a == "non" or a == "off" then PK.db.ui.iconeClasse = false
        elseif a == "oui" or a == "on" then PK.db.ui.iconeClasse = nil
        else PK.db.ui.iconeClasse = PK.db.ui.iconeClasse == false and nil or false end
        PK:Print(PK.db.ui.iconeClasse == false and L("Icône de classe masquée (/tr icone oui pour la revoir).")
            or L("Icône de la classe jouée affichée en tête du guide."))
        if PK.UpdateUI then PK:UpdateUI() end
    elseif cmd == "notes" then
        -- conseils écrits en jeu par celui qui a joué la route : affichés sous l'étape, ou masqués
        local a = (arg or ""):lower()
        if a == "non" or a == "off" then PK.db.notesRoute = false
        elseif a == "oui" or a == "on" then PK.db.notesRoute = nil
        else PK.db.notesRoute = PK.db.notesRoute == false and nil or false end
        PK:Print(PK.db.notesRoute == false and L("Conseils des routes masqués (/tr notes oui pour les revoir).")
            or L("Conseils des routes affichés sous l'étape (/tr notes non pour les masquer)."))
        if PK.Refresh then PK:Refresh() end
    elseif cmd == "quetes" or cmd == "quêtes" then
        -- quêtes des guides chargés dont aucune source ne donne le nom
        local manque = PK.QuetesSansNom and PK:QuetesSansNom() or {}
        if #manque == 0 then
            PK:Print(L("Toutes les quêtes des guides chargés ont leur nom."))
        else
            local l = {}
            for i = 1, math.min(#manque, 40) do l[#l + 1] = tostring(manque[i]) end
            PK:Print(LF("%d quête(s) sans nom (le jeu les nommera dès qu'il les connaîtra) : %s", #manque, table.concat(l, ", ")))
        end
    elseif cmd == "debug" then
        if arg == "effacer" or arg == "reset" then PK.db.lastErrors = {}; PK.errors = {}; PK:Print("erreurs effacées") end
        PK:DebugInfo()
    elseif cmd == "load" then
        if PK.guides[arg] then
            PK.char.manualGuide = true
            PK:LoadGuide(arg, "auto")
        else
            PK:Print(LF("Guide introuvable : %s", tostring(arg)))
        end
    elseif cmd == "reset" then
        if PK.currentGuide then PK:LoadGuide(PK.currentGuide.id, 1) end
    elseif cmd == "auto" then
        local on = not PK.db.auto.accept
        PK.db.auto.accept, PK.db.auto.turnin = on, on
        PK:Print(on and L("Quêtes automatiques : |cff00ff00activées|r (maintiens Maj pour les ignorer ponctuellement)")
            or L("Quêtes automatiques : |cffff4040désactivées|r (maintiens Maj pour les ignorer ponctuellement)"))
    elseif cmd == "lock" then
        local locked = not PK.db.ui.locked
        PK.db.ui.locked, PK.db.arrow.locked = locked, locked
        PK:Print(locked and L("Fenêtres verrouillées.") or L("Fenêtres déverrouillées."))
        if PK.ApplyLayout then PK:ApplyLayout() end
    elseif cmd == "stats" then
        PK:PrintStats()
    elseif cmd == "share" then
        PK:ShareMissing()
    elseif cmd == "autoshare" then
        PK.db.duo.share = not PK.db.duo.share
        PK:Print(PK.db.duo.share and L("Partage automatique : activé") or L("Partage automatique : désactivé"))
    elseif cmd == "bug" or cmd == "report" or cmd == "signaler" or cmd == "idee" or cmd == "idée" or cmd == "suggestion" or cmd == "feedback" then
        PK:ToggleReport((cmd == "idee" or cmd == "idée" or cmd == "suggestion") and "idea" or nil)
    elseif cmd == "equipement" or cmd == "équipement" or cmd == "gear" or cmd == "stuff" then
        PK:GearCommand(arg)
    elseif cmd == "recompense" or cmd == "récompense" or cmd == "reward" then
        PK:GearCommand("recompense")
    elseif cmd == "mort" or cmd == "deathskip" or cmd == "death" then
        PK:DeathSkipCommand(arg)
    elseif cmd == "donjon" or cmd == "donjons" or cmd == "dungeon" or cmd == "dungeons" then
        PK:DungeonCommand(arg)
    elseif cmd == "cherche" or cmd == "chercher" or cmd == "search" or cmd == "lookup" then
        PK:Lookup(arg)
    elseif cmd == "va" or cmd == "go" then
        PK:LookupGo(arg)
    elseif cmd == "rares" or cmd == "rare" then
        PK:RaresCommand()
    elseif cmd == "persos" or cmd == "alts" or cmd == "personnages" then
        PK:AltsCommand()
    elseif cmd == "plaques" or cmd == "nameplates" or cmd == "monstres" then
        PK:QuestMobsCommand(arg)
    elseif cmd == "camp" or cmd == "campement" or cmd == "feu" then
        PK:CampCommand()
    elseif cmd == "dj" or cmd == "guidedonjon" then
        if arg == "" then PK:SuggestDungeons(true) else PK:LoadDungeonGuide(arg) end
    elseif cmd == "infos" or cmd == "info" or cmd == "tips" then
        PK:InfosCommand(arg)
    elseif cmd == "proches" or cmd == "proche" or cmd == "nearby" or cmd == "pendant" then
        PK:NearbyCommand(arg)
    elseif cmd == "services" or cmd == "service" then
        PK:ServicesCommand()
    elseif PK.ServiceKindFromWord and PK:ServiceKindFromWord(cmd) then
        PK:GoToService(PK:ServiceKindFromWord(cmd))
    elseif cmd == "ranger" or cmd == "journal" or cmd == "cleanup" then
        PK:QuestLogCleanup()
    elseif cmd == "confort" or cmd == "comfort" or cmd == "auto2" then
        PK:ComfortCommand(arg)
    elseif cmd == "boutons" or cmd == "buttons" or cmd == "actions" then
        PK:ActionsCommand(arg)
    elseif cmd == "secteurs" or cmd == "secteur" or cmd == "sectors" or cmd == "areas" then
        PK:SecteursCommand(arg)
    elseif cmd == "chemin" or cmd == "chemins" or cmd == "path" or cmd == "spf" then
        PK:NavCommand(arg)
    elseif cmd == "repere" or cmd == "repère" or cmd == "waypoint" or cmd == "balise" then
        PK:WaypointCommand()
    elseif cmd == "positions" or cmd == "position" then
        PK:PositionsCommand(arg)
    elseif cmd == "collecte" or cmd == "collect" then
        PK:CollectCommand(arg)
    elseif cmd == "essai" or cmd == "tryon" then
        if PK.TryOnDiagnostic then PK:TryOnDiagnostic() else PK:Print("Ouvre d'abord l'onglet Équipement en vue personnage.") end
    elseif cmd == "lfg" or cmd == "groupe?" then
        PK:DungeonLFG()
    elseif cmd == "alerts" then
        PK.db.alerts.enabled = not PK.db.alerts.enabled
        PK:Print(PK.db.alerts.enabled and L("Alertes de danger : activées") or L("Alertes de danger : désactivées"))
    elseif cmd == "watch" then
        PK.db.duo.watch = not PK.db.duo.watch
        PK:Print(PK.db.duo.watch and L("Surveillance du duo : activée") or L("Surveillance du duo : désactivée"))
    elseif cmd == "pins" then
        local on = not PK.db.pins.world
        PK.db.pins.world, PK.db.pins.minimap = on, on
        PK:UpdateMapPins()
        PK:Print(on and L("Repères carte et minimap : affichés") or L("Repères carte et minimap : masqués"))
    elseif cmd == "trackerbg" then
        PK:ToggleTrackerBackground()
    elseif cmd == "onglets" or cmd == "tabs" then
        PK:ToggleTabs()
    elseif cmd == "attach" then
        PK:ToggleTrackerAttach()
    elseif cmd == "tracker" and PK:IsDocked("quests") then
        PK:SelectTab(PK:ActiveTab() == "quests" and "guide" or "quests")
    elseif cmd == "tracker" then
        PK.db.tracker.shown = not PK.db.tracker.shown
        PK:UpdateTracker()
        PK:Print(PK.db.tracker.shown and L("Suivi des quêtes : affiché") or L("Suivi des quêtes : masqué"))
    elseif cmd == "arrow" then
        PK.db.arrow.shown = not PK.db.arrow.shown
        PK:UpdateArrowVisibility()
    elseif cmd == "langue" or cmd == "language" or cmd == "lang" then
        if PK.LanguageCommand then PK:LanguageCommand(arg) end
    elseif PK.LayoutCommand and PK:LayoutCommand(cmd, arg) then
        -- géré par Layout.lua
    else
        for _, line in ipairs(helpShort()) do PK:Print(line) end
    end
end

-- /tr debug : ce que l'addon voit du personnage (pour les signalements)
function PK:DebugInfo()
    local race, raceTok = UnitRace("player")
    local cls, clsTok = UnitClass("player")
    local v, b, _, iface = "?", "?", nil, "?"
    if GetBuildInfo then v, b, _, iface = GetBuildInfo() end
    self:Print(string.format("v%s %s | jeu %s.%s (%s) | %s / %s (%s) %s (%s) niv. %d | carte %s",
        self.version, tostring(self.flavor or "Classic"), tostring(v), tostring(b), tostring(iface),
        tostring(UnitFactionGroup("player")), tostring(race), tostring(raceTok), tostring(cls), tostring(clsTok),
        UnitLevel("player") or 0, tostring(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))))
    local n = 0
    for _ in pairs(self.guides or {}) do n = n + 1 end
    local ok, chain = pcall(self.GetRaceChain, self)
    self:Print(string.format("guides : %d | route de ta race : %s | guide enregistré : %s", n,
        ok and (#chain > 0 and (chain[1] .. " … " .. chain[#chain] .. " (" .. #chain .. ")") or "aucune") or ("erreur " .. tostring(chain)),
        tostring(self.char and self.char.guideId)))
    if TaverneRoutesCollect and TaverneRoutesCollect.err then self:Print("collecte : " .. tostring(TaverneRoutesCollect.err):gsub("\n", " | ")) end
    local used = self.MissingAPI and self:MissingAPI() or {}
    self:Print("fonctions utilisées absentes : " .. (#used > 0 and table.concat(used, ", ") or "aucune"))
    local miss = {}
    for _, f in ipairs({ "GetNumTalentTabs", "GetTalentInfo", "GetTalentTabInfo", "GetNumTalents", "LearnTalent",
            "UnitCharacterPoints", "GetTalentPrereqs", "GetNumSkillLines", "GetSkillLineInfo", "GetQuestDifficultyColor",
            "GetQuestLogQuestText", "QuestLogPushQuest", "GetNumAvailableQuests", "GetBindLocation", "GetPlayerFacing" }) do
        if _G[f] == nil then miss[#miss + 1] = f end
    end
    self:Print("fonctions absentes (sans remplaçante) : " .. (#miss > 0 and table.concat(miss, ", ") or "aucune"))
    if self.WorldWaypointMissing then
        local wm = self:WorldWaypointMissing()
        self:Print("repère dans le monde : " .. (#wm == 0 and "disponible" or ("manque " .. table.concat(wm, ", "))))
    end
    local cl = self.compatDefined or {}
    self:Print("fonctions recréées : " .. (#cl > 0 and table.concat(cl, ", ") or "aucune"))
    -- seulement les erreurs de cette version (les anciennes sont déjà corrigées)
    local errs = {}
    for _, e in ipairs((self.db and self.db.lastErrors) or {}) do if e[3] == self.version then errs[#errs + 1] = e end end
    if #errs == 0 then self:Print("aucune erreur dans cette version") end
    for i = 1, math.min(3, #errs) do
        self:Print(string.format("erreur %d (%s, v%s) : %s", i, tostring(errs[i][1]), tostring(errs[i][3]), tostring(errs[i][2]):gsub("\n", " | ")))
    end
end
