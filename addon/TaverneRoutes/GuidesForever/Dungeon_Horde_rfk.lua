-- Kraal de Tranchebauge (27-35) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-rfk-horde",
    name = "Kraal de Tranchebauge (27-35)",
    faction = "Horde",
    minLevel = 27,
    maxLevel = 35,
    map = 1413,
    kind = "dungeon",
    dungeonKey = "rfk",
    rev = "c7b6a6c4",
    quests = {
        [1102] = "Un destin funeste",
        [1109] = "Corvée de guano",
        [1113] = "Des cœurs zélés",
        [1221] = "Racines de Feuillebleue",
    },
    steps = {
        { manual = true, text = "Kraal de Tranchebauge : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 1102 }, npc = "Stonespire le Vieil", at = { 36.0, 59.9 }, map = 1456 },
        { accept = { 1109 }, npc = "Maître apothicaire Faranell", at = { 48.8, 69.3 }, map = 1458 },
        { accept = { 1221 }, npc = "Mebok Mizzyrix", at = { 62.4, 37.6 } },
        { complete = { 1221, 1109, 1102 }, at = { 42.6, 90.0 }, optional = true, dungeon = "rfk", block = true, text = "Entre dans Kraal de Tranchebauge. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 1221 }, npc = "Mebok Mizzyrix", at = { 62.4, 37.6 }, optional = true, dungeon = "rfk" },
        { turnin = { 1102 }, npc = "Stonespire le Vieil", at = { 36.0, 59.9 }, map = 1456, optional = true, dungeon = "rfk" },
        { accept = { 1113 }, turnin = { 1109 }, npc = "Maître apothicaire Faranell", at = { 48.8, 69.3 }, map = 1458, optional = true, dungeon = "rfk" },
        { manual = true, optional = true, text = "Conseil : Suite à faire plus tard (objectifs ailleurs) : Des cœurs zélés." },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
