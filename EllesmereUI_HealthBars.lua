if EUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (EllesmereUI_ClientGate.lua)
--------------------------------------------------------------------------------
--  EllesmereUI_HealthBars.lua
--  Finds EllesmereUI's health bars (nameplates, unit frames, raid and party
--  frames) and hands each one to the bar features (Health Ticks, Health
--  Animations). It reads the module namespaces through EllesmereUI._ModuleNS and
--  changes no module file. Nothing is registered while no feature is on.
--
--  A feature (HB.AddFeature) is a table:
--    Resolve()          settings changed: rebuild what the feature needs per place
--    Wants(place)       true when the feature draws on that place now
--    Apply(bar, e, force)  draw on the bar. Called only while the unit exists and
--                       the bar fills left to right. force: a new occupant or a new
--                       max health, so start over
--    Clear(bar, e)      remove what the feature drew (cheap when nothing is there)
--    Health(unit, set)  optional, UNIT_HEALTH: set = HB.byUnit[unit] (bar -> entry)
--    Redo(bar, e)       optional, after a loading screen: build the bar's drawing again
--  An entry e: place, unit, kind ("plate", "raid", "unit"), owner, ffd.
--  Features keep their per-bar state in weak tables of their own.
--------------------------------------------------------------------------------
local EllesmereUI = EllesmereUI

local pairs, ipairs, next, type = pairs, ipairs, next, type
local UnitExists = UnitExists
local GetTime = GetTime
local EMPTY = {}

local HB = {}
EllesmereUI.HealthBars = HB

