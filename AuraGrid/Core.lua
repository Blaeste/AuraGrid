-- AuraGrid : buffs / debuffs du joueur en grilles déplaçables (SecureAuraHeaderTemplate)
local ADDON, ns = ...
local A = {}
ns.A = A
_G.AuraGrid = A
local L = ns.L

local BASE = 32          -- taille des boutons dans le template (on change la taille via SetScale)
local TIMER_SPACE = 12   -- place pour le minuteur sous l'icône
A.BASE = BASE
A.headers, A.movers, A.buttons = {}, {}, {}

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffd25aAuraGrid|r: " .. msg) end
A.Print = Print
local function isSecret(v) return issecretvalue and issecretvalue(v) or false end
local function clean(v) if v == nil or isSecret(v) then return nil end return v end

A.DEFAULTS = {
    buffs   = { orient = "H", dirX = "LEFT", dirY = "DOWN", perLine = 12, lines = 3, size = 32, spacing = 4, sort = "TIME" },
    debuffs = { orient = "H", dirX = "LEFT", dirY = "DOWN", perLine = 8,  lines = 2, size = 36, spacing = 4, sort = "TIME" },
}
A.KINDS = { "buffs", "debuffs" }
A.LABEL = { buffs = "Buffs", debuffs = "Debuffs" }   -- sert aussi aux noms de cadres : ne pas traduire ici
function A:KindLabel(kind) return L[self.LABEL[kind]] end   -- libellé affiché (traduit à l'affichage)

---------------------------------------------------------------------------
-- Lecture des auras (API classique OU C_UnitAuras récent)
---------------------------------------------------------------------------
-- Sur ce client, en combat, les auras peuvent être « secrètes » : l'API lève alors une erreur
-- (« Auras cannot be accessed when secret while tainted ») au lieu de répondre. On l'attrape :
-- renvoie nil, true quand la lecture est bloquée (l'appelant garde alors l'affichage précédent).
function A.GetAura(unit, index, filter)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, d = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
        if not ok then return nil, true end
        if not d then return nil end
        if isSecret(d.name) then return nil, true end
        return clean(d.name), clean(d.icon), clean(d.applications), clean(d.dispelName), clean(d.duration), clean(d.expirationTime)
    end
    if not UnitAura then return nil end
    local ok, name, icon, count, dtype, duration, expires = pcall(UnitAura, unit, index, filter)
    if not ok then return nil, true end
    if isSecret(name) then return nil, true end
    return clean(name), clean(icon), clean(count), clean(dtype), clean(duration), clean(expires)
end

---------------------------------------------------------------------------
-- Géométrie d'une grille
---------------------------------------------------------------------------
-- coin du premier bouton : TOPRIGHT si on pousse vers la gauche et vers le bas, etc.
function A:Corner(c)
    return (c.dirY == "DOWN" and "TOP" or "BOTTOM") .. (c.dirX == "LEFT" and "RIGHT" or "LEFT")
end

function A:TimerSpace()
    return self.db.settings.timer and TIMER_SPACE or 0
end

-- attributs du header (en unités « non mises à l'échelle » du template)
function A:LayoutAttributes(c)
    local scale = c.size / BASE
    local gap = c.spacing / scale
    local sx = (c.dirX == "LEFT" and -1 or 1) * (BASE + gap)
    local sy = (c.dirY == "DOWN" and -1 or 1) * (BASE + gap + self:TimerSpace())
    local at = { point = self:Corner(c), wrapAfter = c.perLine, maxWraps = c.lines }
    if c.orient == "H" then
        at.xOffset, at.yOffset, at.wrapXOffset, at.wrapYOffset = sx, 0, 0, sy
    else
        at.xOffset, at.yOffset, at.wrapXOffset, at.wrapYOffset = 0, sy, sx, 0
    end
    at.sortMethod = c.sort
    at.sortDirection = (c.sort == "TIME") and "-" or "+"
    return at, scale
end

-- taille à l'écran de la grille pleine (pour le cadre de déplacement)
function A:GridSize(c)
    local cols, rows = c.perLine, c.lines
    if c.orient == "V" then cols, rows = c.lines, c.perLine end
    local timer = self:TimerSpace() * c.size / BASE
    return cols * (c.size + c.spacing) - c.spacing, rows * (c.size + c.spacing + timer) - c.spacing
end

-- position par défaut du coin (coordonnées depuis le coin bas-gauche de l'écran)
function A:DefaultPos(kind)
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if kind == "buffs" then return w - 205, h - 13 end
    return w - 205, h - 160
end

function A:Pos(kind)
    local c = self.db[kind]
    if not c.x then c.x, c.y = self:DefaultPos(kind) end
    return c.x, c.y
end

---------------------------------------------------------------------------
-- Headers sécurisés
---------------------------------------------------------------------------
function A:CreateHeader(kind)
    local h = CreateFrame("Frame", "AuraGrid" .. self.LABEL[kind] .. "Header", UIParent, "SecureAuraHeaderTemplate")
    h.kind = kind
    h:SetAttribute("unit", "player")
    h:SetAttribute("filter", kind == "buffs" and "HELPFUL" or "HARMFUL")
    h:SetAttribute("template", "AuraGridButtonTemplate")
    h:SetAttribute("minWidth", 1)
    h:SetAttribute("minHeight", 1)
    if kind == "buffs" then
        h:SetAttribute("includeWeapons", 1)
        h:SetAttribute("weaponTemplate", "AuraGridButtonTemplate")
    end
    h:SetFrameStrata("MEDIUM")
    self.headers[kind] = h
    return h
end

-- Applique réglages + position. Hors combat uniquement (le header est protégé).
function A:Apply(kind)
    if InCombatLockdown() then
        self.pending = true
        return false
    end
    local h, c = self.headers[kind], self.db[kind]
    local at, scale = self:LayoutAttributes(c)
    local x, y = self:Pos(kind)
    if h then
        h:SetScale(scale)
        for k, v in pairs(at) do h:SetAttribute(k, v) end
        h:ClearAllPoints()
        h:SetPoint(at.point, UIParent, "BOTTOMLEFT", x / scale, y / scale)
        h:Show()
    end
    -- cadre de déplacement + démo mis à jour même sans grille sécurisée
    self:UpdateMover(kind)
    if self.demo and self.UpdateDemo then self:UpdateDemo(kind) end
    if self.UpdateLive and self:OwnDisplay() then self:UpdateLive(kind) end
    return true
end

function A:ApplyAll()
    local ok = true
    for _, kind in ipairs(self.KINDS) do ok = self:Apply(kind) and ok end
    return ok
end

---------------------------------------------------------------------------
-- Boutons (créés par le header à partir du template XML)
---------------------------------------------------------------------------
local function Edge(btn, p1, p2, vertical)
    local e = btn:CreateTexture(nil, "OVERLAY")
    e:SetPoint(p1); e:SetPoint(p2)
    if vertical then e:SetWidth(1) else e:SetHeight(1) end
    return e
end

function AuraGrid_InitButton(btn)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints()
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.edges = {
        Edge(btn, "TOPLEFT", "TOPRIGHT"), Edge(btn, "BOTTOMLEFT", "BOTTOMRIGHT"),
        Edge(btn, "TOPLEFT", "BOTTOMLEFT", true), Edge(btn, "TOPRIGHT", "BOTTOMRIGHT", true),
    }
    btn.count = btn:CreateFontString(nil, "OVERLAY")
    btn.count:SetFont("Fonts\\ARIALN.TTF", 13, "OUTLINE")
    btn.count:SetPoint("BOTTOMRIGHT", -1, 2)
    btn.timer = btn:CreateFontString(nil, "OVERLAY")
    btn.timer:SetFont("Fonts\\ARIALN.TTF", 11, "OUTLINE")
    btn.timer:SetPoint("TOP", btn, "BOTTOM", 0, -1)
    btn:RegisterForClicks("RightButtonUp")
    A.buttons[btn] = true
    A:SetBorder(btn, 0, 0, 0)
end

function A:SetBorder(btn, r, g, b)
    for _, e in ipairs(btn.edges) do e:SetColorTexture(r, g, b, 1) end
end

function AuraGrid_OnAttributeChanged(btn, name)
    if name == "index" or name == "target-slot" then A:UpdateButton(btn) end
end

function AuraGrid_OnEnter(btn)
    GameTooltip:SetOwner(btn, "ANCHOR_BOTTOMLEFT")
    local slot = btn:GetAttribute("target-slot")
    if slot then
        GameTooltip:SetInventoryItem("player", slot)
    else
        local h = btn:GetParent()
        local index = btn:GetAttribute("index")
        if index and h then GameTooltip:SetUnitAura("player", index, h:GetAttribute("filter")) end
    end
    GameTooltip:AddLine(L["Clic droit : retirer"], 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

function AuraGrid_OnLeave() GameTooltip:Hide() end

function A:UpdateButton(btn)
    local h = btn:GetParent()
    if not h or not h.kind or not btn.icon then return end
    local slot = btn:GetAttribute("target-slot")
    if slot then
        -- enchantement d'arme temporaire (poison, pierre à aiguiser...)
        local _, mhExp, mhCharges, _, _, ohExp, ohCharges = GetWeaponEnchantInfo()
        local exp, charges = mhExp, mhCharges
        if slot ~= 16 then exp, charges = ohExp, ohCharges end
        btn.icon:SetTexture(GetInventoryItemTexture("player", slot))
        btn.count:SetText((charges and charges > 1) and charges or "")
        btn.expires = exp and (GetTime() + exp / 1000) or nil
        self:SetBorder(btn, 0.6, 0.3, 1)
        self:UpdateTimer(btn)
        return
    end
    local index = btn:GetAttribute("index")
    if not index then return end
    local name, icon, count, dtype, _, expires = A.GetAura("player", index, h:GetAttribute("filter"))
    if not name and icon == true then return end   -- lecture bloquée (combat) : on garde l'affichage
    if not name then
        btn.expires = nil
        return
    end
    btn.icon:SetTexture(icon)
    btn.count:SetText((count and count > 1) and count or "")
    btn.expires = (expires and expires > 0) and expires or nil
    if h.kind == "debuffs" then
        local c = DebuffTypeColor and (DebuffTypeColor[dtype or "none"] or DebuffTypeColor.none)
        if c then self:SetBorder(btn, c.r, c.g, c.b) else self:SetBorder(btn, 0.8, 0, 0) end
    else
        self:SetBorder(btn, 0, 0, 0)
    end
    self:UpdateTimer(btn)
end

function A.FormatTime(left)
    if left >= 3600 then return math.floor(left / 3600 + 0.5) .. "h" end
    if left >= 60 then return math.floor(left / 60 + 0.5) .. "m" end
    if left >= 10 then return math.floor(left + 0.5) .. "s" end
    return string.format("%.1f", left)
end

function A:UpdateTimer(btn)
    if not self.db.settings.timer or not btn.expires then
        btn.timer:SetText("")
        return
    end
    local left = btn.expires - GetTime()
    if left <= 0 then btn.timer:SetText("") return end
    btn.timer:SetText(A.FormatTime(left))
    if left < 10 then btn.timer:SetTextColor(1, 0.35, 0.35) else btn.timer:SetTextColor(1, 0.9, 0.6) end
end

function A:RefreshButtons()
    for btn in pairs(self.buttons) do
        if btn:IsVisible() then self:UpdateButton(btn) end
    end
end

---------------------------------------------------------------------------
-- Cadres de déplacement (mode déverrouillé)
---------------------------------------------------------------------------
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- Déplace EN DIRECT la vraie grille, l'aperçu démo et le cadre (sans recalculer toute la grille)
function A:Reposition(kind)
    local c = self.db[kind]
    local x, y = self:Pos(kind)
    local corner = self:Corner(c)
    local h = self.headers[kind]
    if h and not InCombatLockdown() then
        local s = h:GetScale()
        h:ClearAllPoints()
        h:SetPoint(corner, UIParent, "BOTTOMLEFT", x / s, y / s)
    end
    -- aperçu démo + grille de secours (attention : ipairs s'arrêterait au 1er nil, d'où la boucle à la main)
    for _, group in pairs({ demo = self.previews or false, live = self.live or false }) do
        local p = group and group[kind]
        if p and p:IsShown() then
            local s = p:GetScale()
            p:ClearAllPoints()
            p:SetPoint(corner, UIParent, "BOTTOMLEFT", x / s, y / s)
        end
    end
    local m = self.movers[kind]
    if m then
        m:ClearAllPoints()
        m:SetPoint(corner, UIParent, "BOTTOMLEFT", x, y)
        self:PlaceLabel(kind)
    end
    if self.RefreshCoords then self:RefreshCoords() end
end

-- Décalage précis (flèches des options)
function A:Nudge(kind, dx, dy)
    if InCombatLockdown() then return Print(L["impossible de déplacer en combat."]) end
    local x, y = self:Pos(kind)
    self.db[kind].x = clamp(x + dx, 0, UIParent:GetWidth())
    self.db[kind].y = clamp(y + dy, 0, UIParent:GetHeight())
    self:Reposition(kind)
end

local function StopDrag(m)
    m:SetScript("OnUpdate", nil)
    m.drag = nil
end

local VIOLET, GOLD = { 0.545, 0.424, 1 }, { 1, 0.82, 0.35 }

-- bordure épaisse (2 px) recolorable
local function ThickBorder(f, size)
    local edges = {}
    for i, s in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true } }) do
        local e = f:CreateTexture(nil, "OVERLAY")
        e:SetPoint(s[1]); e:SetPoint(s[2])
        if s[3] then e:SetWidth(size) else e:SetHeight(size) end
        edges[i] = e
    end
    return function(c, a) for _, e in ipairs(edges) do e:SetColorTexture(c[1], c[2], c[3], a or 1) end end
end

function A:CreateMover(kind)
    -- au-dessus de TOUT (y compris la fenêtre d'options) pour qu'on le voie et qu'on puisse l'attraper
    local m = CreateFrame("Frame", nil, UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetToplevel(true)
    m:EnableMouse(true)
    -- cadre visible : un peu plus grand que la grille, pour ne couper ni les icônes ni les minuteurs (voir PlaceLabel)
    m.box = CreateFrame("Frame", nil, m)
    m.box:SetFrameLevel(m:GetFrameLevel())
    m.bg = m.box:CreateTexture(nil, "BACKGROUND")
    m.bg:SetAllPoints()
    m.SetBorder = ThickBorder(m.box, 2)
    local function Idle()
        m.bg:SetColorTexture(VIOLET[1], VIOLET[2], VIOLET[3], 0.18)
        m.SetBorder(VIOLET, 1)
    end
    local function Hot()
        m.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.22)
        m.SetBorder(GOLD, 1)
    end
    m.Idle, m.Hot = Idle, Hot
    Idle()

    -- grande étiquette à côté du cadre (placée par PlaceLabel)
    m.label = m:CreateFontString(nil, "OVERLAY")
    m.label:SetFont("Fonts\\FRIZQT__.TTF", 14, "OUTLINE")
    m.label:SetText("|cffffd25a" .. self:KindLabel(kind):upper() .. "|r\n|cffdddddd" .. L["glisse l'ancre ou le cadre"] .. "|r")

    -- L'ANCRE : gros carré doré avec l'icône « déplacer », qui pulse, sur le coin de la 1re icône
    local a = CreateFrame("Frame", nil, m)
    a:SetSize(30, 30)
    a:SetFrameLevel(m:GetFrameLevel() + 5)
    a:EnableMouse(true)
    a.bg = a:CreateTexture(nil, "BACKGROUND")
    a.bg:SetAllPoints()
    a.bg:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    a.SetBorder = ThickBorder(a, 2)
    a.SetBorder({ 0.1, 0.06, 0.02 }, 1)
    a.icon = a:CreateTexture(nil, "ARTWORK")
    a.icon:SetPoint("TOPLEFT", 4, -4)
    a.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    a.icon:SetTexture("Interface\\CURSOR\\UI-Cursor-Move")
    local pulse = a:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.55)
    fade:SetDuration(0.7)
    a.pulse = pulse
    m.anchor = a

    -- coordonnées affichées pendant le glissement
    m.coords = m:CreateFontString(nil, "OVERLAY")
    m.coords:SetFont("Fonts\\ARIALN.TTF", 12, "OUTLINE")
    m.coords:SetPoint("TOP", a, "BOTTOM", 0, -3)

    -- glisser-déposer « à la main » : la grille suit la souris à chaque image
    local function Begin(_, button)
        if button ~= "LeftButton" then return end
        if InCombatLockdown() then return Print(L["impossible de déplacer en combat."]) end
        local scale = UIParent:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        local x0, y0 = A:Pos(kind)
        m.drag = { cx = cx / scale, cy = cy / scale, x = x0, y = y0, scale = scale }
        Hot()
        m:SetScript("OnUpdate", function(self)
            if InCombatLockdown() then return StopDrag(self) end
            local d = self.drag
            local nx, ny = GetCursorPosition()
            local c = A.db[kind]
            c.x = clamp(d.x + nx / d.scale - d.cx, 0, UIParent:GetWidth())
            c.y = clamp(d.y + ny / d.scale - d.cy, 0, UIParent:GetHeight())
            A:Reposition(kind)
            self.coords:SetText(string.format("%d , %d", math.floor(c.x + 0.5), math.floor(c.y + 0.5)))
        end)
    end
    local function Finish()
        StopDrag(m)
        m.coords:SetText("")
        Idle()
    end
    for _, f in ipairs({ m, a }) do
        f:SetScript("OnMouseDown", Begin)
        f:SetScript("OnMouseUp", Finish)
        f:SetScript("OnEnter", function() if not m.drag then Hot() end end)
        f:SetScript("OnLeave", function() if not m.drag then Idle() end end)
    end
    m:SetScript("OnShow", function() a.pulse:Play() end)
    m:SetScript("OnHide", function() a.pulse:Stop(); Finish() end)
    m:Hide()
    self.movers[kind] = m
end

-- Cadre visible et étiquette. L'étiquette se range à côté de la grille, à l'opposé de l'ancre dorée : elle ne passe
-- ni sous l'ancre, ni sur l'autre grille, ni hors de l'écran en haut. Sans place de ce côté, elle va de l'autre.
local PAD, GAP, ANCHOR = 3, 8, 15
function A:PlaceLabel(kind)
    local m, c = self.movers[kind], self.db[kind]
    if not m then return end
    local x = self:Pos(kind)
    local w = math.max((self:GridSize(c)), 60)
    local left = c.dirX == "LEFT"            -- la grille part de la droite : ancre à droite
    -- les minuteurs sont sous les icônes : vers le haut, ceux de la 1re ligne dépassent sous le coin de départ
    local timer = self:TimerSpace() * c.size / BASE
    local low = PAD + (timer > 0 and 3 or 0) + (c.dirY == "DOWN" and 0 or timer)
    m.box:ClearAllPoints()
    m.box:SetPoint("TOPLEFT", m, "TOPLEFT", -PAD, PAD)
    m.box:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", PAD, -low)

    local need = (m.label:GetStringWidth() or 0) + PAD + GAP
    local x1 = left and x - w or x           -- bord gauche de la grille
    local onLeft = left
    if left and x1 < need then onLeft = false
    elseif not left and UIParent:GetWidth() - (x1 + w) < need then onLeft = true end
    local gap = PAD + GAP + ((onLeft ~= left) and ANCHOR or 0)
    m.label:ClearAllPoints()
    m.label:SetJustifyH(onLeft and "RIGHT" or "LEFT")
    if onLeft then m.label:SetPoint("TOPRIGHT", m, "TOPLEFT", -gap, 0)
    else m.label:SetPoint("TOPLEFT", m, "TOPRIGHT", gap, 0) end
end

function A:UpdateMover(kind)
    local m, c = self.movers[kind], self.db[kind]
    if not m then return end
    local w, h = self:GridSize(c)
    local corner = self:Corner(c)
    local x, y = self:Pos(kind)
    m:SetSize(math.max(w, 60), math.max(h, 30))
    m:ClearAllPoints()
    m:SetPoint(corner, UIParent, "BOTTOMLEFT", x, y)
    -- l'ancre est centrée sur le coin de départ de la grille (là où s'affiche la 1re icône)
    m.anchor:ClearAllPoints()
    m.anchor:SetPoint("CENTER", m, corner)
    self:PlaceLabel(kind)
    -- visible si déverrouillé OU pendant que les options sont ouvertes (jamais en combat)
    m:SetShown((not self.db.settings.locked or self.editing) and not InCombatLockdown())
