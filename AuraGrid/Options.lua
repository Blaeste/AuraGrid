-- AuraGrid : fenêtre d'options (surfaces du jeu : Theme.lua)
local ADDON, ns = ...
local A = ns.A
local L = ns.L

local LOGO_ROUND = "Interface\\AddOns\\AuraGrid\\LogoRound"
local Kit = ns.Kit
local C = Kit.C
local RED = { 1, 0.40, 0.33 }                   -- debuffs, auras masquées

local function Muted(parent) return Kit.Text(parent, 11, C.mut[1], C.mut[2], C.mut[3]) end
-- titre de section : police du jeu, filet qui s'efface vers la droite
local function Section(p, text, c)
    local fs = Kit.Title(p, 12, c)
    fs:SetPoint("TOPLEFT", 12, -10)
    fs:SetText(text)
    local line = Kit.Rule(p)
    line:SetPoint("TOPLEFT", 12, -26)
    line:SetPoint("TOPRIGHT", -12, -26)
    return fs
end

---------------------------------------------------------------------------
-- Groupes de choix (un seul choisi)
---------------------------------------------------------------------------
local W, H = 620, 526
local LANG_ORDER = { "auto", "fr", "en" }
local LANG_LABEL = { auto = "Auto", fr = "Français", en = "English" }   -- traduit à l'affichage
local function NextIn(list, cur)
    for i, v in ipairs(list) do
        if v == cur then return list[i % #list + 1] end
    end
    return list[1]
end
local TOP = -56                                 -- haut des panneaux, sous les onglets
local COL_W = (W - 9 * 2 - 8) / 2

-- réglage = { titre, clé, { {valeur, libellé}, ... }, largeur d'un choix }  (titres / libellés passés dans L[] à l'affichage)
local SETTINGS = {
    { "Disposition", "orient", { { "H", "Horizontale" }, { "V", "Verticale" } }, 135 },
    { "Sens horizontal", "dirX", { { "LEFT", "Vers la gauche" }, { "RIGHT", "Vers la droite" } }, 135 },
    { "Sens vertical", "dirY", { { "DOWN", "Vers le bas" }, { "UP", "Vers le haut" } }, 135 },
    { "Icônes par ligne (ou colonne)", "perLine", { { 4, "4" }, { 6, "6" }, { 8, "8" }, { 10, "10" }, { 12, "12" }, { 16, "16" } }, 43 },
    { "Nombre de lignes (ou colonnes)", "lines", { { 1, "1" }, { 2, "2" }, { 3, "3" }, { 4, "4" }, { 6, "6" } }, 43 },
    { "Taille des icônes", "size", { { 24, "24" }, { 28, "28" }, { 32, "32" }, { 36, "36" }, { 40, "40" }, { 48, "48" } }, 43 },
    { "Espacement", "spacing", { { 0, "0" }, { 2, "2" }, { 4, "4" }, { 6, "6" }, { 8, "8" } }, 43 },
    { "Tri", "sort", { { "TIME", "Temps restant" }, { "NAME", "Nom" }, { "INDEX", "Ordre" } }, 89 },
}

function A:CreateOptions()
    local o = CreateFrame("Frame", "AuraGridOptions", UIParent)
    o:SetSize(W, H)
    o:SetPoint("CENTER")
    o:SetFrameStrata("DIALOG")
    o:SetToplevel(true)
    o:SetMovable(true)
    o:EnableMouse(true)
    o:SetClampedToScreen(true)
    o:Hide()
    tinsert(UISpecialFrames, "AuraGridOptions")
    -- le mode démo s'allume à l'ouverture des options (hors combat) et s'éteint à la fermeture
    o:SetScript("OnShow", function()
        -- onglet Réglages : démo + cadres de déplacement ; onglets d'auras : tes vraies auras
        A:ShowOptionsPage(A.optionsPage or "settings")
    end)
    o:SetScript("OnHide", function()
        if A.demo then A:SetDemo(false) end
        A:SetEditing(false)
    end)
    self.options = o

    -- cadre du jeu, titre, logo dans le rond
    local frame = Kit.Window(o, "AuraGrid", true)
    local function Movable(f)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", function() o:StartMoving() end)
        f:SetScript("OnDragStop", function() o:StopMovingOrSizing() end)
    end
    local band = CreateFrame("Frame", nil, o)
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT", -26, 0)
    band:SetHeight(24)
    Movable(band)
    local logo = CreateFrame("Frame", nil, o)
    logo:SetSize(56, 56)
    logo:SetPoint("CENTER", o, "TOPLEFT", 25, -22)
    logo:SetFrameLevel(o:GetFrameLevel() + 5)
    Movable(logo)
    local face = logo:CreateTexture(nil, "ARTWORK")
    face:SetAllPoints()
    face:SetTexture(LOGO_ROUND)
    local close = Kit.Close(frame, 24)
    close:SetPoint("TOPRIGHT", 1, 1)
    close:SetScript("OnClick", function() o:Hide() end)

    -- onglets + pages
    o.pages, o.tabs = {}, {}
    local pg = CreateFrame("Frame", nil, o)
    pg:SetAllPoints()
    o.pages.settings = pg
    for _, id in ipairs({ "active", "hidden" }) do
        local page = CreateFrame("Frame", nil, o)
        page:SetAllPoints()
        page:Hide()
        o.pages[id] = page
    end
    local TABS = { { "settings", L["Réglages"] }, { "active", L["Auras actives"] }, { "hidden", L["Masquées"] } }
    for i, t in ipairs(TABS) do
        local tab = Kit.Tab(o, t[2])
        tab:SetFrameLevel(o:GetFrameLevel() + 12)
        if i == 1 then
            tab:SetPoint("BOTTOMLEFT", o, "TOPLEFT", 64, TOP - 1)
        else
            tab:SetPoint("BOTTOMLEFT", o.tabs[i - 1], "BOTTOMRIGHT", -8, 0)
        end
        tab:SetScript("OnClick", function() A:ShowOptionsPage(t[1]) end)
        tab.id = t[1]
        o.tabs[i] = tab
    end

    -- réglages communs aux deux grilles
    local top = Kit.Panel(CreateFrame("Frame", nil, pg))
    top:SetPoint("TOPLEFT", 9, TOP)
    top:SetSize(W - 18, 34)
    o.timer = Kit.Check(top, L["Minuteurs"])
    o.timer:SetPoint("LEFT", 12, 0)
    o.timer:SetScript("OnClick", function()
        A.db.settings.timer = not A.db.settings.timer
        A:ApplyAll()
        A:RefreshButtons()
        A:RefreshOptions()
    end)
    o.blizz = Kit.Check(top, L["Masquer ceux de Blizzard"])
    o.blizz:SetPoint("LEFT", o.timer.label, "RIGHT", 22, 0)
    o.blizz:SetScript("OnClick", function()
        A.db.settings.hideBlizzard = not A.db.settings.hideBlizzard
        if A.db.settings.hideBlizzard then
            A:HideBlizzard()
        else
            A.Print(L["les buffs Blizzard reviendront après /reload."])
        end
        A:RefreshOptions()
    end)
    local reset = Kit.Button(top, L["Réinitialiser"], 90, 20)
    reset:SetPoint("RIGHT", -8, 0)
    reset:SetScript("OnClick", function() A:ResetPositions() end)
    o.unlock = Kit.Button(top, L["Déverrouiller (déplacer)"], 140, 20)
    o.unlock:SetPoint("RIGHT", reset, "LEFT", -6, 0)
    o.unlock:SetScript("OnClick", function() A:ToggleMove() end)

    o.msg = Muted(pg)
    o.msg:SetPoint("BOTTOMLEFT", 15, 16)
    o.msg:SetWidth(W - 26 - 120 * 2 - 6 - 10)

    o.demo = Kit.Button(pg, L["Mode démo"], 120, 20, "red")
    o.demo:SetPoint("BOTTOMRIGHT", -11, 12)
    o.demo:SetScript("OnClick", function()
        if InCombatLockdown() then
            o.msg:SetText("|cffff5555" .. L["Pas de mode démo en combat."] .. "|r")
            return
        end
        A:SetDemo(not A.demo)
    end)

    -- langue : bouton qui fait défiler auto / fr / en (appliquée après /reload)
    o.lang = Kit.Button(pg, "", 120, 20)
    o.lang:SetPoint("RIGHT", o.demo, "LEFT", -6, 0)
    o.lang:SetScript("OnClick", function()
        local s = A.db.settings
        s.lang = NextIn(LANG_ORDER, s.lang)
        o.msg:SetText(L["Langue enregistrée : tape /reload pour l'appliquer."])
        A:RefreshOptions()
    end)

    -- deux colonnes : Buffs / Debuffs
    o.groups = {}
    for col, kind in ipairs(A.KINDS) do
        local p = Kit.Panel(CreateFrame("Frame", nil, pg))
        p:SetSize(COL_W, 388)
        p:SetPoint("TOPLEFT", 9 + (col - 1) * (COL_W + 8), TOP - 42)
        Section(p, A:KindLabel(kind), kind == "debuffs" and RED or C.gold)
        local y = -33
        for _, set in ipairs(SETTINGS) do
            local label = Kit.Text(p, 11)
            label:SetPoint("TOPLEFT", 12, y)
            label:SetText(L[set[1]])
            for i, opt in ipairs(set[3]) do
                local pill = Kit.Link(p, L[opt[2]], 18)
                pill:SetWidth(set[4])
                pill:SetPoint("TOPLEFT", 12 + (i - 1) * (set[4] + 3), y - 14)
                pill:SetScript("OnClick", function()
                    A.db[kind][set[2]] = opt[1]
                    if A:Apply(kind) then
                        o.msg:SetText("")
                    else
                        o.msg:SetText("|cffff5555" .. L["En combat : appliqué automatiquement à la fin du combat."] .. "|r")
                    end
                    A:RefreshOptions()
                end)
                pill.kind, pill.key, pill.value = kind, set[2], opt[1]
                o.groups[#o.groups + 1] = pill
            end
            y = y - 39
        end

        -- Position précise : flèches (5 px, Maj = 1 px) + coordonnées en direct
        local plabel = Kit.Text(p, 11)
        plabel:SetPoint("TOPLEFT", 12, y)
        plabel:SetText(L["Position (Maj + clic = 1 px)"])
        local arrows = { { "<", -1, 0 }, { ">", 1, 0 }, { "^", 0, 1 }, { "v", 0, -1 } }
        for i, a in ipairs(arrows) do
            local b = Kit.Button(p, a[1], 28, 18)
            b:SetPoint("TOPLEFT", 12 + (i - 1) * 32, y - 15)
            b:SetScript("OnClick", function()
                local step = IsShiftKeyDown() and 1 or 5
                A:Nudge(kind, a[2] * step, a[3] * step)
            end)
        end
        local coords = Muted(p)
        coords:SetPoint("TOPLEFT", 12 + 4 * 32 + 8, y - 18)
        o.coords = o.coords or {}
        o.coords[kind] = coords
    end
end

function A:RefreshCoords()
    local o = self.options
    if not o or not o.coords then return end
    for kind, fs in pairs(o.coords) do
        local x, y = self:Pos(kind)
        fs:SetText(string.format("x %d   y %d", math.floor(x + 0.5), math.floor(y + 0.5)))
    end
end

function A:RefreshOptions()
    local o = self.options
    if not o then return end
    local s = self.db.settings
    local visible = self:MoversVisible()     -- l'état RÉEL à l'écran, pas seulement le réglage
    Kit.SetActive(o.unlock, visible)
    o.unlock:SetLabel(visible and L["Verrouiller"] or L["Déverrouiller (déplacer)"])
    o.timer:SetChecked(s.timer and true or false)
    o.blizz:SetChecked(s.hideBlizzard and true or false)
    o.demo:SetLabel(self.demo and L["Mode démo : ON"] or L["Mode démo"])
    o.lang:SetLabel(string.format(L["Langue : %s"], L[LANG_LABEL[s.lang] or LANG_LABEL.auto]))
    for _, pill in ipairs(o.groups) do
        Kit.SetActive(pill, self.db[pill.kind][pill.key] == pill.value)
    end
    self:RefreshCoords()
end

function A:ShowOptionsPage(id)
    local o = self.options
    self.optionsPage = id
    for pid, page in pairs(o.pages) do page:SetShown(pid == id) end
    for _, tab in ipairs(o.tabs) do tab:SetSelected(tab.id == id) end
    if not InCombatLockdown() then
        local settings = (id == "settings")
        if self.SetDemo then self:SetDemo(settings) end   -- sur les onglets d'auras on veut voir les VRAIES
        self:SetEditing(settings)
    end
    if id == "settings" then self:RefreshOptions() else self:RefreshAuraTabs() end
end

---------------------------------------------------------------------------
-- Onglets « Auras actives » et « Masquées »
---------------------------------------------------------------------------
local LIST_ROWS, LIST_ROW_H = 13, 28

local function AuraList(page, title, help)
    local list = Kit.Panel(CreateFrame("Frame", nil, page))
    list:SetPoint("TOPLEFT", 9, TOP)
    list:SetSize(W - 18, 430)
    Section(list, title)
    local hl = Muted(list)
    hl:SetPoint("TOPLEFT", 12, -33)
    hl:SetText(help)
    list:EnableMouseWheel(true)
    list.offset = 0
    local bar = Kit.ScrollBar(list)
    bar:SetPoint("TOPRIGHT", -9, -66)
    bar:SetPoint("BOTTOMRIGHT", -9, 20)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    bar:SetObeyStepOnDrag(true)
    bar:SetScript("OnValueChanged", function(_, v)
        v = math.floor((v or 0) + 0.5)
        if v == list.offset then return end
        list.offset = v
        A:RefreshAuraTabs()
    end)
    list:SetScript("OnMouseWheel", function(_, d) bar:SetValue(list.offset - d * 2) end)
    -- borne le défilement au nombre de lignes
    function list:Fit(count)
        local last = math.max(0, count - LIST_ROWS)
        self.offset = math.max(0, math.min(self.offset, last))
        bar:SetMinMaxValues(0, last)
        bar:SetValue(self.offset)
        bar:SetActive(last > 0)
    end
    list.rows = {}
    for i = 1, LIST_ROWS do
        local row = CreateFrame("Frame", nil, list)
        row:SetSize(W - 18 - 30, LIST_ROW_H)
        row:SetPoint("TOPLEFT", 6, -54 - (i - 1) * LIST_ROW_H)
        Kit.Row(row)
        row:Stripe(i)
        row.bar = row:CreateTexture(nil, "ARTWORK")
        row.bar:SetPoint("TOPLEFT", 0, -3)
        row.bar:SetPoint("BOTTOMLEFT", 0, 3)
        row.bar:SetWidth(2)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", 8, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = Kit.Text(row, 12)
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.name:SetWidth(240)
        row.info = Muted(row)
        row.info:SetPoint("LEFT", row, "LEFT", 300, 0)
        row.info:SetWidth(150)
        list.rows[i] = row
    end
    list.empty = Muted(list)
    list.empty:SetPoint("CENTER")
    return list
end

function A:CreateAuraPages()
    local o = self.options
    if o.active then return end

    -- AURAS ACTIVES
    local act = AuraList(o.pages.active, L["Auras actives"],
        L["Toutes tes auras en ce moment. « Affichée » / « Masquée » décide si elle apparaît dans tes grilles."])
    act.empty:SetText(L["Aucun buff ni debuff actif pour l'instant."])
    for _, row in ipairs(act.rows) do
        row.toggle = Kit.Check(row, L["Affichée"])     -- cochée = visible dans tes grilles
        row.toggle:SetPoint("RIGHT", -80, 0)
        row.toggle:SetScript("OnClick", function()
            if row.aura then
                A:SetHidden(row.aura.name, not A:IsHidden(row.aura.name), row.aura.icon, row.aura.kind)
            end
        end)
    end
    act.mode = Muted(o.pages.active)
    act.mode:SetPoint("BOTTOMLEFT", 15, 16)
    act.mode:SetWidth(W - 32)
    o.active = act

    -- MASQUÉES
    local hid = AuraList(o.pages.hidden, L["Auras masquées"],
        L["Elles restent cachées à chaque fois qu'elles reviennent. « Réafficher » pour les remettre dans tes grilles."])
    hid.empty:SetText(L["Aucune aura masquée."])
    for _, row in ipairs(hid.rows) do
        row.restore = Kit.Button(row, L["Réafficher"], 100, 18)
        row.restore:SetPoint("RIGHT", -6, 0)
        row.restore:SetScript("OnClick", function()
            if row.auraName then A:SetHidden(row.auraName, false) end
        end)
    end
    local all = Kit.Button(o.pages.hidden, L["Tout réafficher"], 120, 20, "red")
    all:SetPoint("BOTTOMRIGHT", -11, 12)
    all:SetScript("OnClick", function() A:ShowAllHidden() end)
    o.hidden = hid
end

function A:RefreshAuraTabs()
    local o = self.options
    if not o or not o:IsShown() or not o.active then return end
    local page = self.optionsPage

    if page == "active" then
        local act = o.active
        local entries = {}
        for _, kind in ipairs(self.KINDS) do
            for _, a in ipairs(self:ReadAuras(kind, true)) do
                a.kind = kind
                entries[#entries + 1] = a
            end
        end
        act:Fit(#entries)
        for i, row in ipairs(act.rows) do
            local a = entries[act.offset + i]
            if a then
                local hidden = self:IsHidden(a.name)
                row.aura = a
                row.icon:SetTexture(a.icon)
                row.icon:SetDesaturated(hidden)
                row.name:SetText(a.name .. ((a.count and a.count > 1) and ("  |cffffd25ax" .. a.count .. "|r") or ""))
                row.name:SetTextColor(unpack(hidden and C.mut or C.ink))
                local col = (a.kind == "buffs") and C.gold or RED
                row.bar:SetColorTexture(col[1], col[2], col[3], 1)
                local left = a.expires and (a.expires - GetTime())
                row.info:SetText(((a.kind == "buffs") and "|cffffd25aBuff|r" or "|cffff5555Debuff|r") ..
                    "   " .. ((left and left > 0) and A.FormatTime(left) or L["permanent"]))
                row.toggle.label:SetText(hidden and L["Masquée"] or L["Affichée"])
                row.toggle.label:SetTextColor(unpack(hidden and C.mut or C.gold))
                row.toggle:SetChecked(not hidden)
                row:Show()
            else
                row.aura = nil
                row:Hide()
            end
        end
        act.empty:SetShown(#entries == 0)
        if self:HiddenCount() > 0 and not self.fallback then
            act.mode:SetText(L["|cffffd25aAuras masquées : affichage AuraGrid actif|r (le clic droit pour retirer un buff ne marche que hors combat)."])
        elseif self.fallback then
            act.mode:SetText(L["Mode secours actif : affichage AuraGrid."])
        else
            act.mode:SetText(L["Grille sécurisée de Blizzard (clic droit pour retirer, même en combat)."])
        end

    elseif page == "hidden" then
        local hid = o.hidden
        local names = {}
        for name in pairs(self.db.hidden) do names[#names + 1] = name end
        table.sort(names)
        hid:Fit(#names)
        for i, row in ipairs(hid.rows) do
            local name = names[hid.offset + i]
            if name then
                local e = self.db.hidden[name]
                row.auraName = name
                row.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                row.name:SetText(name)
                local col = (e.kind == "debuffs") and RED or C.gold
                row.bar:SetColorTexture(col[1], col[2], col[3], 1)
                row.info:SetText(((e.kind == "debuffs") and "|cffff5555Debuff|r" or "|cffffd25aBuff|r") ..
                    (e.t and ("   " .. string.format(L["masquée le %s"], date(L["%d/%m"], e.t))) or ""))
                row:Show()
            else
                row.auraName = nil
                row:Hide()
            end
        end
        hid.empty:SetShown(#names == 0)
    end
end

function A:ToggleOptions()
    if not self.options then
        self:CreateOptions()
        self:CreateAuraPages()
    end
    self.options:SetShown(not self.options:IsShown())
end