-- Effective health is a native 12.2 calculation. Keep a separate lazy calculator
-- from the absorb painters, whose clamp modes and state have other consumers.
if EllesmereUI.IS_122 and CreateUnitHealPredictionCalculator and UnitGetDetailedHealPrediction then
    local EH, calc, percentCurve = {}
    EllesmereUI.EffectiveHealth = EH
    local function Read(unit)
        if not calc then calc = CreateUnitHealPredictionCalculator() end
        if not calc.GetEffectiveHealth or not calc.EvaluateEffectiveHealthPercent then return end
        UnitGetDetailedHealPrediction(unit, nil, calc)
        return calc
    end
    function EH.Amount(unit)
        local c = Read(unit)
        if c then return c:GetEffectiveHealth() end
        return UnitHealth(unit)
    end
    function EH.Percent(unit)
        local c = Read(unit)
        if not c then return UnitHealthPercent(unit, true, CurveConstants.ScaleTo100) end
        if not percentCurve then
            percentCurve = C_CurveUtil.CreateCurve()
            percentCurve:SetType(Enum.LuaCurveType.Linear)
            -- Scale without the stock 0..1 curve's upper clamp.
            percentCurve:AddPoint(0, 0)
            percentCurve:AddPoint(10000, 1000000)
        end
        return c:EvaluateEffectiveHealthPercent(percentCurve)
    end
    function EH.Color(unit, curve)
        local c = Read(unit)
        if c then return c:EvaluateEffectiveHealthPercent(curve) end
        return UnitHealthPercent(unit, true, curve)
    end

    EH.TextHighlightDefault = { r = 0.45, g = 0.80, b = 1 }
    EH.TextHighlightSamplePercent = 118
    EH.TextHighlightKeys = { "EffectiveAmountEnabled", "EffectiveAmountColor",
        "EffectivePercentEnabled", "EffectivePercentColor", "EffectiveHideDecimals" }
    function EH.AddTextHighlightDefaults(settings, prefix)
        for _, suffix in ipairs(EH.TextHighlightKeys) do
            if suffix:sub(-7) == "Enabled" or suffix == "EffectiveHideDecimals" then
                settings[prefix .. suffix] = false
            else
                settings[prefix .. suffix] = CopyTable(EH.TextHighlightDefault)
            end
        end
    end
    local textKinds = {
        effectivehp = "Amount", effectiveHealth = "Amount",
        effectivepct = "Percent", effectivepctnosign = "Percent",
        effectiveHealthPercent = "Percent", effectiveHealthPercentNoSign = "Percent",
    }
    local combinedText = {
        effectiveboth = true,
        effectiveHealthHealthPercent = true,
        effectiveHealthEffectivePercent = true,
    }
    local effectiveTagModes = {
        ["hp:effective"] = "effectivehp", ["hp:effective:abr"] = "effectivehp",
        ["hp:effective:pct"] = "effectivepct", ["hp:effective:pct:int"] = "effectivepct",
        ["hp:effective:pct:whole100"] = "effectivepct", ["hp:effective:pct:trim"] = "effectivepct",
    }
    function EH.TextHighlightMode(mode, parsed)
        if mode ~= "custom" then return textKinds[mode] and mode or nil end
        if not parsed or #parsed.keys ~= 1 then return end
        local tagMode = effectiveTagModes[parsed.keys[1]]
        if not tagMode then return end
        if parsed.fmt == "%s" or (tagMode == "effectivepct" and parsed.fmt == "%s%%") then return tagMode end
    end

    function EH.IsTextHighlightMode(mode) return textKinds[mode] ~= nil end

    function EH.HasEffectiveText(mode, parsed)
        return textKinds[mode] ~= nil or combinedText[mode] == true
            or (mode == "custom" and parsed and parsed.reads.effective == true)
    end

    local function HighlightForKind(settings, prefix, kind)
        local key = prefix .. "Effective" .. kind
        if settings[key .. "Enabled"] == true then
            return settings[key .. "Color"] or EH.TextHighlightDefault
        end
    end

    function EH.TextHighlight(settings, prefix, mode, parsed)
        local kind = textKinds[EH.TextHighlightMode(mode, parsed)]
        if kind then return HighlightForKind(settings, prefix, kind) end
    end

    -- The format itself contains only layout literals and placeholders. The
    -- values stay in SetFormattedText's argument lane, even in the colored form.
    function EH.MixedTextFormat(settings, prefix, fmt, keys)
        local amount = HighlightForKind(settings, prefix, "Amount")
        local percent = HighlightForKind(settings, prefix, "Percent")
        if not amount and not percent then return end
        local index, colored, percentAt = 0, false, nil
        local function ColorTag(token, after)
            if token == "%%" then
                if percentAt == after then return "" end
                return token
            end
            index = index + 1
            local kind = textKinds[effectiveTagModes[keys[index]]]
            local color
            if kind == "Amount" then color = amount elseif kind == "Percent" then color = percent end
            if not color then return token end
            colored = true
            if kind == "Percent" and fmt:sub(after, after + 1) == "%%" then
                token, percentAt = "%s%%", after + 2
            end
            return EllesmereUI.ColorText(token, color.r, color.g, color.b)
        end
        local result = fmt:gsub("(%%[%%s])()", ColorTag)
        if colored then return result end
    end

    function EH.UseMixedTextHighlight(unit, samplePercent)
        if samplePercent then return samplePercent > 100 end
        if not unit then return false end
        local _, instance = IsInInstance()
        if instance == "arena" or instance == "pvp" then return false end
        local ok, percent = pcall(EH.Percent, unit)
        return ok and not issecretvalue(percent) and percent ~= nil and percent > 100
    end

    local percentFormatters = {}
    function EH.FormatTextPercent(percent, format, hideDecimals)
        if not hideDecimals or format == "%.0f" or format == "%d" then return string.format(format, percent) end
        if not issecretvalue(percent) then
            return string.format(percent >= 100 and "%.0f" or format, percent)
        end
        if C_StringUtil and C_StringUtil.CreateNumericRuleFormatter then
            local formatter = percentFormatters[format]
            if not formatter then
                formatter = C_StringUtil.CreateNumericRuleFormatter()
                formatter:SetBreakpoints({ { threshold = 0, format = format }, { threshold = 100, format = "%.0f" } })
                percentFormatters[format] = formatter
            end
            local ok, text = pcall(formatter.FormatNumber, formatter, percent)
            if ok then return text end
        end
        return string.format(format, percent)
    end

    local trimPercentFormatters = {}
    function EH.FormatTrimmedPercent(percent, format)
        local step = format == "%.2f" and 0.01 or (format == "%.1f" and 0.1)
        if not step then return string.format(format, percent) end
        if not issecretvalue(percent) then
            return (string.format(format, percent):gsub("(%.[0-9]-)0+$", "%1"):gsub("%.$", ""))
        end
        if C_StringUtil and C_StringUtil.CreateNumericRuleFormatter then
            local formatter = trimPercentFormatters[format]
            if formatter == nil then
                local candidate = C_StringUtil.CreateNumericRuleFormatter()
                local supported = pcall(candidate.SetBreakpoints, candidate, {
                    { threshold = 0, step = step, format = "%.7g" },
                    { threshold = 100000, format = "%.0f" },
                })
                if supported then
                    local ok, sample = pcall(candidate.FormatNumber, candidate, 90 + step)
                    supported = ok and (sample == (step == 0.01 and "90.01" or "90.1"))
                end
                formatter = supported and candidate or false
                trimPercentFormatters[format] = formatter
            end
            if formatter then
                local ok, text = pcall(formatter.FormatNumber, formatter, percent)
                if ok then return text end
            end
        end
        return string.format(format, percent)
    end

    local function RestoreTextColor(fs, state)
        if not state.active then return end
        state.writing = true
        fs:SetTextColor(state.r, state.g, state.b, state.a)
        state.writing, state.active = nil, nil
    end

    local function NewTextCurve(normal, highlight)
        local curve = C_CurveUtil.CreateColorCurve()
        curve:SetType(Enum.LuaCurveType.Step)
        curve:AddPoint(0, normal)
        -- Check the native boundary before using the curve on restricted data.
        -- Try the next representable double, then the next single.
        local function AddBoundary(nextValue)
            curve:AddPoint(nextValue, highlight)
            curve:AddPoint(1000000, highlight)
            local r, g, b = curve:Evaluate(100):GetRGB()
            local x, y, z = curve:Evaluate(nextValue):GetRGB()
            return r ~= x or g ~= y or b ~= z
        end
        if AddBoundary(100 + 2^-46) then return curve end
        curve:ClearPoints()
        curve:AddPoint(0, normal)
        if AddBoundary(100 + 2^-17) then return curve end
    end

    local function ApplyTextCurve(fs, curve, percent)
        fs:SetTextColor(curve:Evaluate(percent):GetRGBA())
    end

    function EH.PaintTextHighlight(fs, unit, highlight, samplePercent)
        local state = fs._euiEffectiveTextTint
        if not highlight then
            if state then RestoreTextColor(fs, state) end
            return
        end
        if not state then
            local r, g, b, a = fs:GetTextColor()
            if issecretvalue(r) or not r then return end
            state = { r = r, g = g, b = b, a = a }
            fs._euiEffectiveTextTint = state
            hooksecurefunc(fs, "SetTextColor", function(_, nr, ng, nb, na)
                if state.writing then return end
                state.r, state.g, state.b, state.a = nr, ng, nb, na
                state.active, state.curve, state.pick = nil, nil, nil
            end)
        end
        -- Arena and battleground tokens can be restricted for the calculator.
        local _, instance = IsInInstance()
        if not samplePercent and (not unit or instance == "arena" or instance == "pvp") then
            RestoreTextColor(fs, state)
            return
        end
        local percent = samplePercent
        if unit then
            local ok, measured = pcall(EH.Percent, unit)
            if not ok then
                RestoreTextColor(fs, state)
                return
            end
            percent = measured
        end
        if not issecretvalue(percent) then
            if not percent or percent <= 100 then
                RestoreTextColor(fs, state)
                return
            end
            state.writing = true
            fs:SetTextColor(highlight.r, highlight.g, highlight.b, state.a)
            state.writing, state.active = nil, true
            return
        end
        if issecretvalue(state.r) or issecretvalue(state.g) or issecretvalue(state.b) or issecretvalue(state.a) then
            RestoreTextColor(fs, state)
            return
        end
        if state.pick ~= highlight then
            local normal = CreateColor(state.r, state.g, state.b, state.a or 1)
            local color = CreateColor(highlight.r, highlight.g, highlight.b, state.a or 1)
            state.curve, state.pick = NewTextCurve(normal, color), highlight
        end
        if state.curve then
            state.writing = true
            local ok = pcall(ApplyTextCurve, fs, state.curve, percent)
            state.writing = nil
            if ok then
                state.active = true
                return
            end
        end
        RestoreTextColor(fs, state)
    end