end

function A:SetEditing(on)
    self.editing = on and true or false
    for _, kind in ipairs(self.KINDS) do self:UpdateMover(kind) end
end

-- Les cadres de déplacement sont-ils VRAIMENT affichés en ce moment ?
function A:MoversVisible()
    return (not self.db.settings.locked or self.editing) and not InCombatLockdown()
end

-- Interrupteur unique (bouton des options, clic droit minimap, /ag lock|unlock) :
-- agit sur ce qu'on voit, que les options soient ouvertes ou non.
function A:ToggleMove(show)
    if show == nil then show = not self:MoversVisible() end
    if show then
        if InCombatLockdown() then return Print(L["impossible de déverrouiller en combat."]) end
        self:SetLocked(false)
    else
        self.editing = false        -- sinon les options ouvertes garderaient les cadres affichés
        self:SetLocked(true)
    end
    if self.RefreshOptions then self:RefreshOptions() end
end

function A:SetLocked(locked)
    if not locked and InCombatLockdown() then return Print(L["impossible de déverrouiller en combat."]) end
    self.db.settings.locked = locked
    for _, kind in ipairs(self.KINDS) do self:UpdateMover(kind) end
end

function A:ResetPositions()
    if InCombatLockdown() then return Print(L["impossible en combat."]) end
    for _, kind in ipairs(self.KINDS) do
        self.db[kind].x, self.db[kind].y = nil, nil
        self:Apply(kind)
    end
