-- TaverneRoutes - Groupe (5 joueurs max, toi compris) : composition détectée automatiquement + coéquipiers
-- ajoutés à la main, rôles, route commune, quêtes de classe des coéquipiers, quêtes de groupe
local _, PK = ...
local L, LF = PK.L, PK.LF
-- minuscule au milieu d'une phrase, sauf en allemand (noms communs avec majuscule)
local function lowerName(s) if PK.locale == "deDE" then return s end return string.lower(s) end

local RACES = { Alliance = { "Human", "Dwarf", "Gnome", "NightElf" }, Horde = { "Orc", "Troll", "Tauren", "Scourge" } }
local RACE_FR = { Human = "Humain", Dwarf = "Nain", Gnome = "Gnome", NightElf = "Elfe de la nuit",
                  Orc = "Orc", Troll = "Troll", Tauren = "Tauren", Scourge = "Mort-vivant", Skyborne = "Éolide" }
local CLASS_FR = { WARRIOR = "Guerrier", PALADIN = "Paladin", HUNTER = "Chasseur", ROGUE = "Voleur", PRIEST = "Prêtre",
                   SHAMAN = "Chaman", MAGE = "Mage", WARLOCK = "Démoniste", DRUID = "Druide" }
local RACE_CLASSES = {
    Human = { "WARRIOR", "PALADIN", "ROGUE", "PRIEST", "MAGE", "WARLOCK" },
    Dwarf = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST" },
    Gnome = { "WARRIOR", "ROGUE", "MAGE", "WARLOCK" },
    NightElf = { "WARRIOR", "HUNTER", "ROGUE", "PRIEST", "DRUID" },
    Orc = { "WARRIOR", "HUNTER", "ROGUE", "SHAMAN", "WARLOCK" },
    Troll = { "WARRIOR", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE" },
    Tauren = { "WARRIOR", "HUNTER", "SHAMAN", "DRUID" },
    Scourge = { "WARRIOR", "ROGUE", "PRIEST", "MAGE", "WARLOCK" },
}
-- WoW Forever : Skyborne (Éolide) et nouvelles combinaisons race/classe (données du jeu 1.60.1)
if PK.flavor then
    RACE_CLASSES.Skyborne = { "WARRIOR", "HUNTER", "ROGUE", "DRUID", "MAGE", "SHAMAN" }
    for race, cls in pairs({ Human = "HUNTER", Orc = "MAGE", Dwarf = "SHAMAN", Scourge = "PALADIN", Gnome = "PRIEST", Troll = "WARLOCK" }) do
        table.insert(RACE_CLASSES[race], cls)
    end
end
local ROLES = { TANK = "Tank", HEAL = "Soigneur", DPS = "DPS" }
local CLASS_ROLES = {
    WARRIOR = { "TANK", "DPS" }, PALADIN = { "HEAL", "TANK", "DPS" }, DRUID = { "HEAL", "TANK", "DPS" },
    PRIEST = { "HEAL", "DPS" }, SHAMAN = { "HEAL", "DPS" },
    HUNTER = { "DPS" }, ROGUE = { "DPS" }, MAGE = { "DPS" }, WARLOCK = { "DPS" },
}
local DEFAULT_ROLE = { WARRIOR = "TANK", PRIEST = "HEAL" }
local MAX_GROUP = 5
PK.RACE_FR, PK.CLASS_FR, PK.ROLE_FR, PK.RACE_CLASSES, PK.CLASS_ROLES = RACE_FR, CLASS_FR, ROLES, RACE_CLASSES, CLASS_ROLES

-- Noms affichés, traduits au moment de l'affichage (les tables ci-dessus restent en français : elles servent
-- aussi aux alias de saisie). Littéraux explicites pour que l'extraction du catalogue les trouve.
local function raceName(token)
    if not token then return nil end
    local t = { Human = L("Humain"), Dwarf = L("Nain"), Gnome = L("Gnome"), NightElf = L("Elfe de la nuit"),
                Orc = L("Orc"), Troll = L("Troll"), Tauren = L("Tauren"), Scourge = L("Mort-vivant"), Skyborne = L("Éolide") }
    return t[token] or token
