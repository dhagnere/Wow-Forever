-- Serres-Rocheuses : Val calciné (25-27) : généré depuis la base de quêtes Questie (Classic Era)
-- Ne pas modifier à la main : relancer gen_guides.py
local _, PK = ...

PK:RegisterGuide({
    id = "horde-2030-d",
    name = "Serres-Rocheuses : Val calciné (25-27)",
    faction = "Horde",
    minLevel = 24,
    maxLevel = 27,
    map = 1442,
    next = "horde-2030-e",
    rev = "b903e4e8",
    quests = {
        [5881] = "Puiser dans les réserves",
        [6282] = "La menace des harpies",
        [6283] = "La lignée Rougefurie",
        [6381] = "Nouvelle vie",
        [6393] = "Guerre élémentaire",
    },
    steps = {
        { accept = { 6381 }, npc = "Tammra Windfield", at = { 47.5, 58.4 }, text = "Repère : Tammra Windfield, à Roche-Soleil : Nouvelle vie." },
        { accept = { 6393 }, npc = "Tsunaman", at = { 47.4, 64.2 }, text = "Repère : Tsunaman : guerre élémentaire." },
        { accept = { 6282 }, npc = "Maggran Earthbinder", at = { 47.2, 61.2 }, text = "Repère : Maggran Earthbinder : la menace des harpies." },
        { complete = { 6381 }, at = { 33.0, 68.5 }, text = "Plante les graines enchantées dans les monticules de poussière de Gaea du Val calciné, vers l'ouest." },
        { complete = { 6393 }, at = { 34.3, 65.8 }, text = "Repère : Incendrites sur les élémentaires de feu du Val calciné.", danger = "Destructeurs ardents (26-27) au sud du val : un à la fois." },
        { complete = { 6282 }, at = { 32.1, 66.6 }, text = "Repère : Harpies Rougefurie dans le Val calciné (harpies, embusquées, tueuses, volplumes).", danger = "Déchiqueteuse Rougefurie (ÉLITE 26) au nid ouest (30,62) : ne la tire pas. Sœur Riven (élite rare 28) au sud-ouest (29,69)." },
        { turnin = { 6381 }, npc = "Tammra Windfield", at = { 47.5, 58.4 } },
        { turnin = { 6393 }, npc = "Tsunaman", at = { 47.4, 64.2 } },
        { turnin = { 6282 }, npc = "Maggran Earthbinder", at = { 47.2, 61.2 }, text = "Ne saisis pas La lignée Rougefurie, sauf en groupe de 3 ou plus (étape suivante)." },
        { accept = { 6283 }, npc = "Maggran Earthbinder", at = { 47.2, 61.2 }, group = 3, text = "Conseil : Maggran Earthbinder : La lignée Rougefurie (élite, en groupe)." },
        { complete = { 6283 }, at = { 30.8, 61.9 }, group = 3, text = "Repère : La déchiqueteuse Rougefurie, au nid ouest du Val calciné.", danger = "Élite 26 entourée de harpies : nettoyez le nid, puis le tank la prend. Sœur Riven (élite rare 28) rôde au sud-ouest." },
        { turnin = { 6283 }, npc = "Maggran Earthbinder", at = { 47.2, 61.2 }, group = 3 },
        { accept = { 5881 }, npc = "Maggran Earthbinder", at = { 47.2, 61.2 }, text = "Conseil : Maggran : lettre pour Grish Longrunner, en haut du Grand élévateur (Mille pointes). Garde-la." },
        { level = 26, text = "Repère : Niveau 26 avant Hautebrande." },
        { npc = "Tharm", at = { 45.1, 59.8 }, manual = true, text = "Repère : Vole vers Orgrimmar (Tharm)." },
    },
})
