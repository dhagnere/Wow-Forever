-- Cavernes des lamentations (17-24) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-wc-alliance",
    name = "Cavernes des lamentations (17-24)",
    faction = "Alliance",
    minLevel = 17,
    maxLevel = 24,
    map = 1413,
    kind = "dungeon",
    dungeonKey = "wc",
    rev = "7dfa2ff1",
    quests = {
        [865] = "Les cornes de raptors",
        [959] = "Fuite de porto aux docks",
        [1486] = "Les peaux communes",
        [1487] = "L'éradication des Déviants",
        [1491] = "Les potions d'intelligence",
        [3370] = "Au coeur des cauchemars",
        [6981] = "L'Eclat luminescent",
    },
    steps = {
        { manual = true, text = "Cavernes des lamentations : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 1486 }, npc = "Nalpak", at = { 46.0, 35.7 } },
        { accept = { 959 }, npc = "Grutier Bigglefuzz", at = { 63.1, 37.6 } },
        { accept = { 1487 }, npc = "Ebru", at = { 46.0, 35.7 } },
        { accept = { 865 }, npc = "Mebok Mizzyrix", at = { 62.4, 37.6 } },
        { complete = { 865 }, at = { 52.9, 45.0 } },
        { accept = { 1491 }, turnin = { 865 }, npc = "Mebok Mizzyrix", at = { 62.4, 37.6 } },
        { complete = { 1486, 959, 1491, 1487, 6981 }, at = { 46.0, 36.3 }, optional = true, dungeon = "wc", block = true, text = "Entre dans Cavernes des lamentations. Fais les missions de ton journal à l'intérieur. Certaines missions commencent par un objet ramassé dans l'instance : prends-les en le lisant." },
        { turnin = { 1486 }, npc = "Nalpak", at = { 46.0, 35.7 }, optional = true, dungeon = "wc" },
        { turnin = { 959 }, npc = "Grutier Bigglefuzz", at = { 63.1, 37.6 }, optional = true, dungeon = "wc" },
        { turnin = { 1491 }, npc = "Mebok Mizzyrix", at = { 62.4, 37.6 }, optional = true, dungeon = "wc" },
        { turnin = { 1487 }, npc = "Ebru", at = { 46.0, 35.7 }, optional = true, dungeon = "wc" },
        { accept = { 3370 }, turnin = { 6981 }, npc = "Falla Sagewind", at = { 48.2, 32.8 }, optional = true, dungeon = "wc" },
        { turnin = { 3370 }, npc = "Mathrengyl Bearwalker", at = { 35.4, 8.4 }, map = 1457, optional = true },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
