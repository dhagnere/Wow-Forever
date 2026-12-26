-- TaverneRoutes - Comparaison d'équipement : meilleure récompense de quête, fenêtre « Équiper ? » au butin, infobulle.
-- Les poids de statistiques viennent du modèle de talents choisi (onglet Talents), sinon de la classe.
-- Calcul simplifié (somme pondérée des statistiques) : fait pour le leveling, pas pour l'optimisation de raid.
local _, PK = ...
local L, LF = PK.L, PK.LF

---------------------------------------------------------------------------
-- Poids par profil (valeur d'un point de chaque statistique ; DPS = dégâts par seconde de l'arme)
---------------------------------------------------------------------------
local W = {
    melee_str  = { STR = 2.0, AGI = 1.0, STA = 0.6, AP = 1.0, DPS = 6.0, RDPS = 1.0, ARMOR = 0.02, HIT = 10, CRIT = 10 },
    tank       = { STA = 1.5, STR = 1.0, AGI = 0.8, ARMOR = 0.10, DEF = 1.5, DPS = 2.0, RDPS = 0.5, AP = 0.3, DODGE = 12, PARRY = 12, BLOCK = 6, HP5 = 1 },
    melee_agi  = { AGI = 2.0, STR = 1.0, STA = 0.6, AP = 1.0, DPS = 6.0, RDPS = 1.0, ARMOR = 0.02, HIT = 10, CRIT = 10 },
    hunter     = { AGI = 2.0, INT = 0.6, STA = 0.6, AP = 0.8, RAP = 0.9, STR = 0.1, RDPS = 6.0, DPS = 0.8, ARMOR = 0.02, HIT = 10, CRIT = 10 },
    -- farouche (leveling) : 1 Force = 2 PA, l'Agilité donne PA, critique et armure ; en % pour toucher/critique/esquive
    feral      = { AGI = 1.8, STR = 1.8, STA = 1.1, AP = 0.9, ARMOR = 0.07, INT = 0.35, SPI = 0.25, HIT = 16, CRIT = 16, DODGE = 10, DEF = 0.7, HP5 = 0.9 },
    ret        = { STR = 2.0, AGI = 0.8, INT = 0.4, STA = 0.6, AP = 1.0, DPS = 6.0, ARMOR = 0.02, HIT = 10, CRIT = 10 },
    enh        = { STR = 2.0, AGI = 1.2, INT = 0.5, STA = 0.6, AP = 1.0, DPS = 6.0, ARMOR = 0.02, HIT = 10, CRIT = 10 },
    caster_dps = { INT = 1.0, SPI = 0.8, STA = 0.6, SP = 1.2, SPELLHIT = 10, SPELLCRIT = 10, MP5 = 1.5 },
    shadow     = { INT = 1.0, SPI = 1.2, STA = 0.6, SP = 1.2, SPELLHIT = 10, MP5 = 1.5 },
    warlock    = { STA = 1.0, INT = 0.8, SPI = 1.0, SP = 1.2, SPELLHIT = 10 },
    healer     = { INT = 1.4, SPI = 0.8, STA = 0.5, HEAL = 0.8, SP = 0.6, MP5 = 2.0, SPELLCRIT = 8 },
    -- Shockadin (31/0/20) : mêlée à deux mains (Force divine, Sceau d'autorité, Spécialisation Arme 2M) et Horion sacré
    -- en dégâts comme en soin. La Force reste en tête mais moins qu'en Vindicte ; Intelligence, puissance des sorts et
    -- mana comptent ; le critique sert deux fois (Conviction : coups et sorts ; Illumination et Puissance sacrée :
    -- soins). Un objet de puissance des sorts porte SP et HEAL : 0,55 + 0,30 = 0,85 par point, sous la Force, pour
    -- qu'une pièce de plaque de Force garde la main sur une pièce de tissu de lanceur de sorts.
    shockadin  = { STR = 1.6, INT = 0.9, AP = 0.8, AGI = 0.6, STA = 0.6, SP = 0.55, HEAL = 0.30, SPI = 0.4, MP5 = 1.5,
                   DPS = 5.0, ARMOR = 0.02, HIT = 8, CRIT = 8, SPELLHIT = 3, SPELLCRIT = 6 },
    -- Mage : un jeu de poids par modèle. RDPS = dégâts de la baguette, qui finissent les monstres sans mana.
    -- mage_solo : avant le farm (moins de 20), un monstre à la fois ; Esprit et baguette réduisent les pauses.
    mage_solo  = { INT = 1.0, SPI = 0.9, STA = 0.8, SP = 1.2, MP5 = 1.5, SPELLHIT = 4, SPELLCRIT = 8, RDPS = 1.5, ARMOR = 0.01 },
    -- mage_farm (18/0/33) : tenir au milieu du paquet et enchaîner les pulls. Précision 3/3 donne déjà 6 % de toucher.
    mage_farm  = { INT = 1.3, STA = 1.2, SPI = 0.7, SP = 0.7, MP5 = 2.0, SPELLHIT = 2, SPELLCRIT = 6, RDPS = 0.6, ARMOR = 0.03 },
    -- mage_feu (12/36/3) : toucher, puissance des sorts, critique (Enflammer, Réchauffement), puis Intelligence.
    mage_feu   = { SP = 1.3, SPELLHIT = 14, SPELLCRIT = 12, INT = 0.6, SPI = 0.4, STA = 0.4, MP5 = 1.2, RDPS = 0.2 },
    -- mage_pvp (17/0/34) : survivre à un étourdissement, puis burst. Précision 2/3 atteint déjà les 4 % de toucher
    -- utiles contre un joueur.
    mage_pvp   = { STA = 1.3, SP = 1.1, INT = 0.9, SPI = 0.2, MP5 = 0.8, SPELLHIT = 1, SPELLCRIT = 9, RDPS = 0.2, ARMOR = 0.02 },
}
-- Part utile des dégâts limités à une école (« dégâts de Feu +12 ») ; école absente = 0. Profil absent d'ici : toutes
-- les écoles comptent, comme avant.
local SCHOOLS = {
    mage_solo = { FROST = 1, FIRE = 0.2 }, mage_farm = { FROST = 1, FIRE = 0.3, ARCANE = 0.2 },
    mage_feu = { FIRE = 1 }, mage_pvp = { FROST = 1, ARCANE = 0.1 },
}
local function schoolShare(profile, key)
    local s = SCHOOLS[profile:match(">([%w_]+)@") or profile]
    local school = s and key:match("^ITEM_MOD_(%u+)_DAMAGE_DONE_SHORT$")
    if not school or school == "SPELL" then return 1 end
    return s[school] or 0
end
local PROFILE_BY_TREE = {
    armes = "melee_str", fureur = "melee_str", protection = "tank", vindicte = "ret", sacre = "healer",
    betes = "hunter", precision = "hunter", survie = "hunter", combat = "melee_agi", assassinat = "melee_agi",
    finesse = "melee_agi", ombre = "shadow", discipline = "healer", amelioration = "enh", elementaire = "caster_dps",
    restauration = "healer", givre = "caster_dps", feu = "caster_dps", arcanes = "caster_dps",
    affliction = "warlock", destruction = "warlock", sm = "warlock", demonologie = "warlock",
    farouche = "feral", equilibre = "caster_dps", shockadin = "shockadin",
}
local CLASS_DEFAULT = {
    WARRIOR = "melee_str", PALADIN = "ret", HUNTER = "hunter", ROGUE = "melee_agi", PRIEST = "shadow",
    SHAMAN = "enh", MAGE = "caster_dps", WARLOCK = "warlock", DRUID = "feral",
}
-- arbre principal d'après les points déjà placés (quand aucun modèle n'est connu, par exemple sur Forever)
local TREE_PROFILE = {
    WARRIOR = { "melee_str", "melee_str", "tank" }, PALADIN = { "healer", "tank", "ret" },
    HUNTER = { "hunter", "hunter", "hunter" }, ROGUE = { "melee_agi", "melee_agi", "melee_agi" },
    PRIEST = { "healer", "healer", "shadow" }, SHAMAN = { "caster_dps", "enh", "healer" },
    MAGE = { "caster_dps", "caster_dps", "caster_dps" }, WARLOCK = { "warlock", "warlock", "warlock" },
    DRUID = { "caster_dps", "feral", "healer" },
}
local PROFILE_NAME = {
    melee_str = "Force", tank = "Tank", melee_agi = "Agilité", hunter = "Chasseur", feral = "Farouche",
    ret = "Vindicte", shockadin = "Shockadin", enh = "Amélioration", caster_dps = "Sorts", shadow = "Ombre", warlock = "Démoniste", healer = "Soins",
    mage_solo = "cible unique", mage_farm = "farm de zone", mage_feu = "Feu", mage_pvp = "PvP",
}
-- clés de GetItemStats -> statistique interne
local STAT_KEYS = {
    ITEM_MOD_STRENGTH_SHORT = "STR", ITEM_MOD_AGILITY_SHORT = "AGI", ITEM_MOD_STAMINA_SHORT = "STA",
    ITEM_MOD_INTELLECT_SHORT = "INT", ITEM_MOD_SPIRIT_SHORT = "SPI", RESISTANCE0_NAME = "ARMOR",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "DPS", ITEM_MOD_ATTACK_POWER_SHORT = "AP", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "RAP",
    ITEM_MOD_SPELL_POWER_SHORT = "SP", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "SP", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "HEAL",
    ITEM_MOD_HIT_RATING_SHORT = "HIT", ITEM_MOD_CRIT_RATING_SHORT = "CRIT", ITEM_MOD_HIT_SPELL_RATING_SHORT = "SPELLHIT",
    ITEM_MOD_CRIT_SPELL_RATING_SHORT = "SPELLCRIT", ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "DEF",
    ITEM_MOD_MANA_REGENERATION_SHORT = "MP5", ITEM_MOD_POWER_REGEN0_SHORT = "MP5",
    ITEM_MOD_HEALTH_REGEN_SHORT = "HP5", ITEM_MOD_HEALTH_REGENERATION_SHORT = "HP5",
    ITEM_MOD_DODGE_RATING_SHORT = "DODGE", ITEM_MOD_PARRY_RATING_SHORT = "PARRY", ITEM_MOD_BLOCK_RATING_SHORT = "BLOCK",
}