end

---------------------------------------------------------------------------
-- Cadres Blizzard
---------------------------------------------------------------------------
function A:HideBlizzard()
    for _, n in ipairs({ "BuffFrame", "DebuffFrame", "TemporaryEnchantFrame" }) do
        local f = _G[n]
        if f then
            f:UnregisterAllEvents()
            f:Hide()
            if not f.__auraGridHooked then
                f.__auraGridHooked = true
                hooksecurefunc(f, "Show", function(s) if A.db.settings.hideBlizzard then s:Hide() end end)
            end
        end
    end
end

---------------------------------------------------------------------------
-- Événements
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("UNIT_AURA")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")

local function Setup()
    -- 1) les cadres de déplacement d'abord : ils ne dépendent de rien
    for _, kind in ipairs(A.KINDS) do A:CreateMover(kind) end
    -- 2) les grilles sécurisées : si le client ne les gère pas, on le dit clairement au lieu de tout casser
    local okAll = true
    for _, kind in ipairs(A.KINDS) do
        local ok, err = pcall(A.CreateHeader, A, kind)
        if not ok then
            okAll = false
            A.headerError = tostring(err)
        end
    end
    if okAll then
        if A.db.settings.hideBlizzard then A:HideBlizzard() end
    else
        Print(L["|cffff5555impossible de créer les grilles sécurisées sur ce client|r : passage en mode secours."])
        Print(L["détail : "] .. (A.headerError or "?"))
    end
    A:ApplyAll()
    A.ready = true
