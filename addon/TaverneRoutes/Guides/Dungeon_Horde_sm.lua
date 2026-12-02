-- Monastère écarlate (30-44) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-sm-horde",
    name = "Monastère écarlate (30-44)",
    faction = "Horde",
    minLevel = 30,
    maxLevel = 44,
    map = 1420,
    kind = "dungeon",
    dungeonKey = "sm",
    rev = "6f3231ab",
    quests = {
        [1048] = "Au monastère écarlate",
        [1049] = "Compendium des Déchus",
        [1109] = "Corvée de guano",
        [1113] = "Des cœurs zélés",
    },
    steps = {
        { manual = true, text = "Monastère écarlate : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 1049 }, npc = "Sage Truthseeker", at = { 34.4, 46.9 }, map = 1456, race = { "Orc", "Tauren", "Troll" } },
        { accept = { 1048 }, npc = "Varimathras", at = { 56.2, 92.2 }, map = 1458 },
        { accept = { 1109 }, npc = "Maître apothicaire Faranell", at = { 48.8, 69.3 }, map = 1458 },
        { accept = { 1113 }, turnin = { 1109 }, npc = "Maître apothicaire Faranell", at = { 48.8, 69.3 }, map = 1458 },
        { complete = { 1113, 1049, 1048 }, at = { 82.6, 33.8 }, race = { "Orc", "Tauren", "Troll" }, optional = true, dungeon = "sm", block = true, text = "Entre dans Monastère écarlate. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 1049 }, npc = "Sage Truthseeker", at = { 34.4, 46.9 }, map = 1456, race = { "Orc", "Tauren", "Troll" }, optional = true, dungeon = "sm" },
        { turnin = { 1113 }, npc = "Maître apothicaire Faranell", at = { 48.8, 69.3 }, map = 1458, optional = true, dungeon = "sm" },
        { turnin = { 1048 }, npc = "Varimathras", at = { 56.2, 92.2 }, map = 1458, optional = true, dungeon = "sm" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
