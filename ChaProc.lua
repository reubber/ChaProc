local ADDON_NAME, ns = ...

local ENERGY       = (Enum and Enum.PowerType and Enum.PowerType.Energy) or 3
local THISTLE_TEA  = 7676
local DEFAULT_NAME = "Thistle Tea"
local BIND_NAME    = "CLICK ChaProcUseButton:LeftButton"
local FONT         = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"

local issecret = issecretvalue or function() return false end

local defaults = {
    enabled         = true,
    energyThreshold = 5,
    energyHideAt    = 28,
    secretWide      = true,
    playerEnabled   = true,
    mobEnabled      = true,
    mobHpThreshold  = 25,
    requireItem     = true,
    hideOnCooldown  = true,
    clickToUse      = true,
    sound           = true,
    scale           = 1.0,
    itemID          = THISTLE_TEA,
    locked          = true,
    point           = { "RIGHT", "RIGHT", -220, 60 },
}

local db
local testMode = false

local function Print(msg)
    print("|cffffd100ChaProc|r: " .. tostring(msg))
end

local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = DeepCopy(v) end
    return c
end

local function ApplyDefaults(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then dst[k] = DeepCopy(v) end
    end
end

local function SafeBool(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if not ok or issecret(v) then return nil end
    return v and true or false
end

local function GetCount(id)
    local n
    if C_Item and C_Item.GetItemCount then
        n = C_Item.GetItemCount(id)
    elseif GetItemCount then
        n = GetItemCount(id)
    end
    if n == nil or issecret(n) then return 1 end
    return n
end

local function GetIcon(id)
    local icon
    if C_Item and C_Item.GetItemIconByID then icon = C_Item.GetItemIconByID(id) end
    if not icon and GetItemIcon then icon = GetItemIcon(id) end
    return icon or 134400
end

local function GetName(id)
    local n
    if C_Item and C_Item.GetItemNameByID then n = C_Item.GetItemNameByID(id) end
    if not n and C_Item and C_Item.GetItemInfo then n = C_Item.GetItemInfo(id) end
    if not n and GetItemInfo then n = GetItemInfo(id) end
    return n
end

local function IsOnCooldown(id)
    local start, dur
    if C_Container and C_Container.GetItemCooldown then
        start, dur = C_Container.GetItemCooldown(id)
    elseif GetItemCooldown then
        start, dur = GetItemCooldown(id)
    end
    if start == nil or dur == nil or issecret(start) or issecret(dur) then
        return false
    end
    return start > 0 and dur > 1.5
end

local function MakeStepCurve(threshold)
    if not (C_CurveUtil and C_CurveUtil.CreateCurve) then return nil end
    local ok, curve = pcall(function()
        local c = C_CurveUtil.CreateCurve()
        if threshold <= 0 then
            c:AddPoint(0, 0); c:AddPoint(1, 0)
            return c
        elseif threshold > 1 then
            c:AddPoint(0, 1); c:AddPoint(1, 1)
            return c
        end
        local stepType = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
        if stepType then
            c:SetType(stepType)
            c:AddPoint(0, 1)
            c:AddPoint(threshold, 0)
            c:AddPoint(1, 0)
        else
            local eps = 0.0005
            c:AddPoint(0, 1)
            c:AddPoint(math.max(0, threshold - eps), 1)
            c:AddPoint(threshold, 0)
            c:AddPoint(1, 0)
        end
        return c
    end)
    return ok and curve or nil
end

local function GetHideAt()
    return math.max(db.energyHideAt or db.energyThreshold, db.energyThreshold)
end

local energyCurve, energyCurveKey
local function GetEnergyCurve()
    local maxE = UnitPowerMax("player", ENERGY)
    if maxE == nil or issecret(maxE) or maxE <= 0 then maxE = 100 end
    local limit = db.secretWide and GetHideAt() or db.energyThreshold
    local key = limit .. "/" .. maxE
    if key ~= energyCurveKey then
        energyCurve = MakeStepCurve((limit - 0.5) / maxE)
        energyCurveKey = key
    end
    return energyCurve
end

local hpCurve, hpCurveKey
local function GetHpCurve()
    local key = db.mobHpThreshold
    if key ~= hpCurveKey then
        hpCurve = MakeStepCurve(db.mobHpThreshold / 100)
        hpCurveKey = key
    end
    return hpCurve
end

local function SetGateAlpha(gate, value)
    if value == nil or not pcall(gate.SetAlpha, gate, value) then
        gate:SetAlpha(0)
    end
end

local proc, energyGate, hpGate, art
local nameText, reasonText, keyText, moveText
local useButton

local function CreateBorder(parent, size, r, g, b)
    local edges = {}
    for i = 1, 4 do
        local t = parent:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(r, g, b, 1)
        edges[i] = t
    end
    edges[1]:SetPoint("TOPLEFT");     edges[1]:SetPoint("TOPRIGHT");    edges[1]:SetHeight(size)
    edges[2]:SetPoint("BOTTOMLEFT");  edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(size)
    edges[3]:SetPoint("TOPLEFT");     edges[3]:SetPoint("BOTTOMLEFT");  edges[3]:SetWidth(size)
    edges[4]:SetPoint("TOPRIGHT");    edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(size)
    return edges
end

local function SavePosition()
    local point, _, relPoint, x, y = proc:GetPoint(1)
    db.point = { point, relPoint, x, y }
end

local function ApplyPosition()
    proc:ClearAllPoints()
    local p = db.point or defaults.point
    proc:SetPoint(p[1], UIParent, p[2], p[3], p[4])
end

local function BuildProc()
    proc = CreateFrame("Frame", "ChaProcFrame", UIParent)
    proc:SetSize(80, 80)
    proc:SetFrameStrata("HIGH")
    proc:SetClampedToScreen(true)
    proc:SetMovable(true)
    proc:EnableMouse(false)
    proc:RegisterForDrag("LeftButton")
    proc:SetScript("OnDragStart", function(self) self:StartMoving() end)
    proc:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
        if ns.UpdateSecureButton then ns.UpdateSecureButton() end
    end)
    proc:Hide()

    energyGate = CreateFrame("Frame", nil, proc)
    energyGate:SetAllPoints()
    hpGate = CreateFrame("Frame", nil, energyGate)
    hpGate:SetAllPoints()
    art = CreateFrame("Frame", nil, hpGate)
    art:SetAllPoints()

    local burst = art:CreateTexture(nil, "BACKGROUND")
    burst:SetTexture("Interface\\Cooldown\\star4")
    burst:SetBlendMode("ADD")
    burst:SetVertexColor(1, 0.8, 0.2, 0.9)
    burst:SetPoint("CENTER")
    burst:SetSize(190, 190)

    local glow = art:CreateTexture(nil, "BORDER")
    glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.75, 0.1, 1)
    glow:SetPoint("CENTER")
    glow:SetSize(170, 170)

    local bg = art:CreateTexture(nil, "ARTWORK", nil, -1)
    bg:SetColorTexture(0, 0, 0, 0.85)
    bg:SetPoint("TOPLEFT", -3, 3)
    bg:SetPoint("BOTTOMRIGHT", 3, -3)

    local icon = art:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    ns.icon = icon

    local borderHolder = CreateFrame("Frame", nil, art)
    borderHolder:SetPoint("TOPLEFT", -3, 3)
    borderHolder:SetPoint("BOTTOMRIGHT", 3, -3)
    CreateBorder(borderHolder, 3, 1, 0.82, 0.2)

    nameText = art:CreateFontString(nil, "OVERLAY")
    nameText:SetFont(FONT, 18, "OUTLINE")
    nameText:SetTextColor(1, 0.85, 0.25)
    nameText:SetPoint("TOP", art, "BOTTOM", 0, -8)

    reasonText = art:CreateFontString(nil, "OVERLAY")
    reasonText:SetFont(FONT, 12, "OUTLINE")
    reasonText:SetTextColor(1, 1, 1)
    reasonText:SetPoint("TOP", nameText, "BOTTOM", 0, -2)

    keyText = art:CreateFontString(nil, "OVERLAY")
    keyText:SetFont(FONT, 16, "OUTLINE")
    keyText:SetTextColor(1, 1, 1)
    keyText:SetPoint("TOPRIGHT", art, "TOPRIGHT", -2, -3)

    moveText = proc:CreateFontString(nil, "OVERLAY")
    moveText:SetFont(FONT, 12, "OUTLINE")
    moveText:SetTextColor(0.3, 1, 0.3)
    moveText:SetPoint("BOTTOM", proc, "TOP", 0, 10)
    moveText:SetText("Drag to move\n/chaproc move to lock")
    moveText:Hide()

    local spin = burst:CreateAnimationGroup()
    spin:SetLooping("REPEAT")
    local rot = spin:CreateAnimation("Rotation")
    rot:SetDegrees(-360)
    rot:SetDuration(6)

    local glowPulse = glow:CreateAnimationGroup()
    glowPulse:SetLooping("BOUNCE")
    local ga = glowPulse:CreateAnimation("Alpha")
    ga:SetFromAlpha(0.35)
    ga:SetToAlpha(1)
    ga:SetDuration(0.45)

    local iconPulse = art:CreateAnimationGroup()
    iconPulse:SetLooping("BOUNCE")
    local sc = iconPulse:CreateAnimation("Scale")
    if sc.SetScaleFrom then
        sc:SetScaleFrom(1, 1)
        sc:SetScaleTo(1.1, 1.1)
    else
        sc:SetScale(1.1, 1.1)
    end
    sc:SetDuration(0.45)
    sc:SetSmoothing("IN_OUT")

    proc:SetScript("OnShow", function()
        spin:Play(); glowPulse:Play(); iconPulse:Play()
    end)
    proc:SetScript("OnHide", function()
        spin:Stop(); glowPulse:Stop(); iconPulse:Stop()
    end)

    ApplyPosition()
