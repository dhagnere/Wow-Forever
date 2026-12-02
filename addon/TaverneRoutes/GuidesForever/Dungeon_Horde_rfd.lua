-- Souilles de Tranchebauge (35-42) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-rfd-horde",
    name = "Souilles de Tranchebauge (35-42)",
    faction = "Horde",
    minLevel = 35,
    maxLevel = 42,
    map = 1413,
    kind = "dungeon",
    dungeonKey = "rfd",
    rev = "26686f4f",
    quests = {
        [3341] = "L'anéantissement",
        [6521] = "Une alliance impie",
        [6522] = "Une alliance impie",
        [6626] = "L'hôte du mal",
        [97196] = "The Coldbringer's Eye",
    },
    steps = {
        { manual = true, text = "Souilles de Tranchebauge : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 97196 }, npc = "Sutara Plainstalker", at = { 34.6, 23.0 }, map = 1412 },
        { accept = { 3341 }, npc = "Andrew Brownell", at = { 74.0, 33.3 }, map = 1458 },
        { accept = { 6626 }, npc = "Myriam Moonsinger", at = { 49.0, 94.9 } },
        { complete = { 6626, 6522, 97196, 3341 }, at = { 49.0, 95.6 }, optional = true, dungeon = "rfd", block = true, text = "Entre dans Souilles de Tranchebauge. Fais les missions de ton journal à l'intérieur. Certaines missions commencent par un objet ramassé dans l'instance : prends-les en le lisant." },
        { turnin = { 6626 }, npc = "Myriam Moonsinger", at = { 49.0, 94.9 }, optional = true, dungeon = "rfd" },
        { turnin = { 97196 }, npc = "Sutara Plainstalker", at = { 34.6, 23.0 }, map = 1412, optional = true, dungeon = "rfd" },
        { accept = { 6521 }, turnin = { 6522 }, npc = "Varimathras", at = { 56.2, 92.2 }, map = 1458, optional = true, dungeon = "rfd" },
        { manual = true, optional = true, text = "Conseil : Suite à faire plus tard (objectifs ailleurs) : Une alliance impie." },
        { turnin = { 3341 }, npc = "Andrew Brownell", at = { 74.0, 33.3 }, map = 1458, optional = true, dungeon = "rfd" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