local FOREVER_KEYS = {
    ITEM_MOD_HIT_RATING_SHORT = { { "HIT", 0.1 }, { "SPELLHIT", 0.1 } },
    ITEM_MOD_CRIT_RATING_SHORT = { { "CRIT", 1 / 14 }, { "SPELLCRIT", 1 / 14 } },
    ITEM_MOD_HIT_SPELL_RATING_SHORT = { { "SPELLHIT", 0.1 } },
    ITEM_MOD_CRIT_SPELL_RATING_SHORT = { { "SPELLCRIT", 1 / 14 } },
    ITEM_MOD_SPELL_POWER_SHORT = { { "SP", 1 }, { "HEAL", 1 } },
    ITEM_MOD_ATTACK_POWER_SHORT = { { "AP", 1 }, { "RAP", 1 } },
    ITEM_MOD_MELEE_ATTACK_POWER_SHORT = { { "AP", 1 } },
    -- relevés en jeu (Forever) : 14 = 1 % de critique, 10 = 1 % de toucher, 12 = 1 % d'esquive
    ITEM_MOD_DODGE_RATING_SHORT = { { "DODGE", 1 / 12 } },
    ITEM_MOD_PARRY_RATING_SHORT = { { "PARRY", 1 / 12 } },
    ITEM_MOD_BLOCK_RATING_SHORT = { { "BLOCK", 1 / 5 } },
}
for _, sch in ipairs({ "FIRE", "FROST", "SHADOW", "ARCANE", "NATURE", "HOLY" }) do
    FOREVER_KEYS["ITEM_MOD_" .. sch .. "_DAMAGE_DONE_SHORT"] = { { "SP", 1 } }
