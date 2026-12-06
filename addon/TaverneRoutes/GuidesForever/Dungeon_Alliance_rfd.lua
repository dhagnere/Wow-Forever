-- Souilles de Tranchebauge (35-42) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-rfd-alliance",
    name = "Souilles de Tranchebauge (35-42)",
    faction = "Alliance",
    minLevel = 35,
    maxLevel = 42,
    map = 1413,
    kind = "dungeon",
    dungeonKey = "rfd",
    rev = "b619937a",
    quests = {
        [3636] = "Apportez la Lumière",
        [6626] = "L'hôte du mal",
        [96773] = "The Coldbringer's Eye",
    },
    steps = {
        { manual = true, text = "Souilles de Tranchebauge : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 96773 }, npc = "Archimage Lan'dalock", at = { 15.4, 74.0 }, map = 1416 },
        { accept = { 3636 }, npc = "Archevêque Benedictus", at = { 50.3, 45.5 }, map = 1453 },
        { accept = { 6626 }, npc = "Myriam Moonsinger", at = { 49.0, 94.9 } },
        { complete = { 6626, 96773, 3636 }, at = { 49.0, 95.6 }, optional = true, dungeon = "rfd", block = true, text = "Entre dans Souilles de Tranchebauge. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 6626 }, npc = "Myriam Moonsinger", at = { 49.0, 94.9 }, optional = true, dungeon = "rfd" },
        { turnin = { 96773 }, npc = "Archimage Lan'dalock", at = { 15.4, 74.0 }, map = 1416, optional = true, dungeon = "rfd" },
        { turnin = { 3636 }, npc = "Archevêque Benedictus", at = { 50.3, 45.5 }, map = 1453, optional = true, dungeon = "rfd" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
