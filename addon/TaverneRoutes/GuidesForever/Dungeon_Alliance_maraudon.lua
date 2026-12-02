-- Maraudon (44-52) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-maraudon-alliance",
    name = "Maraudon (44-52)",
    faction = "Alliance",
    minLevel = 44,
    maxLevel = 52,
    map = 1443,
    kind = "dungeon",
    dungeonKey = "maraudon",
    rev = "19631d67",
    quests = {
        [7028] = "Forces maléfiques retorses",
        [7041] = "La corruption de Vylelangue",
        [7065] = "Corruption de la terre et de la Graine",
        [7067] = "Les instructions du paria",
        [7070] = "Fragments d'Ombréclat",
    },
    steps = {
        { manual = true, text = "Maraudon : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 7070 }, npc = "Archimage Tervosh", at = { 66.4, 49.3 }, map = 1445 },
        { accept = { 7028 }, npc = "Saule", at = { 62.2, 39.6 } },
        { accept = { 7041 }, npc = "Talendria", at = { 68.5, 8.9 } },
        { accept = { 7067 }, npc = "Paria centaure", at = { 50.4, 86.7 } },
        { accept = { 7065 }, npc = "Gardien Marandis", at = { 63.8, 10.7 } },
        { complete = { 7070, 7028, 7041, 7067, 7065 }, at = { 29.6, 62.6 }, optional = true, dungeon = "maraudon", block = true, text = "Entre dans Maraudon. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 7028 }, npc = "Saule", at = { 62.2, 39.6 }, optional = true, dungeon = "maraudon" },
        { turnin = { 7041 }, npc = "Talendria", at = { 68.5, 8.9 }, optional = true, dungeon = "maraudon" },
        { turnin = { 7067 }, npc = "Paria centaure", at = { 50.4, 86.7 }, optional = true, dungeon = "maraudon" },
        { turnin = { 7065 }, npc = "Gardien Marandis", at = { 63.8, 10.7 }, optional = true, dungeon = "maraudon" },
        { turnin = { 7070 }, npc = "Archimage Tervosh", at = { 66.4, 49.3 }, map = 1445, optional = true, dungeon = "maraudon" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
