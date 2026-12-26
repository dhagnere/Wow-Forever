-- TaverneRoutes - Bouton de la minimap : clic gauche = afficher / masquer le guide, clic droit = panneau central,
-- glisser = le déplacer autour de la minimap
local _, PK = ...
local L, LF = PK.L, PK.LF
local S = PK.S
local C = S.C

local button

local function place()
    local angle = math.rad((PK.db.minimap and PK.db.minimap.angle) or 210)
    local r = (Minimap:GetWidth() or 140) / 2 + 6
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function create()
    local b = CreateFrame("Button", "TaverneRoutesMinimapButton", Minimap)
    b:SetSize(32, 32)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    b.bg:SetSize(20, 20)
    b.bg:SetPoint("CENTER")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture("Interface\\AddOns\\TaverneRoutes\\Media\\logo.tga")
    b.icon:SetSize(21, 21)
    b.icon:SetPoint("CENTER")
    b.border = b:CreateTexture(nil, "OVERLAY")
    b.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    -- l'anneau n'occupe que le coin haut gauche de cette image : à 54 px, il entoure pile un bouton de 32 px
    b.border:SetSize(54, 54)
    b.border:SetPoint("TOPLEFT")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            PK:ToggleHub()
        else
            PK.db.ui.shown = not PK.db.ui.shown
            PK:UpdateUI()
            if PK.UpdateArrowVisibility then PK:UpdateArrowVisibility() end
        end
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            PK.db.minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("TaverneRoutes", C.accent[1], C.accent[2], C.accent[3])
        local g = PK.currentGuide
        if g then GameTooltip:AddLine(L(g.name) or g.id, 1, 1, 1) end
        GameTooltip:AddLine(L("Clic : afficher / masquer le guide"), C.muted[1], C.muted[2], C.muted[3])
        GameTooltip:AddLine(L("Clic droit : menu (groupe, métiers, réglages)"), C.muted[1], C.muted[2], C.muted[3])
        GameTooltip:AddLine(L("Glisser : déplacer ce bouton"), C.muted[1], C.muted[2], C.muted[3])
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button = b
end

function PK:UpdateMinimapButton()
    if not button then return end
    if self.db.minimap.hide then button:Hide() else button:Show(); place() end
end

PK:OnInit(function()
    PK.db.minimap = PK.db.minimap or {}
    if not Minimap then return end
    create()
    PK:UpdateMinimapButton()
end)
