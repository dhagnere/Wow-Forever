-- TaverneRoutes - Suivi d'XP : XP/heure, temps avant le niveau suivant, XP de repos
local _, PK = ...
local L, LF = PK.L, PK.LF

local session = { start = nil, gained = 0, lastXP = nil, lastMax = nil, lastLevel = nil }
PK.xpSession = session

local function snapshot()
    session.lastXP = UnitXP("player")
    session.lastMax = UnitXPMax("player")
    session.lastLevel = UnitLevel("player")
end

PK:OnInit(function()
    session.start = GetTime()
    session.gained = 0
    snapshot()
end)

PK:On("PLAYER_XP_UPDATE", function(_, unit)
    if unit and unit ~= "player" then return end
    if not session.lastXP then snapshot(); return end
    local xp, level = UnitXP("player"), UnitLevel("player")
    local delta
    if level > session.lastLevel then
        -- passage de niveau : reste du niveau précédent + XP du nouveau
        delta = (session.lastMax - session.lastXP) + xp
    else
        delta = xp - session.lastXP
    end
    if delta > 0 then session.gained = session.gained + delta end
    snapshot()
    PK:UpdateXPText()
end)

PK:On("PLAYER_LEVEL_UP", function() C_Timer.After(0.5, function() snapshot(); PK:UpdateXPText() end) end)
PK:On("UPDATE_EXHAUSTION", function() PK:UpdateXPText() end)
PK:On("PLAYER_UPDATE_RESTING", function() PK:UpdateXPText() end)

local function short(n)
    if n >= 10000 then return string.format("%.0fk", n / 1000) end
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(math.floor(n))
end

local function duration(sec)
    if sec >= 3600 then return string.format("%dh%02d", sec / 3600, (sec % 3600) / 60) end
    return LF("%d min", math.max(1, sec / 60))
end

function PK:GetXPStats()
    local xp, max = UnitXP("player"), UnitXPMax("player")
    local elapsed = session.start and (GetTime() - session.start) or 0
    local rate = (elapsed > 60 and session.gained > 0) and (session.gained / elapsed * 3600) or nil
    local rested = GetXPExhaustion() or 0
    return {
        xp = xp, max = max,
        pct = max > 0 and (xp / max * 100) or 0,
        perHour = rate,
        eta = rate and ((max - xp) / rate * 3600) or nil,
        rested = rested,
        restedPct = max > 0 and (rested / max * 100) or 0,
        resting = IsResting(),
    }
end

function PK:GetXPText()
    if UnitLevel("player") >= (GetMaxPlayerLevel and GetMaxPlayerLevel() or 60) then
        return "|cffffd100" .. L("Niveau maximum atteint") .. "|r"
    end
    local s = self:GetXPStats()
    local parts = { LF("XP %s/%s (%.0f%%)", short(s.xp), short(s.max), s.pct) }
    if s.perHour then
        parts[#parts + 1] = short(s.perHour) .. "/h"
        parts[#parts + 1] = LF("niv. dans %s", duration(s.eta))
    end
    if s.rested > 0 then
        parts[#parts + 1] = "|cff4fa3ff" .. LF("Repos %.0f%%", s.restedPct) .. "|r"
    elseif s.resting then
        parts[#parts + 1] = "|cff4fa3ff" .. L("Au repos") .. "|r"
    end
    return table.concat(parts, "  ·  ")
end
