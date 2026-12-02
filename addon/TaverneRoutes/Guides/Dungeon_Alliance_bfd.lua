-- Profondeurs de Brassenoire (22-30) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "donjon-bfd-alliance",
    name = "Profondeurs de Brassenoire (22-30)",
    faction = "Alliance",
    minLevel = 22,
    maxLevel = 30,
    map = 1440,
    kind = "dungeon",
    dungeonKey = "bfd",
    rev = "72e4ba9a",
    quests = {
        [971] = "La connaissance des profondeurs",
        [1199] = "Le crépuscule descend",
        [1275] = "Recherches sur la corruption",
    },
    steps = {
        { manual = true, text = "Profondeurs de Brassenoire : missions à prendre avant d'entrer (chaînes de prérequis comprises), ensuite l'accès de l'instance." },
        { accept = { 1275 }, npc = "Gershala Nightwhisper", at = { 38.3, 43.0 }, map = 1439 },
        { accept = { 971 }, npc = "Gerrig Bonegrip", at = { 50.8, 5.6 }, map = 1455 },
        { accept = { 1199 }, npc = "Garde d'argent Manados", at = { 55.2, 24.0 }, map = 1457 },
        { complete = { 971, 1275, 1199 }, at = { 14.5, 14.2 }, optional = true, dungeon = "bfd", block = true, text = "Entre dans Profondeurs de Brassenoire. Fais les missions de ton journal à l'intérieur." },
        { turnin = { 1275 }, npc = "Gershala Nightwhisper", at = { 38.3, 43.0 }, map = 1439, optional = true, dungeon = "bfd" },
        { turnin = { 971 }, npc = "Gerrig Bonegrip", at = { 50.8, 5.6 }, map = 1455, optional = true, dungeon = "bfd" },
        { turnin = { 1199 }, npc = "Garde d'argent Manados", at = { 55.2, 24.0 }, map = 1457, optional = true, dungeon = "bfd" },
        { manual = true, text = "Donjon terminé : « Détecter mon guide » (onglet Guide) te rapporte sur ton itinéraire." },
    },
})
