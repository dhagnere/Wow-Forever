-- Hache-tripes (56-60) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-dm-alliance",
    name = "Hache-tripes (56-60)",
    faction = "Alliance",
    minLevel = 56,
    maxLevel = 60,
    map = 1444,
    kind = "dungeon",
    dungeonKey = "dm",
    rev = "6501b836",
    quests = {
        [7441] = "Pusillin et l'Ancien Azj'Tordin",
        [7482] = "Légendes elfiques",
        [7488] = "Le filet de Lethtendris",
        [7494] = "Le bastion de Feathermoon",
    },
    steps = {
        { manual = true, text = "Hache-tripes : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 7494 }, npc = "Crieur Goodman", at = { 47.5, 64.2 }, map = 1453 },
        { accept = { 7488 }, npc = "Latronicus Moonspear", at = { 30.4, 46.2 } },
        { accept = { 7441 }, npc = "Azj'Tordin", at = { 76.9, 37.4 } },
        { accept = { 7482 }, npc = "Erudite Runethorn", at = { 31.6, 43.5 } },
        { complete = { 7488, 7494, 7441, 7482 }, at = { 58.0, 44.5 }, optional = true, dungeon = "dm", block = true, text = "Entre dans Hache-tripes. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 7488 }, npc = "Latronicus Moonspear", at = { 30.4, 46.2 }, optional = true, dungeon = "dm" },
        { turnin = { 7494 }, npc = "Latronicus Moonspear", at = { 30.4, 46.2 }, optional = true, dungeon = "dm" },
        { turnin = { 7441 }, npc = "Azj'Tordin", at = { 76.9, 37.4 }, optional = true, dungeon = "dm" },
        { turnin = { 7482 }, npc = "Erudite Runethorn", at = { 31.6, 43.5 }, optional = true, dungeon = "dm" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
