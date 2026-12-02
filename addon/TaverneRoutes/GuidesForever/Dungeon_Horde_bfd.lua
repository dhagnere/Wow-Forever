-- Profondeurs de Brassenoire (22-30) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-bfd-horde",
    name = "Profondeurs de Brassenoire (22-30)",
    faction = "Horde",
    minLevel = 22,
    maxLevel = 30,
    map = 1440,
    kind = "dungeon",
    dungeonKey = "bfd",
    rev = "9bb782eb",
    quests = {
        [6562] = "Problèmes dans les profondeurs",
        [6563] = "L'Essence d'Aku'Mai",
        [6564] = "Allégeance aux Dieux très anciens",
        [6565] = "Allégeance aux Dieux très anciens",
        [6921] = "Parmi les ruines",
    },
    steps = {
        { manual = true, text = "Profondeurs de Brassenoire : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 6562 }, npc = "Tsunaman", at = { 47.4, 64.2 }, map = 1442 },
        { accept = { 6563, 6921 }, npc = "Je'neu Sancrea", at = { 11.6, 34.3 } },
        { complete = { 6562, 6563, 6564, 6921 }, at = { 14.5, 14.2 }, optional = true, dungeon = "bfd", block = true, text = "Entre dans Profondeurs de Brassenoire. Fais les missions de ton journal à l'intérieur. Certaines missions commencent par un objet ramassé dans l'instance : prends-les en le lisant." },
        { turnin = { 6562 }, npc = "Je'neu Sancrea", at = { 11.6, 34.3 }, optional = true, dungeon = "bfd" },
        { turnin = { 6563 }, npc = "Je'neu Sancrea", at = { 11.6, 34.3 }, optional = true, dungeon = "bfd" },
        { accept = { 6565 }, turnin = { 6564 }, npc = "Je'neu Sancrea", at = { 11.6, 34.3 }, optional = true, dungeon = "bfd" },
        { manual = true, optional = true, text = "Conseil : Suite à faire plus tard (objectifs ailleurs) : Allégeance aux Dieux très anciens." },
        { turnin = { 6921 }, npc = "Je'neu Sancrea", at = { 11.6, 34.3 }, optional = true, dungeon = "bfd" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
