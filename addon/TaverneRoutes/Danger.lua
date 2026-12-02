-- TaverneRoutes - Alertes Hardcore : élites et rares à proximité, cible trop haut niveau
local _, PK = ...
local L, LF = PK.L, PK.LF

-- Alerte visible au centre de l'écran + son + ligne de chat
function PK:Alert(text)
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        RaidNotice_AddMessage(RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    end
    self:Print("|cffff4040" .. text .. "|r")
end

PK:OnInit(function()
    PK.db.alerts = PK.db.alerts or {}
    if PK.db.alerts.enabled == nil then PK.db.alerts.enabled = true end
    PK:SyncModeSettings(false)
    PK.db.alerts.levelGap = PK.db.alerts.levelGap or 3
end)

local seen = {} -- [GUID] = moment de la dernière alerte

-- libellés traduits à l'affichage (la langue est choisie après le chargement du fichier)
local function dangerLabel(classification)
    if classification == "elite" then return L("ÉLITE")
    elseif classification == "rareelite" then return L("ÉLITE RARE")
    elseif classification == "rare" then return L("RARE")
    elseif classification == "worldboss" then return L("BOSS") end
end

local function check(unit, fromTarget)
    if not PK.db.alerts.enabled or not unit or not UnitExists(unit) then return end
    if UnitIsPlayer(unit) or UnitIsDead(unit) or not UnitCanAttack("player", unit) then return end
    local guid = UnitGUID(unit)
    if PK.Secret(guid) or PK.Secret(UnitName(unit)) or PK.Secret(UnitLevel(unit)) then return end
    local now = GetTime()
    if guid and seen[guid] and now - seen[guid] < 120 then return end

    local name = UnitName(unit) or "?"
    local level = UnitLevel(unit)
    local mine = UnitLevel("player")
    local kind = dangerLabel(UnitClassification(unit) or "")
    local lvlText = (level == -1) and "??" or tostring(level)

    local msg
    if kind then
        msg = LF("%s à proximité : %s (niv. %s)", kind, name, lvlText)
    elseif fromTarget and (level == -1 or level - mine >= PK.db.alerts.levelGap) then
        msg = LF("Attention : %s est niveau %s (toi %d)", name, lvlText, mine)
    end
    if msg then
        if guid then seen[guid] = now end
        PK:Alert(msg)
    end
end

-- les plaques de nom repèrent les monstres avant qu'on les cible (plaques ennemies à activer : touche V)
PK:On("NAME_PLATE_UNIT_ADDED", function(_, unit) check(unit, false) end)
PK:On("UPDATE_MOUSEOVER_UNIT", function() check("mouseover", false) end)
PK:On("PLAYER_TARGET_CHANGED", function() check("target", true) end)

-- Les alertes de danger suivent le mode : actives en Hardcore, coupées en mode normal
-- (seulement quand le mode change, pour respecter un choix fait ensuite avec /tr alerts)
function PK:SyncModeSettings(announce)
    local hc = self:IsHardcore()
    if self.db.lastModeHC ~= hc then
        self.db.lastModeHC = hc
        self.db.alerts.enabled = hc
        if announce or self.db.lastModeAnnounced then
            self:Print(hc and L("Mode Hardcore : alertes de danger activées, quêtes risquées retirées.")
                or L("Mode normal : alertes de danger coupées, quêtes de groupe possibles en duo, zones de récolte plus larges."))
        end
        self.db.lastModeAnnounced = true
    end
end