end

-- group: where EllesmereUI draws the bar. anim: Health Animations covers it.
-- mine: My Damage Colors works there (enemy plates only).
HB.PLACES = {
    { id = "enemy",        label = "Enemy Nameplates",    group = "plates", anim = true, mine = true },
    { id = "friendly",     label = "Friendly Nameplates", group = "plates", anim = true },
    { id = "raid",         label = "Raid Frames",         group = "raid",   anim = true },
    { id = "party",        label = "Party Frames",        group = "raid",   anim = true },
    { id = "player",       label = "Player Frame",        group = "unit" },
    { id = "target",       label = "Target Frame",        group = "unit" },
    { id = "focus",        label = "Focus Frame",         group = "unit" },
    { id = "targettarget", label = "Target of Target",    group = "unit" },
    { id = "focustarget",  label = "Focus Target",        group = "unit" },
    { id = "pet",          label = "Pet Frame",           group = "unit" },
    { id = "boss",         label = "Boss Frames",         group = "unit" },
}
HB.PLACE = {}
for _, def in ipairs(HB.PLACES) do HB.PLACE[def.id] = def end

local UF_UNITS = {
    player = { "player" }, target = { "target" }, focus = { "focus" },
    targettarget = { "targettarget" }, focustarget = { "focustarget" },
    pet = { "pet" }, boss = { "boss1", "boss2", "boss3", "boss4", "boss5" },
}

