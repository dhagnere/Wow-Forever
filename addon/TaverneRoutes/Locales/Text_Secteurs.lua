-- Textes enUS des secteurs d'objectifs (Secteurs.lua, 1.5.0) : un texte déjà traduit par Text_enUS n'est pas écrasé
local _, PK = ...
PK.RegisterLocale("enUS", function(T)
    local N = {
        ["Objectifs plus précis : chaque objectif a ses secteurs (monstres qui lâchent l'objet, coffres et plantes, monstres à tuer), lus en jeu dans Questie. La flèche et Shortest Path Forever visent le secteur le plus proche de ce qu'il te reste à faire. /tr secteurs pour les voir."] = "Sharper objectives: each objective has its own areas (mobs that drop the item, chests and plants, mobs to kill), read in game from Questie. The arrow and Shortest Path Forever head for the closest area of what you still have to do. /tr secteurs shows them.",
        ["/tr secteurs - secteurs des objectifs de l'étape (source, distance) ; on, off"] = "/tr secteurs - objective areas of the step (source, distance); on, off",
        ["Secteurs : coupés, la flèche vise le point du guide."] = "Areas: off, the arrow points at the guide's spot.",
        ["Secteurs : la flèche vise le secteur de l'objectif le plus proche."] = "Areas: the arrow points at the closest objective area.",
        ["Secteurs : Questie en jeu (QuestieDB), puis la base de TaverneRoutes."] = "Areas: Questie in game (QuestieDB), then TaverneRoutes' own data.",
        ["Secteurs : base de TaverneRoutes (QuestieDB absent ou illisible)."] = "Areas: TaverneRoutes' own data (QuestieDB missing or unreadable).",
        ["Secteurs coupés (/tr secteurs on pour les remettre)."] = "Areas are off (/tr secteurs on to turn them back on).",
        ["Aucun secteur pour l'étape en cours : la flèche vise le point du guide."] = "No area for the current step: the arrow points at the guide's spot.",
        ["%s%d. %s · carte %d · %.1f, %.1f · rayon %.0f m · à %s m · %s"] = "%s%d. %s · map %d · %.1f, %.1f · radius %.0f yd · %s yd away · %s",
        ["base"] = "data",
        ["route relevée"] = "recorded route",
    }
    for k, v in pairs(N) do if T[k] == nil then T[k] = v end end
end)
