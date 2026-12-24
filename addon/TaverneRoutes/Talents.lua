-- TaverneRoutes - Talents : modèles conseillés par classe, prochain point à placer, rappel dans le guide,
-- surbrillance dans la fenêtre des talents du jeu (+ panneau du modèle et bouton « Apprendre »)
local _, PK = ...
local L, LF = PK.L, PK.LF
local S = PK.S
local C = S.C

local byId = {}      -- [classe] = { [id talent] = { tab = n, talent = t } }

local function myClass() return select(2, UnitClass("player")) end

local function index(cls)
    if byId[cls] then return byId[cls] end
    local map = {}
    for ti, tab in ipairs((PK.talentTrees or {})[cls] or {}) do
        for _, t in ipairs(tab.talents) do map[t.id] = { tab = ti, talent = t } end
    end
    byId[cls] = map
    return map
end
PK.TalentIndex = index

-- WoW Forever : talents du système moderne (C_Traits / C_ClassTalents), arbres dans TalentData_Forever.lua
local function traitsMode()
    return PK.flavor and C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetNodeInfo and true or false
end
PK.TraitsMode = traitsMode
local function traitConfig()
    local ok, cfg = pcall(C_ClassTalents.GetActiveConfigID)
    return ok and cfg or nil
end
local function treeID()
    local tree = (PK.talentTrees or {})[myClass()]
    return tree and tree[1] and tree[1].tree
end

function PK:TalentsAvailable()
    if not self.flavor then return true end
    return traitsMode() and treeID() ~= nil
end