local PLATE_TOKEN, RAID_TOKEN = {}, {}
for i = 1, 40 do
    PLATE_TOKEN["nameplate" .. i] = true
    RAID_TOKEN["raid" .. i] = true
end
for i = 1, 4 do RAID_TOKEN["party" .. i] = true end
RAID_TOKEN.player = true

local function ModNS(folder)
    local reg = EllesmereUI._ModuleNS
    return type(reg) == "table" and reg[folder] or nil
end
local function NP() return ModNS("EllesmereUINameplates") end
local function RF() return ModNS("EllesmereUIRaidFrames") end
local function UF() return ModNS("EllesmereUIUnitFrames") end

-------------------------------------------------------------------------------
--  Features
-------------------------------------------------------------------------------
local FEATURES = {}
local WANT = {}   -- WANT[place] = at least one feature draws there
local anyOn = false
local reported = {}

-- A feature error is shown once, then ignored, so one bug cannot break the
-- other feature or spam the player.
local function Safe(f, fn, ...)
    if not fn then return end
    local ok, err = pcall(fn, ...)
    if not ok and not reported[f] then
        reported[f] = true
        geterrorhandler()(err)
    end
end

function HB.AddFeature(f)
    FEATURES[#FEATURES + 1] = f
end

local function Resolve()
    for i = 1, #FEATURES do Safe(FEATURES[i], FEATURES[i].Resolve) end
    anyOn = false
    for _, def in ipairs(HB.PLACES) do
        local w = false
        for i = 1, #FEATURES do
            if FEATURES[i].Wants(def.id) then
                w = true
                break
            end
        end
        WANT[def.id] = w
        if w then anyOn = true end
    end
end

-------------------------------------------------------------------------------
--  Attached bars. BARS[bar] = entry; byUnit[unit][bar] = entry (unit events).
-------------------------------------------------------------------------------
local BARS = setmetatable({}, { __mode = "k" })
local byUnit = {}
HB.BARS, HB.byUnit = BARS, byUnit

-- The features follow a left-to-right horizontal fill only.
local function AxisOK(bar)
    if bar:GetOrientation() == "VERTICAL" then return false end
    if bar:GetReverseFill() then return false end
    if bar._euiInv then return false end
    return true
end

local function Apply(bar, e, force)
    local unit = e.unit
    local ok = (unit and UnitExists(unit) and AxisOK(bar)) and true or false
    local place = e.place
    for i = 1, #FEATURES do
        local f = FEATURES[i]
        if ok and f.Wants(place) then
            Safe(f, f.Apply, bar, e, force)
        else
            Safe(f, f.Clear, bar, e)
        end
    end
end

local function Unlink(bar, e)
    local u = e.unit
    if u then
        local set = byUnit[u]
        if set then set[bar] = nil end
    end
    e.unit = nil
end

local function Detach(bar)
    local e = BARS[bar]
    if not e then return end
    for i = 1, #FEATURES do Safe(FEATURES[i], FEATURES[i].Clear, bar, e) end
    Unlink(bar, e)
end
HB.Detach = Detach

local function Attach(bar, place, unit, kind, owner, force, ffd)
    if not WANT[place] then
        Detach(bar)
        return
    end
    local e = BARS[bar]
    if not e then
        e = {}
        BARS[bar] = e
    end
    local same = (e.unit == unit and e.place == place and e.owner == owner)
    if e.unit ~= unit then
        Unlink(bar, e)
        local set = byUnit[unit]
        if not set then
            set = {}
            byUnit[unit] = set
        end
        set[bar] = e
        e.unit = unit
    end
    e.place, e.kind, e.owner, e.ffd = place, kind, owner, ffd
    Apply(bar, e, force or not same)
end

-------------------------------------------------------------------------------
--  Nameplates
-------------------------------------------------------------------------------
-- The plate for a token: (plate, place) or nil.
local function PlateFor(unit)
    local np = NP()
    if not np then return nil end
    local pl = np.plates and np.plates[unit]
    if pl and pl.unit == unit and pl.health then return pl, "enemy" end
    pl = np.friendlyPlates and np.friendlyPlates[unit]
    if pl and pl.unit == unit and pl.health then return pl, "friendly" end
    return nil
end

local function AttachPlate(unit, force)
    local pl, place = PlateFor(unit)
    if not pl then return false end
    Attach(pl.health, place, unit, "plate", pl, force)
    return true
end

local function DetachKindForUnit(unit, kind)
    local set = byUnit[unit]
    if not set then return end
    for bar, e in pairs(set) do
        if e.kind == kind then Detach(bar) end  -- only clears its own key
    end
end

local function ScanPlates(force)
    local np = NP()
    for bar, e in pairs(BARS) do
        if e.kind == "plate" and e.unit then
            local pl = PlateFor(e.unit)
            if pl ~= e.owner then Detach(bar) end
        end
    end
    if not np then return end
    for _, pl in pairs(np.plates or EMPTY) do
        local u = pl.unit
        if u and pl.health then Attach(pl.health, "enemy", u, "plate", pl, force) end
    end
    for _, pl in pairs(np.friendlyPlates or EMPTY) do
        local u = pl.unit
        if u and pl.health then Attach(pl.health, "friendly", u, "plate", pl, force) end
    end
end

-------------------------------------------------------------------------------
--  Raid and party frames
-------------------------------------------------------------------------------
local raidQueued, raidForce, lastLazyRaid = false, false, 0
local SCAN_SEEN = {}

local function ScanRaid(force)
    local rf = RF()
    local seen = SCAN_SEEN
    for k in pairs(seen) do seen[k] = nil end
    if rf and type(rf.GetFFD) == "function" then
        local lists = { rf._allButtons, rf._partyAllButtons }
        for li = 1, 2 do
            local list = lists[li]
            if type(list) == "table" then
                for i = 1, #list do
                    local btn = list[i]
                    local d = btn and rf.GetFFD(btn)
                    local bar = d and d.health
                    if bar and d.styled and btn:IsVisible() then
                        local unit = btn:GetAttribute("unit")
                        if type(unit) == "string" and unit ~= "" then
                            Attach(bar, d._isParty and "party" or "raid", unit, "raid", btn, force, d)
                            seen[bar] = true
                        end
                    end
                end
            end
        end
    end
    for bar, e in pairs(BARS) do
        if e.kind == "raid" and e.unit and not seen[bar] then Detach(bar) end
    end
end

local function QueueRaidScan(force, delay)
    if force then raidForce = true end
    if raidQueued then return end
    raidQueued = true
    C_Timer.After(delay or 0, function()
        raidQueued = false
        local f = raidForce
        raidForce = false
        if anyOn then ScanRaid(f) end
    end)
end

-- A raid or party token fired an event but has no bar: look again, at most
-- every 3 seconds (EllesmereUI may build or show its frames late).
local function LazyRaid()
    local now = GetTime()
    if now - lastLazyRaid < 3 then return end
    lastLazyRaid = now
    QueueRaidScan(false)
end

-------------------------------------------------------------------------------
--  Unit frames
-------------------------------------------------------------------------------
local function ScanUnit(place, force)
    local uf = UF()
    local frames = uf and uf.frames
    for _, unit in ipairs(UF_UNITS[place]) do
        local f = type(frames) == "table" and frames[unit]
        local bar = type(f) == "table" and f.Health
        if bar then Attach(bar, place, unit, "unit", f, force) end
    end
end

-- The owner still shows this unit on this bar.
local function StillValid(bar, e, unit)
    local kind = e.kind
    if kind == "plate" then
        local pl = PlateFor(unit)
        return pl ~= nil and pl == e.owner and pl.health == bar
    elseif kind == "raid" then
        return e.owner:GetAttribute("unit") == unit
    end
    return true
end

-------------------------------------------------------------------------------
--  Events (registered only while a feature is on)
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local H = {}

-- Detaches the bars of a token whose owner moved on. Returns whether a valid
-- plate bar and a valid raid bar remain.
local function CheckUnit(unit, set)
    local hasPlate, hasRaid = false, false
    for bar, e in pairs(set) do
        if not StillValid(bar, e, unit) then
            Detach(bar)  -- only clears its own key: allowed during the walk
        elseif e.kind == "plate" then
            hasPlate = true
        elseif e.kind == "raid" then
            hasRaid = true
        end
    end
    return hasPlate, hasRaid
end

local function FindMissing(unit, hasPlate, hasRaid)
    if not hasPlate and PLATE_TOKEN[unit] then
        AttachPlate(unit, true)
    elseif not hasRaid and RAID_TOKEN[unit] then
        LazyRaid()
    end
end

function H.UNIT_HEALTH(unit)
    local set = byUnit[unit]
    local hasPlate, hasRaid = false, false
    if set and next(set) then
        hasPlate, hasRaid = CheckUnit(unit, set)
        if next(set) then
            for i = 1, #FEATURES do
                local f = FEATURES[i]
                if f.Health then Safe(f, f.Health, unit, set) end
            end
        end
    end
    FindMissing(unit, hasPlate, hasRaid)
end

function H.UNIT_MAXHEALTH(unit)
    local set = byUnit[unit]
    local hasPlate, hasRaid = false, false
    if set and next(set) then
        hasPlate, hasRaid = CheckUnit(unit, set)
        for bar, e in pairs(set) do Apply(bar, e, true) end
    end
    FindMissing(unit, hasPlate, hasRaid)
end

function H.NAME_PLATE_UNIT_ADDED(unit)
    DetachKindForUnit(unit, "plate")
    if not AttachPlate(unit, true) then
        -- The plate may be attached after this handler: look again a frame later.
        C_Timer.After(0, function()
            if anyOn then AttachPlate(unit, true) end
        end)
    end
end

function H.NAME_PLATE_UNIT_REMOVED(unit)
    DetachKindForUnit(unit, "plate")
end

function H.PLAYER_TARGET_CHANGED()
    ScanUnit("target", true)
    ScanUnit("targettarget", true)
end

function H.PLAYER_FOCUS_CHANGED()
    ScanUnit("focus", true)
    ScanUnit("focustarget", true)
end

function H.UNIT_TARGET(unit)
    if unit == "target" then
        ScanUnit("targettarget", true)
    elseif unit == "focus" then
        ScanUnit("focustarget", true)
    end
end

function H.UNIT_PET(unit)
    if unit == "player" then ScanUnit("pet", true) end
end

function H.INSTANCE_ENCOUNTER_ENGAGE_UNIT()
    ScanUnit("boss", true)
    C_Timer.After(0.2, function()
        if anyOn then ScanUnit("boss", true) end
    end)
end

function H.GROUP_ROSTER_UPDATE()
    -- A token may have a new occupant: the secure headers reassign their buttons
    -- in their own handler, so look a frame later, and once more after a moment.
    QueueRaidScan(true, 0)
    C_Timer.After(0.5, function() QueueRaidScan(false) end)
end

function H.PLAYER_ENTERING_WORLD()
    C_Timer.After(0, function() HB.Refresh(true) end)
end

-- A push in the first frames after a loading screen can run before the game has
-- laid the frames out: build every drawn bar again once it has.
function H.LOADING_SCREEN_DISABLED()
    C_Timer.After(0.5, function()
        if not anyOn then return end
        for bar, e in pairs(BARS) do
            if e.unit then
                for i = 1, #FEATURES do
                    local f = FEATURES[i]
                    if f.Redo then Safe(f, f.Redo, bar, e) end
                end
            end
        end
        HB.Refresh(true)
    end)
end

ev:SetScript("OnEvent", function(_, event, a1)
    local h = H[event]
    if h then h(a1) end
end)

local BASE_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD",
    "LOADING_SCREEN_DISABLED" }
