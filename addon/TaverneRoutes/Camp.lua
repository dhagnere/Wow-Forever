-- TaverneRoutes - Guide « Feux de camp » (WoW Forever, idée de Hr Pn) : « The Great Outdoors » chez le donneur de ta
-- race, puis le « Camping 101 » de chacun de tes métiers (le maître du métier t'apprend l'objet de campement).
-- Construit à la demande d'après tes métiers : /tr camp, ou « Choisir un guide » > Feux de camp.
local _, PK = ...
local L, LF = PK.L, PK.LF

-- donneur conseillé selon la race (le plus proche de la zone de départ)
local GIVER_BY_RACE = {
    Tauren = "Kaga Wildhoof", Orc = "Brakk", Troll = "Brakk", Scourge = "Eleanor Shackleton",
    Human = "Sam Sarsaparilla", NightElf = "Lyreena Duskblade", Dwarf = "Eric Brighthammer", Gnome = "Eric Brighthammer",
}

local function factionLetter() return (UnitFactionGroup and UnitFactionGroup("player")) == "Alliance" and "A" or "H" end

local function pickGiver()
    local list = PK.profGreatOutdoors or {}
    local _, race = UnitRace("player")
    local want = GIVER_BY_RACE[race or ""]
    local fac = factionLetter()
    local fallback
    for _, e in ipairs(list) do
        local ok = e[2] == fac or e[2] == "N" and race and race:find("Skyborne")
        if e.races and race and not e.races:find(race, 1, true) then ok = false end
        if ok then
            if e[3] == want then return e end
            fallback = fallback or e
        end
        if race and race:find("Skyborne") and e[2] == "N" then return e end
    end
    return fallback
end

local function greatOutdoorsDone()
    for _, e in ipairs(PK.profGreatOutdoors or {}) do
        if PK:IsTurnedIn(e[1]) then return e end
    end
end

function PK:BuildCampGuide()
    if not (self.profGreatOutdoors and self.profCamping) then return nil end
    local giver = greatOutdoorsDone() or pickGiver()
    if not giver then return nil end
    local steps = {}
    steps[#steps + 1] = { manual = true, text = L("Feux de camp : « The Great Outdoors » (une seule fois par personnage), puis un « Camping 101 » par métier pour apprendre ton objet de campement.") }
    local go = giver[1]
    steps[#steps + 1] = { accept = { go }, npc = giver[3], at = { giver[5], giver[6] }, map = giver[4],
        text = LF("%s : « The Great Outdoors ».", L(giver[3])) }
    steps[#steps + 1] = { complete = { go }, at = { giver[5], giver[6] }, map = giver[4],
        text = L("Assieds-toi près du feu de camp basique, juste à côté, et attends le buff « Repos renforcé ».") }
    steps[#steps + 1] = { turnin = { go }, npc = giver[3], at = { giver[5], giver[6] }, map = giver[4], text = L(giver[3]) }
    if self.ScanProfessions then self:ScanProfessions() end
    local known = self.profKnown or {}
    local n = 0
    for token, list in pairs(self.profCamping) do
        if known[token] then
            local row
            for _, e in ipairs(list) do if e[3] == giver[3] then row = e end end
            if not row then for _, e in ipairs(list) do if e[2] == giver[2] then row = e; break end end end
            if row then
                n = n + 1
                local prof = self.ProfName and self.ProfName(token) or token
                steps[#steps + 1] = { accept = { row[1] }, npc = row[3], at = { row[5], row[6] }, map = row[4],
                    text = LF("%s : Camping 101 (%s).", L(row[3]), prof) }
                steps[#steps + 1] = { turnin = { row[1] }, npc = row[7], at = { row[9], row[10] }, map = row[8],
                    text = LF("%s, maître de %s : il t'apprend à fabriquer ton objet de campement.", L(row[7]), prof) }
            end
        end
    end
    if n == 0 then
        steps[#steps + 1] = { manual = true, text = L("Apprends un métier (récolte ou artisanat) : chaque métier a son « Camping 101 » chez le même donneur.") }
    else
        steps[#steps + 1] = { manual = true, text = L("Fabrique ton objet de campement (fenêtre du métier), puis pose-le près d'un feu de camp : le campement s'agrandit à chaque objet.") }
    end
    local g = { id = "camp-" .. factionLetter(), name = L("Feux de camp"), faction = UnitFactionGroup("player"),
        minLevel = 4, maxLevel = 60, map = giver[4], kind = "camp", steps = steps, quests = {} }
    for _, s in ipairs(steps) do
        for _, key in ipairs({ "accept", "turnin", "complete" }) do
            for _, q in ipairs(s[key] or {}) do g.quests[q] = self.WorldQuestTitle and self:WorldQuestTitle(q) or "" end
        end
    end
    self:RegisterGuide(g)
    return g
end

function PK:CampCommand()
    local g = self:BuildCampGuide()
    if not g then self:Print(L("Feux de camp : pas de quête de campement dans cette version du jeu.")); return end
    self:LoadGuide(g.id, 1)
    self:Print(L("Guide « Feux de camp » chargé. « Détecter mon guide » te ramène ensuite sur ta route."))
end

PK:OnInit(function() if PK.flavor then PK:BuildCampGuide() end end)
