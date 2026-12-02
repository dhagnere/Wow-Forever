-- Gouffre de Ragefeu (13-18) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-rfc-horde",
    name = "Gouffre de Ragefeu (13-18)",
    faction = "Horde",
    minLevel = 13,
    maxLevel = 18,
    map = 1454,
    kind = "dungeon",
    dungeonKey = "rfc",
    rev = "0538b5bb",
    quests = {
        [5723] = "Tester la force de l'ennemi",
        [5725] = "Le pouvoir de détruire...",
        [5726] = "Ennemis cachés",
        [5727] = "Ennemis cachés",
        [5728] = "Ennemis cachés",
        [5729] = "Ennemis cachés",
        [5730] = "Ennemis cachés",
        [5761] = "Tuer la bête",
    },
    steps = {
        { manual = true, text = "Gouffre de Ragefeu : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 5723 }, npc = "Rahauro", at = { 70.1, 29.5 }, map = 1456 },
        { accept = { 5725 }, npc = "Varimathras", at = { 56.2, 92.2 }, map = 1458 },
        { accept = { 5761 }, npc = "Neeru Fireblade", at = { 49.5, 50.6 } },
        { accept = { 5726 }, npc = "Thrall", at = { 31.7, 37.8 } },
        { accept = { 5727 }, turnin = { 5726 }, npc = "Thrall", at = { 31.7, 37.8 } },
        { accept = { 5728 }, turnin = { 5727 }, npc = "Thrall", at = { 31.7, 37.8 } },
        { complete = { 5723, 5725, 5728, 5761 }, at = { 52.8, 49.6 }, optional = true, dungeon = "rfc", block = true, text = "Entre dans Gouffre de Ragefeu. Fais les missions de ton journal à l'intérieur." },
        { accept = { 5729 }, turnin = { 5728 }, npc = "Thrall", at = { 31.7, 37.8 }, optional = true, dungeon = "rfc" },
        { accept = { 5730 }, turnin = { 5729 }, npc = "Neeru Fireblade", at = { 49.5, 50.6 }, optional = true },
        { turnin = { 5730 }, npc = "Thrall", at = { 31.7, 37.8 }, optional = true },
        { turnin = { 5761 }, npc = "Neeru Fireblade", at = { 49.5, 50.6 }, optional = true, dungeon = "rfc" },
        { turnin = { 5723 }, npc = "Rahauro", at = { 70.1, 29.5 }, map = 1456, optional = true, dungeon = "rfc" },
        { turnin = { 5725 }, npc = "Varimathras", at = { 56.2, 92.2 }, map = 1458, optional = true, dungeon = "rfc" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
