-- La Prison (23-30) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-stockade-alliance",
    name = "La Prison (23-30)",
    faction = "Alliance",
    minLevel = 23,
    maxLevel = 30,
    map = 1453,
    kind = "dungeon",
    dungeonKey = "stockade",
    rev = "c736e4f7",
    quests = {
        [303] = "La guerre contre les Sombrefer",
        [377] = "Crime et Châtiments",
        [378] = "Fureur dans les Profondeurs",
        [386] = "Ce qui se passait ailleurs…",
        [387] = "Écraser la rébellion",
        [388] = "La couleur du Sang",
    },
    steps = {
        { manual = true, text = "La Prison : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 377 }, npc = "Conseiller Millstipe", at = { 71.9, 47.8 }, map = 1431 },
        { accept = { 386 }, npc = "Garde Berton", at = { 26.3, 46.6 }, map = 1433 },
        { accept = { 387 }, npc = "Gardien Thelwater", at = { 41.1, 58.1 } },
        { accept = { 388 }, npc = "Nikova Raskol", at = { 69.9, 39.0 } },
        { accept = { 303 }, npc = "Motley Garmason", at = { 49.7, 18.2 }, map = 1437 },
        { complete = { 303 }, at = { 57.0, 23.0 }, map = 1437 },
        { accept = { 378 }, turnin = { 303 }, npc = "Motley Garmason", at = { 49.7, 18.2 }, map = 1437 },
        { complete = { 386, 377, 387, 388, 378 }, at = { 41.1, 58.1 }, optional = true, dungeon = "stockade", block = true, text = "Entre dans La Prison. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 387 }, npc = "Gardien Thelwater", at = { 41.1, 58.1 }, optional = true, dungeon = "stockade" },
        { turnin = { 388 }, npc = "Nikova Raskol", at = { 69.9, 39.0 }, optional = true, dungeon = "stockade" },
        { turnin = { 377 }, npc = "Conseiller Millstipe", at = { 71.9, 47.8 }, map = 1431, optional = true, dungeon = "stockade" },
        { turnin = { 386 }, npc = "Garde Berton", at = { 26.3, 46.6 }, map = 1433, optional = true, dungeon = "stockade" },
        { turnin = { 378 }, npc = "Motley Garmason", at = { 49.7, 18.2 }, map = 1437, optional = true, dungeon = "stockade" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
