-- TaverneRoutes - Suivi des métiers : détection des métiers du personnage (ou choix manuel), conseils de montée
-- par tranche (où récolter, quoi fabriquer, composants dans les sacs), maîtres et paliers, métiers conseillés
local _, PK = ...
local L, LF = PK.L, PK.LF

local PROFS = {
    MINING = { fr = "Minage", en = "Mining", kind = "gather" },
    HERBALISM = { fr = "Herboristerie", en = "Herbalism", kind = "gather" },
    SKINNING = { fr = "Dépeçage", en = "Skinning", kind = "skin" },
    ALCHEMY = { fr = "Alchimie", en = "Alchemy", kind = "craft" },
    BLACKSMITHING = { fr = "Forge", en = "Blacksmithing", kind = "craft" },
    ENCHANTING = { fr = "Enchantement", en = "Enchanting", kind = "craft" },
    ENGINEERING = { fr = "Ingénierie", en = "Engineering", kind = "craft" },
    LEATHERWORKING = { fr = "Travail du cuir", en = "Leatherworking", kind = "craft" },
    TAILORING = { fr = "Couture", en = "Tailoring", kind = "craft" },
    COOKING = { fr = "Cuisine", en = "Cooking", kind = "craft", secondary = true },
    FIRSTAID = { fr = "Secourisme", en = "First Aid", kind = "craft", secondary = true },
    FISHING = { fr = "Pêche", en = "Fishing", kind = "fish", secondary = true },
}
local ORDER = { "MINING", "HERBALISM", "SKINNING", "ALCHEMY", "BLACKSMITHING", "ENCHANTING", "ENGINEERING",
                "LEATHERWORKING", "TAILORING", "FIRSTAID", "COOKING", "FISHING" }
PK.PROFS = PROFS

-- Noms affichés, traduits à l'affichage (p.fr reste la clé française : alias de saisie, détection)
local function profName(token)
    local t = { MINING = L("Minage"), HERBALISM = L("Herboristerie"), SKINNING = L("Dépeçage"), ALCHEMY = L("Alchimie"),
                BLACKSMITHING = L("Forge"), ENCHANTING = L("Enchantement"), ENGINEERING = L("Ingénierie"),
                LEATHERWORKING = L("Travail du cuir"), TAILORING = L("Couture"), COOKING = L("Cuisine"),
                FIRSTAID = L("Secourisme"), FISHING = L("Pêche") }
    return t[token] or (PROFS[token] and PROFS[token].fr) or tostring(token)
end
PK.ProfName = profName

local function simplify(s)
    s = string.lower(s or "")
    return (s:gsub("é", "e"):gsub("è", "e"):gsub("ê", "e"):gsub("ç", "c"):gsub("[%s%-']", ""))
end
local ALIASES, EXACT = {}, {}
for token, p in pairs(PROFS) do
    ALIASES[simplify(p.fr)] = token; ALIASES[simplify(p.en)] = token; ALIASES[simplify(token)] = token
    EXACT[p.fr] = token; EXACT[p.en] = token   -- détection : nom exact du métier seulement
end
local PROF_MAX = { [75] = true, [150] = true, [225] = true, [300] = true }
ALIASES["mine"], ALIASES["herbo"], ALIASES["depecage"], ALIASES["alchi"], ALIASES["inge"] = "MINING", "HERBALISM", "SKINNING", "ALCHEMY", "ENGINEERING"
ALIASES["enchant"], ALIASES["cuir"], ALIASES["tdc"], ALIASES["secou"], ALIASES["peche"] = "ENCHANTING", "LEATHERWORKING", "LEATHERWORKING", "FIRSTAID", "FISHING"
function PK:ParseProfession(s) return ALIASES[simplify(s)] end
-- client dans une autre langue : nom du métier traduit (détection et saisie), une fois la langue choisie
PK:OnInit(function()
    for token in pairs(PROFS) do
        local name = profName(token)
        EXACT[name] = EXACT[name] or token
        ALIASES[simplify(name)] = ALIASES[simplify(name)] or token
    end
end)

-- paliers : plafond -> rang, rang suivant, niveau requis pour le suivant
local CAPS = { [75] = { "Apprenti", "Compagnon", 10 }, [150] = { "Compagnon", "Expert", 20 },
               [225] = { "Expert", "Artisan", 35 }, [300] = { "Artisan" } }
local RANK_OK = { Compagnon = { Compagnon = true, Expert = true, Artisan = true },
                  Expert = { Expert = true, Artisan = true }, Artisan = { Artisan = true } }
-- rang affiché (les rangs ci-dessus et ceux des données restent des clés françaises)
local function rankName(rank)
    local t = { Apprenti = L("Apprenti"), Compagnon = L("Compagnon"), Expert = L("Expert"), Artisan = L("Artisan") }
    return t[rank] or L(rank)
end

