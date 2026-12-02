-- Hache-tripes (56-60) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-dm-horde",
    name = "Hache-tripes (56-60)",
    faction = "Horde",
    minLevel = 56,
    maxLevel = 60,
    map = 1444,
    kind = "dungeon",
    dungeonKey = "dm",
    rev = "560b7748",
    quests = {
        [7441] = "Pusillin et l'Ancien Azj'Tordin",
        [7481] = "Légendes elfiques",
        [7489] = "Le filet de Lethtendris",
        [7492] = "Camp Mojache",
    },
    steps = {
        { manual = true, text = "Hache-tripes : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 7492 }, npc = "Messager Balthazad", at = { 63.9, 44.1 }, map = 1458 },
        { accept = { 7489 }, npc = "Talo Thornhoof", at = { 76.2, 43.8 } },
        { accept = { 7441 }, npc = "Azj'Tordin", at = { 76.9, 37.4 } },
        { accept = { 7481 }, npc = "Sage Korolusk", at = { 75.2, 43.8 } },
        { complete = { 7489, 7492, 7441, 7481 }, at = { 58.0, 44.5 }, optional = true, dungeon = "dm", block = true, text = "Entre dans Hache-tripes. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 7489 }, npc = "Talo Thornhoof", at = { 76.2, 43.8 }, optional = true, dungeon = "dm" },
        { turnin = { 7492 }, npc = "Talo Thornhoof", at = { 76.2, 43.8 }, optional = true, dungeon = "dm" },
        { turnin = { 7441 }, npc = "Azj'Tordin", at = { 76.9, 37.4 }, optional = true, dungeon = "dm" },
        { turnin = { 7481 }, npc = "Sage Korolusk", at = { 75.2, 43.8 }, optional = true, dungeon = "dm" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