end

ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        AuraGridDB = AuraGridDB or {}
        local db = AuraGridDB
        for _, kind in ipairs(A.KINDS) do
            db[kind] = db[kind] or {}
            for k, v in pairs(A.DEFAULTS[kind]) do
                if db[kind][k] == nil then db[kind][k] = v end
            end
        end
        db.settings = db.settings or {}
        local s = db.settings
        if s.locked == nil then s.locked = true end
        if s.timer == nil then s.timer = true end
        if s.hideBlizzard == nil then s.hideBlizzard = true end
        if s.minimap == nil then s.minimap = true end
        if s.lang ~= "fr" and s.lang ~= "en" then s.lang = "auto" end
        ns.SetLanguage(s.lang)           -- langue fixée une fois pour toute la session
        db.hidden = db.hidden or {}
        A.db = db
    elseif event == "PLAYER_LOGIN" then
        if InCombatLockdown() then A.setupPending = true else Setup() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if A.setupPending then A.setupPending = nil; Setup() end
        if A.pending then
            A.pending = nil
            A:ApplyAll()
            Print(L["réglages appliqués (fin du combat)."])
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if A.demo then
            A:SetDemo(false)             -- on retrouve tout de suite les vraies auras
            Print(L["mode démo coupé (combat)."])
        end
        if A.db and not A.db.settings.locked then
            A:SetLocked(true)            -- on referme les cadres de déplacement en entrant en combat
            Print(L["cadres verrouillés (combat)."])
        end
        if A.editing then A:SetEditing(false) end
    elseif event == "UNIT_AURA" and arg1 == "player" then
        C_Timer.After(0, function() A:RefreshButtons() end)
    elseif event == "PLAYER_ENTERING_WORLD" and A.ready then
        A:RefreshButtons()
    end
