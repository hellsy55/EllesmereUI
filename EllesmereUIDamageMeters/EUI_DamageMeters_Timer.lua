if EUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (EllesmereUI_ClientGate.lua)
-------------------------------------------------------------------------------
--  EUI_DamageMeters_Timer.lua
--
--  The standalone combat timer, the show/hide hotkey and the timer's
--  unlock element.
--  Reads the earlier Damage Meters files through ns and ns._dmInternals.
-------------------------------------------------------------------------------
local _, ns = ...
local I = ns._dmInternals
-- EllesmereUIDamageMeters.lua or an earlier EUI_DamageMeters_*.lua file
-- failed to load.
if not I or I.broken then return end
I.broken = true

local EUI = EllesmereUI

local DB, MAX_WINDOWS, _windows = I.DB, I.MAX_WINDOWS, I._windows
local FormatTimer = I.FormatTimer
local FormatTimerDecimal, GetAccentRGB = I.FormatTimerDecimal, I.GetAccentRGB
local SetDMFont, SetSATimer = I.SetDMFont, I.SetSATimer

-- Shared state: one copy per file. A write goes through the Set<Name>
-- function of ns._dmInternals, which hands the value to every copy.
local _ttFrame
I.ttFrameSetters[#I.ttFrameSetters + 1] = function(v) _ttFrame = v end

-- Assigned below; the ticker calls the same display updater.
local UpdateSATimerText

-- Standalone Combat Timer
local _saTimer  -- frame reference
local _saTimerFS -- fontstring
I.saTimerSetters[#I.saTimerSetters + 1] = function(v) _saTimer = v end
local _saTimerBG -- backdrop texture
local _saTimerBorder -- PP border child frame
local _saTimerPreview = false
local _saTimerStart
local _saTimerDuration = 0
local _saTimerEncounter = false
local _saTimerEnabled = false
local _saTimerWatchesTarget = false
local _saTimerHasTarget = true
local _saTicker, _saTickerRate

local function GetSATimerPreviewText()
    return DB().standaloneTimerDecimal and "11:37.0" or "11:37"
end

-- Per-user font override for the standalone timer only (standaloneTimerFont,
-- a dropdown key: "__global"/nil = follow the Damage Meters module font).
local function GetSATimerFontOverride()
    local key = DB().standaloneTimerFont
    if key and key ~= "__global" and EllesmereUI and EllesmereUI.ResolveFontName then
        local path = EllesmereUI.ResolveFontName(key)
        if path and path ~= "" then return path end
    end
    return nil
end

local function GetSATimerColor()
    local cfg = DB()
    if cfg.standaloneTimerUseAccent then return GetAccentRGB() end
    local c = cfg.standaloneTimerColor
    return c and c.r or 1, c and c.g or 1, c and c.b or 1
end

local function ApplySATimerColor()
    if not _saTimerFS then return end
    local cfg = DB()
    local r, g, b = GetSATimerColor()
    local desaturate = cfg.standaloneTimerShowOOC and cfg.standaloneTimerDesatOOC and not _saTimerStart
    if desaturate then
        -- Luminance gray and reduced opacity, even with a white timer color.
        local l = 0.299 * r + 0.587 * g + 0.114 * b
        r, g, b = l, l, l
    end
    _saTimerFS:SetTextColor(r, g, b, 1)
    _saTimer:SetAlpha(desaturate and 0.5 or 1)
end

local function ApplySATimerStyle()
    if not _saTimer or not _saTimerFS then return end
    local cfg = DB()
    _saTimer:SetFrameStrata(cfg.standaloneTimerStrata or "HIGH")

    local outline = cfg.standaloneTimerOutline or "INHERIT"
    local outlineFlags
    if outline == "NONE" then
        outlineFlags = ""
    elseif outline == "THICKOUTLINE" then
        outlineFlags = "THICKOUTLINE"
    elseif outline == "INHERIT" then
        outlineFlags = nil
    else
        outlineFlags = "OUTLINE"
    end
    SetDMFont(_saTimerFS, cfg.standaloneTimerSize or 26, outlineFlags, GetSATimerFontOverride())
    ApplySATimerColor()

    local previousText = _saTimerFS:GetText()
    -- Auto-size worst case must cover the decimal form, or live tenths clip.
    _saTimerFS:SetText(cfg.standaloneTimerDecimal and "99:99.9" or "99:99")
    local autoWidth = (_saTimerFS:GetStringWidth() or 30) + 4
    local autoHeight = (_saTimerFS:GetStringHeight() or 14) + 4
    _saTimerFS:SetText(previousText)
    _saTimer:SetSize(cfg.standaloneTimerWidth and math.max(40, cfg.standaloneTimerWidth) or autoWidth,
                     cfg.standaloneTimerHeight and math.max(20, cfg.standaloneTimerHeight) or autoHeight)

    if _saTimerBG then
        local c = cfg.standaloneTimerBackgroundColor or { r = 0, g = 0, b = 0, a = 0 }
        _saTimerBG:SetColorTexture(c.r or 0, c.g or 0, c.b or 0, c.a or 0)
    end

    if _saTimerBorder then
        local PP = EllesmereUI and EllesmereUI.PP
        local c = cfg.standaloneTimerBorderColor or { r = 0, g = 0, b = 0, a = 1 }
        local borderSize = math.max(0, math.floor((cfg.standaloneTimerBorderSize or 0) + 0.5))
        if borderSize > 0 and PP and PP.UpdateBorder then
            PP.UpdateBorder(_saTimerBorder, borderSize, c.r or 0, c.g or 0, c.b or 0, c.a == nil and 1 or c.a)
            _saTimerBorder:Show()
        else
            _saTimerBorder:Hide()
        end
    end

    _saTimerFS:ClearAllPoints()
    local borderSize = cfg.standaloneTimerBorderSize or 0
    local inset = borderSize > 0 and borderSize + 3 or 0
    _saTimerFS:SetPoint("LEFT", _saTimer, "LEFT", inset, 0)
    _saTimerFS:SetPoint("RIGHT", _saTimer, "RIGHT", -inset, 0)
    -- Preserve the old binary left-align preference until the user chooses
    -- a value in the new three-way alignment control.
    local textAlign = cfg.standaloneTimerTextAlign
    if not textAlign then
        local anchor = cfg.standaloneTimerAnchor or "free"
        if anchor == "free" then
            textAlign = cfg.standaloneTimerAlignLeft and "LEFT" or "RIGHT"
        else
            textAlign = (anchor == "topleft" or anchor == "bottomleft") and "LEFT" or "RIGHT"
        end
    end
    _saTimerFS:SetJustifyH(textAlign)
end

-- The standalone stopwatch follows combat/encounter edges, not meter sessions.
local function SyncSATimerTicker(rate)
    if _saTickerRate == rate then return end
    if _saTicker then _saTicker:Cancel(); _saTicker = nil end
    _saTickerRate = rate
    if rate then _saTicker = C_Timer.NewTicker(rate, UpdateSATimerText) end
end

UpdateSATimerText = function()
    if not _saTimer or not _saTimerFS then return end
    local cfg = DB()
    local hidden = ns._toggleHidden and cfg.toggleIncludeTimer and not ns._optionsOpen
        and not EUI._unlockActive and not _saTimerPreview
    local noTarget = cfg.standaloneTimerOnlyWithTarget and not _saTimerHasTarget
        and not _saTimerPreview and not ns._optionsOpen and not EUI._unlockActive
    local live = _saTimerStart ~= nil
    if not cfg.standaloneTimer or hidden or noTarget or not (live or cfg.standaloneTimerShowOOC or _saTimerPreview) then
        _saTimer:Hide()
        -- Combat edges keep the stopwatch; a target-hidden display needs no ticker.
        SyncSATimerTicker(not noTarget and cfg.standaloneTimer and live and hidden and 0.25 or nil)
        return
    end

    local text
    if _saTimerPreview and not live and not cfg.standaloneTimerShowOOC then
        text = GetSATimerPreviewText()
    else
        local duration = live and (GetTime() - _saTimerStart) or _saTimerDuration
        text = cfg.standaloneTimerDecimal and FormatTimerDecimal(duration) or FormatTimer(duration)
    end
    if _saTimerFS:GetText() ~= text then _saTimerFS:SetText(text) end
    _saTimer:Show()
    SyncSATimerTicker(live and (cfg.standaloneTimerDecimal and 0.1 or 0.25) or nil)
end

local function StartSATimer(encounter)
    if not _saTimerStart then
        _saTimerStart = GetTime()
        _saTimerDuration = 0
        ApplySATimerColor()
    end
    if encounter then _saTimerEncounter = true end
    UpdateSATimerText()
end

local function StopSATimer()
    if not _saTimerStart then return end
    _saTimerDuration = GetTime() - _saTimerStart
    _saTimerStart = nil
    _saTimerEncounter = false
    ApplySATimerColor()
    UpdateSATimerText()
end
ns.StopSATimer = StopSATimer

local function EncounterActive()
    if C_InstanceEncounter and C_InstanceEncounter.IsEncounterInProgress then
        return C_InstanceEncounter.IsEncounterInProgress()
    end
    if IsEncounterInProgress then return IsEncounterInProgress() end
end

local function SyncSATimerCombat()
    if EncounterActive() then
        StartSATimer(true)
    elseif InCombatLockdown() then
        _saTimerEncounter = false
        StartSATimer(false)
    else
        StopSATimer()
    end
end

local function RefreshSATimerTarget()
    local exists = UnitExists("target")
    -- If a client restricts this answer, keep the timer available.
    _saTimerHasTarget = (issecretvalue and issecretvalue(exists)) or exists == true
end

local function SATimerEvent(_, event)
    if event == "PLAYER_TARGET_CHANGED" then
        RefreshSATimerTarget()
        UpdateSATimerText()
    elseif event == "ENCOUNTER_START" then
        StartSATimer(true)
    elseif event == "PLAYER_REGEN_DISABLED" then
        if not (_G._EUIDM_PvpBlocked and _G._EUIDM_PvpBlocked()) then StartSATimer(false) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        -- A death or temporary loss of personal combat does not end a boss fight.
        if not _saTimerEncounter or EncounterActive() == false then StopSATimer() end
    elseif event == "ENCOUNTER_END" then
        if _saTimerEncounter then StopSATimer() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if _saTimerWatchesTarget then RefreshSATimerTarget() end
        SyncSATimerCombat()
    end
end

local function SyncSATimerEvents()
    local cfg = DB()
    local enabled = cfg.standaloneTimer == true
    local watchTarget = enabled and cfg.standaloneTimerOnlyWithTarget == true
    if watchTarget ~= _saTimerWatchesTarget then
        _saTimerWatchesTarget = watchTarget
        if watchTarget then
            RefreshSATimerTarget()
            _saTimer:RegisterEvent("PLAYER_TARGET_CHANGED")
            if EUI.RegisterUnlockModeListener then
                EUI:RegisterUnlockModeListener("EDM_CombatTimer", UpdateSATimerText, UpdateSATimerText)
            end
        else
            _saTimer:UnregisterEvent("PLAYER_TARGET_CHANGED")
            if EUI.UnregisterUnlockModeListener then EUI:UnregisterUnlockModeListener("EDM_CombatTimer") end
            _saTimerHasTarget = true
        end
    end
    if enabled == _saTimerEnabled then return end
    _saTimerEnabled = enabled
    if enabled then
        _saTimer:RegisterEvent("PLAYER_REGEN_DISABLED")
        _saTimer:RegisterEvent("PLAYER_REGEN_ENABLED")
        _saTimer:RegisterEvent("ENCOUNTER_START")
        _saTimer:RegisterEvent("ENCOUNTER_END")
        _saTimer:RegisterEvent("PLAYER_ENTERING_WORLD")
        SyncSATimerCombat()
    else
        _saTimer:UnregisterAllEvents()
        _saTimerStart, _saTimerDuration, _saTimerEncounter = nil, 0, false
        _saTimerPreview = false
        SyncSATimerTicker(nil)
    end
end

-- 0: no rule of its own hides the window, 1: one for its data, 2: one for the instance.
local function HiddenRank(w) return w._ruleHidden and 2 or w._emptyVis == false and 1 or 0 end

local function RepositionSATimer()
    if not _saTimer then return end
    local cfg = DB()
    local anchor = cfg.standaloneTimerAnchor or "free"
    -- Lock Position & Disable Click, or anchored to the windows: click-through and
    -- immovable; the shift+drag lane only exists for an unlocked Free Move timer.
    -- Set before the return below: it holds for a timer an unlock anchor places too.
    -- Our own frame, so the direct mouse-state writes are safe.
    local mouse = anchor == "free" and cfg.standaloneTimerLocked ~= true
    _saTimer:SetMovable(mouse)
    _saTimer:EnableMouse(mouse)
    if _saTimer.EnableMouseMotion then _saTimer:EnableMouseMotion(mouse) end
    -- While the timer has a live unlock anchor link, the anchor system owns
    -- its position -- do not fight it. A timer built after login (switched on
    -- for the first time) has no spot yet and asks for it. With its anchor target
    -- away the timer stands at its own spot below.
    if EUI.UnlockAnchorPlaces("EDM_CombatTimer", _saTimer) then
        if _saTimer:GetNumPoints() == 0 and EUI.ReapplyOwnAnchor then
            EUI.ReapplyOwnAnchor("EDM_CombatTimer")
        end
        return
    end

    _saTimer:ClearAllPoints()

    if anchor == "free" then
        local pos = cfg.standaloneTimerPos
        if pos and pos.point then
            _saTimer:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
        elseif pos and pos.x and pos.y then
            -- Legacy drag format: TOPLEFT offset from UIParent's BOTTOMLEFT
            _saTimer:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
        else
            local W1 = _windows[1]
            if W1 and W1.frame then
                _saTimer:SetPoint("BOTTOMRIGHT", W1.frame, "TOPRIGHT", 0, 5)
            else
                _saTimer:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            end
        end
        return
    end

    -- Find the highest (max top) and lowest (min bottom) window: among those no rule
    -- of their own hides, else those hidden for their data alone, else all of them. Not
    -- by what shows now: a hover or an open Unlock Mode session shows a window for the
    -- moment only.
    local best = 2
    for _, w in ipairs(_windows) do
        if w.frame then best = math.min(best, HiddenRank(w)) end
    end
    local topWin, botWin
    local maxTop, minBot = -math.huge, math.huge
    for _, w in ipairs(_windows) do
        if w.frame and HiddenRank(w) == best then
            -- A window with no place yet (it waits for its unlock anchor) serves
            -- only while no other does: the timer lands with it
            local t = w.frame:GetTop()
            local b = w.frame:GetBottom()
            if not topWin or (t and t > maxTop) then maxTop = t or maxTop; topWin = w end
            if not botWin or (b and b < minBot) then minBot = b or minBot; botWin = w end
        end
    end

    local isTop = anchor == "topleft" or anchor == "topright"
    local isLeft = anchor == "topleft" or anchor == "bottomleft"
    local ref = isTop and topWin or botWin

    if not ref or not ref.frame then
        _saTimer:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        return
    end

    if isTop and isLeft then
        _saTimer:SetPoint("BOTTOMLEFT", ref.frame, "TOPLEFT", 0, 0)
    elseif isTop then
        _saTimer:SetPoint("BOTTOMRIGHT", ref.frame, "TOPRIGHT", 0, 0)
    elseif isLeft then
        _saTimer:SetPoint("TOPLEFT", ref.frame, "BOTTOMLEFT", 0, 0)
    else
        _saTimer:SetPoint("TOPRIGHT", ref.frame, "BOTTOMRIGHT", 0, 0)
    end
end

-- A window was added, closed, moved or resized: a timer anchored to the windows
-- may belong on another one now. Free Move keeps its spot. An open Unlock Mode session
-- moves the timer itself and has it placed as it closes.
ns.DMWindowSetChanged = function()
    if not EUI._unlockActive and (DB().standaloneTimerAnchor or "free") ~= "free" then RepositionSATimer() end
end

-- Styles, places and hides the standalone timer as it is built (combat state then
-- decides whether it shows); a profile swap runs it again on the kept timer.
local function SetupSATimer()
    _saTimer:SetMovable(true)
    _saTimer:EnableMouse(true)
    ApplySATimerStyle()
    _saTimerFS:SetText("0:00")

    RepositionSATimer()

    _saTimer:Hide()
    SyncSATimerEvents()
    UpdateSATimerText()  -- Show Out of Combat can bring it straight back up
end

local function CreateSATimer()
    if _saTimer then return end
    local cfg = DB()

    SetSATimer(CreateFrame("Frame", "EllesmereUIDMStandaloneTimer", UIParent))
    _saTimer:SetSize(1, 1)
    _saTimer:SetClampedToScreen(true)
    _saTimer:SetFrameStrata("HIGH")
    _saTimer:SetScript("OnEvent", SATimerEvent)
    local fromLeft, fromTop -- where a Shift-drag picked the timer up, nil without one
    _saTimer:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and IsShiftKeyDown() then
            local c = DB()
            -- Belt and braces: locked timers are click-through (EnableMouse
            -- off), so this handler should never fire while locked.
            if c.standaloneTimerLocked then return end
            if (c.standaloneTimerAnchor or "free") == "free" then
                fromLeft, fromTop = self:GetLeft(), self:GetTop()
                self:StartMoving()
            end
        end
    end)
    _saTimer:SetScript("OnMouseUp", function(self)
        -- Only a drag that moved it places the timer: a click saves nothing.
        if not fromLeft then return end
        self:StopMovingOrSizing()
        local left, top = self:GetLeft(), self:GetTop()
        local moved = left and top and math.abs(left - fromLeft) + math.abs(top - fromTop) > 1
        fromLeft = nil
        local c = DB()
        if moved and (c.standaloneTimerAnchor or "free") == "free" then
            c.standaloneTimerPos = { x = left, y = top }
            -- Manual placement overrides an unlock-mode anchor, as on the meter windows.
            if EllesmereUIDB and EllesmereUIDB.unlockAnchors then
                EllesmereUIDB.unlockAnchors["EDM_CombatTimer"] = nil
            end
        else
            -- StartMoving took it off its anchors: back onto window 1 or its unlock anchor
            RepositionSATimer()
            if EUI.ReapplyOwnAnchor then EUI.ReapplyOwnAnchor("EDM_CombatTimer") end
        end
    end)

    _saTimerBG = _saTimer:CreateTexture(nil, "BACKGROUND")
    _saTimerBG:SetAllPoints()

    _saTimerBorder = CreateFrame("Frame", nil, _saTimer)
    _saTimerBorder:SetAllPoints(_saTimer)
    _saTimerBorder:SetFrameLevel(_saTimer:GetFrameLevel() + 5)
    local PP = EllesmereUI and EllesmereUI.PP
    if PP and PP.CreateBorder then PP.CreateBorder(_saTimerBorder, 0, 0, 0, 1, 1) end

    _saTimerFS = _saTimer:CreateFontString(nil, "OVERLAY")
    SetupSATimer()
end

ns.ApplySATimer = function()
    if DB().standaloneTimer then
        if not _saTimer then CreateSATimer() end
        SyncSATimerEvents()
        ApplySATimerStyle()
        RepositionSATimer()
        UpdateSATimerText()
    elseif _saTimer then
        SyncSATimerEvents()
        _saTimer:Hide()
    end
end

ns.ShowSATimerPreview = function()
    if not DB().standaloneTimer then return end
    if not _saTimer then CreateSATimer() end
    _saTimerPreview = not DB().standaloneTimerShowOOC
    UpdateSATimerText()
end
ns.HideSATimerPreview = function()
    _saTimerPreview = false
    UpdateSATimerText()
end

-------------------------------------------------------------------------------
--  Show/hide all windows hotkey
-------------------------------------------------------------------------------

-- Re-applies the current toggle state to every frame it covers. Also used by the
-- options page when the Combat Timer / Spell History checkboxes change while the
-- toggle is already active, so the newly included element follows immediately.
-- includeSpellHistory is read here rather than inside ApplySpellHistory because that
-- entry point rebuilds the icon strip and the bar window unconditionally; with the
-- default (Spell History not covered) the hotkey would pay both rebuilds per press.
ns.ApplyDMToggleState = function(includeSpellHistory)
    -- The row tooltip is parented to UIParent, not to the window, so it would be
    -- left floating if the hotkey is pressed while hovering a row
    if ns._toggleHidden and _ttFrame then ns.DMHideTooltip(true) end
    for _, w in ipairs(_windows) do w.UpdateVisibility() end
    if _saTimer then UpdateSATimerText() end
    if includeSpellHistory == nil then includeSpellHistory = DB().toggleIncludeSpellHistory end
    if includeSpellHistory and ns.ApplySpellHistory then ns.ApplySpellHistory() end
end

ns.ToggleDMWindows = function()
    ns._toggleHidden = not ns._toggleHidden
    ns.ApplyDMToggleState()
    -- The mouseover scan caches each target's isActive answer per visibility
    -- generation, so without a bump it keeps the pre-toggle answer and re-shows a
    -- hover-gated window on the next pass. Deferred by a frame the way the
    -- dispatcher defers its own events: this runs from a hardware keypress, and
    -- other modules' updaters have no business running in that context.
    if EUI.RequestVisibilityUpdate then C_Timer.After(0, EUI.RequestVisibilityUpdate) end
end

-- Both damage meter hotkeys live on override bindings, which are protected: a rebind
-- during combat has to wait for regen (pressing the key itself is a hardware click and
-- works in combat). UPDATE_BINDINGS matters too -- LoadBindings, which the settings
-- panel runs on cancel and on a binding-set switch, drops every override, so a
-- configured key would otherwise stay dead until the next profile change. Our own
-- writes raise that event as well, hence the short self-write window.
-- Zero cost with no key: the event is registered only while a key is laid down, and a
-- pass that finds nothing configured and nothing applied never touches the binding API.
do
    local kbFrame = CreateFrame("Frame")
    local selfWriteUntil = 0
    -- The key each button currently carries (nil = none). Tracked apart from the
    -- configured key so that clearing a key still gets its one ClearOverrideBindings,
    -- and so a key dropped by LoadBindings is re-laid from the configured value.
    local appliedReset, appliedToggle

    local function WantKey(key)
        if key == nil or key == "" then return nil end
        return key
    end

    ns.ApplyDMKeybinds = function()
        local c = DB()
        local wantReset, wantToggle = WantKey(c.resetDataKey), WantKey(c.toggleWindowsKey)
        if not wantReset and not wantToggle and not appliedReset and not appliedToggle then
            kbFrame:UnregisterEvent("UPDATE_BINDINGS")
            return
        end
        if InCombatLockdown() then
            ns.CombatQueue.Defer("DMKeybinds", ns.ApplyDMKeybinds)
            return
        end
        selfWriteUntil = GetTime() + 0.5
        local resetBtn = _G.EllesmereUIDMResetBindBtn
        if resetBtn then
            ClearOverrideBindings(resetBtn)
            if wantReset then
                SetOverrideBindingClick(resetBtn, true, wantReset, "EllesmereUIDMResetBindBtn")
            end
            appliedReset = wantReset
        end
        local toggleBtn = _G.EllesmereUIDMToggleBindBtn
        if toggleBtn then
            ClearOverrideBindings(toggleBtn)
            if wantToggle then
                SetOverrideBindingClick(toggleBtn, true, wantToggle, "EllesmereUIDMToggleBindBtn")
            end
            appliedToggle = wantToggle
        end
        if wantReset or wantToggle then
            kbFrame:RegisterEvent("UPDATE_BINDINGS")
        else
            kbFrame:UnregisterEvent("UPDATE_BINDINGS")
        end
    end

    kbFrame:SetScript("OnEvent", function(_, event)
        -- Ours, echoing back: ignore, or we re-enter forever
        if event == "UPDATE_BINDINGS" and GetTime() < selfWriteUntil then return end
        ns.ApplyDMKeybinds()
    end)
end

-- Accent color callback for standalone timer
EUI.RegAccent({ type = "callback", fn = function()
    if not _saTimer or not _saTimerFS then return end
    local cfg = DB()
    if cfg.standaloneTimerUseAccent then
        ApplySATimerColor()
    end
end })

-- Unlock-mode element for the standalone timer, built on demand by ns.RegisterDMUnlock (lives here since the closures need the _saTimer upvalues above). Sizes to its text and would shift children, so it may anchor TO elements but never serve as an anchor target.
ns.MakeSATimerUnlockElement = function(MK)
    return MK({
        key   = "EDM_CombatTimer",
        label = "Combat Timer",
        group = "Damage Meters",
        order = 650 + MAX_WINDOWS + 1,
        noResize = true,
        noAnchorTarget = true,
        getFrame = function() return _saTimer end,
        getSize = function()
            if _saTimer then return _saTimer:GetWidth(), _saTimer:GetHeight() end
            return 60, 20
        end,
        isHidden = function() return not DB().standaloneTimer end,
        savePos = function(_, point, relPoint, x, y, _, _, restoring)
            local cfg = DB()
            cfg.standaloneTimerPos = { point = point, relPoint = relPoint or point, x = x, y = y }
            -- A manual unlock-mode move implies free placement: un-snap the window-anchor mode or RepositionSATimer would fight the drag. A discarded session's restore is no move
            if not restoring and (cfg.standaloneTimerAnchor or "free") ~= "free" then
                cfg.standaloneTimerAnchor = "free"
            end
        end,
        loadPos = function()
            local pos = DB().standaloneTimerPos
            if not pos then return nil end
            if pos.point then
                return { point = pos.point, relPoint = pos.relPoint, x = pos.x, y = pos.y }
            end
            if pos.x and pos.y then
                -- Legacy drag format: TOPLEFT offset from UIParent's BOTTOMLEFT
                return { point = "TOPLEFT", relPoint = "BOTTOMLEFT", x = pos.x, y = pos.y }
            end
            return nil
        end,
        clearPos = function() DB().standaloneTimerPos = nil end,
        applyPos = function() RepositionSATimer() end,
        -- Anchored to the windows, the timer is placed by RepositionSATimer alone: the
        -- spot saved from Free Move stays stored but is not applied over it. An unlock
        -- anchor link still owns the timer while it places it.
        isPositionHeld = function()
            return (DB().standaloneTimerAnchor or "free") ~= "free"
                and not EUI.UnlockAnchorPlaces("EDM_CombatTimer", _saTimer)
        end,
    })
end

I.CreateSATimer, I.SetupSATimer = CreateSATimer, SetupSATimer
I.broken = false
