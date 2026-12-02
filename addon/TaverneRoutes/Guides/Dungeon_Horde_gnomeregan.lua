-- Gnomeregan (26-34) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-gnomeregan-horde",
    name = "Gnomeregan (26-34)",
    faction = "Horde",
    minLevel = 26,
    maxLevel = 34,
    map = 1426,
    kind = "dungeon",
    dungeonKey = "gnomeregan",
    rev = "8cdd5291",
    quests = {
        [2841] = "Guerre des plates-formes",
        [2842] = "L'ingénieur en chef Scooty",
        [2843] = "Gnomer-paaarti !",
    },
    steps = {
        { manual = true, text = "Gnomeregan : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 2841 }, npc = "Nogg", at = { 76.0, 25.4 }, map = 1454 },
        { accept = { 2842 }, npc = "Sovik", at = { 75.5, 25.4 }, map = 1454 },
        { accept = { 2843 }, npc = "Scooty", at = { 27.6, 77.5 }, map = 1434 },
        { complete = { 2841, 2842, 2843 }, at = { 24.4, 39.8 }, optional = true, dungeon = "gnomeregan", block = true, text = "Entre dans Gnomeregan. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 2842 }, npc = "Scooty", at = { 27.6, 77.5 }, map = 1434, optional = true, dungeon = "gnomeregan" },
        { turnin = { 2843 }, npc = "Scooty", at = { 27.6, 77.5 }, map = 1434, optional = true, dungeon = "gnomeregan" },
        { turnin = { 2841 }, npc = "Nogg", at = { 76.0, 25.4 }, map = 1454, optional = true, dungeon = "gnomeregan" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