end)

-- minuteurs : une seule boucle pour tous les boutons (5 fois / seconde)
local acc = 0
ev:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.2 or not A.db then return end
    acc = 0
    for btn in pairs(A.buttons) do
        if btn:IsVisible() then A:UpdateTimer(btn) end
    end
end)

function AuraGrid_OnCompartmentClick() A:ToggleOptions() end

SLASH_AURAGRID1 = "/ag"
SLASH_AURAGRID2 = "/auragrid"
local function Help()
    Print(L["/ag : ouvrir/fermer les options"])
    Print(L["/ag unlock | lock : déverrouiller / verrouiller les grilles"])
    Print(L["/ag reset : positions par défaut"])
    Print(L["/ag demo : mode démo  -  /ag minimap : bouton minimap"])
    Print(L["/ag secours : mode secours  -  /ag debug : diagnostic"])
    Print(L["/ag lang auto|fr|en : langue (après /reload)"])
end

SlashCmdList.AURAGRID = function(msg)
    msg = (msg or ""):lower()
    local langArg = msg:match("^lang%s*(%S*)%s*$")
    if langArg then
        if langArg == "auto" or langArg == "fr" or langArg == "en" then
            A.db.settings.lang = langArg
            Print(L["Langue enregistrée : tape /reload pour l'appliquer."])
        else
            Print(L["/ag lang auto|fr|en : langue (après /reload)"])
        end
    elseif msg == "help" or msg == "aide" or msg == "?" then
        Help()
    elseif msg == "unlock" or msg == "move" or msg == "deplacer" then
        A:ToggleMove(true)
        -- diagnostic : où sont les cadres, et les grilles sécurisées existent-elles ?
        for _, kind in ipairs(A.KINDS) do
            local m = A.movers[kind]
            local x, y = A:Pos(kind)
            if not m then
                Print("|cffff5555" .. string.format(L["%s : cadre de déplacement absent !"], A:KindLabel(kind)) .. "|r")
            else
                Print(string.format(L["%s : ancre dorée en x=%d y=%d (%s)"], A:KindLabel(kind), x, y, m:IsShown() and L["visible"] or ("|cffff5555" .. L["caché"] .. "|r")))
            end
        end
        if A.headerError then Print("|cffff5555" .. L["grilles sécurisées indisponibles :"] .. "|r " .. A.headerError) end
    elseif msg == "lock" then
        A:ToggleMove(false)
    elseif msg == "reset" then
        A:ResetPositions()
    elseif msg == "debug" then
        A:Debug()
    elseif msg == "secours" or msg == "fallback" then
        if A.fallback then
            A.db.settings.forceSecure = true
            A:DisableFallback()
            Print(L["mode secours désactivé (grille sécurisée forcée). /ag secours pour le remettre."])
        else
            A.db.settings.forceSecure = nil
            A:EnableFallback(L["demandé avec /ag secours"])
        end
    elseif msg == "demo" or msg == "d\195\169mo" then   -- alias saisi « démo » (commande, pas un texte affiché)
        A:SetDemo(not A.demo)
        Print(L["mode démo : "] .. (A.demo and "ON" or "OFF"))
    elseif msg == "minimap" then
        A.db.settings.minimap = not A.db.settings.minimap
        A:UpdateMinimapButton()
        Print(L["bouton minimap : "] .. (A.db.settings.minimap and L["affiché"] or L["masqué"]))
    else
        A:ToggleOptions()
    end
end
