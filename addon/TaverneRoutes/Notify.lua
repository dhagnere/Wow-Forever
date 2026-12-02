-- TaverneRoutes - Infos discrètes : les conseils automatiques (« pendant que tu es là », métiers en ville,
-- donjon à ton niveau, objectifs terminés, vente des gris…) ne vont plus dans la discussion.
-- La dernière s'affiche sur une ligne en bas de la fenêtre du guide ; survol = les précédentes, clic = l'effacer.
-- /tr infos chat les renvoie aussi dans la discussion (comme avant).
local _, PK = ...
local L, LF = PK.L, PK.LF

local LIFE = 180      -- secondes d'affichage de la dernière info
local KEEP = 8        -- infos gardées pour l'infobulle
PK.tips = PK.tips or {}

local function now() return GetTime and GetTime() or 0 end

function PK:ChatTips()
    return self.db and self.db.ui and self.db.ui.chatTips == true
end

-- text : le message ; key : remplace une info précédente de même clé (ex. « nearby »)
function PK:Notify(text, key)
    if not text or text == "" then return end
    if self:ChatTips() then self:Print(text) end
    local tips = self.tips
    if key then
        for i = #tips, 1, -1 do if tips[i].key == key then table.remove(tips, i) end end
    end
    table.insert(tips, 1, { text = text, key = key, t = now() })
    while #tips > KEEP do table.remove(tips) end
    self.tipHidden = nil
    if self.UpdateUI and self.frame and self.frame:IsShown() then self:UpdateUI() end
end

-- retire une info devenue fausse (ex. le métier vient d'être appris)
function PK:RemoveTip(key)
    local changed
    for i = #self.tips, 1, -1 do
        if self.tips[i].key == key then table.remove(self.tips, i); changed = true end
    end
    if changed and self.UpdateUI and self.frame and self.frame:IsShown() then self:UpdateUI() end
end

function PK:HasTip(key)
    for _, t in ipairs(self.tips) do if t.key == key then return true end end
    return false
end

-- la ligne à afficher (nil si rien de récent)
function PK:GetTipText()
    local t = self.tips[1]
    if not t or self.tipHidden or now() - t.t > LIFE then return nil end
    return "|cffffd100•|r " .. t.text
end

function PK:ShowTipsTooltip(owner)
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, "ANCHOR_TOP")
    GameTooltip:SetText(L("Infos TaverneRoutes"), 1, 0.82, 0.3)
    for i, t in ipairs(self.tips) do
        local age = math.floor((now() - t.t) / 60)
        GameTooltip:AddLine((age > 0 and ("|cff9a9a9a" .. LF("il y a %d min", age) .. "|r  ") or "") .. t.text, 0.9, 0.9, 0.9, true)
        if i >= KEEP then break end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L("Clic : effacer · /tr infos chat : aussi dans la discussion"), 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

function PK:DismissTip()
    self.tipHidden = true
    if GameTooltip then GameTooltip:Hide() end
    if self.UpdateUI then self:UpdateUI() end
end

function PK:InfosCommand(arg)
    arg = (arg or ""):lower()
    if arg == "chat" then
        self.db.ui.chatTips = not self:ChatTips()
        self:Print(self:ChatTips() and L("Infos : aussi dans la discussion.")
            or L("Infos : seulement sur la ligne en bas de la fenêtre du guide (plus de messages dans la discussion)."))
        return
    end
    if #self.tips == 0 then self:Print(L("Aucune info pour l'instant.")); return end
    for i = #self.tips, 1, -1 do self:Print(self.tips[i].text) end
end

-- l'info expire : on rafraîchit la fenêtre quand elle disparaît
if C_Timer and C_Timer.NewTicker then
    local shown = false
    C_Timer.NewTicker(10, function()
        local has = PK.GetTipText and PK:GetTipText() ~= nil
        if shown and not has and PK.frame and PK.frame:IsShown() then PK:UpdateUI() end
        shown = has
    end)
end
