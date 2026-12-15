-- AuraGrid : bouton sur la minimap (nommé « ...MinimapButton » pour que MiniDock le range tout seul)
local ADDON, ns = ...
local A = ns.A
local L = ns.L
local LOGO = "Interface\\AddOns\\AuraGrid\\Logo"
local LOGO_ROUND = LOGO .. "Round"                -- version ronde, pour le bouton

local function Position(b)
    local angle = math.rad(A.db.settings.minimapAngle or 160)
    local r = (Minimap:GetWidth() / 2) + 10
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

function A:CreateMinimapButton()
    if self.mmButton then return end
    local b = CreateFrame("Button", "AuraGridMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(LOGO_ROUND)
    icon:SetSize(21, 21)
    icon:SetPoint("TOPLEFT", 6, -5)
    b.icon = icon                                -- MiniDock reprend cette icône dans sa liste
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            A:ToggleMove()
            A.Print(A:MoversVisible() and L["grilles déverrouillées : glisse l'ancre dorée."] or L["grilles verrouillées."])
        else
            A:ToggleOptions()
        end
    end)
    b:SetScript("OnDragStart", function(s)
        s:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            A.db.settings.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            Position(s)
        end)
    end)
    b:SetScript("OnDragStop", function(s) s:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(s)
        GameTooltip:SetOwner(s, "ANCHOR_LEFT")
        GameTooltip:AddLine("|T" .. LOGO .. ":16|t AuraGrid")
        GameTooltip:AddLine(L["Clic gauche : options"], 1, 1, 1)
        GameTooltip:AddLine((A:MoversVisible() and L["Clic droit : verrouiller"] or L["Clic droit : déverrouiller (déplacer)"]), 1, 1, 1)
        GameTooltip:AddLine(L["Glisser : déplacer le bouton"], 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.mmButton = b
    self:UpdateMinimapButton()
end

function A:UpdateMinimapButton()
    local b = self.mmButton
    if not b then return end
    if self.db.settings.minimap then
        Position(b)
        b:Show()
    else
        b:Hide()
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function() A:CreateMinimapButton() end)