end
local function className(token)
    if not token then return nil end
    local t = { WARRIOR = L("Guerrier"), PALADIN = L("Paladin"), HUNTER = L("Chasseur"), ROGUE = L("Voleur"),
                PRIEST = L("Prêtre"), SHAMAN = L("Chaman"), MAGE = L("Mage"), WARLOCK = L("Démoniste"), DRUID = L("Druide") }
    return t[token] or token
end
local function roleName(token)
    if not token then return nil end
    local t = { TANK = L("Tank"), HEAL = L("Soigneur"), DPS = L("DPS") }
    return t[token] or token
end
PK.RaceName, PK.ClassName, PK.RoleName = raceName, className, roleName

local function defaultRole(cls) return DEFAULT_ROLE[cls] or "DPS" end
local function roleAllowed(cls, role)
    for _, r in ipairs(CLASS_ROLES[cls] or {}) do if r == role then return true end end
    return false
end

-- accepte les noms français ou anglais, avec ou sans accents ni majuscules
local function simplify(s)
    s = string.lower(s or "")
    s = s:gsub("é", "e"):gsub("è", "e"):gsub("ê", "e"):gsub("ô", "o"):gsub("[%s%-']", "")
    return s
end
local RACE_ALIASES, CLASS_ALIASES, ROLE_ALIASES = {}, {}, {}
for token, fr in pairs(RACE_FR) do RACE_ALIASES[simplify(fr)] = token; RACE_ALIASES[simplify(token)] = token end
RACE_ALIASES["elfe"], RACE_ALIASES["undead"], RACE_ALIASES["mortvivant"], RACE_ALIASES["mv"] = "NightElf", "Scourge", "Scourge", "Scourge"
RACE_ALIASES["elfedelanuit"], RACE_ALIASES["ne"] = "NightElf", "NightElf"
for token, fr in pairs(CLASS_FR) do CLASS_ALIASES[simplify(fr)] = token; CLASS_ALIASES[simplify(token)] = token end
CLASS_ALIASES["demo"], CLASS_ALIASES["chamane"], CLASS_ALIASES["pal"], CLASS_ALIASES["war"] = "WARLOCK", "SHAMAN", "PALADIN", "WARRIOR"
for token, fr in pairs(ROLES) do ROLE_ALIASES[simplify(fr)] = token; ROLE_ALIASES[simplify(token)] = token end
ROLE_ALIASES["heal"], ROLE_ALIASES["healer"], ROLE_ALIASES["soin"], ROLE_ALIASES["dd"] = "HEAL", "HEAL", "HEAL", "DPS"
function PK:ParseRace(s) return RACE_ALIASES[simplify(s)] end
function PK:ParseClass(s) return CLASS_ALIASES[simplify(s)] end
function PK:ParseRole(s) return ROLE_ALIASES[simplify(s)] end

PK:OnInit(function()
    PK.char.mates = PK.char.mates or {}
    PK.char.roles = PK.char.roles or {}
    PK.db.group = PK.db.group or {}
    -- quêtes de classe des coéquipiers : masquées par défaut (chacun suit sa propre progression)
    if PK.db.group.classStepsV2 == nil then PK.db.group.classSteps, PK.db.group.classStepsV2 = false, true end
    if PK.db.group.groupQuests == nil then PK.db.group.groupQuests = true end
end)

---------------------------------------------------------------------------
-- Composition
---------------------------------------------------------------------------
function PK:GetMyRole()
    local cls = select(2, UnitClass("player"))
    local r = self.char.role
    if r and roleAllowed(cls, r) then return r end
    return defaultRole(cls)
end

