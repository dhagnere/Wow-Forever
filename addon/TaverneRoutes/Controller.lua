-- TaverneRoutes - Manette et raccourcis clavier : actions du guide dans Échap > Raccourcis > AddOns (« TaverneRoutes »).
-- Fonctionne avec la manette native du jeu (raccourcis attribuables aux boutons) et avec ConsolePort.
local _, PK = ...
local L = PK.L

local ACTIONS = {
    next = function() PK:SkipStep() end,
    prev = function() PK:PreviousStep() end,
    toggle = function() PK.db.ui.shown = not PK.db.ui.shown; PK:UpdateUI() end,
    hub = function() PK:ToggleHub() end,
    equip = function() if not PK:GearPopupAnswer(true) then PK:Print(L("Aucun objet à équiper pour l'instant.")) end end,
    skipgear = function() PK:GearPopupAnswer(false) end,
    share = function() if PK.ShareMissing then PK:ShareMissing() end end,
    lfg = function() PK:DungeonLFG() end,
    arrow = function() SlashCmdList.TAVERNEROUTES("arrow") end,
}

function TaverneRoutes_Binding(action)
    local f = ACTIONS[action]
    if f then f() end
end

PK:OnInit(function()
    _G.BINDING_HEADER_TAVERNEROUTES = "TaverneRoutes"
    _G.BINDING_NAME_TAVERNEROUTES_NEXT = L("Étape suivante (valider / passer)")
    _G.BINDING_NAME_TAVERNEROUTES_PREV = L("Étape précédente")
    _G.BINDING_NAME_TAVERNEROUTES_TOGGLE = L("Afficher / masquer le guide")
    _G.BINDING_NAME_TAVERNEROUTES_HUB = L("Ouvrir le panneau TaverneRoutes")
    _G.BINDING_NAME_TAVERNEROUTES_GEAR_EQUIP = L("Équiper l'objet proposé")
    _G.BINDING_NAME_TAVERNEROUTES_GEAR_SKIP = L("Ignorer l'objet proposé")
    _G.BINDING_NAME_TAVERNEROUTES_SHARE = L("Partager les quêtes manquantes au groupe")
    _G.BINDING_NAME_TAVERNEROUTES_LFG = L("Message de recherche de groupe (donjon)")
    _G.BINDING_NAME_TAVERNEROUTES_ARROW = L("Afficher / masquer la flèche")
end)

-- Manette native : rappel une fois, quand le mode manette du jeu est activé
PK:On("PLAYER_ENTERING_WORLD", function()
    if PK.char and not PK.db.padHint and C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled() then
        PK.db.padHint = true
        PK:Print(L("Manette détectée : attribue les actions TaverneRoutes (étape suivante, équiper l'objet proposé…) dans Échap > Raccourcis > AddOns > TaverneRoutes. Les quêtes automatiques évitent les fenêtres de dialogue."))
    end
end)
