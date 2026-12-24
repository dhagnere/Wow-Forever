-- TaverneRoutes - Meilleurs objets (BiS 1/2/3) niveau par niveau, selon classe, race, faction, niveau et modèle de talents.
-- Données : BisData.lua (objets, quêtes, butin des donjons et des PNJ nommés, marchands). Onglet « Équipement » du panneau.
local _, PK = ...
local L, LF = PK.L, PK.LF

local CLASS_ID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
local RACE_ID = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Undead = 5, Tauren = 6, Gnome = 7, Troll = 8 }
local ALLIANCE, HORDE = 77, 178
local bit = bit or bit32

-- Emplacements affichés, dans l'ordre de la fiche de personnage
PK.BIS_SLOTS = {
    { key = "HEAD", label = "Tête", locs = { INVTYPE_HEAD = true }, inv = { 1 } },
    { key = "NECK", label = "Cou", locs = { INVTYPE_NECK = true }, inv = { 2 } },
    { key = "SHOULDER", label = "Épaules", locs = { INVTYPE_SHOULDER = true }, inv = { 3 } },
    { key = "BACK", label = "Dos", locs = { INVTYPE_CLOAK = true }, inv = { 15 } },
    { key = "CHEST", label = "Torse", locs = { INVTYPE_CHEST = true, INVTYPE_ROBE = true }, inv = { 5 } },
    { key = "WRIST", label = "Poignets", locs = { INVTYPE_WRIST = true }, inv = { 9 } },
    { key = "HANDS", label = "Mains", locs = { INVTYPE_HAND = true }, inv = { 10 } },
    { key = "WAIST", label = "Taille", locs = { INVTYPE_WAIST = true }, inv = { 6 } },
    { key = "LEGS", label = "Jambes", locs = { INVTYPE_LEGS = true }, inv = { 7 } },
    { key = "FEET", label = "Pieds", locs = { INVTYPE_FEET = true }, inv = { 8 } },
    { key = "FINGER", label = "Anneau 1", locs = { INVTYPE_FINGER = true }, inv = { 11 } },
    { key = "FINGER2", label = "Anneau 2", locs = { INVTYPE_FINGER = true }, inv = { 12 }, second = "FINGER" },
    { key = "TRINKET", label = "Bijou 1", locs = { INVTYPE_TRINKET = true }, inv = { 13 } },
    { key = "TRINKET2", label = "Bijou 2", locs = { INVTYPE_TRINKET = true }, inv = { 14 }, second = "TRINKET" },
    { key = "MAINHAND", label = "Main droite", locs = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }, inv = { 16 } },
    { key = "OFFHAND", label = "Main gauche", locs = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }, inv = { 17 } },
    { key = "RANGED", label = "À distance", locs = { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true }, inv = { 18 } },
}

local function playerClass() return select(2, UnitClass("player")) end
local function playerRaceID()
    local a, b, c = UnitRace("player")
    return (type(c) == "number" and c) or RACE_ID[b or ""] or RACE_ID[a or ""]
end
-- artisanat : ligne de compétence -> métier (Professions.lua)
local CRAFT_TOKEN = { [164] = "BLACKSMITHING", [165] = "LEATHERWORKING", [197] = "TAILORING", [202] = "ENGINEERING", [333] = "ENCHANTING" }
PK.CRAFT_TOKEN = CRAFT_TOKEN
local function faction() return UnitFactionGroup and UnitFactionGroup("player") or "Alliance" end
local function hasBit(mask, id)
    if not mask or mask == -1 or mask == 0 then return true end
    if not id then return true end
    return bit.band(mask, bit.lshift(1, id - 1)) ~= 0
end
-- Races : masques jusqu'à 2^33 (Forever : Éolides de l'Alliance = 2^32, de la Horde = 2^33), hors de portée de bit.*
local SKYBORNE_BIT = { [95] = 2 ^ 32, [96] = 2 ^ 33 }
local function maskHas(mask, b) return math.floor(mask / b) % 2 == 1 end
local function raceOK(mask, rid)
    if not mask or mask <= 0 or not rid then return true end
    local sb = SKYBORNE_BIT[rid]
    if sb then
        if mask >= 2 ^ 32 then return maskHas(mask, sb) end
        -- masque de Classic : l'Éolide passe seulement si toutes les races de sa faction y sont
        local fm = rid == 95 and ALLIANCE or HORDE
        return bit.band(mask % 2 ^ 32, fm) == fm
    end
    if rid > 31 then return true end
    return maskHas(mask, 2 ^ (rid - 1))
end
PK.RaceMaskOK = raceOK

PK:OnInit(function()
    PK.db.bis = PK.db.bis or {}
    if PK.db.bis.dungeons == nil then PK.db.bis.dungeons = true end
    if PK.db.bis.groupQuests == nil then PK.db.bis.groupQuests = true end
    if PK.db.bis.crafts == nil then PK.db.bis.crafts = true end
end)

-- Source utilisable par ce personnage à ce niveau ? Renvoie la source et le niveau à partir duquel on peut l'obtenir
-- Contenu visé au niveau 60 : leveling (quêtes, donjons à 5, tes métiers), pré-raid (+ objets fabriqués à acheter),
-- raid (+ butin et quêtes de raid). Avant 60 : toujours leveling.
local function content(level, opts)
    if level < 60 then return "leveling" end
    return opts.content == "raid" and "raid" or "preraid"
end
PK.BisContent = content