end

---------------------------------------------------------------------------
-- Ce que la classe peut porter
---------------------------------------------------------------------------
local ARMOR = { -- sous-classe d'armure (4) -> niveau minimum, nil = jamais
    WARRIOR = { [1] = 1, [2] = 1, [3] = 1, [4] = 40, [6] = 1 }, PALADIN = { [1] = 1, [2] = 1, [3] = 1, [4] = 40, [6] = 1, [7] = 1 },
    HUNTER = { [1] = 1, [2] = 1, [3] = 40 }, SHAMAN = { [1] = 1, [2] = 1, [3] = 40, [6] = 1, [9] = 1 },
    ROGUE = { [1] = 1, [2] = 1 }, DRUID = { [1] = 1, [2] = 1, [8] = 1 },
    PRIEST = { [1] = 1 }, MAGE = { [1] = 1 }, WARLOCK = { [1] = 1 },
}
local WEAPONS = { -- sous-classe d'arme (2)
    WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 }, PALADIN = { 0, 1, 4, 5, 6, 7, 8 },
    HUNTER = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 }, ROGUE = { 2, 3, 4, 7, 13, 15, 16, 18 },
    PRIEST = { 4, 10, 15, 19 }, SHAMAN = { 0, 1, 4, 5, 10, 13, 15 }, MAGE = { 7, 10, 15, 19 },
    WARLOCK = { 7, 10, 15, 19 }, DRUID = { 4, 5, 10, 13, 15 },
}
local DUAL_WIELD = { WARRIOR = 20, ROGUE = 10, HUNTER = 20 }
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
    -- bijoux : seulement leurs statistiques et effets « Équipé : » (les effets « Utiliser » ne sont pas chiffrés)
    INVTYPE_TRINKET = { 13, 14 },
}

local function playerClass() return select(2, UnitClass("player")) end

-- Poids effectifs : sur Forever, le druide en forme de félin ou d'ours frappe avec les dégâts de son arme
-- (annonce de Blizzard sur le druide de Forever ; simulateur : 1 DPS d'arme = 14 PA). En Classic, l'arme ne
-- compte pas en forme. Les lanceurs de sorts tapent aussi avec leur arme à bas niveau : petit poids de départage.
local CASTERS = { caster_dps = true, shadow = true, warlock = true, healer = true,
    mage_solo = true, mage_farm = true, mage_feu = true, mage_pvp = true }
local effective = {}
-- profil de transition « avant>après@t » : poids mêlés, t = 0 (avant) à 1 (après)
local function blend(profile)
    local a, b, t = profile:match("^([%w_]+)>([%w_]+)@([%d%.]+)$")
    if not a then return nil end
    t = math.max(0, math.min(1, tonumber(t) or 0))
    local wa, wb, out = W[a] or {}, W[b] or {}, {}
    for k, v in pairs(wa) do out[k] = (1 - t) * v end
    for k, v in pairs(wb) do out[k] = (out[k] or 0) + t * v end
    return out, b
end
local function weights(profile)
    local key = profile .. (PK.flavor and ":f" or ":c")
    if effective[key] then return effective[key] end
    local base, cible = blend(profile)
    if base then profile = cible else base = W[profile] or {} end
    local w = {}
    for k, v in pairs(base) do w[k] = v end
    if profile == "feral" and PK.flavor then w.DPS = 14 * (base.AP or 0.9) end
    if CASTERS[profile] and not w.DPS then w.DPS = 0.1 end
    effective[key] = w
    return w
end
PK.GearWeightsFor = weights
local function level() return UnitLevel and UnitLevel("player") or 1 end

-- Profil d'un modèle de talents à un niveau donné. Un modèle peut changer de poids en route (`gear`, `gearAvant`,
-- `gearBascule` dans TalentData) : le Shockadin joue en Vindicte tant qu'il n'a pas Horion sacré. Le niveau de bascule
-- est celui où le modèle place ce talent (le n-ième point au niveau 9 + n) ; les trois niveaux d'avant mêlent les deux
-- jeux de poids, pour qu'une récompense prise à 28 ou 29 serve encore après 30.
local TRANSITION = 3
function PK:GearBascule(build)
    if not (build and build.gearBascule and build.order) then return nil end
    for i, id in ipairs(build.order) do if id == build.gearBascule then return 9 + i end end
    return nil
