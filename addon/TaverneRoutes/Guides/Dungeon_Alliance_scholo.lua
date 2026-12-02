-- Scholomance (58-60) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-scholo-alliance",
    name = "Scholomance (58-60)",
    faction = "Alliance",
    minLevel = 58,
    maxLevel = 60,
    map = 1422,
    kind = "dungeon",
    dungeonKey = "scholo",
    rev = "77bb25e7",
    quests = {
        [5343] = "Fortune de la famille Barov",
        [5344] = "Le dernier Barov",
        [5382] = "Docteur Theolen Krastinov, le boucher",
        [5384] = "Kirtonos le héraut",
        [5461] = "L'humain, Ras Murmegivre",
        [5515] = "Sac des horreurs de Krastinov",
        [5529] = "Portée contaminée",
        [5582] = "L'écaille de dragon luisante",
    },
    steps = {
        { manual = true, text = "Scholomance : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 5529 }, npc = "Betina Bigglezink", at = { 81.5, 59.7 }, map = 1423 },
        { accept = { 5343 }, npc = "Weldon Barov", at = { 43.5, 83.7 } },
        { accept = { 5382, 5515, 5384 }, npc = "Eva Sarkhoff", at = { 70.2, 73.7 } },
        { complete = { 5529, 5582, 5343, 5382, 5384, 5515 }, at = { 69.5, 74.5 }, optional = true, dungeon = "scholo", block = true, text = "Entre dans Scholomance. Fais les missions de ton journal à l'intérieur. Certaines missions commencent par un objet ramassé dans l'instance : prends-les en le lisant." },
        { accept = { 5344 }, turnin = { 5343 }, npc = "Weldon Barov", at = { 43.5, 83.7 }, optional = true, dungeon = "scholo" },
        { manual = true, optional = true, text = "Conseil : Suite à faire plus tard (objectifs ailleurs) : Le dernier Barov." },
        { turnin = { 5382 }, npc = "Eva Sarkhoff", at = { 70.2, 73.7 }, optional = true, dungeon = "scholo" },
        { turnin = { 5384 }, npc = "Eva Sarkhoff", at = { 70.2, 73.7 }, optional = true, dungeon = "scholo" },
        { accept = { 5461 }, npc = "Magistrat Marduke", at = { 70.6, 74.1 }, optional = true },
        { manual = true, optional = true, text = "Conseil : Suite à faire plus tard (objectifs ailleurs) : L'humain, Ras Murmegivre." },
        { turnin = { 5515 }, npc = "Eva Sarkhoff", at = { 70.2, 73.7 }, optional = true, dungeon = "scholo" },
        { turnin = { 5529 }, npc = "Betina Bigglezink", at = { 81.5, 59.7 }, map = 1423, optional = true, dungeon = "scholo" },
        { turnin = { 5582 }, npc = "Betina Bigglezink", at = { 81.5, 59.7 }, map = 1423, optional = true, dungeon = "scholo" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
