-- TaverneRoutes - Récompense de quête conseillée selon la classe et le rôle
local _, PK = ...
local L, LF = PK.L, PK.LF

-- itemClassID 4 = armure, 2 = arme ; sous-classes autorisées par classe
local ALLOWED = {
    PRIEST = { [4] = { [0] = true, [1] = true }, [2] = { [4] = true, [10] = true, [15] = true, [19] = true } },
    -- chasseur : tissu/cuir (mailles au 40), armes à distance et armes de corps à corps à deux mains
    HUNTER = { [4] = { [0] = true, [1] = true, [2] = true },
               [2] = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true,
                       [10] = true, [13] = true, [15] = true, [16] = true, [18] = true } },
    -- paladin : jusqu'aux mailles et boucliers, masses, épées, haches, armes d'hast
    PALADIN = { [4] = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true },
                [2] = { [0] = true, [1] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true } },
    -- voleur : tissu/cuir ; dagues, épées, masses à une main, poings, armes de jet, arcs, fusils, arbalètes
    ROGUE = { [4] = { [0] = true, [1] = true, [2] = true },
              [2] = { [2] = true, [3] = true, [4] = true, [7] = true, [13] = true, [15] = true, [16] = true, [18] = true } },
    -- mage et démoniste : tissu ; bâtons, épées à une main, dagues, baguettes
    MAGE = { [4] = { [0] = true, [1] = true }, [2] = { [7] = true, [10] = true, [15] = true, [19] = true } },
    WARLOCK = { [4] = { [0] = true, [1] = true }, [2] = { [7] = true, [10] = true, [15] = true, [19] = true } },
    -- druide : tissu/cuir ; bâtons, masses, dagues, armes de poing
    DRUID = { [4] = { [0] = true, [1] = true, [2] = true }, [2] = { [4] = true, [5] = true, [10] = true, [13] = true, [15] = true } },
    -- chaman : tissu/cuir/boucliers ; haches, masses, bâtons, dagues, armes de poing
    SHAMAN = { [4] = { [0] = true, [1] = true, [2] = true, [6] = true },
               [2] = { [0] = true, [1] = true, [4] = true, [5] = true, [10] = true, [13] = true, [15] = true } },
    WARRIOR = { [4] = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true },
                [2] = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true,
                        [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true } },
}

local WEIGHTS = {
    PRIEST = { ITEM_MOD_INTELLECT_SHORT = 1, ITEM_MOD_SPIRIT_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 0.7,
               RESISTANCE0_NAME = 0.01, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 1.5 },
    WARRIOR = { ITEM_MOD_STRENGTH_SHORT = 1, ITEM_MOD_AGILITY_SHORT = 0.7, ITEM_MOD_STAMINA_SHORT = 0.8,
                RESISTANCE0_NAME = 0.02, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3 },
    ROGUE = { ITEM_MOD_AGILITY_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 0.6, ITEM_MOD_STRENGTH_SHORT = 0.5,
              RESISTANCE0_NAME = 0.01, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3 },
    MAGE = { ITEM_MOD_INTELLECT_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 0.8, ITEM_MOD_SPIRIT_SHORT = 0.6,
             RESISTANCE0_NAME = 0.01, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 1.5 },
    WARLOCK = { ITEM_MOD_STAMINA_SHORT = 1, ITEM_MOD_INTELLECT_SHORT = 0.8, ITEM_MOD_SPIRIT_SHORT = 0.6,
                RESISTANCE0_NAME = 0.01, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 1.5 },
    DRUID = { ITEM_MOD_INTELLECT_SHORT = 0.8, ITEM_MOD_STRENGTH_SHORT = 0.8, ITEM_MOD_AGILITY_SHORT = 0.6,
              ITEM_MOD_STAMINA_SHORT = 0.8, ITEM_MOD_SPIRIT_SHORT = 0.5, RESISTANCE0_NAME = 0.02 },
    SHAMAN = { ITEM_MOD_STRENGTH_SHORT = 1, ITEM_MOD_INTELLECT_SHORT = 0.7, ITEM_MOD_STAMINA_SHORT = 0.8,
               ITEM_MOD_AGILITY_SHORT = 0.4, RESISTANCE0_NAME = 0.02, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 2.5 },
    HUNTER = { ITEM_MOD_AGILITY_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 0.6, ITEM_MOD_INTELLECT_SHORT = 0.3,
               ITEM_MOD_STRENGTH_SHORT = 0.1, RESISTANCE0_NAME = 0.01, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 2 },
    PALADIN = { ITEM_MOD_STRENGTH_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 0.8, ITEM_MOD_INTELLECT_SHORT = 0.4,
                ITEM_MOD_SPIRIT_SHORT = 0.2, ITEM_MOD_AGILITY_SHORT = 0.3, RESISTANCE0_NAME = 0.02,
                ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3 },
}

