-- TaverneRoutes - WoW Forever : quelques cartes de zone ont été agrandies ou décalées (Mulgore, Maleterres de l'Est,
-- Les Carmines, Hurlevent). Les coordonnées des données (Classic) sont converties au chargement dans le repère
-- des cartes de Forever, pour que la flèche, la carte, les distances et les coordonnées affichées correspondent
-- au jeu. Calcul : bornes des cartes (UiMapAssignment) de Classic Era 1.15.9 et de Forever 1.60.1.70790.
local _, PK = ...

-- [carte] = { ax, bx, ay, by } : x_forever = ax × x_classic + bx (coordonnées 0 à 1), idem pour y
PK.MAPFIX = {
    [1412] = { 0.834800, 0.070075, 0.834942, 0.131539 }, -- Mulgore
    [1423] = { 0.899758, -0.016465, 0.900436, -0.037790 }, -- Maleterres de l'Est
    [1433] = { 1.000000, -0.050864, 1.000000, 0.000000 }, -- Les Carmines
    [1453] = { 0.773679, 0.196804, 0.773827, 0.244333 }, -- Hurlevent
}

local function round1(v) return math.floor(v * 10 + 0.5) / 10 end

-- Convertit (x, y) d'une carte : échelle 100 (par défaut) ou 1
function PK:MapFixXY(map, x, y, scale1)
    local f = self.MAPFIX[map]
    if not f or type(x) ~= "number" or type(y) ~= "number" then return x, y end
    if scale1 then return f[1] * x + f[2], f[3] * y + f[4] end
    return round1((f[1] * x / 100 + f[2]) * 100), round1((f[3] * y / 100 + f[4]) * 100)
end

local done = {}

-- tableau { …, carte, x, y, … } : convertit la première carte suivie de deux nombres
local function fixTuple(t)
    if done[t] then return end
    for i = 1, #t - 2 do
        local m = t[i]
        if type(m) == "number" and PK.MAPFIX[m] and type(t[i + 1]) == "number" and type(t[i + 2]) == "number"
                and t[i + 1] >= 0 and t[i + 1] <= 100 and t[i + 2] >= 0 and t[i + 2] <= 100 then
            t[i + 1], t[i + 2] = PK:MapFixXY(m, t[i + 1], t[i + 2])
            done[t] = true
            return
        end
    end
end

-- parcours d'une table de données (profondeur limitée) : tuples et zones { map = …, spots = { { x, y } } }
local function walk(t, depth)
    if type(t) ~= "table" or depth > 6 or done[t] then return end
    if type(t.map) == "number" and PK.MAPFIX[t.map] and type(t.spots) == "table" then
        for _, s in ipairs(t.spots) do
            if not done[s] then s[1], s[2] = PK:MapFixXY(t.map, s[1], s[2]); done[s] = true end
        end
        done[t] = true
        return
    end
    fixTuple(t)
    for _, v in pairs(t) do if type(v) == "table" then walk(v, depth + 1) end end
end

function PK:ApplyMapFix()
    if not self.flavor then return end
    -- guides : position de chaque étape (carte de l'étape ou du guide)
    for _, g in pairs(self.guides or {}) do
        for _, step in ipairs(g.steps or {}) do
            local m = step.map or g.map
            if step.at and self.MAPFIX[m] and not done[step.at] and not self.MAPFIX_BAKED then
                step.at[1], step.at[2] = self:MapFixXY(m, step.at[1], step.at[2])
                done[step.at] = true
            end
            if self.MAPFIX[m] then step.mapfix = m end -- coordonnées du texte : converties à l'affichage
        end
    end
    -- données : zones des objectifs, maîtres de classe et de métier, récoltes, équipement, donjons
    -- (questArea et trainerData sont déjà convertis à la génération de Data_Forever.lua : PK.MAPFIX_BAKED ;
    -- profTrainers / profGather / profCamping par ProfData_Forever.lua : PK.MAPFIX_BAKED_PROF)
    local tables = { "bisQuests", "bisNpcs", "bisDungeons", "TRAINERS", "DUNGEONS" }
    if not self.MAPFIX_BAKED then tables[#tables + 1] = "questArea"; tables[#tables + 1] = "trainerData" end
    if not self.MAPFIX_BAKED_PROF then
        for _, n in ipairs({ "profTrainers", "profGather", "profCamping" }) do tables[#tables + 1] = n end
    end
    for _, name in ipairs(tables) do walk(self[name], 0) end
    -- cimetières : [carte] = { { x, y } } en échelle 0 à 1
    for m, list in pairs(self.graveyards or {}) do
        if self.MAPFIX[m] then
            for _, p in ipairs(list) do
                if not done[p] then p[1], p[2] = self:MapFixXY(m, p[1], p[2], true); done[p] = true end
            end
        end
    end
end

PK:OnInit(function() PK:ApplyMapFix() end)

-- Texte d'étape (déjà traduit) : « (38,20) » -> coordonnées de la carte de Forever
function PK:MapFixText(step, text)
    local m = step and step.mapfix
    if not m or type(text) ~= "string" then return text end
    return (text:gsub("%((%d+)[%.,]?%d*,%s?(%d+)[%.,]?%d*%)", function(x, y)
        local nx, ny = self:MapFixXY(m, tonumber(x), tonumber(y))
        return string.format("(%d,%d)", math.floor(nx + 0.5), math.floor(ny + 0.5))
    end))
end