-- Membres : toi, puis les joueurs du groupe (détectés), puis les coéquipiers ajoutés à la main
function PK:GetGroupMembers()
    local list, seen = {}, {}
    local myName = UnitName("player")
    local myCls = select(2, UnitClass("player"))
    list[1] = { name = myName, race = select(2, UnitRace("player")), class = myCls,
                level = UnitLevel("player"), role = self:GetMyRole(), me = true, source = "toi" }
    seen[myName or "?"] = true
    for i = 1, 4 do
        local u = "party" .. i
        if UnitExists(u) and #list < MAX_GROUP then
            local name = PK.SafeUnit(UnitName, u)
            if name and not seen[name] and not PK.IsMe(name) then
                local cls = select(2, UnitClass(u))
                local p = self.partners and self.partners[name]
                local role = (p and p.role) or self.char.roles[name]
                if not role or not roleAllowed(cls, role) then role = defaultRole(cls) end
                list[#list + 1] = { name = name, race = select(2, UnitRace(u)), class = cls, level = UnitLevel(u),
                                    role = role, unit = u, source = "groupe", addon = p ~= nil }
                seen[name] = true
            end
        end
    end
    for i, m in ipairs(self.char.mates) do
        if #list >= MAX_GROUP then break end
        if not seen[m.name] then
            local role = m.role
            if not role or not roleAllowed(m.class, role) then role = defaultRole(m.class) end
            list[#list + 1] = { name = m.name, race = m.race, class = m.class, role = role, source = "manuel", mateIndex = i }
            seen[m.name] = true
        end
    end
    return list
end

function PK:GroupSize() return #self:GetGroupMembers() end

function PK:GroupRoles()
    local roles = { TANK = 0, HEAL = 0, DPS = 0 }
    for _, m in ipairs(self:GetGroupMembers()) do roles[m.role] = (roles[m.role] or 0) + 1 end
    return roles
end

-- Coéquipier (pas toi) concerné par une étape de classe
function PK:CompanionFor(step)
    if not step.class or not (self.db.group and self.db.group.classSteps) then return nil end
    for _, m in ipairs(self:GetGroupMembers()) do
        if not m.me and m.class then
            local okClass = (type(step.class) == "table") and tContains(step.class, m.class) or step.class == m.class
            local okRace = true
            if step.race then
                okRace = false
                for _, r in ipairs(step.race) do if r == m.race then okRace = true end end
            end
            if okClass and okRace then return m end
        end
    end
end

-- Étape « quête de groupe » : assez de joueurs et au moins un tank ou un soigneur
function PK:GroupAllows(step)
    if not step.group then return true end
    if not (self.db.group and self.db.group.groupQuests) then return false end
    -- mode normal : une mort ne coûte qu'un retour au cimetière, le duo suffit
    if not self:IsHardcore() then return self:GroupSize() >= 2 end
    if self:GroupSize() < step.group then return false end
    local roles = self:GroupRoles()
    return roles.TANK > 0 or roles.HEAL > 0
end

-- Étape d'accompagnement terminée : le coéquipier (avec l'addon) a dépassé cette étape
function PK:CompanionPassed(step, index)
    local m = self:CompanionFor(step)
    if not m then return false end
    local p = self.partners and self.partners[m.name]
    local g = self.currentGuide
    if p and g and p.guideId and p.index then
        if p.guideId == g.id then return p.index == 0 or p.index > index end
        -- le coéquipier est sur un guide plus loin dans la route
        local pos, mine = nil, nil
        for i, id in ipairs(self:GetRaceChain()) do
            if id == p.guideId then pos = i end
            if id == g.id then mine = i end
        end
        return pos and mine and pos > mine or false
    end
    return false
end

---------------------------------------------------------------------------
-- Coéquipiers ajoutés à la main
---------------------------------------------------------------------------
function PK:AddMate(name, race, cls, role)
    if not name or name == "" then return false, L("nom manquant") end
    if #self.char.mates >= MAX_GROUP - 1 then return false, L("5 joueurs maximum, toi compris") end
    race, cls = self:ParseRace(race or ""), self:ParseClass(cls or "")
    if not race then return false, L("race inconnue") end
    if not cls then return false, L("classe inconnue") end
    local okc = false
    for _, c in ipairs(RACE_CLASSES[race]) do if c == cls then okc = true end end
    if not okc then return false, LF("%s ne peut pas être %s", raceName(race), lowerName(className(cls))) end
    local faction = UnitFactionGroup("player")
    if not tContains(RACES[faction] or {}, race) then return false, LF("%s n'est pas de ta faction", raceName(race)) end
    role = role and self:ParseRole(role) or defaultRole(cls)
    if not roleAllowed(cls, role) then role = defaultRole(cls) end
    for _, m in ipairs(self.char.mates) do
        if m.name:lower() == name:lower() then m.race, m.class, m.role = race, cls, role; self:OnGroupChanged(); return true end
    end
    table.insert(self.char.mates, { name = name, race = race, class = cls, role = role })
    self:OnGroupChanged()
    return true
