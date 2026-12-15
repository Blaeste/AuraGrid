-- AuraGrid : mode démo — remplit les grilles de faux buffs / debuffs pour voir les réglages en direct
-- Aperçu non sécurisé qui reprend EXACTEMENT les calculs du header (A:LayoutAttributes).
local ADDON, ns = ...
local A = ns.A

local I = "Interface\\Icons\\"
local FAKE = {
    buffs = {
        { I .. "Spell_Holy_WordFortitude", 1800 }, { I .. "Spell_Nature_Regeneration", 1750, 0 },
        { I .. "Spell_Holy_MagicalSentry", 1500 }, { I .. "Spell_Holy_GreaterBlessingofKings", 900 },
        { I .. "Spell_Holy_FistOfJustice", 600 }, { I .. "Ability_Warrior_BattleShout", 115 },
        { I .. "Spell_Holy_PowerWordShield", 28, 0 }, { I .. "Spell_Holy_Renew", 14 },
        { I .. "Spell_Nature_Thorns", 540 }, { I .. "Spell_Frost_FrostArmor02", 1700 },
        { I .. "INV_Potion_32", 3500 }, { I .. "Spell_Fire_SealOfFire", 45, 3 },
        { I .. "Spell_Nature_Lightning", 9 }, { I .. "INV_Misc_Food_15", 850 },
        { I .. "Spell_Holy_SealOfWisdom", 300 }, { I .. "Spell_Shadow_AntiShadow", 7200 },
    },
    debuffs = {
        { I .. "Spell_Shadow_ShadowWordPain", 18, 0, "Magic" }, { I .. "Spell_Nature_CorrosiveBreath", 12, 3, "Poison" },
        { I .. "Spell_Shadow_CurseOfSargeras", 120, 0, "Curse" }, { I .. "Spell_Shadow_CallofBone", 300, 0, "Disease" },
        { I .. "Ability_Warrior_Sunder", 30, 5, "none" }, { I .. "Spell_Frost_FrostNova", 8, 0, "Magic" },
    },
}
A.FAKE = FAKE

local function Preview(kind)
    A.previews = A.previews or {}
    local p = A.previews[kind]
    if p then return p end
    p = CreateFrame("Frame", nil, UIParent)
    p:SetSize(1, 1)
    p:SetFrameStrata("MEDIUM")
    p:EnableMouse(false)
    p.icons = {}
    p:Hide()
    A.previews[kind] = p
    return p
end

local function FakeButton(p)
    local b = CreateFrame("Button", nil, p)   -- Button : InitButton appelle RegisterForClicks
    b:SetSize(A.BASE, A.BASE)
    AuraGrid_InitButton(b)        -- même rendu que les vrais boutons (icône, bordure, charges, minuteur)
    b:EnableMouse(false)
    A.buttons[b] = nil            -- géré à part (pas de mise à jour « vraie aura »)
    A.demoButtons = A.demoButtons or {}
    A.demoButtons[b] = true
    return b
end

-- Redessine l'aperçu d'une grille avec ses réglages actuels
function A:UpdateDemo(kind)
    local p = Preview(kind)
    if not self.demo then p:Hide() return end
    local c = self.db[kind]
    local at, scale = self:LayoutAttributes(c)
    local x, y = self:Pos(kind)
    p:SetScale(scale)
    p:ClearAllPoints()
    p:SetPoint(at.point, UIParent, "BOTTOMLEFT", x / scale, y / scale)
    local total = c.perLine * c.lines
    local list = FAKE[kind]
    for i = 1, math.max(total, #p.icons) do
        local b = p.icons[i]
        if i <= total then
            if not b then
                b = FakeButton(p)
                p.icons[i] = b
            end
            local f = list[(i - 1) % #list + 1]
            local col, row = (i - 1) % at.wrapAfter, math.floor((i - 1) / at.wrapAfter)
            b:ClearAllPoints()
            b:SetPoint(at.point, p, at.point, col * at.xOffset + row * at.wrapXOffset, col * at.yOffset + row * at.wrapYOffset)
            b.icon:SetTexture(f[1])
            b.count:SetText((f[3] and f[3] > 1) and f[3] or "")
            b.demoDur = f[2]
            if not b.expires then b.expires = GetTime() + f[2] * (0.4 + 0.6 * ((i * 37) % 100) / 100) end
            if kind == "debuffs" then
                local col4 = DebuffTypeColor and (DebuffTypeColor[f[4] or "none"] or DebuffTypeColor.none)
                if col4 then self:SetBorder(b, col4.r, col4.g, col4.b) end
            else
                self:SetBorder(b, 0, 0, 0)
            end
            self:UpdateTimer(b)
            b:Show()
        elseif b then
            b:Hide()
        end
    end
    p:Show()
end

function A:SetDemo(on)
    self.demo = on and true or false
    for _, kind in ipairs(self.KINDS) do
        local h = self.headers[kind]
        -- alpha (autorisé même en combat) plutôt que Hide() sur un cadre protégé
        if h then h:SetAlpha((self.demo or self:OwnDisplay()) and 0 or 1) end
        self:UpdateDemo(kind)
        if self.UpdateLive then self:UpdateLive(kind) end   -- la grille de secours se cache pendant la démo
    end
    if self.RefreshOptions then self:RefreshOptions() end
end

-- les minuteurs de démo tournent en boucle
local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.2 or not A.demo or not A.demoButtons then return end
    acc = 0
    local now = GetTime()
    for b in pairs(A.demoButtons) do
        if b:IsVisible() then
            if b.expires and b.expires - now <= 0 then b.expires = now + (b.demoDur or 30) end
            A:UpdateTimer(b)
        end
    end
end)