local registered = false

local function SyncEvents()
    if anyOn and not registered then
        for _, e in ipairs(BASE_EVENTS) do ev:RegisterEvent(e) end
        ev:RegisterUnitEvent("UNIT_TARGET", "target", "focus")
        ev:RegisterUnitEvent("UNIT_PET", "player")
        registered = true
    elseif not anyOn and registered then
        for _, e in ipairs(BASE_EVENTS) do ev:UnregisterEvent(e) end
        ev:UnregisterEvent("UNIT_TARGET")
        ev:UnregisterEvent("UNIT_PET")
        registered = false
    end
end

-------------------------------------------------------------------------------
--  Refresh: settings changed, a profile switch or a new world. force: redraw
--  every bar. An option change calls QueueRefresh (one pass per 0.05 s, so a
--  slider drag draws once per pause, not once per step).
-------------------------------------------------------------------------------
function HB.Refresh(force)
    Resolve()
    SyncEvents()
    if not anyOn then
        for bar in pairs(BARS) do Detach(bar) end
        return
    end
    ScanPlates(force)
    ScanRaid(force)
    for place in pairs(UF_UNITS) do ScanUnit(place, force) end
end

local refreshQueued = false
function HB.QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.05, function()
        refreshQueued = false
        HB.Refresh(false)
    end)
end

-- One refresh at login (the saved settings are there by then). The event leaves
-- the list afterwards.
local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    HB.Refresh(true)
end)
