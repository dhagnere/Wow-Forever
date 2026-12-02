-- Donjon d'Ombrecroc (22-30) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-sfk-horde",
    name = "Donjon d'Ombrecroc (22-30)",
    faction = "Horde",
    minLevel = 22,
    maxLevel = 30,
    map = 1421,
    kind = "dungeon",
    dungeonKey = "sfk",
    rev = "c0797847",
    quests = {
        [1013] = "Le Livre d'Ur",
        [1014] = "Arugal doit mourir",
    },
    steps = {
        { manual = true, text = "Donjon d'Ombrecroc : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 1013 }, npc = "Gardien Bel'dugur", at = { 53.7, 54.5 }, map = 1458 },
        { accept = { 1014 }, npc = "Dalar Dawnweaver", at = { 44.2, 39.8 } },
        { complete = { 1013, 1014 }, at = { 44.8, 67.8 }, optional = true, dungeon = "sfk", block = true, text = "Entre dans Donjon d'Ombrecroc. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 1014 }, npc = "Dalar Dawnweaver", at = { 44.2, 39.8 }, optional = true, dungeon = "sfk" },
        { turnin = { 1013 }, npc = "Gardien Bel'dugur", at = { 53.7, 54.5 }, map = 1458, optional = true, dungeon = "sfk" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
