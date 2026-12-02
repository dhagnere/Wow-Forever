-- Monastère écarlate (30-44) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-sm-alliance",
    name = "Monastère écarlate (30-44)",
    faction = "Alliance",
    minLevel = 30,
    maxLevel = 44,
    map = 1420,
    kind = "dungeon",
    dungeonKey = "sm",
    rev = "5a91d6b9",
    quests = {
        [261] = "Sur le chemin écarlate",
        [1050] = "Mythologie des Titans",
        [1052] = "Sur le chemin écarlate",
        [1053] = "Au nom de la Lumière",
        [96800] = "Past Due",
    },
    steps = {
        { manual = true, text = "Monastère écarlate : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 96800 }, npc = "Magus Olvek", at = { 9.6, 62.6 }, map = 1416 },
        { accept = { 1050 }, npc = "Bibliothécaire Mae Paledust", at = { 75.0, 12.5 }, map = 1455 },
        { accept = { 261 }, npc = "Frère Anton", at = { 66.5, 7.9 }, map = 1443 },
        { complete = { 261 }, at = { 64.0, 89.5 }, map = 1443 },
        { accept = { 1052 }, turnin = { 261 }, npc = "Frère Anton", at = { 66.5, 7.9 }, map = 1443 },
        { accept = { 1053 }, turnin = { 1052 }, npc = "Raleigh le Dévot", at = { 51.5, 58.4 }, map = 1424 },
        { complete = { 1050, 96800, 1053 }, at = { 82.6, 33.8 }, optional = true, dungeon = "sm", block = true, text = "Entre dans Monastère écarlate. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 96800 }, npc = "Magus Olvek", at = { 9.6, 62.6 }, map = 1416, optional = true, dungeon = "sm" },
        { turnin = { 1053 }, npc = "Raleigh le Dévot", at = { 51.5, 58.4 }, map = 1424, optional = true, dungeon = "sm" },
        { turnin = { 1050 }, npc = "Bibliothécaire Mae Paledust", at = { 75.0, 12.5 }, map = 1455, optional = true, dungeon = "sm" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
