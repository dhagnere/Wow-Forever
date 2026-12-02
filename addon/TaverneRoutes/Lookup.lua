-- TaverneRoutes - Encyclopédie : /tr cherche <texte> (quêtes, PNJ, monstres, objets de quête), /tr va <n> pour
-- y mettre la flèche ; /tr rares (monstres rares de la zone) ; /tr persos (tes autres personnages).
local _, PK = ...
local L, LF = PK.L, PK.LF

local results = {}

local function norm(s)
    s = tostring(s or ""):lower()
    local map = { ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
        ["î"] = "i", ["ï"] = "i", ["ô"] = "o", ["ö"] = "o", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ç"] = "c", ["ñ"] = "n", ["ß"] = "ss" }
    return (s:gsub("[%z\1-\127\194-\244][\128-\191]*", function(c) return map[c] or c end))
end

local function mapName(m)
    if PK.profMapNames and PK.profMapNames[m] then return L(PK.profMapNames[m]) end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
    return info and info.name or tostring(m)
end

function PK:Lookup(text)
    wipe(results)
    local want = norm(text)
    if #want < 3 then self:Print(L("Cherche au moins 3 lettres.")); return results end
    local function add(r) if #results < 12 then results[#results + 1] = r end end
    -- quêtes
    for q, e in pairs(self.worldQuests or {}) do
        local title = self:WorldQuestTitle(q)
        if norm(title):find(want, 1, true) or norm(e[15]):find(want, 1, true) then
            add({ kind = "quest", label = LF("Quête « %s » (niveau %d) — %s, %s", title, e[1], L(e[10]), mapName(e[7])), m = e[7], x = e[8], y = e[9], name = e[10] })
        end
    end
    -- PNJ (donneurs, receveurs, services)
    local seen = {}
    for _, list in pairs(self.worldServices or {}) do
        for _, s in ipairs(list) do
            if not seen[s[4]] and norm(L(s[4])):find(want, 1, true) then
                seen[s[4]] = true
            end
        end
    end
    for m, list in pairs(self.worldServices or {}) do
        for _, s in ipairs(list) do
            if seen[s[4]] == true then
                seen[s[4]] = "done"
                add({ kind = "npc", label = LF("PNJ %s — %s (%.0f, %.0f)", L(s[4]), mapName(m), s[2], s[3]), m = m, x = s[2], y = s[3], name = s[4] })
            end
        end
    end
    for q, e in pairs(self.worldQuests or {}) do
        for _, k in ipairs({ { e[10], e[7], e[8], e[9] }, { e[14], e[11], e[12], e[13] } }) do
            if k[1] ~= "" and not seen[k[1]] and norm(L(k[1])):find(want, 1, true) then
                seen[k[1]] = "done"
                add({ kind = "npc", label = LF("PNJ %s — %s (%.0f, %.0f)", L(k[1]), mapName(k[2]), k[3], k[4]), m = k[2], x = k[3], y = k[4], name = k[1] })
            end
        end
    end
    -- monstres et objets de quête (qui le lâche, pour quelle quête)
    for q, how in pairs(self.questHow or {}) do
        for _, h in ipairs(how) do
            local item = h[2]
            if item and norm(L(item)):find(want, 1, true) and not seen["i:" .. item] then
                seen["i:" .. item] = true
                local a = self.questArea and self.questArea[q]
                add({ kind = "item", label = LF("Objet %s — sur %s (quête « %s »)", L(item), table.concat(h[3] or {}, ", "), self:WorldQuestTitle(q)),
                    m = a and a[1], x = a and a[2], y = a and a[3], name = item })
            end
        end
    end
    for name in pairs(self.questMobs or {}) do
        if norm(L(name)):find(want, 1, true) and not seen["m:" .. name] then
            seen["m:" .. name] = true
            local qs = self.questMobs[name]
            local a = qs and self.questArea and self.questArea[qs[1]]
            add({ kind = "mob", label = LF("Monstre %s — quête « %s »", L(name), qs and self:WorldQuestTitle(qs[1]) or "?"),
                m = a and a[1], x = a and a[2], y = a and a[3], name = name })
        end
    end
    if #results == 0 then self:Print(LF("Rien trouvé pour « %s ».", text)); return results end
    self:Print(LF("Résultats pour « %s » (/tr va <numéro> : la flèche y va) :", text))
    for i, r in ipairs(results) do self:Print(string.format("  %d. %s", i, r.label)) end
    return results
end

function PK:LookupGo(n)
    local r = results[tonumber(n) or 0]
    if not (r and r.m and r.x) then self:Print(L("Numéro inconnu ou sans position : relance /tr cherche.")); return end
    self:SetFocus(r.m, r.x, r.y, r.name)
    self:Print(LF("Flèche : %s (clic droit sur la flèche pour revenir au guide).", L(r.name)))
end

---------------------------------------------------------------------------
-- Rares de la zone
---------------------------------------------------------------------------
function PK:RaresCommand()
    local m = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local list = m and self.worldRares and self.worldRares[m]
    if not list or #list == 0 then self:Print(L("Aucun rare connu dans cette zone.")); return end
    wipe(results)
    self:Print(LF("Rares de %s (/tr va <numéro> pour y aller) :", mapName(m)))
    for i, r in ipairs(list) do
        results[i] = { m = m, x = r[4], y = r[5], name = r[1] }
        local lvl = r[2] == r[3] and tostring(r[2]) or (r[2] .. "-" .. r[3])
        self:Print(string.format("  %d. %s (%s%s) — %.0f, %.0f", i, L(r[1]), lvl, r[6] and (", " .. L("élite")) or "", r[4], r[5]))
    end
end

---------------------------------------------------------------------------
-- Autres personnages (instantané à la déconnexion)
---------------------------------------------------------------------------
local function snapshot()
    if not (PK.db and PK.char) then return end
    PK.db.alts = PK.db.alts or {}
    local name, realm = UnitName("player"), GetRealmName and GetRealmName() or ""
    if not name then return end
    local g = PK.currentGuide
    local _, idx = PK:GetCurrentStep()
    local profs = {}
    for token, k in pairs(PK.profKnown or {}) do profs[#profs + 1] = (PK.ProfName and PK.ProfName(token) or token) .. " " .. (k.rank or 0) end
    PK.db.alts[name .. "-" .. realm] = {
        name = name, realm = realm, class = select(2, UnitClass("player")), level = UnitLevel("player"),
        guide = g and g.name, step = idx, gold = GetMoney and GetMoney() or 0, zone = GetRealZoneText and GetRealZoneText() or "",
        profs = table.concat(profs, ", "), t = time and time() or 0,
    }
end
PK:On("PLAYER_LOGOUT", snapshot)
PK:On("PLAYER_LEVEL_UP", function() if C_Timer then C_Timer.After(1, snapshot) end end)

function PK:AltsCommand()
    snapshot()
    local list = {}
    for _, a in pairs(self.db.alts or {}) do list[#list + 1] = a end
    table.sort(list, function(a, b) return (a.level or 0) > (b.level or 0) end)
    self:Print(LF("Tes personnages (%d) :", #list))
    for _, a in ipairs(list) do
        local gold = a.gold and (GetCoinTextureString and GetCoinTextureString(a.gold) or (math.floor(a.gold / 10000) .. " po")) or ""
        self:Print(LF("  %s (%s) niveau %d — %s, étape %d · %s · %s%s", a.name, a.realm or "", a.level or 0, a.guide and L(a.guide) or "?",
            a.step or 0, a.zone or "", gold, (a.profs and a.profs ~= "") and (" · " .. a.profs) or ""))
    end
end