-- Poids par rôle (remplacent ceux de la classe quand le rôle choisi le demande)
local ROLE_WEIGHTS = {
    WARRIOR_TANK = { ITEM_MOD_STAMINA_SHORT = 1, ITEM_MOD_STRENGTH_SHORT = 0.6, ITEM_MOD_AGILITY_SHORT = 0.6,
                     RESISTANCE0_NAME = 0.05, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 1, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 1.5 },
    PALADIN_TANK = { ITEM_MOD_STAMINA_SHORT = 1, ITEM_MOD_STRENGTH_SHORT = 0.6, ITEM_MOD_INTELLECT_SHORT = 0.4,
                     RESISTANCE0_NAME = 0.05, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 1.5 },
    PALADIN_HEAL = { ITEM_MOD_INTELLECT_SHORT = 1, ITEM_MOD_SPIRIT_SHORT = 0.5, ITEM_MOD_STAMINA_SHORT = 0.6,
                     RESISTANCE0_NAME = 0.01, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 0.5 },
    DRUID_TANK = { ITEM_MOD_STAMINA_SHORT = 1, ITEM_MOD_AGILITY_SHORT = 0.8, ITEM_MOD_STRENGTH_SHORT = 0.6,
                   RESISTANCE0_NAME = 0.05 },
    DRUID_HEAL = { ITEM_MOD_INTELLECT_SHORT = 1, ITEM_MOD_SPIRIT_SHORT = 0.8, ITEM_MOD_STAMINA_SHORT = 0.5, RESISTANCE0_NAME = 0.01 },
    SHAMAN_HEAL = { ITEM_MOD_INTELLECT_SHORT = 1, ITEM_MOD_SPIRIT_SHORT = 0.6, ITEM_MOD_STAMINA_SHORT = 0.6, RESISTANCE0_NAME = 0.01 },
    PRIEST_DPS = { ITEM_MOD_INTELLECT_SHORT = 0.9, ITEM_MOD_SPIRIT_SHORT = 1, ITEM_MOD_STAMINA_SHORT = 0.8,
                   RESISTANCE0_NAME = 0.01, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 1.5 },
}

local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_2HWEAPON = { 16 }, INVTYPE_SHIELD = { 17 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}

local function classToken() return select(2, UnitClass("player")) end