-- métiers secondaires : Expert et Artisan ne s'apprennent pas chez le maître
-- (textes construits à l'affichage, pour être traduits dans la langue choisie)
local function secondaryNext(token, max)
    local t = {
        COOKING = { [150] = L("Expert : livre « Livre de cuisine d'expert », vendu par Shandrina (Orneval, Alliance/Horde) ou les marchands de Gadgetzan."),
                    [225] = L("Artisan : quête de Dirge Quikcleave à Gadgetzan (Tanaris), niveau 35.") },
        FIRSTAID = { [150] = L("Expert : livre « Secourisme d'expert - Sous les bandages », Deneb Walker (Stromgarde, Arathi) pour l'Alliance, Balai Lok'Wein (Marécage d'Âprefange) pour la Horde."),
                     [225] = L("Artisan : quête de triage à Theramore (Alliance) ou Trépas-d'Orgrim (Horde), niveau 35.") },
        FISHING = { [150] = L("Expert : livre « Pêche d'expert - Le bar et vous », Vieil homme Heming à Baie-du-Butin (Strangleronce)."),
                    [225] = L("Artisan : quête de Nat Pagle (Marécage d'Âprefange), avec la compétence 225.") },
    }
    return t[token] and t[token][max]
end

local function smeltTips()
    return {
        { 1, 65, L("Fonds aussi le minerai de cuivre (barres de cuivre) : chaque barre peut rapporter un point.") },
        { 65, 125, L("Fonds l'étain et le bronze (cuivre + étain) et l'argent dès 75 pour des points faciles.") },
        { 125, 175, L("Fer : fusion apprise à 125 chez le maître. L'or (155) et l'acier (165, fer + charbon) donnent aussi des points.") },
        { 175, 245, L("Fonds le mithril (175) et le vrai-argent (230).") },
        { 245, 300, L("Fonds le thorium (250).") },
    }
end

local FISH_BANDS = { { 1, 75, 1, 10 }, { 75, 150, 10, 20 }, { 150, 225, 20, 30 }, { 225, 300, 30, 45 } }

PK:OnInit(function()
    PK.db.prof = PK.db.prof or {}
    if PK.db.prof.shown == nil then PK.db.prof.shown = false end
    PK.db.prof.collapsed = PK.db.prof.collapsed or {}
    PK.char.profs = PK.char.profs or {}
    -- une ancienne détection confondait l'armure « Cuir » avec le Travail du cuir : on repart de la détection
    if not PK.char.profsV2 then wipe(PK.char.profs); PK.char.profsV2 = true end
end)

---------------------------------------------------------------------------
-- Détection
---------------------------------------------------------------------------
-- Métiers connus : [token] = { rank, max }
function PK:ScanProfessions()
    local found = {}
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank, _, _, max = GetSkillLineInfo(i)
            -- nom exact + plafond de métier (75/150/225/300) : évite « Cuir » (armure), les armes, etc.
            local token = name and not isHeader and EXACT[name]
            -- plafond habituel (75/150/225/300) ; sur Forever certains plafonds diffèrent : le nom exact suffit alors
            if token and (PROF_MAX[max or 0] or ((max or 0) > 0 and (max or 0) <= 300)) then found[token] = { rank = rank or 0, max = max } end
        end
    elseif self.ProfessionsFallback then
        for _, p in ipairs(self.ProfessionsFallback()) do
            local token = EXACT[p[1]]
            if token then found[token] = { rank = p[2] or 0, max = p[3] } end
        end
    end
    self.profKnown = found
    return found
end

-- Métiers suivis : ceux choisis à la main, sinon ceux du personnage
function PK:GetTrackedProfessions()
    local known = self:ScanProfessions()
    local list = {}
    if #self.char.profs > 0 then
        for _, t in ipairs(self.char.profs) do list[#list + 1] = t end
    else
        for _, t in ipairs(ORDER) do if known[t] then list[#list + 1] = t end end
    end
    return list
end

function PK:AddProfession(token)
    token = PROFS[token] and token or self:ParseProfession(token or "")
    if not token then return false end
    if #self.char.profs == 0 then
        for _, t in ipairs(self:GetTrackedProfessions()) do self.char.profs[#self.char.profs + 1] = t end
    end
    if not tContains(self.char.profs, token) then self.char.profs[#self.char.profs + 1] = token end
    self:UpdateProfFrame()
    return token
end

function PK:RemoveProfession(token)
    token = PROFS[token] and token or self:ParseProfession(token or "")
    if not token then return false end
    if #self.char.profs == 0 then
        for _, t in ipairs(self:GetTrackedProfessions()) do self.char.profs[#self.char.profs + 1] = t end
    end
    for i, t in ipairs(self.char.profs) do if t == token then table.remove(self.char.profs, i) end end
    self:UpdateProfFrame()
    return token
end

---------------------------------------------------------------------------
-- Conseils
---------------------------------------------------------------------------
local function myFaction() return UnitFactionGroup("player") == "Horde" and "H" or "A" end

local function zoneOK(map)
    local z = PK.profZones and PK.profZones[map]
    if not z then return false end
    if z[3] ~= "C" and z[3] ~= myFaction() then return false end
    -- Hardcore : pas plus de 2 niveaux au-dessus de toi ; mode normal : 6
    return z[1] <= (UnitLevel("player") or 1) + (PK:IsHardcore() and 2 or 6)
end

local function zoneName(map)
    local z = PK.profZones and PK.profZones[map]
    return z and L(z[4]) or tostring(map)
end

function PK:ItemName(id)
    local name = GetItemInfo and GetItemInfo(id)
    return name or (self.profItemNames and self.profItemNames[id] and L(self.profItemNames[id])) or LF("objet %s", tostring(id))
end

local function itemLink(id)
    local link = GetItemInfo and select(2, GetItemInfo(id))
    return link or ("[" .. PK:ItemName(id) .. "]")
end

local function bagCount(id) return GetItemCount and GetItemCount(id, true) or 0 end

-- Maître le plus proche ayant le rang demandé (nil = n'importe lequel)
function PK:NearestProfTrainer(token, rank)
    local list = self.profTrainers and self.profTrainers[token]
    if not list then return nil end
    local fac = myFaction()
    local cont, px, py = self:GetPlayerWorldPos()
    local best, bestDist, fallback
    for _, t in ipairs(list) do
        local okFac = t[6] == "AH" or t[6] == fac
        local okRank = not rank or t[2] == "" or (RANK_OK[rank] and RANK_OK[rank][t[2]])
        if okFac and okRank then
            fallback = fallback or t
            local c, pos = C_Map.GetWorldPosFromMapPos(t[3], CreateVector2D(t[4] / 100, t[5] / 100))
            if c and pos and cont == c then
                local wx, wy = pos:GetXY()
                local d = math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2)
                if not bestDist or d < bestDist then best, bestDist = t, d end
            end
        end
    end
    return best or fallback, bestDist
end

local function trainerLine(t)
    local place = (PK.profMapNames and PK.profMapNames[t[3]] and L(PK.profMapNames[t[3]])) or zoneName(t[3])
    local rank = t[2] ~= "" and (" " .. string.lower(rankName(t[2]))) or ""
    return string.format("%s%s (%s, %.0f, %.0f)", L(t[1]), rank, place, t[4], t[5])
end

-- WoW Forever : entrée la plus proche d'une liste { ..., carte, x, y } (indices des coordonnées donnés)
local function nearestEntry(list, fi, mi)
    local fac = myFaction()
    local cont, px, py = PK:GetPlayerWorldPos()
    local best, bestDist, fallback
    for _, e in ipairs(list or {}) do
        if e[fi] == fac and (e[mi] or 0) > 0 then
            fallback = fallback or e
            local c, pos = C_Map.GetWorldPosFromMapPos(e[mi], CreateVector2D(e[mi + 1] / 100, e[mi + 2] / 100))
            if c and pos and cont == c then
                local wx, wy = pos:GetXY()
                local d = math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2)
                if not bestDist or d < bestDist then best, bestDist = e, d end
            end
        end
    end
    return best or fallback
end

local function placeName(map) return (PK.profMapNames and PK.profMapNames[map] and L(PK.profMapNames[map])) or zoneName(map) end

-- Conseils propres à WoW Forever : quête Camping 101 du métier, objet de camp, nourriture
function PK:ForeverProfessionAdvice(token, known, add)
    if not self.flavor then return end
    local lvl = UnitLevel("player") or 1
    local list = self.profCamping and self.profCamping[token]
    if list and lvl >= 4 then
        local done = false
        for _, e in ipairs(list) do if self:IsTurnedIn(e[1]) then done = true end end
        -- objet de camp déjà obtenu (récompense de la quête, ou fabriqué) : plus de rappel
        for _, id in ipairs(self.profCampItem and self.profCampItem[token] or {}) do
            local n = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id, true)) or (GetItemCount and GetItemCount(id, true)) or 0
            if n > 0 then done = true end
        end
        local inLog = false
        for _, e in ipairs(list) do if self.questLog[e[1]] then inLog = e end end
        if inLog then
            add(LF("Camping 101 : va voir %s (%s, %.0f, %.0f) : XP et objet de camp.", L(inLog[7]), placeName(inLog[8]), inLog[9], inLog[10]),
                "|cffffd100", { inLog[8], inLog[9], inLog[10], L(inLog[7]) })
        elseif not done and (known or token == "COOKING") then
            local goDone = false
            for _, g in ipairs(self.profGreatOutdoors or {}) do if self:IsTurnedIn(g[1]) then goDone = true end end
            if not goDone then
                -- « The Great Outdoors » : une par race (Kaga Wildhoof pour les Taurens, Eleanor pour les Réprouvés…)
                local _, myRace = UnitRace("player")
                local mine = {}
                for _, e in ipairs(self.profGreatOutdoors or {}) do
                    if not e.races or (myRace and ("," .. e.races .. ","):find("," .. myRace .. ",", 1, true)) then mine[#mine + 1] = e end
                end
                local g = nearestEntry(#mine > 0 and mine or self.profGreatOutdoors, 2, 4)
                if g then
                    add(LF("Camping 101 (XP) : d'abord « The Great Outdoors » chez %s (%s, %.0f, %.0f), près de son feu de camp.",
                        L(g[3]), placeName(g[4]), g[5], g[6]), "|cffffd100", { g[4], g[5], g[6], L(g[3]) })
                end
            else
                local e = nearestEntry(list, 2, 4) or nearestEntry(list, 2, 8)
                if e then
                    local who = e[3] and string.format("%s (%s, %.0f, %.0f)", L(e[3]), placeName(e[4]), e[5], e[6])
                        or string.format("%s (%s)", L(e[7]), placeName(e[8]))
                    add(LF("Camping 101 (XP) : une quête par métier, ouverte à toute ta faction. Celle-ci : prends-la chez %s, puis va voir %s.", who, L(e[7])), "|cffffd100",
                        e[3] and { e[4], e[5], e[6], L(e[3]) } or { e[8], e[9], e[10], L(e[7]) })
                end
            end
        end
    end
    if not known then return end
    local rank = known.rank or 0
    if token == "COOKING" then
        add(L("Forever : mange assis 10 s -> « Bien nourri » 15 min ; les plats cuisinés donnent des stats, certains +5 % d'XP sur les monstres."), "|cff999999")
        if rank < 90 then add(L("Kit de feu de camp (Cuisine 1) : campement pour le groupe (repos, réparations, bonus d'1 h). Compagnon à 90, Expert à 200."), "|cff999999") end
    elseif rank < 20 and token ~= "FISHING" then
        add(L("Niveau 20 du métier : premier objet de camp (bonus d'1 h pour le groupe), appris auprès du maître."), "|cff999999")
    end
end

-- Lignes de conseil d'un métier : { text, color, focus = { map, x, y, label } }
function PK:ProfessionAdvice(token)
    local p = PROFS[token]
    local known = self:ScanProfessions()[token]
    local out = {}
    local function add(text, color, focus) out[#out + 1] = { text = text, color = color, focus = focus } end
    local lvl = UnitLevel("player") or 1
    if not known then
        local t = self:NearestProfTrainer(token)
        add(t and LF("Pas encore appris : va voir un maître : %s.", trainerLine(t)) or L("Pas encore appris : va voir un maître."),
            "|cffffd100", t and { t[3], t[4], t[5], L(t[1]) })
        self:ForeverProfessionAdvice(token, nil, add)
        return out, nil
    end
    local rank, max = known.rank, known.max
    -- palier de maître
    local cap = CAPS[max]
    if cap and cap[2] and rank >= max - 25 then
        if p.secondary and secondaryNext(token, max) then
            add(secondaryNext(token, max), "|cffffd100")
        elseif lvl < cap[3] then
            add(LF("Plafond %d : %s au niveau %d (tu es %d).", max, rankName(cap[2]), cap[3], lvl), "|cffffd100")
        else
            local t = self:NearestProfTrainer(token, cap[2])
            add(LF("Plafond %d : apprends %s chez %s.", max, rankName(cap[2]), t and trainerLine(t) or L("un maître")),
                "|cffffd100", t and { t[3], t[4], t[5], L(t[1]) })
        end
    end
    self:ForeverProfessionAdvice(token, known, add)
    if rank >= 300 then add(L("Compétence maximale."), "|cff40ff40"); return out, known end

    if p.kind == "gather" then
        for _, b in ipairs((self.profGather or {})[token] or {}) do
            if rank >= b.lo and rank < b.hi or (b.hi == 300 and rank >= b.lo) then
                add(LF("%s jusqu'à %d.", L(b.label), b.hi), "|cffffffff")
                local here = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
                -- priorité : la zone où tu es, puis les zones de ta route, puis les plus denses
                local onRoute = {}
                for _, id in ipairs(self:GetRaceChain()) do
                    local g = self.guides[id]
                    if g then onRoute[g.map] = true end
                end
                local zones = {}
                for _, z in ipairs(b.zones) do zones[#zones + 1] = z end
                local function prio(z) return (z.map == here and 0) or (onRoute[z.map] and 1) or 2 end
                table.sort(zones, function(x, y)
                    if prio(x) ~= prio(y) then return prio(x) < prio(y) end
                    return x.count > y.count
                end)
                local shown = 0
                for _, z in ipairs(zones) do
                    if zoneOK(z.map) and shown < 3 then
                        shown = shown + 1
                        local s = z.spots[1]
                        local mark = z.map == here and (" " .. L("|cff40ff40(tu y es)|r")) or ""
                        add("  " .. LF("%s : zone dense vers %.0f, %.0f%s", zoneName(z.map), s[1], s[2], mark),
                            "|cffcccccc", { z.map, s[1], s[2], L(b.label) })
                    end
                end
                if shown == 0 then add("  " .. L("Aucune zone sûre à ton niveau : monte de niveau d'abord."), "|cffff8040") end
                break
            end
        end
        if token == "MINING" then
            for _, s in ipairs(smeltTips()) do
                if rank >= s[1] and rank < s[2] then add(s[3], "|cff999999") end
            end
        end
    elseif p.kind == "skin" then
        local maxLvl = rank < 100 and math.floor(10 + rank / 10) or math.floor(rank / 5)
        add(LF("Dépèce les bêtes jusqu'au niveau %d (celles de %d-%d donnent le plus de points).",
            maxLvl, math.max(1, maxLvl - 3), maxLvl), "|cffffffff")
        local shown = {}
        for map, z in pairs(self.profZones or {}) do
            if zoneOK(map) and z[1] <= maxLvl and z[2] >= maxLvl - 2 and #shown < 3 then shown[#shown + 1] = zoneName(map) end
        end
        if #shown > 0 then add("  " .. LF("Zones : %s", table.concat(shown, ", ")), "|cffcccccc") end
    elseif p.kind == "fish" then
        for _, band in ipairs(FISH_BANDS) do
            if rank >= band[1] and rank < band[2] then
                local shown = {}
                for map, z in pairs(self.profZones or {}) do
                    if zoneOK(map) and z[1] >= band[3] and z[1] < band[4] and #shown < 4 then shown[#shown + 1] = zoneName(map) end
                end
                table.sort(shown)
                add(LF("Pêche jusqu'à %d dans les zones de niveau %d-%d.", band[2], band[3], band[4]), "|cffffffff")
                if #shown > 0 then add("  " .. LF("Par exemple : %s", table.concat(shown, ", ")), "|cffcccccc") end
                add("  " .. L("Une canne et des appâts aident (marchand de pêche) ; chaque prise peut rapporter un point."), "|cff999999")
            end
        end
    else -- artisanat
        local steps = (self.profCraft or {})[token]
        if not steps then
            add(L("Parcours de montée non disponible pour ce métier."), "|cff999999")
        else
            local fac = myFaction() == "H" and "Horde" or "Alliance"
            -- étapes qui couvrent la compétence : celle de ta faction d'abord, les autres en variante
            local cur, nxt, others = nil, nil, {}
            for _, s in ipairs(steps) do
                if (not s.faction or s.faction == fac) and rank >= s.lo and rank < s.hi then
                    if not cur or (s.faction and not cur.faction) then
                        if cur then others[#others + 1] = cur end
                        cur = s
                    else
                        others[#others + 1] = s
                    end
                end
            end
            if cur then
                for _, s in ipairs(steps) do
                    if (not s.faction or s.faction == fac) and s.lo >= cur.hi and (not nxt or s.lo < nxt.lo) then nxt = s end
                end
            end
            if cur and cur.untested then
                add(LF("Au-delà de 225 : parcours non testé sur la bêta de %s, à vérifier en jeu.", self.flavor or "Forever"), "|cffff8040")
            end
            if cur then
                local left = math.max(1, math.ceil(cur.count * (cur.hi - rank) / math.max(1, cur.hi - cur.lo)))
                local what = cur.item and itemLink(cur.item) or LF("« %s »", cur.spell and L(cur.spell) or "?")
                add(LF("Fabrique %d x %s jusqu'à %d.", left, what, cur.hi), "|cffffffff")
                if cur.mats then
                    local parts = {}
                    for _, m in ipairs(cur.mats) do
                        local need, have = m[2] * left, bagCount(m[1])
                        local col = have >= need and "|cff40ff40" or "|cffff8080"
                        parts[#parts + 1] = string.format("%s%d/%d|r %s", col, have, need, PK:ItemName(m[1]))
                    end
                    add("  " .. LF("Composants : %s", table.concat(parts, ", ")), "|cffcccccc")
                end
                if cur.recipe then add("  " .. LF("À apprendre d'abord : %s", PK:ItemName(cur.recipe)), "|cffffd100") end
                if cur.train then
                    -- recette de maître : rappel tant qu'elle n'est pas connue
                    local known = (IsPlayerSpell and IsPlayerSpell(cur.train)) or (IsSpellKnown and IsSpellKnown(cur.train))
                    if not known then
                        add("  " .. L("Recette de maître : si tu ne l'as pas, apprends-la chez un maître du métier (elle ne s'achète pas)."), "|cffffd100")
                    end
                end
                if cur.note then add("  " .. L(cur.note), "|cff999999") end
                if cur.alt then
                    local names = {}
                    for _, a in ipairs(cur.alt) do names[#names + 1] = PK:ItemName(a) end
                    add("  " .. LF("Sinon : %s", table.concat(names, ", ")), "|cff999999")
                end
                for _, o in ipairs(others) do
                    add("  " .. LF("Ou : %s (jusqu'à %d)", o.item and PK:ItemName(o.item) or (o.spell and L(o.spell) or "?"), o.hi), "|cff999999")
                end
                if nxt then
                    local nwhat = nxt.item and PK:ItemName(nxt.item) or (nxt.spell and L(nxt.spell) or "?")
                    add(LF("Ensuite (%d) : %s", nxt.lo, nwhat), "|cff888888")
                end
            end
        end
    end
    return out, known
end

---------------------------------------------------------------------------
-- Métiers conseillés selon la classe et le rôle
---------------------------------------------------------------------------
-- (construit à l'affichage, pour que les descriptions soient traduites)
local function adviceTable()
    return {
        WARRIOR = { { "MINING", "BLACKSMITHING", L("armes et armures en plaques/mailles, pierres à aiguiser") },
                    { "MINING", "ENGINEERING", L("grenades et mannequins : le meilleur outil de survie") } },
        PALADIN = { { "MINING", "BLACKSMITHING", L("armes et armures, pierres à aiguiser") },
                    { "HERBALISM", "ALCHEMY", L("potions de soin et de mana, élixirs (idéal en soigneur)") } },
        HUNTER = { { "MINING", "ENGINEERING", L("lunettes de visée, grenades, mannequin : survie et dégâts") },
                   { "SKINNING", "LEATHERWORKING", L("carquois/gibernes et armure en cuir") } },
        ROGUE = { { "MINING", "ENGINEERING", L("grenades et filets : contrôle et fuite") },
                  { "SKINNING", "LEATHERWORKING", L("armure en cuir et nécessaires d'armure") } },
        PRIEST = { { "TAILORING", "ENCHANTING", L("robes et sacs, enchantements") },
                   { "HERBALISM", "ALCHEMY", L("potions de mana et de soin, élixirs") } },
        MAGE = { { "TAILORING", "ENCHANTING", L("robes et sacs, enchantements") },
                 { "HERBALISM", "ALCHEMY", L("potions de mana et de soin, élixirs") } },
        WARLOCK = { { "TAILORING", "ENCHANTING", L("robes et sacs, enchantements") },
                    { "HERBALISM", "ALCHEMY", L("potions de mana et de soin, élixirs") } },
        SHAMAN = { { "MINING", "ENGINEERING", L("grenades et mannequin : survie") },
                   { "SKINNING", "LEATHERWORKING", L("armure en cuir (mailles au 40)") } },
        DRUID = { { "HERBALISM", "ALCHEMY", L("potions et élixirs (idéal en soigneur)") },
                  { "SKINNING", "LEATHERWORKING", L("armure en cuir pour l'ours et le félin") } },
    }
end
function PK:RecommendedProfessions()
    local cls = select(2, UnitClass("player"))
    local list = {}
    for _, a in ipairs(adviceTable()[cls] or {}) do list[#list + 1] = a end
    -- un soigneur passe l'alchimie en premier
    if self.GetMyRole and self:GetMyRole() == "HEAL" then
        table.sort(list, function(x, y) return (x[2] == "ALCHEMY" and 0 or 1) < (y[2] == "ALCHEMY" and 0 or 1) end)
    end
    return list
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local frame, rowPool = nil, {}
local WIDTH = 330

local function getRow(i)
    if rowPool[i] then return rowPool[i] end
    local r = CreateFrame("Button", nil, frame)
    r:SetHeight(14)
    r.hl = PK.S.Rect(r, PK.S.C.hover, "BACKGROUND")
    r.hl:SetAllPoints(); r.hl:Hide()
    r.text = PK.S.Text(r, "small", PK.S.C.text)
    r.text:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if self.onRightClick then self.onRightClick() end
        elseif self.onClick then
            self.onClick()
        end
    end)
    r:SetScript("OnEnter", function(self)
        if self.onClick then self.hl:Show() end
        if self.tip then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.tip, 1, 1, 1, 1, true); GameTooltip:Show() end
    end)
    r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
    rowPool[i] = r
    return r
end

local function create()
    local S = PK.S
    frame = S.Panel("TaverneRoutesProfFrame", UIParent, WIDTH, 60)
    local pt = PK.db.prof.point
    if pt then frame:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else frame:SetPoint("LEFT", UIParent, "LEFT", 40, 80) end
    S.Draggable(frame, function(p, rp, x, y) PK.db.prof.point = { p, rp, x, y } end)
    PK.profFrame = frame
    frame.pkBodyTop = 34
    frame.pkRestore = function()
        frame:ClearAllPoints()
        local p = PK.db.prof.point
        if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else frame:SetPoint("LEFT", UIParent, "LEFT", 40, 80) end
    end
    local head = S.Header(frame, L("Métiers"), 26)
    frame.pkChrome = { head }
    head.title:SetFontObject(S.Fonts.small)
    frame.title = head.title
    local close = head:AddButton(S.IconButton(head, "x", L("Masquer (menu > Métiers pour la réafficher)"),
        function() PK.db.prof.shown = false; PK:UpdateProfFrame() end, 20))
    frame.fold = head:AddButton(S.IconButton(head, "–", L("Replier / déplier"), function()
        PK.db.prof.folded = not PK.db.prof.folded
        PK:UpdateProfFrame()
    end, 20))
    frame.fold.SetText = function(self, t) self.label:SetText(t == "-" and "–" or t) end
    frame.cfg = head:AddButton(S.IconButton(head, "+", L("Choisir les métiers suivis"), function() PK:ToggleHub("prof") end, 20))
end

function PK:UpdateProfFrame()
    if not self.db or not self.db.prof then return end
    local docked = self.IsDocked and self:IsDocked("prof")
    if (docked and not self:TabShown("prof")) or (not docked and not self.db.prof.shown) then
        if frame then frame:Hide() end
        return
    end
    if not frame then create() end
    frame:Show()
    local folded = self.db.prof.folded and not docked
    local WIDTH = frame:GetWidth()
    frame.fold:SetText(folded and "+" or "-")
    self:ScanProfessions()
    local lines = {}
    local function add(text, onClick, tip, onRightClick)
        lines[#lines + 1] = { text = text, onClick = onClick, tip = tip, onRightClick = onRightClick }
    end
    if not folded then
        local tracked = self:GetTrackedProfessions()
        for _, token in ipairs(tracked) do
            local p = PROFS[token]
            local k = (self.profKnown or {})[token]
            local collapsed = self.db.prof.collapsed[token]
            local head = string.format("%s %s%s", collapsed and "+" or "–", profName(token),
                k and string.format("  |cff9da3b0%d / %d|r", k.rank, k.max) or ("  |cff707784" .. L("(à apprendre)") .. "|r"))
            add("|cffe0a23b" .. head .. "|r", function()
                self.db.prof.collapsed[token] = not self.db.prof.collapsed[token]; self:UpdateProfFrame()
            end, L("Clic : replier / déplier\nClic droit : ne plus suivre ce métier"), function()
                self:RemoveProfession(token)
                self:Print(LF("Métier retiré du suivi : %s (/tr metiers auto pour revenir à la détection).", profName(token)))
            end)
            if not collapsed then
                for _, a in ipairs((self:ProfessionAdvice(token))) do
                    local f = a.focus
                    add((a.color or "") .. a.text .. "|r", f and function() self:SetFocus(f[1], f[2], f[3], f[4]) end,
                        f and L("Clic : la flèche te guide jusque-là") or nil)
                end
            end
        end
        if #tracked == 0 then
            add(L("|cffccccccAucun métier détecté. Conseillés pour toi (clic pour les suivre) :|r"))
            for _, r in ipairs(self:RecommendedProfessions()) do
                add(string.format("  |cff80c0ff%s + %s|r : %s", profName(r[1]), profName(r[2]), r[3]), function()
                    self:AddProfession(r[1]); self:AddProfession(r[2]); self:AddProfession("FIRSTAID"); self:AddProfession("COOKING")
                end)
            end
            add("  " .. L("|cff999999Secourisme et cuisine sont utiles à tout le monde en Hardcore.|r"))
        end
    end
    local y = -34
    for i, l in ipairs(lines) do
        local r = getRow(i)
        r:ClearAllPoints()
        if i > 1 and l.text:find("^|cffe0a23b") then y = y - 6 end
        r:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, y)
        r:SetWidth(WIDTH - 24)
        r.text:SetWidth(WIDTH - 24)
        r.text:SetText(l.text)
        r.onClick, r.tip, r.onRightClick = l.onClick, l.tip, l.onRightClick or false
        local h = math.max(14, r.text:GetStringHeight() + 2)
        r:SetHeight(h)
        r:Show()
        y = y - h
    end
    for i = #lines + 1, #rowPool do rowPool[i]:Hide() end
    frame:SetHeight(folded and 28 or (-y + 10))
    if docked then self:RefreshDock() end
end

function PK:ToggleProfFrame()
    if self.IsDocked and self:IsDocked("prof") then
        self:SelectTab(self:ActiveTab() == "prof" and "guide" or "prof"); return
    end
    self.db.prof.shown = not self.db.prof.shown
    self:UpdateProfFrame()
end

function PK:ProfCommand(arg)
    local sub, rest = (arg or ""):match("^(%S*)%s*(.-)$")
    sub = (sub or ""):lower()
    if sub == "" then
        self:ToggleProfFrame()
    elseif sub == "add" or sub == "ajouter" then
        local t = self:AddProfession(rest)
        self:Print(t and LF("Métier suivi : %s", profName(t)) or LF("Métier inconnu : %s", rest))
        self.db.prof.shown = true; self:UpdateProfFrame()
    elseif sub == "del" or sub == "retirer" then
        local t = self:RemoveProfession(rest)
        self:Print(t and LF("Métier retiré : %s", profName(t)) or LF("Métier inconnu : %s", rest))
    elseif sub == "auto" then
        wipe(self.char.profs); self:UpdateProfFrame()
        self:Print(L("Métiers : ceux de ton personnage (détection automatique)."))
    elseif sub == "conseil" or sub == "conseils" then
        self:Print(L("Métiers conseillés pour ta classe :"))
        for _, r in ipairs(self:RecommendedProfessions()) do
            self:Print(string.format("  %s + %s : %s", profName(r[1]), profName(r[2]), r[3]))
        end
        self:Print("  " .. L("+ Secourisme et Cuisine (et la Pêche) pour tout le monde."))
    else
        self:Print(L("/tr metiers [add <métier> | del <métier> | auto | conseil]"))
    end
end

local pending
local function refreshSoon()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function() pending = nil; PK:UpdateProfFrame() end)
end
PK:On("SKILL_LINES_CHANGED", refreshSoon)
PK:On("CHAT_MSG_SKILL", refreshSoon)
PK:On("BAG_UPDATE", refreshSoon)
PK:On("PLAYER_LEVEL_UP", refreshSoon)
PK:On("ZONE_CHANGED_NEW_AREA", refreshSoon)
PK:OnInit(function() C_Timer.After(2, function() PK:UpdateProfFrame() end) end)

---------------------------------------------------------------------------
-- En capitale : proposer d'apprendre ou de monter ses métiers chez les maîtres de la ville (idée de Hr Pn)
---------------------------------------------------------------------------
local CAPITALS = { [1453] = true, [1455] = true, [1457] = true, [1454] = true, [1456] = true, [1458] = true }
local SECONDARY = { COOKING = true, FIRSTAID = true, FISHING = true }
local cityTold = {}

local function trainersHere(token, map, rank)
    local fac = myFaction()
    for _, t in ipairs((PK.profTrainers or {})[token] or {}) do
        local okRank = not rank or t[2] == "" or (RANK_OK[rank] and RANK_OK[rank][t[2]])
        if t[3] == map and (t[6] == "AH" or t[6] == fac) and okRank then return t end
    end
end

function PK:CityProfessionAdvice(map)
    local lines = {}
    local lvl = UnitLevel and UnitLevel("player") or 1
    local known = self:ScanProfessions()
    local primaries = 0
    for token, k in pairs(known) do
        if not SECONDARY[token] then primaries = primaries + 1 end
        local cap = CAPS[k.max or 0]
        if cap and cap[2] and (k.rank or 0) >= (k.max or 0) - 25 and lvl >= (cap[3] or 99) then
            local t = trainersHere(token, map, cap[2])
            if t then
                lines[#lines + 1] = LF("%s %d/%d : passe %s chez %s.", profName(token), k.rank or 0, k.max or 0,
                    string.lower(rankName(cap[2])), trainerLine(t))
            end
        end
    end
    if lvl >= 5 and primaries < 2 then
        local here = {}
        for token in pairs(self.profTrainers or {}) do
            if not known[token] and not SECONDARY[token] and trainersHere(token, map) then here[#here + 1] = profName(token) end
        end
        table.sort(here)
        if #here > 0 then
            lines[#lines + 1] = LF("Tu as %d métier(s) principal(aux) sur 2 : maîtres ici pour %s (/tr metiers pour les conseils).", primaries, table.concat(here, ", "))
        end
    end
    if lvl >= 5 then
        for token in pairs(SECONDARY) do
            local t = not known[token] and trainersHere(token, map)
            if t then lines[#lines + 1] = LF("%s : pas encore appris — %s.", profName(token), trainerLine(t)) end
        end
    end
    return lines
end

local cityMap
local function cityText(lines) return L("En ville, côté métiers :") .. " " .. table.concat(lines, " · ") end

local function onZone()
    if not (PK.db and PK.char) or PK.db.cityProf == false then return end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not (map and CAPITALS[map]) or cityTold[map] then return end
    cityTold[map] = true
    local lines = PK:CityProfessionAdvice(map)
    if #lines == 0 then return end
    cityMap = map
    PK:Notify(cityText(lines), "city")
end

-- métier appris ou rang monté pendant que le conseil est affiché : on le met à jour (ou on l'enlève)
local function refreshCityTip()
    if not (cityMap and PK.HasTip and PK:HasTip("city")) then return end
    local lines = PK:CityProfessionAdvice(cityMap)
    if #lines == 0 then PK:RemoveTip("city")
    else
        for _, t in ipairs(PK.tips) do if t.key == "city" then t.text = cityText(lines) end end
        if PK.UpdateUI and PK.frame and PK.frame:IsShown() then PK:UpdateUI() end
    end
end
PK:On("SKILL_LINES_CHANGED", function() if C_Timer then C_Timer.After(0.5, refreshCityTip) else refreshCityTip() end end)
PK:On("CHAT_MSG_SKILL", function() if C_Timer then C_Timer.After(0.5, refreshCityTip) else refreshCityTip() end end)
PK:On("ZONE_CHANGED_NEW_AREA", function() if C_Timer then C_Timer.After(3, onZone) end end)
PK:On("PLAYER_ENTERING_WORLD", function() if C_Timer then C_Timer.After(10, onZone) end end)