end

function PK:RemoveMate(name)
    for i, m in ipairs(self.char.mates) do
        if m.name:lower() == (name or ""):lower() then table.remove(self.char.mates, i); self:OnGroupChanged(); return true end
    end
    return false
end

-- Change le rôle d'un membre (toi, un joueur du groupe ou un coéquipier manuel)
function PK:SetRole(name, role)
    role = self:ParseRole(role or "")
    if not role then return false, L("rôle inconnu (tank, soigneur, dps)") end
    for _, m in ipairs(self:GetGroupMembers()) do
        if m.name and m.name:lower() == (name or ""):lower() then
            if not roleAllowed(m.class, role) then
                return false, LF("%s ne peut pas être %s", className(m.class), lowerName(roleName(role)))
            end
            if m.me then
                self.char.role = role
                if self.BroadcastRole then self:BroadcastRole() end
            elseif m.source == "manuel" then
                self.char.mates[m.mateIndex].role = role
            else
                self.char.roles[m.name] = role
            end
            self:OnGroupChanged()
            return true
        end
    end
    return false, L("membre introuvable")
end

---------------------------------------------------------------------------
-- Route commune
---------------------------------------------------------------------------
-- Guides de départ de la faction : { id, nom, races }
function PK:GetRouteStarts()
    local starts, faction = {}, UnitFactionGroup("player")
    for _, id in ipairs(self.guideOrder) do
        local g = self.guides[id]
        if g.races and (not g.faction or g.faction == faction) then
            local isStart = true
            for _, other in pairs(self.guides) do
                if other.next == id and other.races then isStart = false end
            end
            if isStart then starts[#starts + 1] = g end
        end
    end
    table.sort(starts, function(a, b) return a.id < b.id end)
    return starts
end

local function routeLabel(g)
    local races = {}
    for _, r in ipairs(g.races or {}) do races[#races + 1] = raceName(r) end
    return LF("%s (route %s)", g.name and L(g.name) or g.id, table.concat(races, "/"))
end
PK.RouteLabel = routeLabel

-- Les membres ont-ils des routes de départ différentes ?
function PK:GroupNeedsRouteChoice()
    local starts = {}
    for _, m in ipairs(self:GetGroupMembers()) do
        for _, g in ipairs(self:GetRouteStarts()) do
            if m.race and tContains(g.races, m.race) then starts[g.id] = true end
        end
    end
    local n = 0
    for _ in pairs(starts) do n = n + 1 end
    return n > 1
end

function PK:SetGroupRoute(id)
    if id == nil or id == "auto" or id == "" then
        self.char.groupRoute = nil
        self:Print(L("Route : celle de ta race."))
    else
        local g = self.guides[id]
        if not g then return false end
        self.char.groupRoute = id
        self:Print(LF("Route choisie : %s. « Changer de route » dans l'onglet Guide pour revenir à celle de ta race.", routeLabel(g)))
    end
    self.char.manualGuide = nil
    self:ScanQuestLog()
    self:AutoSelectGuide(true)
    return true
end

---------------------------------------------------------------------------
-- Changements de groupe
---------------------------------------------------------------------------
local lastWarnKey
function PK:OnGroupChanged()
    if self.GroupNeedsRouteChoice and self:GroupNeedsRouteChoice() and not self.char.groupRoute then
        local key = ""
        for _, m in ipairs(self:GetGroupMembers()) do key = key .. (m.race or "") .. "," end
        if key ~= lastWarnKey then
            lastWarnKey = key
            self:Print(L("|cffffd100Races différentes dans le groupe : choisis la route commune avec /tr route (ou /tr groupe).|r"))
        end
    end
    if self.UpdateGroupFrame then self:UpdateGroupFrame() end
    if self.currentGuide then self:Refresh(false) end
end

PK:On("GROUP_ROSTER_UPDATE", function() C_Timer.After(1, function() PK:OnGroupChanged() end) end)

---------------------------------------------------------------------------
-- Texte et commandes
---------------------------------------------------------------------------
function PK:DescribeMember(m)
    local parts = { m.name or "?" }
    if m.race then parts[#parts + 1] = raceName(m.race) end
    if m.class then parts[#parts + 1] = lowerName(className(m.class)) end
    local s = table.concat(parts, " ")
    s = s .. " · " .. (roleName(m.role) or "?")
    if m.level then s = s .. " · " .. LF("niv. %s", m.level) end
    if m.source == "manuel" then s = s .. " " .. L("(ajouté)")
    elseif m.source == "groupe" then s = s .. " " .. (m.addon and L("(addon)") or L("(groupe)")) end
    return s
end

function PK:PrintGroup()
    local members = self:GetGroupMembers()
    self:Print(LF("Groupe (%d/%d) :", #members, MAX_GROUP))
    for _, m in ipairs(members) do self:Print("  " .. self:DescribeMember(m)) end
    local r = self.char.groupRoute and self.guides[self.char.groupRoute]
    self:Print("  " .. LF("Route : %s", r and routeLabel(r) or L("celle de ta race")))
    local roles = self:GroupRoles()
    local gq = (#members >= 3 and (roles.TANK > 0 or roles.HEAL > 0)) and L("|cff40ff40actives|r")
        or L("|cffaaaaaainactives (3 joueurs dont un tank ou un soigneur)|r")
    self:Print("  " .. LF("Quêtes de groupe : %s", gq))
end

function PK:GroupCommand(sub, rest)
    sub = (sub or ""):lower()
    if sub == "" or sub == "list" or sub == "liste" then
        self:PrintGroup()
    elseif sub == "add" or sub == "ajouter" then
        local name, race, cls, role = rest:match("^(%S+)%s+(%S+)%s+(%S+)%s*(%S*)")
        if not name then
            self:Print(L("Usage : /tr mate add <nom> <race> <classe> [tank|soigneur|dps]"))
            return
        end
        local ok, err = self:AddMate(name, race, cls, role ~= "" and role or nil)
        self:Print(ok and LF("Ajouté : %s", name) or LF("Impossible : %s", err))
        if ok then self:PrintGroup() end
    elseif sub == "del" or sub == "retirer" or sub == "remove" then
        self:Print(self:RemoveMate(rest) and LF("Retiré : %s", rest) or LF("Introuvable : %s", rest))
    elseif sub == "clear" or sub == "vider" then
        wipe(self.char.mates); self:OnGroupChanged(); self:Print(L("Coéquipiers ajoutés supprimés."))
    elseif sub == "role" or sub == "rôle" then
        local name, role = rest:match("^(%S+)%s+(%S+)")
        if not name then
            -- /tr mate role soigneur : ton propre rôle
            name, role = UnitName("player"), rest
        end
        local ok, err = self:SetRole(name, role)
        self:Print(ok and LF("Rôle de %s : %s", name, roleName(self:ParseRole(role))) or LF("Impossible : %s", err))
    else
        self:Print(L("/tr mate [add <nom> <race> <classe> [rôle] | del <nom> | role [nom] <rôle> | clear]"))
    end
end

function PK:RouteCommand(arg)
    local starts = self:GetRouteStarts()
    if not arg or arg == "" then
        local cur = self.char.groupRoute
        self:Print(L("Routes possibles (/tr route <numéro>, /tr route auto = celle de ta race) :"))
        for i, g in ipairs(starts) do
            self:Print(string.format("  %d. %s%s", i, routeLabel(g), (cur == g.id) and (" " .. L("|cff00ff00(choisie)|r")) or ""))
        end
        return
    end
    if arg == "auto" then self:SetGroupRoute(nil); return end
    local n = tonumber(arg)
    local g = n and starts[n] or self.guides[arg]
    if not g then self:Print(LF("Route inconnue : %s", arg)); return end
    self:SetGroupRoute(g.id)
end