function PK:ScoreItem(link)
    if not link then return nil end
    local name, _, _, ilvl, _, _, _, _, equipLoc, _, sellPrice, classID, subClassID = GetItemInfo(link)
    if not name then return nil, "cache" end
    local cls = classToken()
    local allowed = ALLOWED[cls]
    if not allowed or not SLOTS[equipLoc] then return nil, "inutile", sellPrice or 0 end
    if not (allowed[classID] and allowed[classID][subClassID]) then return nil, "inutilisable", sellPrice or 0 end
    local stats = GetItemStats and GetItemStats(link) or {}
    local score = (ilvl or 0) * 0.1
    local role = PK.GetMyRole and PK:GetMyRole() or "DPS"
    local weights = ROLE_WEIGHTS[cls .. "_" .. role] or WEIGHTS[cls]
    for stat, w in pairs(weights) do score = score + (stats[stat] or 0) * w end
    -- en leveling, les DPS au corps à corps préfèrent une arme à deux mains ; un tank garde arme + bouclier
    if role ~= "TANK" and role ~= "HEAL" and (cls == "WARRIOR" or cls == "PALADIN" or cls == "SHAMAN")
        and equipLoc == "INVTYPE_2HWEAPON" then score = score + 3 end
    if role == "TANK" and equipLoc == "INVTYPE_SHIELD" then score = score + 3 end
    -- mages, démonistes et prêtres : la baguette compte beaucoup en leveling
    if (cls == "MAGE" or cls == "WARLOCK" or cls == "PRIEST") and subClassID == 19 then score = score + 2 end
    -- le chasseur vit de son arme à distance
    if cls == "HUNTER" and (equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT") then score = score + 3 end
    return score, equipLoc, sellPrice or 0
end

local function equippedScore(equipLoc)
    local worst
    for _, slot in ipairs(SLOTS[equipLoc] or {}) do
        local link = GetInventoryItemLink("player", slot)
        local s = link and PK:ScoreItem(link) or 0
        if not worst or s < worst then worst = s end -- pour les anneaux/bijoux, on remplace le moins bon
    end
    return worst or 0
end

-- Renvoie l'index conseillé, la raison et le lien
function PK:ChooseReward()
    local n = GetNumQuestChoices()
    if n <= 1 then return nil end
    local bestUp, bestUpIndex, bestSell, bestSellIndex, missing = 0, nil, -1, nil, false
    for i = 1, n do
        local link = GetQuestItemLink("choice", i)
        local score, info, sell = self:ScoreItem(link)
        if info == "cache" or not link then missing = true end
        if score then
            local gain = score - equippedScore(info)
            if gain > bestUp then bestUp, bestUpIndex = gain, i end
        end
        if sell and sell > bestSell then bestSell, bestSellIndex = sell, i end
    end
    if missing then return nil, "cache" end
    if bestUpIndex then return bestUpIndex, "amélioration", GetQuestItemLink("choice", bestUpIndex) end
    return bestSellIndex, "vente", bestSellIndex and GetQuestItemLink("choice", bestSellIndex)
end

local glow
local function highlight(index)
    local button = _G["QuestInfoRewardsFrameQuestInfoItem" .. index] or _G["QuestInfoItem" .. index]
    if not button then return end
    if not glow then
        glow = CreateFrame("Frame", nil, UIParent)
        glow.tex = glow:CreateTexture(nil, "OVERLAY")
        glow.tex:SetAllPoints()
        glow.tex:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        glow.tex:SetBlendMode("ADD")
    end
    glow:SetParent(button)
    glow:ClearAllPoints()
    glow:SetAllPoints(button)
    glow:Show()
end

local function recommend(tries)
    local index, reason, link = PK:ChooseReward()
    if reason == "cache" then
        if tries < 6 then C_Timer.After(0.3, function() recommend(tries + 1) end) end
        return
    end
    if not index then return end
    highlight(index)
    if reason == "amélioration" then
        PK:Notify(LF("Récompense conseillée : %s (meilleure que ton équipement actuel).", link or "?"))
    else
        PK:Notify(LF("Récompense conseillée : %s (aucune amélioration, c'est la plus chère à revendre).", link or "?"))
    end
end

-- Le conseil de récompense est donné par Gear.lua (même calcul que les infobulles et la fenêtre « Équiper ? ») :
-- ici, plus de second message qui pouvait le contredire.
PK.LegacyRewardRecommend = recommend
PK:On("QUEST_FINISHED", function() if glow then glow:Hide() end end)