local function sourceOK(s, level, opts)
    local kind, ref = s[1], s[2]
    local mode = content(level, opts)
    if kind == "q" then
        local q = PK.bisQuests and PK.bisQuests[ref]
        if not q then return false end
        local races, classes, minLvl, group, fac = q[3], q[4], q[6] or 1, q[7], q[12]
        if races and races ~= 0 then
            local rid = playerRaceID()
            if rid then
                if not raceOK(races, rid) then return false end
            else -- race inconnue (Forever) : on vérifie seulement la faction
                local fm = faction() == "Horde" and HORDE or ALLIANCE
                if bit.band(races % 2 ^ 32, fm) == 0 and races < 2 ^ 32 then return false end
            end
        elseif fac == "A" and faction() ~= "Alliance" then return false
        elseif fac == "H" and faction() ~= "Horde" then return false end
        if classes and classes ~= 0 and not hasBit(classes, CLASS_ID[playerClass()]) then return false end
        if group == 2 and mode ~= "raid" then return false end   -- quête de raid (jetons d'ensemble…)
        if group == 1 and not opts.groupQuests then return false end
        if minLvl > level then return false end
        return true, minLvl
    elseif kind == "d" or kind == "v" then
        local n = PK.bisNpcs and PK.bisNpcs[ref]
        if not n then return false end
        local fac = n[3]
        if fac == "A" and faction() ~= "Alliance" then return false end
        if fac == "H" and faction() ~= "Horde" then return false end
        if kind == "d" and n[7] and n[7] ~= 0 then
            local d = PK.bisDungeons and PK.bisDungeons[n[7]]
            if d and d[6] == 1 then
                if mode ~= "raid" then return false end   -- butin de raid : seulement en mode Raid
            elseif not opts.dungeons then return false end
        end
        return true, 0
    elseif kind == "c" then
        -- artisanat : seulement les métiers de ton personnage ; compétence actuelle, ou celle que tu peux
        -- avoir à ce niveau en montant ton métier avec toi (5 points par niveau, 300 max)
        if opts.crafts == false then return false end
        local token = CRAFT_TOKEN[ref]
        local known = PK.profKnown or (PK.ScanProfessions and PK:ScanProfessions()) or {}
        local mine = token and known[token]
        if not mine then
            -- pas ton métier : objet lié quand équipé (achetable à l'hôtel des ventes) ; lié quand ramassé ou métier
            -- requis pour le porter : jamais
            if s[4] == 1 then return false end
            return true, 0
        end
        local reach = math.max(mine.rank or 0, math.min(300, level * 5))
        if (s[3] or 1) > reach then return false end
        return true, 0
    end
    return false
end

-- Meilleurs objets d'un emplacement : liste triée de { id, score, source }
local function candidates(slot, level, profile, opts, filterLocs)
    local out = {}
    local cid, rid = CLASS_ID[playerClass()], playerRaceID()
    for id, it in pairs(PK.bisItems or {}) do
        local loc = it[1]
        if (filterLocs or slot.locs)[loc] and it[4] <= level and hasBit(it[8], cid) and raceOK(it[9], rid) then
            local info = { loc = loc, classID = it[2], sub = it[3] }
            if PK:CanWear(info, level) then
                local best
                for _, s in ipairs(it[10]) do
                    local ok = sourceOK(s, level, opts)
                    if ok then best = best or s; if s[1] ~= "d" then best = s; break end end
                end
                if best then
                    local ranged = loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT" or loc == "INVTYPE_THROWN"
                    local score = PK:ScoreStats(it[7], profile, ranged)
                    if score > 0 then out[#out + 1] = { id = id, score = score, src = best, loc = loc } end
                end
            end
        end
    end
    table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.id < b.id end)
    return out
end

-- Liste complète : { [clé d'emplacement] = { {id, score, src}, …3 }, twoHand = bool }
function PK:BisList(level, profile)
    level = level or (UnitLevel and UnitLevel("player")) or 1
    profile = profile or self:GearProfile(level)
    local opts = self.db.bis or {}
    local res = {}
    for _, slot in ipairs(self.BIS_SLOTS) do
        if slot.second then
            -- deuxième anneau / bijou : calculé après le premier (un objet différent)
        elseif slot.key == "OFFHAND" then
            local locs = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
            if self:CanDualWield(level) then locs.INVTYPE_WEAPON = true end
            res.OFFHAND = candidates(slot, level, profile, opts, locs)
        else
            res[slot.key] = candidates(slot, level, profile, opts)
        end
    end
    -- arme à deux mains contre arme à une main + main gauche
    local two, one = nil, nil
    for _, c in ipairs(res.MAINHAND) do
        if c.loc == "INVTYPE_2HWEAPON" then two = two or c else one = one or c end
    end
    local off = res.OFFHAND[1]
    local oneTotal = (one and one.score or 0) + (off and off.score or 0)
    if two and two.score >= oneTotal then
        res.twoHand = true
    else
        local onlyOne = {}
        for _, c in ipairs(res.MAINHAND) do if c.loc ~= "INVTYPE_2HWEAPON" then onlyOne[#onlyOne + 1] = c end end
        res.MAINHAND = onlyOne
    end
    -- main gauche : pas le même objet que la main droite (une récompense de quête ne s'obtient qu'une fois)
    if not res.twoHand and res.MAINHAND[1] then
        local mh, off = res.MAINHAND[1].id, {}
        for _, c in ipairs(res.OFFHAND) do if c.id ~= mh then off[#off + 1] = c end end
        res.OFFHAND = off
    end
    -- deuxième anneau et deuxième bijou : les meilleurs après celui du premier emplacement (un objet ne se porte qu'une fois)
    for _, slot in ipairs(self.BIS_SLOTS) do
        if slot.second then
            local first, out = res[slot.second] or {}, {}
            local top = first[1] and first[1].id
            for _, c in ipairs(first) do if c.id ~= top then out[#out + 1] = c end end
            res[slot.key] = out
        end
    end
    for k, list in pairs(res) do
        if type(list) == "table" then for i = #list, 4, -1 do list[i] = nil end end
    end
    return res
end

-- Texte de la source d'un objet
function PK:BisSourceText(src)
    local kind, ref, chance = src[1], src[2], src[3]
    if kind == "q" then
        local q = self.bisQuests[ref]
        local npc = q[11] ~= "" and L(q[11]) or nil
        local tag = q[7] == 1 and (" " .. L("(groupe)")) or (q[7] == 2 and (" " .. L("(raid)")) or "")
        return npc and LF("Quête : %s (%s)%s", L(q[1]), npc, tag) or LF("Quête : %s%s", L(q[1]), tag)
    elseif kind == "d" then
        local n = self.bisNpcs[ref]
        local d = n[7] ~= 0 and self.bisDungeons[n[7]]
        if d then return LF("%s : %s (%s %%)", L(d[1]), L(n[1]), tostring(chance)) end
        local zone = self.profMapNames and self.profMapNames[n[4]]
        return LF("Butin : %s, %s (%s %%)", L(n[1]), zone and L(zone) or "?", tostring(chance))
    elseif kind == "v" then
        local n = self.bisNpcs[ref]
        local zone = self.profMapNames and self.profMapNames[n[4]]
        return LF("Marchand : %s (%s)", L(n[1]), zone and L(zone) or "?")
    elseif kind == "c" then
        local token = CRAFT_TOKEN[ref]
        local mine = token and self.profKnown and self.profKnown[token]
        local name = token and self.ProfName and self.ProfName(token) or "?"
        if not mine then
            return LF("Hôtel des ventes : fabriqué par %s (compétence %d)", name, chance)
        end
        local tag = src[4] == 1 and (" " .. L("(lié quand ramassé)")) or ""
        if (mine.rank or 0) < chance then
            return LF("Artisanat : %s, compétence %d (tu as %d)", name, chance, mine.rank or 0) .. tag
        end
        return LF("Artisanat : %s, compétence %d", name, chance) .. tag
    end
    return "?"
end

-- Couleur de rareté d'un objet (cadre des icônes)
local QUALITY = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 } }
function PK:QualityColor(id)
    local it = self.bisItems and self.bisItems[id]
    local q = it and it[6]
    if not q and GetItemInfo then q = select(3, GetItemInfo(id)) end
    return QUALITY[q or 1] or QUALITY[1]
end

-- Position où aller chercher l'objet (donneur de quête, PNJ, entrée du donjon) : map, x, y, libellé
function PK:BisSourcePos(src)
    local kind, ref = src[1], src[2]
    if kind == "c" then
        return nil
    elseif kind == "q" then
        local q = self.bisQuests[ref]
        if q[8] and q[8] ~= 0 then return q[8], q[9], q[10], L(q[11] ~= "" and q[11] or q[1]) end
    else
        local n = self.bisNpcs[ref]
        if n[7] and n[7] ~= 0 then
            local d = self.bisDungeons[n[7]]
            if d and d[3] ~= 0 then return d[3], d[4], d[5], L(d[1]) end
        elseif n[4] and n[4] ~= 0 then
            return n[4], n[5], n[6], L(n[1])
        end
    end
end

function PK:BisItemName(id)
    local name = GetItemInfo and GetItemInfo(id)
    if name then return name end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    local it = self.bisItems[id]
    return it and L(it[11]) or ("#" .. id)
end

function PK:BisOwned(id)
    if GetItemCount and (GetItemCount(id, true) or 0) > 0 then return true end
    if GetInventoryItemID then
        for s = 1, 18 do if GetInventoryItemID("player", s) == id then return true end end
    end
    return false
end

function PK:GoToBisSource(id)
    local it = self.bisItems[id]
    if not it then return end
    local level = self.bisPageLevel or UnitLevel("player")
    local src
    for _, s in ipairs(it[10]) do if sourceOK(s, level, self.db.bis or {}) then src = s; break end end
    src = src or it[10][1]
    local map, x, y, label = self:BisSourcePos(src)
    self:Print(LF("%s : %s", self:BisItemName(id), self:BisSourceText(src)))
    if map and self.SetFocus then self:SetFocus(map, x, y, label) end
end

---------------------------------------------------------------------------
-- Onglet « Équipement » du panneau central
---------------------------------------------------------------------------
function PK:BuildGearPage(p, w)
    local S, C = PK.S, PK.S.C
    p.head = S.Text(p, "small", C.text)
    p.head:SetPoint("TOPLEFT", 0, 0)
    p.head:SetWidth(w - 130)
    p.head:SetWordWrap(false)
    p.prio = S.Text(p, "tiny", C.gold)
    p.prio:SetPoint("TOPLEFT", 0, -18)
    p.prio:SetWidth(w)
    p.prio:SetWordWrap(false)
    p.lvlLabel = S.Text(p, "small", C.text)
    p.lvlLabel:SetPoint("TOPLEFT", 0, -44)
    -- ligne des filtres : « Inclure : Donjons · Quêtes de groupe · Artisanat »
    p.incl = S.Text(p, "tiny", C.muted)
    p.incl:SetPoint("TOPLEFT", 0, -72)
    p.incl:SetText(L("Inclure :"))
    p.lvlLabel:SetWordWrap(false)
    p.lvlDown = S.IconButton(p, "<", L("Niveau précédent"), function() p.level = math.max(1, (p.level or UnitLevel("player")) - 1); p:Refresh() end, 20)
    p.lvlUp = S.IconButton(p, ">", L("Niveau suivant"), function() p.level = math.min(60, (p.level or UnitLevel("player")) + 1); p:Refresh() end, 20)
    p.lvlNow = S.Button(p, L("Mon niveau"), 80, function() p.level = nil; p:Refresh() end)
    p.lvlNow:SetHeight(20)
    local CONTENTS = { "preraid", "raid" }
    local CONTENT_NAME = { leveling = "Leveling", preraid = "Pré-raid", raid = "Raid" }
    p.contentBtn = S.Button(p, "", 130, function()
        local cur = PK.db.bis.content == "raid" and "raid" or "preraid"
        for i, c in ipairs(CONTENTS) do if c == cur then PK.db.bis.content = CONTENTS[i % #CONTENTS + 1] end end
        p:Refresh()
    end, true, L("Niveau 60 : Pré-raid (quêtes, donjons, artisanat) ou Raid (+ butin et quêtes de raid)."))
    p.contentBtn:SetHeight(20)
    p.contentName = CONTENT_NAME
    p.dungeons = S.Toggle(p, L("Donjons"), function() return PK.db.bis.dungeons end,
        function() PK.db.bis.dungeons = not PK.db.bis.dungeons; p:Refresh() end, L("Inclure le butin des donjons."))
    p.groupQ = S.Toggle(p, L("Quêtes de groupe"), function() return PK.db.bis.groupQuests end,
        function() PK.db.bis.groupQuests = not PK.db.bis.groupQuests; p:Refresh() end, L("Inclure les récompenses des quêtes élites de groupe."))
    p.crafts = S.Toggle(p, L("Artisanat"), function() return PK.db.bis.crafts end,
        function() PK.db.bis.crafts = not PK.db.bis.crafts; p:Refresh() end, L("Inclure l'artisanat : les objets de tes métiers, et ceux des autres métiers qui s'achètent à l'hôtel des ventes."))
    p.crafts:SetWidth(100)
    p.groupQ:SetWidth(130); p.dungeons:SetWidth(90)
    p.viewBtn = S.Button(p, L("Vue personnage"), 110, function()
        PK.db.bis.view = (PK.db.bis.view == "doll") and "list" or "doll"; p:Refresh()
    end, false, L("Personnage au centre et objets autour, ou liste détaillée."))
    p.viewBtn:SetHeight(22)
    p.viewBtn:SetPoint("TOPRIGHT", p, "TOPRIGHT", 0, 2)
    p.dungeons:SetPoint("LEFT", p.incl, "RIGHT", 10, 0)
    p.groupQ:SetPoint("LEFT", p.dungeons, "RIGHT", 14, 0)
    p.crafts:SetPoint("LEFT", p.groupQ, "RIGHT", 14, 0)

    -- liste défilante des emplacements
    local scroll = CreateFrame("ScrollFrame", nil, p)
    scroll:SetPoint("TOPLEFT", 0, -96)
    scroll:SetPoint("BOTTOMRIGHT", 0, 18)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(w, 10)
    scroll:SetScrollChild(body)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, body:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - d * 36)))
    end)
    p.foot = S.Text(p, "tiny", C.faint)
    p.foot:SetPoint("BOTTOMLEFT", 0, 0)
    p.foot:SetWidth(w)
    p.foot:SetWordWrap(false)

    local ROW = 54
    local function itemButton(parent, size)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(size, size)
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
        b.border = S.Rect(b, { 1, 1, 1, 0.15 }, "BACKGROUND")
        b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
        b.rank = S.Text(b, "tiny", C.text)
        b.rank:SetPoint("BOTTOMRIGHT", 2, -2)
        b.check = b:CreateTexture(nil, "OVERLAY")
        b.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        b.check:SetSize(12, 12)
        b.check:SetPoint("TOPLEFT", -3, 3)
        b:SetScript("OnEnter", function(self)
            if not self.cand then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.cand.id) else GameTooltip:SetHyperlink("item:" .. self.cand.id) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(LF("|cffe0a23bTaverneRoutes|r : BiS %d", self.rankN), 1, 1, 1)
            GameTooltip:AddLine(PK:BisSourceText(self.cand.src), 0.8, 0.8, 0.8, true)
            for n, alt in ipairs(self.alts or {}) do
                GameTooltip:AddLine(LF("BiS %d : %s", n + 1, PK:BisItemName(alt.id)), 0.7, 0.7, 0.7)
            end
            if self.enchant then
                GameTooltip:AddLine(LF("Amélioration : %s", PK:EnchantLine(self.enchant)), 0.25, 1, 0.25, true)
                GameTooltip:AddLine(PK:EnchantSourceText(self.enchant), 0.7, 0.7, 0.7, true)
            end
            GameTooltip:AddLine(self.slotKey and L("Clic : BiS 2 et 3. Maj + clic : la flèche t'y emmène. Ctrl + clic : cabine d'essayage.") or L("Clic : la flèche t'y emmène."), 0.5, 0.5, 0.5)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self)
            if not self.cand then return end
            if IsShiftKeyDown and IsShiftKeyDown() then PK:GoToBisSource(self.cand.id); return end
            if IsControlKeyDown and IsControlKeyDown() and DressUpItemLink then
                pcall(DressUpItemLink, select(2, GetItemInfo(self.cand.id)) or ("item:" .. self.cand.id)); return
            end
            if self.slotKey then p:OpenChoice(self) else PK:GoToBisSource(self.cand.id) end
        end)
        return b
    end

    -- menu déroulant : BiS 1, 2, 3 de l'emplacement ; clic = choisir (affiché et essayé), flèche = y aller
    p.choice = {}
    local menu = S.Panel(nil, p, 300, 10)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    if menu.SetBackdropColor then menu:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 1) end
    menu:EnableMouse(true)
    menu:Hide()
    menu.rows = {}
    for n = 1, 3 do
        local r = CreateFrame("Button", nil, menu)
        r:SetSize(296, 40)
        r:SetPoint("TOPLEFT", 2, -2 - (n - 1) * 40)
        r.hl = S.Rect(r, C.hover, "BACKGROUND"); r.hl:SetAllPoints(); r.hl:Hide()
        r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(30, 30); r.icon:SetPoint("LEFT", 6, 0)
        r.frame = S.Rect(r, { 1, 1, 1, 1 }, "BORDER")
        r.frame:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -2, 2); r.frame:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 2, -2)
        r.rank = S.Text(r, "tiny", C.gold); r.rank:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 1)
        r.name = S.Text(r, "small", C.text); r.name:SetPoint("LEFT", r.rank, "RIGHT", 4, 0)
        r.name:SetWidth(200); r.name:SetWordWrap(false)
        r.src = S.Text(r, "tiny", C.faint); r.src:SetPoint("TOPLEFT", r.rank, "BOTTOMLEFT", 0, -3)
        r.src:SetWidth(220); r.src:SetWordWrap(false)
        r.go = S.IconButton(r, ">", L("Y aller : la flèche t'y emmène"), function()
            if r.cand then PK:GoToBisSource(r.cand.id); menu:Hide() end
        end, 22)
        r.go:SetPoint("RIGHT", -4, 0)
        r:SetScript("OnEnter", function(self)
            self.hl:Show()
            if not self.cand then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.cand.id) else GameTooltip:SetHyperlink("item:" .. self.cand.id) end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
        r:SetScript("OnClick", function(self)
            p.choice[menu.slotKey] = self.n
            menu:Hide(); p:Refresh()
        end)
        menu.rows[n] = r
    end
    function p:OpenChoice(b)
        if menu:IsShown() and menu.owner == b then menu:Hide(); return end
        local list = b.list or {}
        menu.owner, menu.slotKey = b, b.slotKey
        local n = 0
        for i = 1, 3 do
            local r, c = menu.rows[i], list[i]
            r.cand, r.n = c, i
            if c then
                n = i
                r.icon:SetTexture(GetItemIcon and GetItemIcon(c.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
                local qc = PK:QualityColor(c.id); r.frame:SetColorTexture(qc[1], qc[2], qc[3], 1)
                r.rank:SetText(((p.choice[b.slotKey] or 1) == i and "> " or "") .. LF("BiS %d", i))
                r.name:SetText(PK:BisItemName(c.id))
                r.src:SetText(PK:BisSourceText(c.src))
                r:Show()
            else
                r:Hide()
            end
        end
        if n == 0 then return end
        menu:SetHeight(4 + n * 40)
        menu:ClearAllPoints()
        menu:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -2)
        menu:Show()
    end
    p:HookScript("OnHide", function() menu:Hide() end)
    p.rows = {}
    for i, slot in ipairs(PK.BIS_SLOTS) do
        local r = CreateFrame("Frame", nil, body)
        r:SetSize(w, ROW)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
        if i % 2 == 0 then local bg = S.Rect(r, { 1, 1, 1, 0.025 }, "BACKGROUND"); bg:SetAllPoints() end
        r.label = S.Text(r, "tiny", C.muted)
        r.label:SetPoint("LEFT", 4, 0)
        r.label:SetWidth(70)
        r.label:SetWordWrap(false)
        r.b1 = itemButton(r, 28); r.b1:SetPoint("LEFT", 78, 0)
        r.name = S.Text(r, "small", C.text)
        r.name:SetPoint("TOPLEFT", r.b1, "TOPRIGHT", 8, 2)
        r.name:SetWidth(w - 78 - 36 - 76 - 8)
        r.name:SetWordWrap(false)
        r.src = S.Text(r, "tiny", C.faint)
        r.src:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
        r.src:SetWidth(w - 78 - 36 - 76 - 8)
        r.src:SetWordWrap(false)
        r.ench = S.Text(r, "tiny", C.success)
        r.ench:SetPoint("TOPLEFT", r.src, "BOTTOMLEFT", 0, -2)
        r.ench:SetWidth(w - 78 - 36 - 76 - 8)
        r.ench:SetWordWrap(false)
        r.ench.hit = CreateFrame("Frame", nil, r)
        r.ench.hit:SetAllPoints(r.ench)
        r.ench.hit:EnableMouse(true)
        r.ench.hit:SetScript("OnEnter", function(self)
            local e, top = self.e, self.top
            if not e then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(PK:EnchantName(e), 0.25, 1, 0.25)
            GameTooltip:AddLine(PK:EnchantStatText(e[3]), 1, 1, 1, true)
            GameTooltip:AddLine(PK:EnchantSourceText(e), 0.7, 0.7, 0.7, true)
            if top then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(LF("Encore mieux, plus tard : %s", PK:EnchantLine(top)), 0.6, 0.6, 0.6, true)
                GameTooltip:AddLine(PK:EnchantSourceText(top), 0.5, 0.5, 0.5, true)
            end
            GameTooltip:Show()
        end)
        r.ench.hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
        r.b3 = itemButton(r, 24); r.b3:SetPoint("RIGHT", -6, 0)
        r.b2 = itemButton(r, 24); r.b2:SetPoint("RIGHT", r.b3, "LEFT", -8, 0)
        r.slot = slot
        p.rows[i] = r
    end
    body:SetHeight(#PK.BIS_SLOTS * ROW)
    p.scroll = scroll

    -- vue « personnage » : modèle 3D au centre, emplacements autour (comme la fiche de personnage)
    local doll = CreateFrame("Frame", nil, p)
    doll:SetPoint("TOPLEFT", 0, -96)
    doll:SetPoint("BOTTOMRIGHT", 0, 18)
    p.doll = doll
    local LEFT = { HEAD = 1, NECK = 2, SHOULDER = 3, BACK = 4, CHEST = 5, WRIST = 6 }
    local RIGHT = { HANDS = 1, WAIST = 2, LEGS = 3, FEET = 4, FINGER = 5, FINGER2 = 6, TRINKET = 7, TRINKET2 = 8 }
    local BOTTOM = { MAINHAND = 1, OFFHAND = 2, RANGED = 3 }
    local SIDE_W = math.floor((w - 170) / 2)
    local model = CreateFrame("DressUpModel", nil, doll)
    model:SetPoint("TOPLEFT", SIDE_W, -4)
    model:SetPoint("BOTTOMRIGHT", -SIDE_W, 48)
    model:EnableMouse(true)
    model.rot = 0
    model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    model:SetScript("OnUpdate", function(self)
        if not self.dragX then return end
        local x = GetCursorPosition()
        self.rot = (self.rot or 0) + (x - self.dragX) / 80
        self.dragX = x
        if self.SetRotation then self:SetRotation(self.rot) end
    end)
    p.model = model
    -- Essayage : le modèle se recharge après SetUnit, on habille donc un peu après (sinon la tenue est écrasée)
    function p:ApplyTryOn(wear)
        local m = self.model
        local key = self.trying and table.concat((function() local t = {} for i, w in ipairs(wear) do t[i] = w.id end return t end)(), ",") or "off"
        if key == self.dressed then return end
        self.dressed = key
        self.wear = wear
        if m.SetUnit then m:SetUnit("player") end
        if not self.trying then return end
        -- le modèle se charge en différé : on habille quand il est chargé (OnModelLoaded) et, par sécurité, après des délais
        if C_Timer and C_Timer.After then
            for _, d in ipairs({ 0.1, 0.4, 1.0 }) do C_Timer.After(d, function() self:DressModel() end) end
        else
            self:DressModel()
        end
    end
    function p:DressModel()
        local m = self.model
        if not (self.trying and self.wear and m:IsShown()) then return end
        if m.Undress then m:Undress() end
        local ok, tried = 0, 0
        for _, w in ipairs(self.wear) do
            local link = select(2, GetItemInfo(w.id)) or ("item:" .. w.id)
            tried = tried + 1
            local good, res
            if w.off then
                good, res = pcall(m.TryOn, m, link, "SECONDARYHANDSLOT")
                if not good then good, res = pcall(m.TryOn, m, link) end
            else
                good, res = pcall(m.TryOn, m, link)
            end
            if good and (res == nil or res == 0 or res == true) then ok = ok + 1 end
        end
        self.tryOnOK = ok
        if tried > 0 and ok == 0 and not self.tryOnWarned then
            self.tryOnWarned = true
            PK:Print(L("L'aperçu 3D n'a pas pu habiller ton personnage : utilise le bouton « Cabine d'essayage »."))
        end
    end
    model:SetScript("OnModelLoaded", function() if p.trying then p:DressModel() end end)
    -- cabine d'essayage du jeu : ajoute tous les BiS affichés (toujours disponible)
    function p:OpenDressingRoom()
        if not DressUpItemLink then PK:Print("Cabine d'essayage : DressUpItemLink absent de ce client."); return end
        local n, err = 0, nil
        for _, w in ipairs(self.wear or {}) do
            local link = select(2, GetItemInfo(w.id)) or ("item:" .. w.id)
            local good, e = pcall(DressUpItemLink, link)
            if good then n = n + 1 else err = err or e end
        end
        if n == 0 then PK:Print(LF("Cabine d'essayage : aucun objet essayé (%s).", tostring(err or (#(self.wear or {}) .. " objet(s)")))) end
    end
    -- /tr essai : diagnostic de l'essayage (à envoyer avec /tr bug si ça ne marche pas)
    function PK:TryOnDiagnostic()
        local m = p.model
        local w = p.wear or {}
        self:Print(LF("Essai : modèle %s, TryOn %s, Undress %s, affiché %s, objets %d, DressUpItemLink %s",
            m and m.GetObjectType and m:GetObjectType() or "?", tostring(m and m.TryOn ~= nil), tostring(m and m.Undress ~= nil),
            tostring(m and m:IsVisible()), #w, tostring(DressUpItemLink ~= nil)))
        if w[1] and m and m.TryOn then
            local link = select(2, GetItemInfo(w[1].id)) or ("item:" .. w[1].id)
            local good, res = pcall(m.TryOn, m, link)
            self:Print(LF("Essai de %s : %s / %s", link, tostring(good), tostring(res)))
        end
    end
    local bg = S.Rect(doll, { 1, 1, 1, 0.03 }, "BACKGROUND")
    bg:SetPoint("TOPLEFT", model, "TOPLEFT"); bg:SetPoint("BOTTOMRIGHT", model, "BOTTOMRIGHT")
    p.tryBtn = S.Button(doll, L("Essayer les BiS"), 120, function()
        p.trying = not p.trying; p:Refresh()
    end, true, L("Habille le personnage avec les meilleurs objets de ce niveau (aperçu seulement)."))
    p.tryBtn:SetHeight(20)
    p.tryBtn:SetWidth(150)
    p.tryBtn:SetPoint("BOTTOM", model, "BOTTOM", 0, 30)
    p.roomBtn = S.Button(doll, L("Cabine d'essayage"), 120, function()
        p:OpenDressingRoom()
    end, false, L("Ouvre la cabine d'essayage du jeu avec les BiS affichés."))
    p.roomBtn:SetHeight(20)
    p.roomBtn:SetWidth(150)
    p.roomBtn:SetPoint("BOTTOM", model, "BOTTOM", 0, 6)
    -- au-dessus du modèle 3D (qui capte la souris pour la rotation) : sinon le clic n'arrive pas aux boutons
    for _, b in ipairs({ p.tryBtn, p.roomBtn }) do b:SetFrameLevel(model:GetFrameLevel() + 10) end
    p.dollHint = S.Text(doll, "tiny", C.faint)
    p.dollHint:SetPoint("TOP", model, "TOP", 0, -2)
    p.dollHint:SetText(L("Glisse pour tourner"))
    p.slots = {}
    local SLOT_H = 44
    for _, slot in ipairs(PK.BIS_SLOTS) do
        local b = itemButton(doll, 34)
        local t = S.Text(doll, "small", C.text); t:SetWordWrap(false)
        local src = S.Text(doll, "tiny", C.faint); src:SetWordWrap(false)
        local k = slot.key
        if LEFT[k] then
            b:SetPoint("TOPLEFT", 0, -((LEFT[k] - 1) * SLOT_H))
            t:SetPoint("TOPLEFT", b, "TOPRIGHT", 6, 0); src:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -2)
            t:SetJustifyH("LEFT"); src:SetJustifyH("LEFT")
            t:SetWidth(SIDE_W - 46); src:SetWidth(SIDE_W - 46)
        elseif RIGHT[k] then
            b:SetPoint("TOPRIGHT", 0, -((RIGHT[k] - 1) * SLOT_H))
            t:SetPoint("TOPRIGHT", b, "TOPLEFT", -6, 0); src:SetPoint("TOPRIGHT", t, "BOTTOMRIGHT", 0, -2)
            t:SetJustifyH("RIGHT"); src:SetJustifyH("RIGHT")
            t:SetWidth(SIDE_W - 46); src:SetWidth(SIDE_W - 46)
        else
            local i = BOTTOM[k]
            b:SetPoint("BOTTOM", doll, "BOTTOM", (i - 2) * 120 - 40, 4)
            t:SetPoint("TOPLEFT", b, "TOPRIGHT", 4, 0); src:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -2)
            t:SetJustifyH("LEFT"); src:SetJustifyH("LEFT")
            t:SetWidth(76); src:SetWidth(76)
        end
        b.slotLabel = L(slot.label)
        p.slots[#p.slots + 1] = { b = b, t = t, src = src, slot = slot }
    end

    -- amélioration conseillée pour l'objet n°1 de l'emplacement (ou l'emplacement vide)
    local function advice(slot, cand, lvl, twoHand)
        local loc, sub, ilvl
        local it = cand and PK.bisItems[cand.id]
        if it then loc, sub, ilvl = it[1], it[3], it[5] end
        if not loc then
            if slot.key == "MAINHAND" then loc = twoHand and "INVTYPE_2HWEAPON" or "INVTYPE_WEAPON"
            elseif slot.key == "OFFHAND" then loc = "INVTYPE_SHIELD"
            else for k in pairs(slot.locs) do loc = k break end end
        end
        if not PK.EnchantAdvice then return nil end
        return PK:EnchantAdvice(loc, sub, lvl, nil, ilvl)
    end
    local function fill(b, cand, n)
        b.cand, b.rankN = cand, n
        if not cand then b:Hide(); return end
        b:Show()
        local qc = PK:QualityColor(cand.id)
        b.border:SetColorTexture(qc[1], qc[2], qc[3], 1)
        b.icon:SetTexture(GetItemIcon and GetItemIcon(cand.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
        b.rank:SetText(n > 1 and tostring(n) or "")
        b.check:SetShown(PK:BisOwned(cand.id))
    end

    function p:Refresh()
        local lvl = self.level or UnitLevel("player") or 1
        if self.choiceLevel ~= lvl then self.choice = {}; self.choiceLevel = lvl end
        PK.bisPageLevel = lvl
        local build = PK.GetTalentBuild and PK:GetTalentBuild()
        self.head:SetText(LF("Modèle : %s", PK:GearProfileName()))
        self.prio:SetText(LF("Équipement : %s", PK:StatPriorityText(build)))
        self.lvlLabel:SetText(LF("Meilleurs objets au niveau %d", lvl))
        self.lvlDown:ClearAllPoints(); self.lvlDown:SetPoint("LEFT", self.lvlLabel, "RIGHT", 6, 0)
        self.lvlUp:ClearAllPoints(); self.lvlUp:SetPoint("LEFT", self.lvlDown, "RIGHT", 0, 0)
        self.lvlNow:ClearAllPoints(); self.lvlNow:SetPoint("LEFT", self.lvlUp, "RIGHT", 4, 0)
        self.contentBtn:ClearAllPoints(); self.contentBtn:SetPoint("LEFT", self.lvlNow, "RIGHT", 8, 0)
        local mode = PK.BisContent(lvl, PK.db.bis)
        self.contentBtn:SetShown(lvl >= 60)
        self.contentBtn:SetLabel(LF("Contenu : %s", L(self.contentName[mode])))
        self.dungeons:Refresh(); self.groupQ:Refresh(); self.crafts:Refresh()
        if PK.ScanProfessions then PK:ScanProfessions() end
        local list = PK:BisList(lvl)
        local dollView = PK.db.bis.view == "doll"
        self.viewBtn:SetLabel(dollView and L("Vue liste") or L("Vue personnage"))
        self.scroll:SetShown(not dollView)
        self.doll:SetShown(dollView)
        if dollView then
            local m = self.model
            if not self.modelReady and m.SetUnit then m:SetUnit("player"); self.modelReady = true end
            if m.SetRotation then m:SetRotation(m.rot or 0) end
            local wear = {}
            for _, sl in ipairs(self.slots) do
                local c = list[sl.slot.key] or {}
                local k = sl.slot.key
                local pick = math.min(self.choice[k] or 1, math.max(1, #c))
                if not c[pick] then pick = 1 end
                local cur = c[pick]
                fill(sl.b, cur, pick)
                sl.b.slotKey, sl.b.list = k, c
                sl.b.alts = {}
                for i = 1, 3 do if c[i] and i ~= pick then sl.b.alts[#sl.b.alts + 1] = c[i] end end
                sl.b.enchant = not (k == "OFFHAND" and list.twoHand) and advice(sl.slot, cur, lvl, list.twoHand) or nil
                if k == "OFFHAND" and list.twoHand then
                    sl.b:Hide()
                    sl.t:SetText(S.Color(C.muted, L("Deux mains"))); sl.src:SetText("")
                elseif cur then
                    sl.t:SetText(PK:BisItemName(cur.id))
                    sl.src:SetText(pick > 1 and LF("%s · BiS %d", sl.b.slotLabel, pick) or sl.b.slotLabel)
                    wear[#wear + 1] = { id = cur.id, off = (k == "OFFHAND") }
                else
                    sl.b:Show(); sl.b.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot"); sl.b.border:SetColorTexture(1, 1, 1, 0.15); sl.b.check:Hide(); sl.b.rank:SetText("")
                    sl.t:SetText(S.Color(C.faint, sl.b.slotLabel)); sl.src:SetText("")
                end
            end
            self.tryBtn:SetLabel(self.trying and L("Mon équipement") or L("Essayer les BiS"))
            self.wear = wear
            self:ApplyTryOn(wear)
        end
        for _, r in ipairs(self.rows) do
            local c = list[r.slot.key] or {}
            r.label:SetText(L(r.slot.label))
            -- BiS choisi en grand, les deux autres en petit (avec leur rang)
            local pk = (self.choice[r.slot.key] and c[self.choice[r.slot.key]]) and self.choice[r.slot.key] or 1
            local others = {}
            for i = 1, 3 do if c[i] and i ~= pk then others[#others + 1] = i end end
            fill(r.b1, c[pk], pk)
            fill(r.b2, others[1] and c[others[1]], others[1] or 2)
            fill(r.b3, others[2] and c[others[2]], others[2] or 3)
            r.b1.slotKey, r.b1.list = r.slot.key, c
            r.b2.slotKey, r.b2.list = r.slot.key, c
            r.b3.slotKey, r.b3.list = r.slot.key, c
            if r.slot.key == "OFFHAND" and list.twoHand then
                r.name:SetText(S.Color(C.muted, L("Arme à deux mains conseillée")))
                r.src:SetText("")
                r.b1:Hide(); r.b2:Hide(); r.b3:Hide()
            elseif c[1] then
                local pick = (self.choice[r.slot.key] and c[self.choice[r.slot.key]]) and self.choice[r.slot.key] or 1
                r.name:SetText(PK:BisItemName(c[pick].id) .. (pick > 1 and S.Color(C.muted, LF("  (BiS %d)", pick)) or ""))
                r.src:SetText(PK:BisSourceText(c[pick].src))
            else
                r.name:SetText(S.Color(C.faint, L("Rien de mieux trouvé à ce niveau")))
                r.src:SetText("")
            end
        end
        for _, r in ipairs(self.rows) do
            local c = list[r.slot.key] or {}
            local e, top
            local pick = (self.choice[r.slot.key] and c[self.choice[r.slot.key]]) and self.choice[r.slot.key] or 1
            if not (r.slot.key == "OFFHAND" and list.twoHand) then e, top = advice(r.slot, c[pick], lvl, list.twoHand) end
            r.ench.hit.e, r.ench.hit.top = e, top
            r.ench:SetText(e and ("|T" .. PK:EnchantIcon(e) .. ":12|t " .. PK:EnchantLine(e)) or "")
        end
        self.foot:SetText(LF("Calcul selon ton modèle de talents. %s = déjà dans tes sacs ou porté. Clic sur un objet : BiS 2 et 3 ; Maj + clic : la flèche t'y emmène.", "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t"))
        if PK.flavor then self.foot:SetText(L("WoW Forever : statistiques et récompenses des nouvelles quêtes issues de la bêta ; butin des donjons tiré de Classic Era. À confirmer après la sortie.")) end
    end
end

-- les noms d'objets arrivent du serveur après coup : on rafraîchit l'onglet s'il est ouvert
PK:On("GET_ITEM_INFO_RECEIVED", function()
    if PK.RefreshHub and TaverneRoutesHub and TaverneRoutesHub:IsShown() then
        if not PK.bisRefreshPending and C_Timer then
            PK.bisRefreshPending = true
            C_Timer.After(0.5, function() PK.bisRefreshPending = false; PK:RefreshHub() end)
        end
    end
end)