end

local pendingSecureUpdate = false
local clickButton

local CLICK_DRIVER = "[combat,harm,nodead] show; hide"

local function UpdateClickButton()
    local active = db.enabled and db.clickToUse and db.locked
    clickButton:SetAttribute("type", "item")
    clickButton:SetAttribute("item", "item:" .. db.itemID)
    clickButton:SetScale(db.scale)
    clickButton:ClearAllPoints()
    local p = db.point or defaults.point
    clickButton:SetPoint(p[1], UIParent, p[2], p[3], p[4])

    if RegisterStateDriver and UnregisterStateDriver then
        UnregisterStateDriver(clickButton, "visibility")
        if active then
            RegisterStateDriver(clickButton, "visibility", CLICK_DRIVER)
        else
            clickButton:Hide()
        end
    elseif active then
        clickButton:Show()
    else
        clickButton:Hide()
    end
end

local function UpdateSecureButton()
    if InCombatLockdown() then
        pendingSecureUpdate = true
        return
    end
    pendingSecureUpdate = false
    useButton:SetAttribute("type", "item")
    useButton:SetAttribute("item", "item:" .. db.itemID)
    if clickButton then UpdateClickButton() end
end

local function BuildClickButton()
    clickButton = CreateFrame("Button", "ChaProcClickButton", UIParent, "SecureActionButtonTemplate")
    clickButton:SetSize(80, 80)
    clickButton:SetFrameStrata("HIGH")
    clickButton:SetFrameLevel(proc:GetFrameLevel() + 20)
    clickButton:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    clickButton:Hide()
