-- AuraGrid : affichage de secours (non sécurisé) quand la grille sécurisée de Blizzard n'affiche rien
-- sur ce client. Mêmes réglages, même position, même rendu. Seule limite : le clic droit pour retirer
-- un buff ne marche qu'HORS combat (règle Blizzard).
local ADDON, ns = ...
local A = ns.A
local L = ns.L

local MAX_AURAS = 40
local FILTER = { buffs = "HELPFUL", debuffs = "HARMFUL" }

---------------------------------------------------------------------------
-- Auras masquées (mémorisées par NOM : une aura masquée le reste à chaque fois qu'elle revient)
---------------------------------------------------------------------------
function A:IsHidden(name)
    return name and self.db.hidden[name] ~= nil
end

function A:HiddenCount()
    local n = 0
    for _ in pairs(self.db.hidden) do n = n + 1 end
    return n
end

function A:SetHidden(name, hide, icon, kind)
    if not name then return end
    if hide then
        self.db.hidden[name] = { icon = icon, kind = kind, t = time() }
    else
        self.db.hidden[name] = nil
    end
    self:RefreshDisplayMode()
end

function A:ShowAllHidden()
    self.db.hidden = {}
    self:RefreshDisplayMode()
end

-- La grille sécurisée ne sait pas filtrer par nom : dès qu'une aura est masquée, on dessine nous-mêmes
function A:OwnDisplay()
    return self.fallback or next(self.db.hidden) ~= nil
end

function A:RefreshDisplayMode()
    local own = self:OwnDisplay()
    for _, kind in ipairs(self.KINDS) do
        local h = self.headers[kind]
        if h then h:SetAlpha((self.demo or own) and 0 or 1) end
    end
    if own and self.db.settings.hideBlizzard then self:HideBlizzard() end
    self:UpdateAllLive()
    if self.RefreshAuraTabs then self:RefreshAuraTabs() end
end

-- Liste des auras réellement présentes, triées selon le réglage (sans les masquées, sauf demande)
-- dernière liste lue avec succès, par type : resservie quand le jeu bloque la lecture (combat)
local lastGood = {}

function A:ReadAuras(kind, includeHidden)
    local list = {}
    for i = 1, MAX_AURAS do
        local name, icon, count, dtype, duration, expires = A.GetAura("player", i, FILTER[kind])
        if not name and icon == true then
            local cache = lastGood[kind .. (includeHidden and "+" or "")]
            return cache and { unpack(cache) } or {}
        end
        if not name then break end
        if includeHidden or not self:IsHidden(name) then
            list[#list + 1] = { index = i, name = name, icon = icon, count = count, dtype = dtype,
                duration = duration, expires = (expires and expires > 0) and expires or nil }
        end
    end
    local sort = self.db[kind].sort
    if sort == "NAME" then
        table.sort(list, function(a, b) return a.name < b.name end)
    elseif sort == "TIME" then
        -- permanents d'abord, puis du plus long au plus court (comme la grille sécurisée)
        table.sort(list, function(a, b)
            local ta, tb = a.expires or math.huge, b.expires or math.huge
            if ta ~= tb then return ta > tb end
            return a.index < b.index
        end)
    end
    lastGood[kind .. (includeHidden and "+" or "")] = list
    return { unpack(list) }
end

local function LiveFrame(kind)
    A.live = A.live or {}
    local f = A.live[kind]
    if f then return f end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(1, 1)
    f:SetFrameStrata("MEDIUM")
    f.icons = {}
    f:Hide()
    A.live[kind] = f
    return f
end

local function LiveButton(f, kind)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(A.BASE, A.BASE)
    AuraGrid_InitButton(b)
    A.buttons[b] = true                 -- minuteurs mis à jour par la boucle commune
    b.live = true
    b:SetScript("OnEnter", function(self)
        if not self.auraIndex then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetUnitAura("player", self.auraIndex, FILTER[kind])
        GameTooltip:AddLine(InCombatLockdown() and L["Retrait impossible en combat (mode secours)"] or L["Clic droit : retirer"], 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" and self.auraIndex and kind == "buffs" and not InCombatLockdown() then
            CancelUnitBuff("player", self.auraIndex, FILTER[kind])
        end
    end)
    return b
end

-- Redessine la grille de secours d'un type
function A:UpdateLive(kind)
    local f = LiveFrame(kind)
    if not self:OwnDisplay() or self.demo then f:Hide() return end
    local c = self.db[kind]
    local at, scale = self:LayoutAttributes(c)
    local x, y = self:Pos(kind)
    f:SetScale(scale)
    f:ClearAllPoints()
    f:SetPoint(at.point, UIParent, "BOTTOMLEFT", x / scale, y / scale)
    local auras = self:ReadAuras(kind)
    local cap = math.min(#auras, c.perLine * c.lines)
    for i = 1, math.max(cap, #f.icons) do
        local b = f.icons[i]
        if i <= cap then
            if not b then
                b = LiveButton(f, kind)
                f.icons[i] = b
            end
            local a = auras[i]
            local col, row = (i - 1) % at.wrapAfter, math.floor((i - 1) / at.wrapAfter)
            b:ClearAllPoints()
            b:SetPoint(at.point, f, at.point, col * at.xOffset + row * at.wrapXOffset, col * at.yOffset + row * at.wrapYOffset)
            b.auraIndex = a.index
            b.icon:SetTexture(a.icon)
            b.count:SetText((a.count and a.count > 1) and a.count or "")
            b.expires = a.expires
            if kind == "debuffs" then
                local col4 = DebuffTypeColor and (DebuffTypeColor[a.dtype or "none"] or DebuffTypeColor.none)
                if col4 then self:SetBorder(b, col4.r, col4.g, col4.b) end
            else
                self:SetBorder(b, 0, 0, 0)
            end
            self:UpdateTimer(b)
            b:Show()
        elseif b then
            b.auraIndex, b.expires = nil, nil
            b:Hide()
        end
    end
    f:Show()
end

function A:UpdateAllLive()
    for _, kind in ipairs(self.KINDS) do self:UpdateLive(kind) end
end

-- Passe en mode secours (automatique ou /ag secours)
function A:EnableFallback(reason, quiet)
    if self.fallback then return end
    self.fallback = true
    self.fallbackReason = reason
    for _, kind in ipairs(self.KINDS) do
        local h = self.headers[kind]
        if h then h:SetAlpha(0) end             -- la grille sécurisée vide ne sert à rien : on la cache
    end
    self:RefreshDisplayMode()
    if not quiet then
        A.Print(string.format(L["|cffffd25amode secours activé|r : %s. Tes buffs s'affichent quand même ; le clic droit pour retirer ne marche que hors combat."], reason or ""))
    end
end

function A:DisableFallback()
    if not self.fallback then return end
    self.fallback = false
    self:RefreshDisplayMode()      -- reste en affichage AuraGrid si des auras sont masquées
end

-- Combien de boutons la grille sécurisée affiche-t-elle vraiment ?
function A:SecureShownCount(kind)
    local h = self.headers[kind]
    if not h then return 0 end
    local n = 0
    for _, child in ipairs({ h:GetChildren() }) do
        if child:IsShown() and (child:GetAttribute("index") or child:GetAttribute("target-slot")) then n = n + 1 end
    end
    return n
end

-- Détection : le jeu voit des auras mais la grille sécurisée n'en montre aucune -> secours
function A:CheckSecure()
    if self.fallback or not self.ready or self.db.settings.forceSecure then return end
    if self.headerError then
        return self:EnableFallback(L["la grille sécurisée n'existe pas sur ce client"])
    end
    for _, kind in ipairs(self.KINDS) do
        local seen = #self:ReadAuras(kind)
        if seen > 0 and self:SecureShownCount(kind) == 0 then
            self.emptyStrikes = (self.emptyStrikes or 0) + 1
            if self.emptyStrikes >= 2 then
                return self:EnableFallback(string.format(L["la grille sécurisée n'affiche pas tes %s"], self:KindLabel(kind):lower()))
            end
            return
        end
    end
    self.emptyStrikes = 0
end

-- Diagnostic complet : /ag debug
function A:Debug()
    local P = A.Print
    P(L["--- diagnostic ---"])
    P(L["API auras : "] .. ((C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) and "C_UnitAuras" or "UnitAura") ..
        L["  ·  mode : "] .. (self.fallback and ("|cffffd25a" .. L["secours"] .. "|r (" .. (self.fallbackReason or "?") .. ")") or L["grille sécurisée"]) ..
        L["  ·  démo : "] .. (self.demo and "ON" or "OFF") .. L["  ·  auras masquées : "] .. self:HiddenCount())
    if self.headerError then P("|cffff5555" .. L["erreur grille sécurisée :"] .. "|r " .. self.headerError) end
    for _, kind in ipairs(self.KINDS) do
        local h = self.headers[kind]
        local x, y = self:Pos(kind)
        local children = h and select("#", h:GetChildren()) or 0
        P(string.format(L["%s : le jeu voit %d aura(s)  ·  grille sécurisée : %s, %d bouton(s) créé(s), %d affiché(s)  ·  position %d,%d"],
            self:KindLabel(kind), #self:ReadAuras(kind),
            h and ((h:IsShown() and L["visible"] or L["cachée"]) .. ", alpha " .. string.format("%.1f", h:GetAlpha())) or L["absente"],
            children, self:SecureShownCount(kind), x, y))
    end
end

-- Événements propres au mode secours
local f = CreateFrame("Frame")
f:RegisterEvent("UNIT_AURA")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, event, unit)
    if not A.db then return end
    if event == "UNIT_AURA" and unit ~= "player" then return end
    if event == "PLAYER_LOGIN" then
        C_Timer.After(3, function() A:CheckSecure() end)
        return
    end
    if A:OwnDisplay() then A:UpdateAllLive() end
    if not A.fallback then C_Timer.After(1, function() A:CheckSecure() end) end
    if A.RefreshAuraTabs then A:RefreshAuraTabs() end
end)
