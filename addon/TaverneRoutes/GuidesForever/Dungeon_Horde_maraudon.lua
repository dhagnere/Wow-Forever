-- Maraudon (44-52) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-maraudon-horde",
    name = "Maraudon (44-52)",
    faction = "Horde",
    minLevel = 44,
    maxLevel = 52,
    map = 1443,
    kind = "dungeon",
    dungeonKey = "maraudon",
    rev = "9b0b56c8",
    quests = {
        [7028] = "Forces maléfiques retorses",
        [7029] = "La corruption de Vylelangue",
        [7064] = "Corruption de la terre et de la graine",
        [7067] = "Les instructions du paria",
        [7068] = "Fragments d'Ombréclat",
        [96776] = "An'she's Radiance",
    },
    steps = {
        { manual = true, text = "Maraudon : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 96776 }, npc = "Olana Brighthoof", at = { 32.6, 24.2 }, map = 1412 },
        { accept = { 7068 }, npc = "Uthel'nay", at = { 39.2, 86.3 }, map = 1454 },
        { accept = { 7028 }, npc = "Saule", at = { 62.2, 39.6 } },
        { accept = { 7029 }, npc = "Vark Battlescar", at = { 23.2, 70.3 } },
        { accept = { 7067 }, npc = "Paria centaure", at = { 50.4, 86.7 } },
        { accept = { 7064 }, npc = "Selendra", at = { 26.9, 77.7 } },
        { complete = { 7068, 7028, 7029, 7067, 7064, 96776 }, at = { 29.6, 62.6 }, optional = true, dungeon = "maraudon", block = true, text = "Entre dans Maraudon. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 7028 }, npc = "Saule", at = { 62.2, 39.6 }, optional = true, dungeon = "maraudon" },
        { turnin = { 7029 }, npc = "Vark Battlescar", at = { 23.2, 70.3 }, optional = true, dungeon = "maraudon" },
        { turnin = { 7067 }, npc = "Paria centaure", at = { 50.4, 86.7 }, optional = true, dungeon = "maraudon" },
        { turnin = { 7064 }, npc = "Selendra", at = { 26.9, 77.7 }, optional = true, dungeon = "maraudon" },
        { turnin = { 96776 }, npc = "Olana Brighthoof", at = { 32.6, 24.2 }, map = 1412, optional = true, dungeon = "maraudon" },
        { turnin = { 7068 }, npc = "Uthel'nay", at = { 39.2, 86.3 }, map = 1454, optional = true, dungeon = "maraudon" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