end

local function BuildUseButton()
    useButton = CreateFrame("Button", "ChaProcUseButton", UIParent, "SecureActionButtonTemplate")
    useButton:SetSize(1, 1)
    useButton:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -50, -50)
    useButton:EnableMouse(false)
    useButton:RegisterForClicks("AnyUp", "AnyDown")
    UpdateSecureButton()
end

local function UpdateKeyText()
    local key = GetBindingKey and GetBindingKey(BIND_NAME)
    if key and GetBindingText then key = GetBindingText(key, true) end
    keyText:SetText(key or "")
end

local function UpdateItemVisuals()
    ns.icon:SetTexture(GetIcon(db.itemID))
    nameText:SetText(string.upper(GetName(db.itemID) or DEFAULT_NAME) .. "!")
end

local function GetTargetKind()
    if not SafeBool(UnitExists, "target") then return nil end
    if SafeBool(UnitIsDeadOrGhost, "target") then return nil end
    if SafeBool(UnitCanAttack, "player", "target") == false then return nil end

    local isPlayer = SafeBool(UnitIsPlayer, "target")
    if isPlayer == nil then
        local _, instanceType = IsInInstance()
        if instanceType == "pvp" or instanceType == "arena" then return "player" end
        return "mob"
    end
    return isPlayer and "player" or "mob"