end
function PK:ProfileOfBuild(build, lvl)
    if not (build and build.id) then return nil end
    local tree = build.id:match("^[a-z]+_([a-z]+)")
    local base = build.gear or (tree and PROFILE_BY_TREE[tree])
    if not base then return nil end
    local bascule = build.gearAvant and self:GearBascule(build)
    if not bascule then return base end
    lvl = lvl or level()
    if lvl >= bascule then return base, bascule, "apres" end
    if lvl > bascule - TRANSITION then
        local t = (lvl - (bascule - TRANSITION)) / TRANSITION
        return string.format("%s>%s@%.2f", build.gearAvant, base, t), bascule, "transition"
    end
    return build.gearAvant, bascule, "avant"
end

function PK:GearProfile(atLevel)
    local build = self.GetTalentBuild and self:GetTalentBuild()
    local prof = self:ProfileOfBuild(build, atLevel)
    if prof then return prof, build end
    local cls = playerClass()
    -- sinon : arbre où il y a le plus de points
    if GetTalentTabInfo and TREE_PROFILE[cls] then
        local best, bestN = nil, 0
        for t = 1, 3 do
            local _, _, spent = GetTalentTabInfo(t)
            spent = tonumber(spent) or 0
            if spent > bestN then best, bestN = t, spent end
        end
        if best then return TREE_PROFILE[cls][best] end
    end
    return CLASS_DEFAULT[cls] or "melee_str"
end

function PK:GearProfileName(atLevel)
    local p, build = self:GearProfile(atLevel)
    if build and build.name then
        local _, bascule, phase = self:ProfileOfBuild(build, atLevel)
        local avant = build.gearAvant and L(PROFILE_NAME[build.gearAvant] or build.gearAvant)
        if phase == "avant" then return LF("%s, en %s jusqu'au niveau %d", L(build.name), avant, bascule) end
        if phase == "transition" then return LF("%s, passage de %s au niveau %d", L(build.name), avant, bascule) end
        return L(build.name)
    end
    return L(PROFILE_NAME[p] or p)
end

-- Priorité des statistiques du profil, pour l'affichage
local STAT_LABEL = { STR = "Force", AGI = "Agilité", STA = "Endurance", INT = "Intelligence", SPI = "Esprit",
    SP = "Puissance des sorts", HEAL = "Soins", AP = "Puissance d'attaque", DEF = "Défense", ARMOR = "Armure",
    DPS = "DPS de l'arme", RDPS = "DPS à distance", HIT = "Toucher", CRIT = "Critique", DODGE = "Esquive",
    SPELLHIT = "Toucher des sorts", SPELLCRIT = "Critique des sorts", MP5 = "Mana toutes les 5 s", HP5 = "Vie toutes les 5 s",
    PARRY = "Parade", BLOCK = "Blocage", RAP = "Puissance d'attaque à distance" }
-- (pour le catalogue de traduction : libellés affichés par L(STAT_LABEL[...]))
local _ = function() return L("DPS de l'arme"), L("DPS à distance"), L("Toucher"), L("Critique"), L("Esquive"),
    L("Toucher des sorts"), L("Critique des sorts"), L("Mana toutes les 5 s"), L("Vie toutes les 5 s"), L("Parade"),
    L("Blocage"), L("Puissance d'attaque à distance"), L("Force"), L("Endurance"), L("Intelligence"), L("Esprit"),
    L("Puissance des sorts"), L("Soins"), L("Puissance d'attaque"), L("Défense"), L("Armure") end
