-- TaverneRoutes - Améliorations d'objets conseillées (enchantements, nécessaires d'armure, lunettes, arcanums…)
-- selon le modèle de talents (poids de Gear.lua). Données : EnchantData.lua (Classic Era) / EnchantData_Forever.lua.
local _, PK = ...
local L, LF = PK.L, PK.LF

-- emplacement d'objet -> emplacements d'amélioration (EnchantData : HEAD, NECK, …, W1 = toute arme de mêlée,
-- W2 = arme à deux mains seulement, SHIELD, RANGED = arc, fusil ou arbalète)
local LOC = {
    INVTYPE_HEAD = { "HEAD" }, INVTYPE_NECK = { "NECK" }, INVTYPE_SHOULDER = { "SHOULDER" }, INVTYPE_CLOAK = { "BACK" },
    INVTYPE_CHEST = { "CHEST" }, INVTYPE_ROBE = { "CHEST" }, INVTYPE_WRIST = { "WRIST" }, INVTYPE_HAND = { "HANDS" },
    INVTYPE_WAIST = { "WAIST" }, INVTYPE_LEGS = { "LEGS" }, INVTYPE_FEET = { "FEET" }, INVTYPE_FINGER = { "FINGER" },
    INVTYPE_WEAPON = { "W1" }, INVTYPE_WEAPONMAINHAND = { "W1" }, INVTYPE_WEAPONOFFHAND = { "W1" },
    INVTYPE_2HWEAPON = { "W1", "W2" }, INVTYPE_SHIELD = { "SHIELD" },
    INVTYPE_RANGED = { "RANGED" }, INVTYPE_RANGEDRIGHT = { "RANGED" },
}
local RANGED_SUB = { [2] = true, [3] = true, [18] = true } -- arc, fusil, arbalète (pas les baguettes ni les armes de jet)

local SRC = {
    ench = "Enchanteur", lw = "Travail du cuir", eng = "Ingénierie", bs = "Forge", tail = "Couture", alch = "Alchimie",
}
local STAT_NAME = {
    STR = "Force", AGI = "Agilité", STA = "Endurance", INT = "Intelligence", SPI = "Esprit", ARMOR = "Armure",
    AP = "Puissance d'attaque", RAP = "Puissance d'attaque à distance", SP = "Puissance des sorts", HEAL = "Soins",
    MP5 = "Mana toutes les 5 s", DEF = "Défense", HIT = "% Toucher", SPELLHIT = "% Toucher des sorts",
    CRIT = "% Critique", SPELLCRIT = "% Critique des sorts", DPS = "dégâts par seconde",
}
local ORDER = { "STR", "AGI", "STA", "INT", "SPI", "AP", "RAP", "SP", "HEAL", "MP5", "HIT", "SPELLHIT", "CRIT", "SPELLCRIT", "DEF", "ARMOR", "DPS" }