end

local lastKnownVisible = false
local energyLatched = false

local function HideProc()
    proc:Hide()
    lastKnownVisible = false
end

function ns.Evaluate()
    if not db or not proc then return end

    if testMode or not db.locked then
        energyGate:SetAlpha(1)
        hpGate:SetAlpha(1)
        reasonText:SetText(testMode and "TEST" or "Move mode")
        proc:Show()
        return
    end

    if not db.enabled then return HideProc() end

    local e = UnitPower("player", ENERGY)
    local energyReadable = e ~= nil and not issecret(e)
    if energyReadable then
        if e < db.energyThreshold then
            energyLatched = true
        elseif e >= GetHideAt() then
            energyLatched = false
        end
    end

    local kind = GetTargetKind()
    if kind == "player" and not db.playerEnabled then kind = nil end
    if kind == "mob" and not db.mobEnabled then kind = nil end
    if not kind then return HideProc() end

    if db.requireItem and GetCount(db.itemID) <= 0 then return HideProc() end
    if db.hideOnCooldown and IsOnCooldown(db.itemID) then return HideProc() end

    if kind == "player" then
        reasonText:SetText("PvP · Low energy")
    else
        reasonText:SetText("PvE · Health < " .. db.mobHpThreshold .. "%")
    end
    proc:Show()

    local known = true

    local energyOK = false
    if energyReadable then
        energyOK = energyLatched
        energyGate:SetAlpha(energyOK and 1 or 0)
    else
        known = false
        local curve = GetEnergyCurve()
        if curve and UnitPowerPercent then
            local ok, v = pcall(UnitPowerPercent, "player", ENERGY, false, curve)
            SetGateAlpha(energyGate, ok and v or nil)
        else
            energyGate:SetAlpha(0)
        end
    end

    local hpOK = true
    if kind == "mob" then
        local h, hm = UnitHealth("player"), UnitHealthMax("player")
        if h ~= nil and hm ~= nil and not issecret(h) and not issecret(hm) and hm > 0 then
            hpOK = (h / hm * 100) < db.mobHpThreshold
            hpGate:SetAlpha(hpOK and 1 or 0)
        else
            known = false
            hpOK = false
            local curve = GetHpCurve()
            if curve and UnitHealthPercent then
                local ok, v = pcall(UnitHealthPercent, "player", false, curve)
                SetGateAlpha(hpGate, ok and v or nil)
            else
                hpGate:SetAlpha(0)
            end
        end
    else
        hpGate:SetAlpha(1)
    end

    local visibleNow = known and energyOK and hpOK
    if visibleNow and not lastKnownVisible and db.sound then
        PlaySound((SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
    end
    lastKnownVisible = visibleNow and true or false
end

local function Refresh()
    if not proc then return end
    proc:SetScale(db.scale)
    proc:EnableMouse(not db.locked)
    if db.locked then moveText:Hide() else moveText:Show() end
    energyCurveKey, hpCurveKey = nil, nil
    UpdateItemVisuals()
    UpdateSecureButton()
    UpdateKeyText()
    ns.Evaluate()
end
ns.Refresh = Refresh

local function BuildSettings()
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then
        return
    end
    local category = Settings.RegisterVerticalLayoutCategory("ChaProc")

    local function Register(key, name)
        local variable = "CHAPROC_" .. key
        local setting = Settings.RegisterAddOnSetting(category, variable, key, db,
            type(defaults[key]), name, defaults[key])
        if setting and setting.SetValueChangedCallback then
            setting:SetValueChangedCallback(function() Refresh() end)
        elseif Settings.SetOnValueChangedCallback then
            Settings.SetOnValueChangedCallback(variable, function() Refresh() end)
        end
        return setting
    end

    local function Checkbox(key, name, tip)
        local setting = Register(key, name)
        Settings.CreateCheckbox(category, setting, tip)
    end

    local function Slider(key, name, tip, minV, maxV, step, fmt)
        local setting = Register(key, name)
        local opts = Settings.CreateSliderOptions(minV, maxV, step)
        if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
            opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, fmt)
        end
        Settings.CreateSlider(category, setting, opts, tip)
    end

    Checkbox("enabled", "Enable ChaProc", "Turns the proc on or off.")
    Slider("energyThreshold", "Show below energy", "The proc appears when your energy drops BELOW this value.",
        1, 60, 1, function(v) return "< " .. v end)
    Slider("energyHideAt", "Hide at energy", "Once shown, the proc stays on screen until your energy reaches this value.",
        1, 100, 1, function(v) return ">= " .. v end)
    Checkbox("secretWide", "Secret energy: use hide threshold",
        "In combat energy may be secret, so the addon cannot remember that the proc was already shown. "
        .. "On: the proc stays visible while energy is below the hide threshold. "
        .. "Off: only the show threshold is used (it disappears quickly).")
    Checkbox("playerEnabled", "Show against players", "Proc when your target is an enemy player.")
    Checkbox("mobEnabled", "Show against mobs", "Proc when your target is a hostile NPC (depends on your health).")
    Slider("mobHpThreshold", "Mobs: your health below", "Against mobs, the proc only appears when YOUR health is below this %.",
        5, 100, 5, function(v) return "< " .. v .. "%" end)
    Checkbox("requireItem", "Only with tea in bags", "Hides the proc when you have no tea.")
    Checkbox("hideOnCooldown", "Hide while on cooldown", "Hides the proc while the tea is on cooldown (when the game allows reading it).")
    Checkbox("clickToUse", "Click icon to drink",
        "In combat with a hostile target, clicking the icon spot drinks the tea. "
        .. "Note: the game does not let the addon disable this area while the proc is invisible.")
    Checkbox("sound", "Alert sound", "Plays a sound when the proc appears (only outside combat restrictions).")
    Slider("scale", "Size", "Proc scale.", 0.5, 2.0, 0.05,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end)

    Settings.RegisterAddOnCategory(category)
    ns.settingsCategory = category
end

local function OnOff(v)
    return v and "|cff00ff00on|r" or "|cffff4040off|r"
end

local function ParseToggle(arg, current)
    if arg == "on" or arg == "1" then return true end
    if arg == "off" or arg == "0" then return false end
    return not current
end

local function ShowHelp()
    Print("commands:")
    print("  /chaproc options     - open the options panel")
    print("  /chaproc move        - unlock/lock to drag the proc")
    print("  /chaproc test        - show/hide the proc for testing")
    print("  /chaproc energy <n>  - show below n energy (current: " .. db.energyThreshold .. ")")
    print("  /chaproc hideat <n>  - stay until energy reaches n (current: " .. GetHideAt() .. ")")
    print("  /chaproc wide on|off - secret energy: show while below hide threshold (" .. OnOff(db.secretWide) .. ")")
    print("  /chaproc pvp on|off  - proc against players (" .. OnOff(db.playerEnabled) .. ")")
    print("  /chaproc mob on|off  - proc against mobs (" .. OnOff(db.mobEnabled) .. ")")
    print("  /chaproc hp <n>      - mobs: your health below n% (current: " .. db.mobHpThreshold .. "%)")
    print("  /chaproc item <id>   - item to use (default 7676 = Thistle Tea; current: " .. db.itemID .. ")")
    print("  /chaproc bag on|off  - require tea in bags (" .. OnOff(db.requireItem) .. ")")
    print("  /chaproc click on|off - click the icon to drink (" .. OnOff(db.clickToUse) .. ")")
    print("  /chaproc sound on|off - alert sound (" .. OnOff(db.sound) .. ")")
    print("  /chaproc scale <0.5-2> - scale (current: " .. db.scale .. ")")
    print("  /chaproc status | reset | on | off | help")
end

local function ShowStatus()
    local e = UnitPower("player", ENERGY)
    local h = UnitHealth("player")
    Print("status:")
    print("  enabled: " .. OnOff(db.enabled) .. "  target: " .. tostring(GetTargetKind() or "none"))
    print("  energy: " .. (issecret(e) and "|cffffaa00secret (using curve)|r" or tostring(e))
        .. "  (show < " .. db.energyThreshold .. ", hide at " .. GetHideAt() .. ", latched: " .. tostring(energyLatched) .. ")")
    print("  health: " .. (issecret(h) and "|cffffaa00secret (using curve)|r" or tostring(h)))
    print("  item " .. db.itemID .. " (" .. tostring(GetName(db.itemID) or "?") .. "): " .. GetCount(db.itemID) .. " in bags")
    print("  curves available: " .. tostring(C_CurveUtil ~= nil and UnitPowerPercent ~= nil))
    local key = GetBindingKey and GetBindingKey(BIND_NAME)
    print("  keybind to drink: " .. (key or "none (Esc > Options > Keybindings > AddOns)"))
end

local function HandleSlash(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" or cmd == "help" then
        ShowHelp()
    elseif cmd == "options" or cmd == "config" then
        local opened = false
        if ns.settingsCategory and Settings and Settings.OpenToCategory then
            opened = pcall(Settings.OpenToCategory, ns.settingsCategory:GetID())
        end
        if not opened then
            Print("options panel unavailable on this client, use the commands (/chaproc help).")
        end
    elseif cmd == "move" then
        db.locked = not db.locked
        Print(db.locked and "position locked." or "drag the proc with the mouse.")
    elseif cmd == "test" then
        testMode = not testMode
        Print("test mode " .. OnOff(testMode))
    elseif cmd == "energy" then
        local n = tonumber(arg)
        if n and n >= 1 and n <= 200 then db.energyThreshold = math.floor(n) end
        Print("shows below " .. db.energyThreshold .. " energy, hides at " .. GetHideAt())
    elseif cmd == "hideat" then
        local n = tonumber(arg)
        if n and n >= 1 and n <= 200 then db.energyHideAt = math.floor(n) end
        Print("hides at " .. GetHideAt() .. " energy")
    elseif cmd == "wide" then
        db.secretWide = ParseToggle(arg, db.secretWide)
        Print("secret energy uses hide threshold: " .. OnOff(db.secretWide))
    elseif cmd == "hp" then
        local n = tonumber(arg)
        if n and n >= 1 and n <= 100 then db.mobHpThreshold = math.floor(n) end
        Print("mobs: proc when your health < " .. db.mobHpThreshold .. "%")
    elseif cmd == "pvp" then
        db.playerEnabled = ParseToggle(arg, db.playerEnabled)
        Print("against players: " .. OnOff(db.playerEnabled))
    elseif cmd == "mob" then
        db.mobEnabled = ParseToggle(arg, db.mobEnabled)
        Print("against mobs: " .. OnOff(db.mobEnabled))
    elseif cmd == "bag" then
        db.requireItem = ParseToggle(arg, db.requireItem)
        Print("require tea in bags: " .. OnOff(db.requireItem))
    elseif cmd == "click" then
        db.clickToUse = ParseToggle(arg, db.clickToUse)
        Print("click icon to drink: " .. OnOff(db.clickToUse)
            .. (InCombatLockdown() and " (applies after combat)" or ""))
    elseif cmd == "sound" then
        db.sound = ParseToggle(arg, db.sound)
        Print("sound: " .. OnOff(db.sound))
    elseif cmd == "scale" then
        local n = tonumber(arg)
        if n and n >= 0.5 and n <= 2 then db.scale = n end
        Print("scale: " .. db.scale)
    elseif cmd == "item" then
        local n = tonumber(arg)
        if n then db.itemID = math.floor(n) end
        Print("item: " .. db.itemID .. " (" .. tostring(GetName(db.itemID) or "loading...") .. ")")
    elseif cmd == "on" or cmd == "off" then
        db.enabled = (cmd == "on")
        Print(OnOff(db.enabled))
    elseif cmd == "status" then
        ShowStatus()
        return
    elseif cmd == "reset" then
        for k in pairs(db) do db[k] = nil end
        ApplyDefaults(db, defaults)
        testMode = false
        if proc then ApplyPosition() end
        Print("settings reset.")
    else
        ShowHelp()
        return
    end
    Refresh()
end

BINDING_HEADER_CHAPROC = "ChaProc"
_G["BINDING_NAME_" .. BIND_NAME] = "Drink Thistle Tea"

local driver = CreateFrame("Frame")
local elapsedSince = 0

local function SafeRegister(event, unit)
    if unit and driver.RegisterUnitEvent then
        pcall(driver.RegisterUnitEvent, driver, event, unit)
    else
        pcall(driver.RegisterEvent, driver, event)
    end
end

local function Init()
    ChaProcDB = ChaProcDB or {}
    db = ChaProcDB
    ApplyDefaults(db, defaults)

    SLASH_CHAPROC1 = "/chaproc"
    SLASH_CHAPROC2 = "/cha"
    SlashCmdList.CHAPROC = HandleSlash

    local _, class = UnitClass("player")
    if class ~= "ROGUE" then
        return
    end

    BuildProc()
    BuildClickButton()
    BuildUseButton()
    ns.UpdateSecureButton = UpdateSecureButton
    pcall(BuildSettings)

    SafeRegister("PLAYER_TARGET_CHANGED")
    SafeRegister("PLAYER_ENTERING_WORLD")
    SafeRegister("PLAYER_REGEN_ENABLED")
    SafeRegister("PLAYER_REGEN_DISABLED")
    SafeRegister("BAG_UPDATE_DELAYED")
    SafeRegister("BAG_UPDATE_COOLDOWN")
    SafeRegister("UPDATE_BINDINGS")
    SafeRegister("GET_ITEM_INFO_RECEIVED")
    SafeRegister("UNIT_POWER_FREQUENT", "player")
    SafeRegister("UNIT_MAXPOWER", "player")
    SafeRegister("UNIT_HEALTH", "player")
    SafeRegister("UNIT_MAXHEALTH", "player")

    driver:SetScript("OnUpdate", function(_, elapsed)
        elapsedSince = elapsedSince + elapsed
        if elapsedSince >= 0.2 then
            elapsedSince = 0
            ns.Evaluate()
        end
    end)

    Refresh()
end

driver:RegisterEvent("PLAYER_LOGIN")
driver:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        Init()
        return
    end
    if event == "PLAYER_REGEN_ENABLED" and pendingSecureUpdate then
        UpdateSecureButton()
    elseif event == "UPDATE_BINDINGS" then
        UpdateKeyText()
    elseif event == "GET_ITEM_INFO_RECEIVED" or event == "PLAYER_ENTERING_WORLD" then
        UpdateItemVisuals()
    elseif event == "UNIT_MAXPOWER" then
        energyCurveKey = nil
    end
    ns.Evaluate()
end)