function PK:GetTalentBuilds(cls)
    if not self:TalentsAvailable() then return {} end
    local list = (self.talentBuilds or {})[cls or myClass()] or {}
    -- modèles importés (code de talents d'un guide ou d'un ami), propres au personnage
    local imp = self.char and self.char.importedBuilds
    if imp and #imp > 0 and (not cls or cls == myClass()) then
        local all = {}
        for _, b in ipairs(imp) do all[#all + 1] = b end
        for _, b in ipairs(list) do all[#all + 1] = b end
        return all
    end
    return list
end

---------------------------------------------------------------------------
-- Import d'un code de talents (bouton « Exporter » de la fenêtre des talents du jeu, guides) : format du jeu,
-- base64 lu bit à bit (bit de poids faible d'abord) : version (8), spécialisation (16), empreinte de l'arbre
-- (16 × 8), puis pour chaque nœud de l'arbre : choisi (1) [, acheté (1), rang partiel (1) + rang (6),
-- nœud à choix (1) + choix (2)]
---------------------------------------------------------------------------
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64V = {}
for i = 1, #B64 do B64V[B64:sub(i, i)] = i - 1 end

local function reader(str)
    local vals = {}
    for c in str:gmatch("[%w%+/]") do vals[#vals + 1] = B64V[c] end
    local pos = 0 -- bit courant
    local r = {}
    function r.read(width)
        local v = 0
        for i = 0, width - 1 do
            local idx = math.floor(pos / 6) + 1
            local digit = vals[idx]
            if digit == nil then error("code trop court") end
            local bit = math.floor(digit / 2 ^ (pos % 6)) % 2
            v = v + bit * 2 ^ i
            pos = pos + 1
        end
        return v
    end
    return r
end

local SPEC_CLASS = { [1482] = "MAGE", [1484] = "DRUID", [1485] = "HUNTER", [1486] = "PALADIN", [1487] = "PRIEST",
    [1488] = "ROGUE", [1489] = "SHAMAN", [1490] = "WARLOCK", [1491] = "WARRIOR" }

-- Décode un code ; renvoie { [nœud] = rangs } et la classe, ou nil + message
function PK:DecodeTalentString(str)
    local cls = myClass()
    local tree = (self.talentTrees or {})[cls]
    if not tree then return nil, L("pas d'arbre de talents pour ta classe") end
    local ok, res = pcall(function()
        local r = reader(str or "")
        local version = r.read(8)
        local spec = r.read(16)
        for _ = 1, 16 do r.read(8) end
        local want = SPEC_CLASS[spec]
        if want and want ~= cls then error(LF("code d'une autre classe (%s)", want)) end
        -- nœuds de l'arbre dans l'ordre du jeu
        local nodes
        if C_Traits and C_Traits.GetTreeNodes and tree[1].tree then
            local okn, list = pcall(C_Traits.GetTreeNodes, tree[1].tree)
            if okn and type(list) == "table" and #list > 0 then nodes = list end
        end
        if not nodes then
            nodes = {}
            for _, tab in ipairs(tree) do for _, t in ipairs(tab.talents) do nodes[#nodes + 1] = t.id end end
            table.sort(nodes)
        end
        local maxr = {}
        for _, tab in ipairs(tree) do for _, t in ipairs(tab.talents) do maxr[t.id] = t.max end end
        local ranks = {}
        for _, id in ipairs(nodes) do
            if r.read(1) == 1 then
                local purchased = true
                if version >= 2 then purchased = r.read(1) == 1 end
                if purchased then
                    local rank = maxr[id] or 1
                    if r.read(1) == 1 then rank = r.read(6) end
                    if r.read(1) == 1 then r.read(2) end
                    if maxr[id] and rank > 0 then ranks[id] = math.min(rank, maxr[id]) end
                end
            end
        end
        return ranks
    end)
    if not ok then return nil, tostring(res):gsub("^.-:%d+: ", "") end
    return res
end

-- Ordre des 51 points à partir des rangs finaux : arbre principal d'abord, palier par palier
function PK:OrderFromRanks(ranks)
    local tree = (self.talentTrees or {})[myClass()] or {}
    local per = {}
    for ti, tab in ipairs(tree) do
        per[ti] = 0
        for _, t in ipairs(tab.talents) do per[ti] = per[ti] + (ranks[t.id] or 0) end
    end
    local tabs = {}
    for ti in ipairs(tree) do tabs[#tabs + 1] = ti end
    table.sort(tabs, function(a, b) return per[a] > per[b] end)
    local order = {}
    for _, ti in ipairs(tabs) do
        local list = {}
        for _, t in ipairs(tree[ti].talents) do if (ranks[t.id] or 0) > 0 then list[#list + 1] = t end end
        table.sort(list, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.c < b.c end)
        for _, t in ipairs(list) do
            for _ = 1, ranks[t.id] do order[#order + 1] = t.id end
        end
    end
    local split = {}
    for ti in ipairs(tree) do split[#split + 1] = tostring(per[ti]) end
    return order, table.concat(split, "/")
end

function PK:ImportTalentString(str, name)
    local ranks, err = self:DecodeTalentString(str)
    if not ranks then self:Print(LF("Code de talents illisible : %s", tostring(err))); return false end
    local order, split = self:OrderFromRanks(ranks)
    if #order == 0 then self:Print(L("Code de talents vide.")); return false end
    self.char.importedBuilds = self.char.importedBuilds or {}
    local n = #self.char.importedBuilds + 1
    local id = "import_" .. n .. "_" .. (time and time() or n)
    table.insert(self.char.importedBuilds, 1, {
        id = id, name = name and name ~= "" and name or LF("Modèle importé %d", n), role = "", kind = "import", rec = false,
        split = split, summary = L("Modèle importé depuis un code de talents (guide ou ami)."), pros = {}, cons = {},
        tips = L("L'ordre des points est calculé par TaverneRoutes : arbre principal d'abord, palier par palier."),
        source = L("Code de talents importé"), order = order, imported = true,
    })
    self:SetTalentBuild(id)
    self:Print(LF("Modèle importé (%s, %d points) et choisi pour ce personnage.", split, #order))
    return true
end

function PK:RemoveImportedBuilds()
    self.char.importedBuilds = nil
    self.char.talentBuild = nil
    self:Print(L("Modèles importés supprimés."))
end

function PK:GetTalentBuild()
    local builds = self:GetTalentBuilds()
    local want = self.char and self.char.talentBuild
    for _, b in ipairs(builds) do if b.id == want then return b end end
    for _, b in ipairs(builds) do if b.rec then return b end end
    return builds[1]
end

function PK:SetTalentBuild(id)
    local avant = self.char.talentBuild
    self.char.talentBuild = id
    if avant ~= id and self.GearReset then self:GearReset() end
    if self.UpdateUI then self:UpdateUI() end
    self:UpdateTalentOverlay()
end

-- Points de talent non dépensés
function PK:UnspentTalentPoints()
    if traitsMode() then
        local cfg, tid = traitConfig(), treeID()
        if cfg and tid and C_Traits.GetTreeCurrencyInfo then
            local ok, list = pcall(C_Traits.GetTreeCurrencyInfo, cfg, tid, false)
            if ok and type(list) == "table" and list[1] and list[1].quantity then return list[1].quantity end
        end
    end
    if UnitCharacterPoints then
        local ok, n = pcall(UnitCharacterPoints, "player")
        if ok and n then return n end
    end
    if GetUnspentTalentPoints then
        local ok, n = pcall(GetUnspentTalentPoints)
        if ok and n then return n end
    end
    local lvl = UnitLevel("player") or 1
    local spent = 0
    for _, r in pairs(self:TalentState().ranks) do spent = spent + r end
    return math.max(0, lvl - 9 - spent)
end

-- État réel des talents du personnage : rangs, position (onglet, index) et icône de chaque talent
function PK:TalentState()
    local cls = myClass()
    local map = index(cls)
    local st = { ranks = {}, pos = {}, icons = {}, names = {}, spent = { 0, 0, 0 }, ok = false }
    if traitsMode() then
        local cfg = traitConfig()
        if not cfg then return st end
        for tab, data in ipairs((self.talentTrees or {})[cls] or {}) do
            for _, t in ipairs(data.talents) do
                local ok, info = pcall(C_Traits.GetNodeInfo, cfg, t.id)
                if ok and info and info.ID and info.ID ~= 0 then
                    local rank = info.currentRank or info.activeRank or info.ranksPurchased or 0
                    st.ranks[t.id], st.pos[t.id] = rank, { tab, t.id }
                    st.icons[t.id] = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(t.spell)
                    st.names[t.id] = GetSpellInfo and GetSpellInfo(t.spell)
                    st.spent[tab] = st.spent[tab] + rank
                    st.ok = true
                    if info.maxRanks and info.maxRanks ~= t.max then st.mismatch = true end
                end
            end
        end
        return st
    end
    if not (GetNumTalentTabs and GetTalentInfo) then return st end
    local tree = (self.talentTrees or {})[cls] or {}
    for tab = 1, math.min(GetNumTalentTabs() or 0, #tree) do
        local lookup = {}
        for _, t in ipairs(tree[tab].talents) do lookup[t.t .. ":" .. t.c] = t end
        for i = 1, (GetNumTalents and GetNumTalents(tab)) or 0 do
            local name, icon, tier, col, rank, maxRank = GetTalentInfo(tab, i)
            local t = tier and lookup[tier .. ":" .. col]
            if t then
                st.ranks[t.id], st.pos[t.id], st.icons[t.id], st.names[t.id] = rank or 0, { tab, i }, icon, name
                st.spent[tab] = st.spent[tab] + (rank or 0)
                st.ok = true
                if maxRank and maxRank ~= t.max then st.mismatch = true end
            end
        end
    end
    return st
end

-- Plan : points du modèle pas encore placés (dans l'ordre), rangs prévus à un niveau donné
function PK:TalentPlan(build, st, atLevel)
    build = build or self:GetTalentBuild()
    st = st or self:TalentState()
    local plan = { next = {}, target = {}, split = { 0, 0, 0 }, extra = {} }
    if not build then return plan end
    local map = index(myClass())
    local run = {}
    for k, id in ipairs(build.order) do
        local lvl = 9 + k
        run[id] = (run[id] or 0) + 1
        if not atLevel or lvl <= atLevel then
            plan.target[id] = run[id]
            local m = map[id]
            if m then plan.split[m.tab] = plan.split[m.tab] + 1 end
        end
        if (st.ranks[id] or 0) < run[id] then
            plan.next[#plan.next + 1] = { level = lvl, id = id, rank = run[id] }
        end
    end
    -- points placés hors du modèle
    for id, r in pairs(st.ranks) do
        if r > (run[id] or 0) then plan.extra[#plan.extra + 1] = id end
    end
    return plan
end

function PK:TalentName(id, st)
    local m = index(myClass())[id]
    -- nom de nos données dans la langue de l'addon (peut différer de celle du client), sinon celui du jeu
    return (m and L(m.talent.name)) or (st and st.names[id]) or LF("talent %s", tostring(id))
end

function PK:TalentTabName(tab)
    local tree = (self.talentTrees or {})[myClass()] or {}
    return tree[tab] and L(tree[tab].name) or LF("arbre %s", tostring(tab))
end

-- Ligne « prochain point » (fenêtre du guide, chat) ; nil s'il n'y a rien à placer
function PK:TalentAdvice()
    if not (self.db.talents and self.db.talents.enabled) then return nil end
    local unspent = self:UnspentTalentPoints()
    if unspent <= 0 then return nil end
    local build = self:GetTalentBuild()
    if not build then return nil end
    local st = self:TalentState()
    local plan = self:TalentPlan(build, st)
    local n = plan.next[1]
    if not n then return nil end
    local m = index(myClass())[n.id]
    local name, tabName = self:TalentName(n.id, st), self:TalentTabName(m.tab)
    local text
    if unspent > 1 and plan.next[2] then
        text = LF("%d points de talent à placer : %s (%s, rang %d/%d), puis %s", unspent, name, tabName, n.rank, m.talent.max,
            self:TalentName(plan.next[2].id, st))
    elseif unspent > 1 then
        text = LF("%d points de talent à placer : %s (%s, rang %d/%d)", unspent, name, tabName, n.rank, m.talent.max)
    else
        text = LF("1 point de talent à placer : %s (%s, rang %d/%d)", name, tabName, n.rank, m.talent.max)
    end
    return text, n, build
end

---------------------------------------------------------------------------
-- Fenêtre des talents du jeu : surbrillance du prochain point et panneau du modèle
---------------------------------------------------------------------------
local glow, side

local function selectedTab()
    if not TalentFrame then return nil end
    if PanelTemplates_GetSelectedTab then
        local ok, t = pcall(PanelTemplates_GetSelectedTab, TalentFrame)
        if ok and t then return t end
    end
    return TalentFrame.selectedTab
end

-- fenêtre des talents du jeu : TalentFrame (Classic) ou PlayerSpellsFrame (Forever, système moderne)
local function talentFrame()
    if TalentFrame and TalentFrame:IsShown() then return TalentFrame end
    if PlayerSpellsFrame and PlayerSpellsFrame:IsShown() then return PlayerSpellsFrame end
    return nil
end

-- Place un point (talent du modèle)
function PK:LearnTalentPoint(id)
    if traitsMode() then
        local cfg = traitConfig()
        if not cfg then return false end
        local ok = pcall(C_Traits.PurchaseRank, cfg, id)
        if ok and C_Traits.CommitConfig then pcall(C_Traits.CommitConfig, cfg) end
        return ok
    end
    local pos = self:TalentState().pos[id]
    if pos and LearnTalent then return pcall(LearnTalent, pos[1], pos[2]) end
    return false
end

local sideParent
-- Panneau du modèle à côté de la fenêtre des talents du jeu, à l'image de la page Talents du panneau central
-- (version A) : filet de la classe, modèle et spé, prochains points en lignes (le premier en or), boutons.
local SIDE_W = 230
local function classColor()
    local cls = myClass()
    local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(cls))
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls])
    if c and c.r then return { c.r, c.g, c.b, 1 } end
    return C.accent
end
local function createSide(parent)
    if side and sideParent == parent then return end
    if side then side:Hide() end
    sideParent = parent
    side = S.Panel(parent == TalentFrame and "TaverneRoutesTalentSide" or nil, parent, SIDE_W, 200)
    side:SetPoint("TOPLEFT", parent, "TOPRIGHT", parent == TalentFrame and -32 or 4, -14)
    side:SetFrameStrata("HIGH")
    side.brand = S.Text(side, "tiny", C.faint)
    side.brand:SetPoint("TOPLEFT", 12, -10)
    side.brand:SetText("TAVERNEROUTES")
    side.bar = S.Rect(side, classColor(), "ARTWORK")
    side.bar:SetSize(4, 28)
    side.bar:SetPoint("TOPLEFT", 10, -26)
    side.build = S.Text(side, "small", C.gold)
    side.build:SetPoint("TOPLEFT", 20, -26)
    side.build:SetWidth(SIDE_W - 30)
    side.build:SetWordWrap(false)
    side.spec = S.Text(side, "tiny", C.muted)
    side.spec:SetPoint("TOPLEFT", 20, -42)
    side.spec:SetWidth(SIDE_W - 30)
    side.spec:SetWordWrap(false)
    side.label = S.Section(side, L("PROCHAINS POINTS"))
    side.label:SetPoint("TOPLEFT", 10, -64)
    side.rows = {}
    for k = 1, 6 do
        local r = CreateFrame("Frame", nil, side)
        r:SetSize(SIDE_W - 20, 18)
        r:SetPoint("TOPLEFT", 10, -(80 + (k - 1) * 19))
        r.bg = S.Rect(r, { C.accent[1], C.accent[2], C.accent[3], 0.16 }, "BACKGROUND")
        r.bg:SetAllPoints(); r.bg:Hide()
        r.lvl = S.Text(r, "tiny", C.faint)
        r.lvl:SetPoint("LEFT", 6, 0); r.lvl:SetWidth(22); r.lvl:SetJustifyH("LEFT")
        r.name = S.Text(r, "small", C.muted)
        r.name:SetPoint("LEFT", 30, 0); r.name:SetPoint("RIGHT", -4, 0)
        r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
        side.rows[k] = r
    end
    side.note = S.Text(side, "tiny", C.warn)
    side.note:SetWidth(SIDE_W - 20)
    side.learn = S.Button(side, L("Apprendre ce point"), SIDE_W - 20, function()
        local _, n = PK:TalentAdvice()
        if n then PK:LearnTalentPoint(n.id) end
        C_Timer.After(0.3, function() PK:UpdateTalentOverlay() end)
    end, true, L("Place le point conseillé (le jeu te demande peut-être de confirmer)"))
    side.change = S.Button(side, L("Changer de modèle"), SIDE_W - 20, function() PK:ToggleHub("talents") end)
end

function PK:UpdateTalentOverlay()
    local tf = talentFrame()
    if not tf then return end
    if not (self.db.talents and self.db.talents.overlay) then
        if glow then glow:Hide() end
        if side then side:Hide() end
        return
    end
    createSide(tf)
    local build = self:GetTalentBuild()
    if not build then side:Hide(); return end
    local st = self:TalentState()
    local plan = self:TalentPlan(build, st)
    side:Show()
    side.bar:SetColorTexture(unpack(classColor()))
    side.build:SetText(L(build.name))
    local main = self.TalentMainTab and self.TalentMainTab(build) or 1
    side.spec:SetText(self:TalentTabName(main) .. "  ·  " .. build.split)
    local y = 80
    for k, r in ipairs(side.rows) do
        local n = plan.next[k]
        if n then
            local m = index(myClass())[n.id]
            local first = k == 1
            r.bg:SetShown(first)
            r.lvl:SetText(tostring(n.level))
            r.lvl:SetTextColor((first and C.gold or C.faint)[1], (first and C.gold or C.faint)[2], (first and C.gold or C.faint)[3])
            r.name:SetText(self:TalentName(n.id, st) .. S.Color(C.faint, "  " .. n.rank .. "/" .. (m and m.talent.max or n.rank)))
            r.name:SetTextColor((first and C.gold or C.muted)[1], (first and C.gold or C.muted)[2], (first and C.gold or C.muted)[3])
            r:Show()
            y = y + 19
        elseif k == 1 then
            r.bg:Hide(); r.lvl:SetText(""); r.name:SetText(S.Color(C.success, L("Modèle complet."))); r:Show()
            y = y + 19
        else
            r:Hide()
        end
    end
    side.note:ClearAllPoints(); side.note:SetPoint("TOPLEFT", side, "TOPLEFT", 10, -(y + 4))
    if #plan.extra > 0 then
        side.note:SetText(LF("%d talent(s) hors du modèle.", #plan.extra)); side.note:Show()
        y = y + 4 + side.note:GetStringHeight()
    else
        side.note:SetText(""); side.note:Hide()
    end
    y = y + 10
    local unspent = self:UnspentTalentPoints()
    side.learn:ClearAllPoints(); side.learn:SetPoint("TOPLEFT", side, "TOPLEFT", 10, -y)
    side.learn:SetShown(unspent > 0 and plan.next[1] ~= nil)
    if side.learn:IsShown() then y = y + 28 end
    side.change:ClearAllPoints(); side.change:SetPoint("TOPLEFT", side, "TOPLEFT", 10, -y)
    side:SetHeight(y + 34)

    -- surbrillance du bouton du prochain talent (onglet affiché seulement)
    local n = plan.next[1]
    local pos = n and st.pos[n.id]
    local btn
    if tf == TalentFrame and pos and pos[1] == selectedTab() then
        for i = 1, 40 do
            local b = _G["TalentFrameTalent" .. i]
            if not b then break end
            if b:GetID() == pos[2] and b:IsShown() then btn = b break end
        end
    elseif tf == PlayerSpellsFrame and n then
        -- Forever : bouton du nœud dans l'arbre du jeu
        local tframe = PlayerSpellsFrame.TalentsFrame
        if tframe and tframe.GetTalentButtonByNodeID then
            local ok, b = pcall(tframe.GetTalentButtonByNodeID, tframe, n.id)
            if ok and b and b.IsVisible and b:IsVisible() then btn = b end
        end
    end
    if btn and unspent > 0 then
        if not glow then
            glow = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
            glow:SetFrameStrata("HIGH")
            S.Skin(glow, { C.gold[1], C.gold[2], C.gold[3], 0.15 }, { C.gold[1], C.gold[2], C.gold[3], 1 })
        end
        glow:SetParent(tf); glow:SetFrameStrata("HIGH")
        glow:ClearAllPoints()
        glow:SetPoint("TOPLEFT", btn, "TOPLEFT", -3, 3)
        glow:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 3, -3)
        glow:Show()
    elseif glow then
        glow:Hide()
    end
end

local hooked
local function hookTalentFrame()
    if hooked or not TalentFrame then return end
    hooked = true
    TalentFrame:HookScript("OnShow", function() PK:UpdateTalentOverlay() end)
    if hooksecurefunc and TalentFrame_Update then
        hooksecurefunc("TalentFrame_Update", function() PK:UpdateTalentOverlay() end)
    end
end

local hookedSpells
local function hookPlayerSpells()
    if hookedSpells or not PlayerSpellsFrame then return end
    hookedSpells = true
    PlayerSpellsFrame:HookScript("OnShow", function() C_Timer.After(0.1, function() PK:UpdateTalentOverlay() end) end)
    PlayerSpellsFrame:HookScript("OnHide", function() if side and sideParent == PlayerSpellsFrame then side:Hide() end end)
end

PK:On("ADDON_LOADED", function(_, name)
    if name == "Blizzard_TalentUI" then hookTalentFrame() end
    if name == "Blizzard_PlayerSpells" then hookPlayerSpells() end
end)

PK:OnInit(function()
    PK.db.talents = PK.db.talents or {}
    if PK.db.talents.enabled == nil then PK.db.talents.enabled = true end
    if PK.db.talents.overlay == nil then PK.db.talents.overlay = true end
    hookTalentFrame()
    hookPlayerSpells()
end)

local function refresh()
    C_Timer.After(0.3, function()
        PK:UpdateTalentOverlay()
        if PK.UpdateUI then PK:UpdateUI() end
    end)
end
PK:On("CHARACTER_POINTS_CHANGED", refresh)
PK:On("TRAIT_CONFIG_UPDATED", refresh)
PK:On("TRAIT_TREE_CURRENCY_INFO_UPDATED", refresh)
PK:On("PLAYER_LEVEL_UP", function()
    C_Timer.After(1, function()
        local text = PK:TalentAdvice()
        if text then PK:Notify(S.Color(C.gold, text), "talents") end
    end)
end)
