-- Kraal de Tranchebauge (27-35) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-rfk-alliance",
    name = "Kraal de Tranchebauge (27-35)",
    faction = "Alliance",
    minLevel = 27,
    maxLevel = 35,
    map = 1413,
    kind = "dungeon",
    dungeonKey = "rfk",
    rev = "913ffa88",
    quests = {
        [1221] = "Racines de Feuillebleue",
    },
    steps = {
        { manual = true, text = "Kraal de Tranchebauge : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 1221 }, npc = "Mebok Mizzyrix", at = { 62.4, 37.6 } },
        { complete = { 1221 }, at = { 42.6, 90.0 }, optional = true, dungeon = "rfk", block = true, text = "Entre dans Kraal de Tranchebauge. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 1221 }, npc = "Mebok Mizzyrix", at = { 62.4, 37.6 }, optional = true, dungeon = "rfk" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