function PK:EnchantStatText(st)
    local parts = {}
    for _, k in ipairs(ORDER) do
        local v = st[k]
        if v and not (k == "RAP" and st.AP) and not (k == "HEAL" and st.SP == v) and not (k == "SPELLHIT" and st.HIT == v)
                and not (k == "SPELLCRIT" and st.CRIT == v) then
            local n = (v == math.floor(v)) and tostring(v) or string.format("%.1f", v)
            parts[#parts + 1] = "+" .. n .. " " .. L(STAT_NAME[k] or k)
        end
    end
    if st.SP and st.HEAL == st.SP then parts[#parts + 1] = L("(dégâts et soins)") end
    return table.concat(parts, ", ")
end

function PK:EnchantSourceText(e)
    local kind, rank, item = e[4], e[5], e[6]
    if kind == "item" then
        return LF("Objet à appliquer (niveau %d)", rank)
    end
    local base = L(SRC[kind] or kind)
    if item and item ~= 0 then return LF("%s : objet fabriqué (compétence %d)", base, rank) end
    return LF("%s (compétence %d)", base, rank)
end

-- Compétence de métier qu'on peut raisonnablement trouver à ce niveau (un artisan de ton niveau)
local function skillCap(level) return math.min(300, math.max(1, level * 5)) end

-- Meilleure amélioration pour un emplacement. loc : INVTYPE_*, sub : sous-classe (armes à distance), capped : limite
-- à ce qu'un artisan de ton niveau sait faire. Renvoie l'entrée et son score.
function PK:BestEnchant(loc, sub, level, profile, capped, ilvl)
    local slots = LOC[loc]
    if not slots or not self.enchants then return nil end
    if loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT" then
        if sub and not RANGED_SUB[sub] then return nil end
    end
    level = level or (UnitLevel and UnitLevel("player")) or 1
    profile = profile or self:GearProfile(level)
    local ranged = slots[1] == "RANGED"
    local want = {}
    for _, s in ipairs(slots) do want[s] = true end
    local best, bestScore
    for _, e in ipairs(self.enchants) do
        local ok = false
        for _, s in ipairs(e[2]) do if want[s] then ok = true break end end
        if ok then
            if e[4] == "item" then ok = level >= e[5]
            elseif capped then ok = e[5] <= skillCap(level) end
        end
        if ok and e[7] and e[7] > 0 and ilvl and ilvl < e[7] then ok = false end
        if ok then
            local sc = self:ScoreStats(e[3], profile, ranged)
            if sc > 0 and (not bestScore or sc > bestScore or (sc == bestScore and e[5] < best[5])) then best, bestScore = e, sc end
        end
    end
    return best, bestScore
end

-- Conseil pour un emplacement : le meilleur à ton niveau, et le meilleur tout court s'il est différent
function PK:EnchantAdvice(loc, sub, level, profile, ilvl)
    local now = self:BestEnchant(loc, sub, level, profile, true, ilvl)
    local top = self:BestEnchant(loc, sub, level, profile, false, ilvl)
    if top == now then top = nil end
    return now, top
end

function PK:EnchantName(e) return e and L(e[8]) or "" end

-- Icône de la source : métier (enchantement, cuir, ingénierie…) ou l'objet à appliquer
local SRC_ICON = {
    ench = "Interface\\Icons\\Trade_Engraving", lw = "Interface\\Icons\\Trade_LeatherWorking",
    eng = "Interface\\Icons\\Trade_Engineering", bs = "Interface\\Icons\\Trade_BlackSmithing",
    tail = "Interface\\Icons\\Trade_Tailoring", alch = "Interface\\Icons\\Trade_Alchemy",
}
function PK:EnchantIcon(e)
    if not e then return nil end
    if e[4] == "item" and e[6] and e[6] ~= 0 and GetItemIcon then
        local ic = GetItemIcon(e[6]); if ic then return ic end
    end
    return SRC_ICON[e[4]] or SRC_ICON.ench
end

-- Ligne courte : « Ench. de bracelets (Force) : +5 Force »
function PK:EnchantLine(e)
    if not e then return nil end
    return LF("%s : %s", self:EnchantName(e), self:EnchantStatText(e[3]))
end

---------------------------------------------------------------------------
-- Infobulle : objet porté sans amélioration -> conseil
---------------------------------------------------------------------------
local function enchantID(link)
    local e = link and link:match("item:%d+:(%d*)")
    return tonumber(e or "") or 0
end

local function onTooltip(tt)
    if not (PK.db and PK.db.gear and PK.db.gear.enabled and PK.db.gear.tooltip) then return end
    local _, link = tt:GetItem()
    if not link or enchantID(link) ~= 0 then return end
    -- seulement pour un objet que tu portes
    local worn = false
    if GetInventoryItemLink then
        for s = 1, 18 do if GetInventoryItemLink("player", s) == link then worn = true break end end
    end
    if not worn then return end
    local _, _, _, ilvl, _, _, _, _, loc, _, _, _, sub = GetItemInfo(link)
    local e = PK:BestEnchant(loc, sub, nil, nil, true, ilvl)
    if not e then return end
    tt:AddLine(LF("|cffe0a23bTaverneRoutes|r : à améliorer avec %s", PK:EnchantLine(e)), 0.8, 0.8, 0.8, true)
    tt:Show()
end

PK.EnchantTooltip = onTooltip
PK:OnInit(function()
    PK:HookItemTooltip(onTooltip)
end)