function PK:StatPriorityText(build)
    local prof = (build and self:ProfileOfBuild(build)) or self:GearProfile()
    local w = weights(prof)
    local list = {}
    local PRIMARY = { STR = 1, AGI = 1, STA = 1, INT = 1, SPI = 1, SP = 1, HEAL = 1, AP = 1, DEF = 1 }
    -- sur Forever, un point de puissance des sorts vaut dégâts et soins : on l'affiche en un seul poids
    local merge = PK.flavor and w.SP and w.HEAL
    for k, v in pairs(w) do
        if PRIMARY[k] and not (merge and k == "HEAL") then
            list[#list + 1] = { k, (merge and k == "SP") and (w.SP + w.HEAL) or v }
        end
    end
    table.sort(list, function(a, b) return a[2] > b[2] end)
    local out = {}
    for i = 1, math.min(4, #list) do out[i] = L(STAT_LABEL[list[i][1]]) end
    return table.concat(out, " > ")
end

---------------------------------------------------------------------------
-- Score d'un objet
---------------------------------------------------------------------------
local function itemInfo(link)
    if not link or not GetItemInfo then return nil end
    local name, _, quality, ilvl, reqLevel, _, _, _, equipLoc, _, sellPrice, classID, subclassID = GetItemInfo(link)
    if not name then return nil end
    return { name = name, quality = quality, ilvl = ilvl, req = reqLevel or 0, loc = equipLoc, sell = sellPrice or 0,
             classID = classID, sub = subclassID }
end

-- Lecture de l'infobulle d'un objet : texte rouge (compétence d'arme non apprise, race, classe…) et DPS d'arme
-- quand le jeu ne le donne pas dans GetItemStats
local scanTip, scanCache = nil, {}
local function tipScan(link)
    if not link or not CreateFrame then return {} end
    local c = scanCache[link]
    if c then return c end
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "TaverneRoutesGearTip", UIParent, "GameTooltipTemplate")
    end
    c = {}
    if scanTip.SetOwner and scanTip.SetHyperlink and scanTip.NumLines then
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
        if scanTip.ClearLines then scanTip:ClearLines() end
        if pcall(scanTip.SetHyperlink, scanTip, link) then
            local nl = scanTip:NumLines()
            for i = 1, (type(nl) == "number" and nl or 0) do
                for _, side in ipairs({ "Left", "Right" }) do
                    local fs = _G["TaverneRoutesGearTipText" .. side .. i]
                    local txt = fs and fs.GetText and fs:GetText()
                    if type(txt) == "string" and txt ~= "" then
                        if fs.GetTextColor then
                            local r, g, b = fs:GetTextColor()
                            if type(r) == "number" and r > 0.95 and g < 0.2 and b < 0.2 then c.red = true end
                        end
                        local d = side == "Left" and txt:match("^%(([%d]+[%.,]?%d*)")
                        if d and not c.dps then c.dps = tonumber((d:gsub(",", "."))) end
                        -- effets « Utiliser : » et « Chances quand vous touchez : » : non chiffrés par le calcul
                        for _, g in ipairs({ ITEM_SPELL_TRIGGER_ONUSE, ITEM_SPELL_TRIGGER_ONPROC }) do
                            if side == "Left" and type(g) == "string" and g ~= "" and txt:sub(1, #g) == g then c.effect = true end
                        end
                    end
                end
            end
        end
        c.read = true
    end
    if c.read then scanCache[link] = c end
    return c
end
function PK:ItemTooltipScan(link) return tipScan(link) end

-- L'objet est-il portable par ta classe (maintenant, ou plus tard pour la plaque / les mailles) ?
function PK:CanWear(info, atLevel, link)
    if not info or not SLOTS[info.loc] then return false end
    -- objet réel : le jeu l'affiche en rouge si tu ne peux pas le porter maintenant (compétence, race…)
    if link and not atLevel and tipScan(link).red then return false end
    local cls = playerClass()
    local lvl = atLevel or level()
    if info.classID == 4 then -- armure
        if info.loc == "INVTYPE_CLOAK" or info.loc == "INVTYPE_NECK" or info.loc == "INVTYPE_FINGER" or info.loc == "INVTYPE_HOLDABLE" or info.loc == "INVTYPE_TRINKET" then
            return true
        end
        local min = (ARMOR[cls] or {})[info.sub]
        if info.sub == 0 then return true end -- divers
        return min ~= nil and lvl >= min
    elseif info.classID == 2 then -- arme
        for _, s in ipairs(WEAPONS[cls] or {}) do if s == info.sub then return true end end
        return false
    end
    return false
end

function PK:ItemScore(link, profile, parts)
    if not link then return 0 end
    profile = profile or self:GearProfile()
    local w = weights(profile)
    local function add(stat, v)
        if parts then parts[stat] = (parts[stat] or 0) + v end
    end
    local stats = GetItemStats and GetItemStats(link) or {}
    local info = itemInfo(link)
    local ranged = info and (info.loc == "INVTYPE_RANGED" or info.loc == "INVTYPE_RANGEDRIGHT" or info.loc == "INVTYPE_THROWN")
    local score, hasDPS = 0, false
    for key, value in pairs(stats) do
        local conv = PK.flavor and FOREVER_KEYS[key]
        if conv then
            -- Forever : scores de toucher et de critique (10 = 1 % de toucher, 14 = 1 % de critique),
            -- puissance des sorts = dégâts et soins, puissance d'attaque aussi à distance
            local share = schoolShare(profile, key)
            for _, c in ipairs(conv) do
                if w[c[1]] and share > 0 then
                    score = score + w[c[1]] * (tonumber(value) or 0) * c[2] * share
                    add(c[1], (tonumber(value) or 0) * c[2] * share)
                end
            end
        else
            local stat = STAT_KEYS[key]
            if stat == "DPS" then hasDPS = true; if ranged then stat = "RDPS" end end
            if stat and w[stat] then score = score + w[stat] * (tonumber(value) or 0); add(stat, tonumber(value) or 0) end
        end
    end
    -- arme sans DPS dans les statistiques : on le lit dans l'infobulle
    if not hasDPS and info and info.classID == 2 then
        local d = tipScan(link).dps
        local stat = ranged and "RDPS" or "DPS"
        if d and w[stat] then score = score + w[stat] * d; add(stat, d) end
    end
    return score
end

-- Score à partir de statistiques déjà connues (données des meilleurs objets) : { STR = 5, DPS = 12.3, … }
function PK:ScoreStats(st, profile, ranged)
    local w = weights(profile or self:GearProfile())
    local score = 0
    for stat, value in pairs(st or {}) do
        if stat == "DPS" and ranged then stat = "RDPS" end
        if w[stat] then score = score + w[stat] * value end
    end
    return score
end

local function equipped(slot) return GetInventoryItemLink and GetInventoryItemLink("player", slot) end

-- Gain d'un objet par rapport à ce que tu portes : renvoie gain (score), pourcentage, emplacement, ou nil s'il n'est pas meilleur
function PK:GearUpgrade(link)
    self.lastGearWhy = nil
    local info = itemInfo(link)
    if (info and (info.req or 0) > level()) and self:CanWear(info) then return nil, "level", info.req end
    if not info or not self:CanWear(info, nil, link) then return nil end
    local cls = playerClass()
    local profile = self:GearProfile()
    local newParts, oldParts = {}, {}
    local new = self:ItemScore(link, profile, newParts)
    if new <= 0 then return nil end
    local slots = SLOTS[info.loc]
    for _, s in ipairs(slots) do if equipped(s) == link then return nil end end -- déjà porté
    local old, slot
    local oldLinks = {}
    if info.loc == "INVTYPE_2HWEAPON" then
        old = self:ItemScore(equipped(16), profile, oldParts) + self:ItemScore(equipped(17), profile, oldParts)
        oldLinks = { equipped(16), equipped(17) }
        slot = 16
    else
        for _, s in ipairs(slots) do
            if s == 17 and info.loc == "INVTYPE_WEAPON" and not (DUAL_WIELD[cls] and level() >= DUAL_WIELD[cls]) then
                -- pas d'ambidextrie : arme à une main seulement en main droite
            else
                local o = self:ItemScore(equipped(s), profile)
                if not old or o < old then old, slot = o, s end
            end
        end
        -- arme à une main contre arme à deux mains portée : on compare à l'arme à deux mains
        local mh = equipped(16)
        local mhInfo = itemInfo(mh)
        if slot == 16 and mhInfo and mhInfo.loc == "INVTYPE_2HWEAPON" then old = self:ItemScore(mh, profile); slot = 16 end
        if slot == 17 and mhInfo and mhInfo.loc == "INVTYPE_2HWEAPON" then return nil end
        if slot then oldLinks = { equipped(slot) }; self:ItemScore(equipped(slot), profile, oldParts) end
    end
    if not old then return nil end
    -- marge : le calcul est une estimation ; un objet à effet non chiffré (Utiliser, chance au toucher) des deux
    -- côtés demande un écart plus net
    local effect = tipScan(link).effect
    for _, l in ipairs(oldLinks) do if l and tipScan(l).effect then effect = true end end
    local margin = effect and 1.10 or 1.04
    local wornAny = false
    for _, l in ipairs(oldLinks) do if l then wornAny = true end end
    if not (old <= 0 and not wornAny) and (new < old * margin or new - old < 2) then return nil end
    self.lastGearWhy = { parts = newParts, old = oldParts, effect = effect, profile = profile }
    -- objet porté presque sans statistiques (blanc de départ, 17 d'armure…) : un pourcentage n'aurait pas de sens
    -- (+2782 %), on dit simplement « nettement meilleur »
    local pct, kind
    local worn = false
    for _, s in ipairs(slots) do if equipped(s) then worn = true end end
    if info.loc == "INVTYPE_2HWEAPON" and (equipped(16) or equipped(17)) then worn = true end
    if old <= 0 and not worn then kind = "empty"
    elseif old <= 0 then kind = "big"
    elseif old < new * 0.25 then kind = "big"
    else pct = math.floor((new - old) / old * 100 + 0.5) end
    return new - old, pct, slot, kind
end

-- Les deux ou trois écarts qui comptent le plus, pour que le conseil se vérifie d'un coup d'œil :
-- « +9,5 DPS de l'arme, +4 Agilité, -3 Endurance »
function PK:GearWhy(why)
    why = why or self.lastGearWhy
    if not why then return nil end
    local w = weights(why.profile)
    local diff = {}
    local seenK = {}
    for k in pairs(why.parts) do seenK[k] = true end
    for k in pairs(why.old) do seenK[k] = true end
    for k in pairs(seenK) do
        local d = (why.parts[k] or 0) - (why.old[k] or 0)
        if math.abs(d) > 0.05 and w[k] then diff[#diff + 1] = { k = k, d = d, v = d * w[k] } end
    end
    table.sort(diff, function(a, b) return math.abs(a.v) > math.abs(b.v) end)
    local PCT = { HIT = true, CRIT = true, DODGE = true, PARRY = true, BLOCK = true, SPELLHIT = true, SPELLCRIT = true }
    local out = {}
    for i = 1, math.min(3, #diff) do
        local e = diff[i]
        local num
        if PCT[e.k] then num = string.format("%+.1f %%", e.d)
        elseif e.k == "DPS" or e.k == "RDPS" then num = string.format("%+.1f", e.d)
        else num = string.format("%+d", e.d >= 0 and math.floor(e.d + 0.5) or -math.floor(-e.d + 0.5)) end
        out[#out + 1] = num .. " " .. L(STAT_LABEL[e.k] or e.k)
    end
    local txt = table.concat(out, ", ")
    if why.effect then txt = txt .. (txt ~= "" and " · " or "") .. L("effet spécial non chiffré : à vérifier") end
    return txt ~= "" and txt or nil
end

---------------------------------------------------------------------------
-- 1. Récompenses de quête
---------------------------------------------------------------------------
local function rewardButton(i)
    return _G["QuestInfoRewardsFrameQuestInfoItem" .. i] or _G["QuestInfoItem" .. i]
end

local glow
local function highlight(i)
    local b = rewardButton(i)
    if not b then return end
    if not glow then
        glow = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        glow:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
        glow:SetBackdropBorderColor(1, 0.82, 0.2, 1)
        glow:SetFrameStrata("DIALOG")
    end
    glow:ClearAllPoints()
    glow:SetPoint("TOPLEFT", b, "TOPLEFT", -2, 2)
    glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2)
    glow:Show()
end

-- Choisit la récompense : la meilleure amélioration, sinon la plus chère à revendre. Renvoie l'index et la raison.
function PK:BestQuestReward(n)
    n = n or (GetNumQuestChoices and GetNumQuestChoices() or 0)
    local best, bestGain, bestPct, sell, sellPrice, missing, bestKind = nil, 0, nil, nil, -1, false, nil
    for i = 1, n do
        local link = GetQuestItemLink and GetQuestItemLink("choice", i)
        local info = itemInfo(link)
        if not info then missing = true
        else
            local gain, pct, _, kind = self:GearUpgrade(link)
            if gain and gain > bestGain then best, bestGain, bestPct, bestKind, self.bestRewardWhy = i, gain, pct, kind, self.lastGearWhy end
            if info.sell > sellPrice then sell, sellPrice = i, info.sell end
        end
    end
    if best then return best, "upgrade", bestPct, missing, bestKind end
    return sell, "sell", sellPrice, missing
end

function PK:ChooseQuestReward(n, tries, suggestOnly)
    local idx, why, val, missing, kind = self:BestQuestReward(n)
    if missing and (tries or 0) < 4 and C_Timer then -- objets pas encore en cache
        C_Timer.After(0.3, function() PK:ChooseQuestReward(n, (tries or 0) + 1, suggestOnly) end)
        return
    end
    if not idx then PK:Print(LF("Choisis ta récompense (%d options).", n)); return end
    local link = GetQuestItemLink("choice", idx)
    local enabled = self.db.gear and self.db.gear.enabled and not suggestOnly
    if why == "upgrade" then
        local msg = val and LF("Meilleure récompense : %s (+%d %% pour %s)", link or "?", val, self:GearProfileName())
            or (kind == "big" and LF("Meilleure récompense : %s (nettement meilleur que ton objet actuel)", link or "?"))
            or LF("Meilleure récompense : %s (emplacement vide)", link or "?")
        local why = self:GearWhy(self.bestRewardWhy)
        if why then msg = msg .. " — " .. why end
        if enabled and self.db.gear.autoReward then
            PK:Print(msg); GetQuestReward(idx)
        else
            PK:Print(msg); highlight(idx)
        end
    else
        local msg = LF("Aucune amélioration : %s se revend le plus cher.", link or "?")
        if enabled and self.db.gear.autoReward then PK:Print(msg); GetQuestReward(idx)
        else PK:Print(msg); highlight(idx) end
    end
end

PK:On("QUEST_FINISHED", function() if glow then glow:Hide() end end)

---------------------------------------------------------------------------
-- 2. Fenêtre « Équiper ? » quand un objet du sac est meilleur
---------------------------------------------------------------------------
local popup
local seen = {}
local queue = {}

local function equipLink(link)
    if InCombatLockdown and InCombatLockdown() then
        PK:Print(L("En combat : l'objet sera proposé à nouveau après le combat."))
        return false
    end
    if EquipItemByName then EquipItemByName(link) end
    return true
end

-- Manette / raccourcis : répondre à la fenêtre « Équiper ? » sans la souris
function PK:GearPopupAnswer(equip)
    if not (popup and popup:IsShown()) then return false end
    local b = equip and popup.equip or popup.skip
    local f = b and b:GetScript("OnClick")
    if f then f(b) end
    return true
end

local function showNext()
    if not popup then
        local S, C = PK.S, PK.S.C
        popup = S.Panel("TaverneRoutesGearPopup", UIParent, 300, 96)
        popup:SetFrameStrata("FULLSCREEN_DIALOG")
        popup:SetPoint("TOP", UIParent, "TOP", 0, -200)
        S.Draggable(popup)
        local stripe = S.Rect(popup, C.success, "ARTWORK")
        stripe:SetPoint("TOPLEFT", 1, -1); stripe:SetPoint("BOTTOMLEFT", 1, 1); stripe:SetWidth(3)
        popup.icon = popup:CreateTexture(nil, "ARTWORK")
        popup.icon:SetSize(36, 36)
        popup.icon:SetPoint("TOPLEFT", 14, -12)
        popup.title = S.Text(popup, "small", C.success)
        popup.title:SetPoint("TOPLEFT", popup.icon, "TOPRIGHT", 10, 0)
        popup.title:SetWidth(230)
        popup.name = S.Text(popup, "body", C.text)
        popup.name:SetPoint("TOPLEFT", popup.title, "BOTTOMLEFT", 0, -3)
        popup.name:SetWidth(230)
        popup.name:SetWordWrap(false)
        popup.why = S.Text(popup, "tiny", C.muted)
        popup.why:SetPoint("TOPLEFT", popup.name, "BOTTOMLEFT", 0, -3)
        popup.why:SetWidth(230)
        popup.equip = S.Button(popup, L("Équiper"), 110, function()
            local item = popup.item
            if item and equipLink(item.link) then table.remove(queue, 1) end
            popup:Hide(); showNext()
        end, true)
        popup.equip:SetPoint("BOTTOMLEFT", 14, 12)
        popup.skip = S.Button(popup, L("Ignorer"), 90, function()
            table.remove(queue, 1); popup:Hide(); showNext()
        end)
        popup.skip:SetPoint("LEFT", popup.equip, "RIGHT", 6, 0)
        popup:SetScript("OnEnter", function(self)
            if self.item and GameTooltip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.item.link); GameTooltip:Show()
            end
        end)
        popup:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    end
    local item = queue[1]
    if not item then popup:Hide(); return end
    popup.item = item
    popup.icon:SetTexture(GetItemIcon and GetItemIcon(item.link) or "Interface\\Icons\\INV_Misc_QuestionMark")
    popup.title:SetText(item.pct and LF("Meilleur que ton équipement : +%d %%", item.pct)
        or (item.kind == "big" and L("Nettement meilleur que ton objet actuel")) or L("Emplacement vide : à équiper"))
    popup.name:SetText(item.link)
    popup.why:SetText(item.why or "")
    popup:SetHeight(item.why and 110 or 96)
    popup:Show()
end
PK.ShowGearPopup = showNext

local function bagSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end
local function bagLink(bag, slot)
    if C_Container and C_Container.GetContainerItemLink then return C_Container.GetContainerItemLink(bag, slot) end
    return GetContainerItemLink and GetContainerItemLink(bag, slot)
end

function PK:ScanBagsForUpgrades()
    if not (self.db.gear and self.db.gear.enabled and self.db.gear.popup) then return end
    local added = false
    for bag = 0, 4 do
        for slot = 1, bagSlots(bag) do
            local link = bagLink(bag, slot)
            if link and not seen[link] then
                local info = itemInfo(link)
                if info then
                    seen[link] = true
                    local gain, pct, _, kind = self:GearUpgrade(link)
                    if gain then
                        local dup = false
                        for _, q in ipairs(queue) do if q.link == link then dup = true end end
                        if not dup then queue[#queue + 1] = { link = link, pct = pct, kind = kind, why = self:GearWhy() }; added = true end
                    end
                end
            end
        end
    end
    if added and not (popup and popup:IsShown()) and not (InCombatLockdown and InCombatLockdown()) then showNext() end
end

local pending = false
local function scanSoon()
    if pending then return end
    pending = true
    local run = function() pending = false; PK:ScanBagsForUpgrades() end
    if C_Timer and C_Timer.After then C_Timer.After(0.5, run) else run() end
end
PK:On("BAG_UPDATE_DELAYED", scanSoon)
PK:On("PLAYER_REGEN_ENABLED", function() if queue[1] and not (popup and popup:IsShown()) then showNext() end end)
-- après un changement d'équipement ou de niveau, les comparaisons changent : on réexamine tout
local function reset() seen = {}; queue = {}; if popup then popup:Hide() end; scanSoon() end
PK:On("PLAYER_EQUIPMENT_CHANGED", reset)
PK:On("PLAYER_LEVEL_UP", reset)
-- changement de modèle de talents : nouveaux poids, on refait les propositions (sacs, infobulles, récompenses)
function PK:GearReset() reset() end

---------------------------------------------------------------------------
-- 3. Infobulle des objets
---------------------------------------------------------------------------
local function onTooltip(tt)
    if not (PK.db and PK.db.gear and PK.db.gear.enabled and PK.db.gear.tooltip) then return end
    local _, link = tt:GetItem()
    if not link then return end
    local info = itemInfo(link)
    if not info or not SLOTS[info.loc] or not PK:CanWear(info) then return end
    local gain, pct, extra, kind = PK:GearUpgrade(link)
    if not gain and pct ~= "level" then return end
    local prof = PK:GearProfileName()
    if gain then
        if pct then tt:AddLine(LF("|cffe0a23bTaverneRoutes|r : |cff40ff40+%d %%|r pour %s", pct, prof))
        elseif kind == "big" then tt:AddLine(LF("|cffe0a23bTaverneRoutes|r : |cff40ff40nettement meilleur|r que ton objet actuel (%s)", prof))
        else tt:AddLine(LF("|cffe0a23bTaverneRoutes|r : |cff40ff40emplacement vide|r (%s)", prof)) end
        local why = PK:GearWhy()
        if why then tt:AddLine("   " .. why, 0.75, 0.75, 0.75, true) end
    elseif pct == "level" then
        tt:AddLine(LF("|cffe0a23bTaverneRoutes|r : amélioration à vérifier au niveau %d", extra or 0))
    end
    tt:Show()
end

PK:OnInit(function()
    PK.db.gear = PK.db.gear or {}
    local g = PK.db.gear
    if g.enabled == nil then g.enabled = true end
    -- le choix d'une récompense parmi plusieurs reste au joueur (il est seulement mis en évidence)
    if not g.rewardManualV2 then g.autoReward = false; g.rewardManualV2 = true end
    if g.autoReward == nil then g.autoReward = false end
    if g.popup == nil then g.popup = true end
    if g.tooltip == nil then g.tooltip = true end
    PK:HookItemTooltip(onTooltip)
    scanSoon()
end)

function PK:GearCommand(arg)
    arg = (arg or ""):lower()
    local g = self.db.gear
    if arg == "recompense" or arg == "récompense" or arg == "reward" then
        g.autoReward = not g.autoReward
        self:Print(g.autoReward and L("Choix automatique de la récompense : activé") or L("Choix automatique de la récompense : désactivé"))
    elseif arg == "scan" then
        seen = {}; self:ScanBagsForUpgrades()
    else
        g.enabled = not g.enabled
        self:Print(g.enabled and LF("Comparaison d'équipement : activée (%s : %s)", self:GearProfileName(), self:StatPriorityText())
            or L("Comparaison d'équipement : désactivée"))
    end
    if self.UpdateOptions then self:UpdateOptions() end
end

PK.GearWeights = W
function PK:CanDualWield(lvl) local c = playerClass(); return DUAL_WIELD[c] ~= nil and (lvl or level()) >= DUAL_WIELD[c] end
