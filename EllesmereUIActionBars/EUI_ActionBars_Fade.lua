if EUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (EllesmereUI_ClientGate.lua)
-------------------------------------------------------------------------------
--  EUI_ActionBars_Fade.lua
--
--  Mouseover fade: hover states, fade in and out, and the hover hooks on
--  bars and data bars.
--  Loads after EUI_ActionBars_Layout.lua; reads ns._internals.
-------------------------------------------------------------------------------
local _, ns = ...

local _G = _G
local ipairs, pairs = ipairs, pairs
local C_Timer_After = C_Timer.After

local EAB, EAB_VTABLE, barButtons = ns.EAB, ns.EAB_VTABLE, ns.barButtons
local I = ns._internals
local BAR_LOOKUP = I.BAR_LOOKUP
local _gridState, _quickKeybindState, ALL_BARS, FadeTo = I._gridState, I._quickKeybindState, I.ALL_BARS, I.FadeTo
local StopFade = I.StopFade
local barFrames, blizzMovableHolders, dataBarFrames = I.barFrames, I.blizzMovableHolders, I.dataBarFrames
local extraBarHolders, GetEABFlyout = I.extraBarHolders, I.GetEABFlyout
local SyncPagingAlpha = I.SyncPagingAlpha
local BAR_LOOKUP, _dragState, _fadeAlpha = I.BAR_LOOKUP, I._dragState, I._fadeAlpha
local abs = math.abs

-------------------------------------------------------------------------------
--  Mouseover Fade System
-------------------------------------------------------------------------------
local hoverStates = {}  -- shared by action bars, data bars, and extra bars

-- Modifier reveal is opt-in. Only an enabled profile with a Mouseover bar
-- registers the event; idle profiles have no per-frame or event work for it.
local modifierShowAllFrame
local modifierShowAllActive = false
local modifierWasHeld = false
local function ModifierKeysHeld()
    return (IsControlKeyDown() and IsShiftKeyDown() and IsAltKeyDown()) and true or false
end
function EAB_VTABLE.Hover.ModifierShowAllHeld()
    return modifierShowAllActive and ModifierKeysHeld() or false
end

-- Every mouseover-enabled bar follows the same state machine: entering marks
-- it hovered and fades in, leaving schedules a guarded fade-out on the next
-- frame. Per-bar attach functions only provide edge-case policies that differ
-- between action bars, data bars, and Blizzard-owned extra bars.
function EAB_VTABLE.Hover.GetSettings(barKey)
    return EAB.db and EAB.db.profile and EAB.db.profile.bars and EAB.db.profile.bars[barKey]
end

function EAB_VTABLE.Hover.GetState(barKey, frame)
    local state = hoverStates[barKey]
    if not state then
        state = { frame = frame, isHovered = false, fadeDir = nil }
        hoverStates[barKey] = state
    else
        state.frame = frame or state.frame
    end
    return state
end

-- The frame a bar's alpha lives on: ours, or for an extra bar (the micro menu,
-- the bag bar) the Blizzard frame itself, which is what AttachExtraBarHoverHooks
-- fades. Shared by the mouseover refresh and the Advanced Fade layer.
local function BarAlphaFrame(key, info)
    local frame = barFrames[key] or (info.isDataBar and dataBarFrames[key])
        or (info.isBlizzardMovable and blizzMovableHolders[key]) or extraBarHolders[key]
        or (info.visibilityOnly and info.frameName and _G[info.frameName])
    if frame and info.visibilityOnly and not info.isDataBar and not info.isBlizzardMovable then
        local blizzFrame = info.frameName and _G[info.frameName]
        if blizzFrame then frame = blizzFrame end
    end
    return frame
end

-------------------------------------------------------------------------------
--  Advanced Fade: an optional per-bar alpha layer, on while at least one of the
--  bar's conditions (advancedFadeConditions) is checked; none checked, the
--  default, is off. A bar with none never reaches it: Visibility, Bar Opacity
--  and the mouseover fade stay that bar's only alpha writers. On a bar with
--  one, the layer runs after those writers and only moves the alpha between
--  the resting value and Advanced Fade Opacity (fadeMaxAlpha); Visibility
--  still decides whether the bar shows at all.
-------------------------------------------------------------------------------
-- WoW Forever has no skyriding: its options leave the condition out, so a
-- profile from retail that carries it is not on for it there.
local FLYING_COUNTS = not EllesmereUI.IS_FOREVER
function EAB_VTABLE.Hover.AdvancedFadeEnabled(s)
    local c = s and s.advancedFadeConditions
    return type(c) == "table" and (c.combat or c.party or c.raid or c.instance
        or c.mounted or (FLYING_COUNTS and c.flying) or c.target or c.enemy_target
        or c.mouseover) and true or false
end
-- The hooks' gate asks the same question.
EAB_VTABLE.Hover.HasCustomFade = EAB_VTABLE.Hover.AdvancedFadeEnabled
-- For the options page (Bar Opacity repaints the layer of a bar that has it on).
EAB.AdvancedFadeOn = EAB_VTABLE.Hover.AdvancedFadeEnabled

function EAB_VTABLE.Hover.AdvancedFadeHovered(state)
    return state and (state.isHovered == true or state.fadeDir == "in") or false
end

-- Any picked condition that holds reveals the bar. The group, instance, mount
-- and skyriding probes are the visibility lanes' own, so a condition reads
-- exactly as the same lane does on the Visibility row.
function EAB_VTABLE.Hover.CustomFadeConditionMet(barKey, s)
    if not EAB_VTABLE.Hover.AdvancedFadeEnabled(s) then return false end
    local c = s.advancedFadeConditions
    if type(c) ~= "table" then return false end

    if c.mouseover and EAB_VTABLE.Hover.AdvancedFadeHovered(hoverStates[barKey]) then return true end
    if c.combat and EllesmereUI.IsInCombat() then return true end
    local inRaid = IsInRaid()
    if c.raid and inRaid then return true end
    if c.party and IsInGroup() and not inRaid then return true end
    if c.instance and EllesmereUI.IsInInstancedContent() then return true end
    if c.mounted and EllesmereUI.IsPlayerMountedLike() then return true end
    if c.flying and EllesmereUI.IsAirborneSkyriding() then return true end
    local targetExists = UnitExists("target")
    if c.target and targetExists then return true end
    if c.enemy_target and targetExists and UnitCanAttack("player", "target") then return true end
    return false
end

function EAB_VTABLE.Hover.CustomFadeFrame(barKey)
    local info = BAR_LOOKUP[barKey]
    if not info or info.noManagedVisibility then return nil, info end
    return BarAlphaFrame(barKey, info), info
end

-- Match the local visibility override before any Advanced Fade alpha write.
function EAB_VTABLE.Hover.SkyridingOverrideAlpha(barKey, s)
    if barKey == "MainBar" and EAB._skyridingVisForced then
        return s._savedBarAlpha or s.mouseoverAlpha or 1
    end
    if s.mouseoverEnabled and s.visShowSkyriding
       and ((EAB_VTABLE.IsSkyriding and EAB_VTABLE.IsSkyriding())
            or (barKey == "MainBar" and EAB_VTABLE.IsInVehicleBar and EAB_VTABLE.IsInVehicleBar())) then
        return s._savedBarAlpha or 1
    end
end

-- Whether the open spellbook or macro panel (Show When Spellbook Is Open), or
-- the Choose Bars view (EUI_ActionBars_PopulatePicker.lua), holds this
-- mouseover bar up: every fade-out of the bar waits until it lets go, which
-- empties its set before it fades the bars out.
function EAB_VTABLE.Hover.SpellbookHolds(barKey)
    local held = _gridState._sbMoForced
    if held ~= nil and held[barKey] == true then return true end
    held = _gridState._popMoForced
    return held ~= nil and held[barKey] == true
end

function EAB_VTABLE.Hover.RefreshCustomFadeBar(barKey, animate, force)
    local s = EAB_VTABLE.Hover.GetSettings(barKey)
    if not EAB_VTABLE.Hover.AdvancedFadeEnabled(s) then return false end

    -- Temporary surfacing modes remain authoritative over alpha rules.
    local spellbookForced = (_gridState._sbNeverForced and _gridState._sbNeverForced[barKey])
        or EAB_VTABLE.Hover.SpellbookHolds(barKey)
    local myslotForced = EAB.db and EAB.db.profile and EAB.db.profile._myslotVisBackup
    if _gridState.shown or _dragState.visible or _quickKeybindState.open
        or spellbookForced or myslotForced then
        local st = hoverStates[barKey]
        if st then st.customFadeTarget = nil end
        return false
    end

    local frame = EAB_VTABLE.Hover.CustomFadeFrame(barKey)
    if not frame then return false end
    local state = hoverStates[barKey]
    local skyAlpha = EAB_VTABLE.Hover.SkyridingOverrideAlpha(barKey, s)
    if skyAlpha ~= nil then
        StopFade(frame, skyAlpha)
        if state then state.customFadeTarget = nil end
        if barKey == "MainBar" then SyncPagingAlpha(skyAlpha) end
        return true
    end

    -- Visibility comes first. While it gates the bar on Mouseover, the hidden
    -- side is the mouseover gate's (alpha 0, timed by Fade Out Time below): the
    -- layer only moves the alpha of a bar the hover has revealed. RestingAlpha
    -- adds the Match All bar whose conditions fail: it must already be at 0
    -- when the driver shows it.
    local visibilityWantsHover = EllesmereUI.VisWantsMouseover(s, "barVisibility", nil, EllesmereUI.VIS_CAPS_DEFAULT)
        or select(2, EAB_VTABLE.Hover.RestingAlpha(barKey, s))
    local hoverHidden = false
    if visibilityWantsHover then
        local over = EAB_VTABLE.Hover.AdvancedFadeHovered(state)
        if not over and EAB.db.profile.mouseoverShowAll then
            over = ns.AnyMouseoverBarHovered()
        end
        if not over then over = EAB_VTABLE.Hover.ModifierShowAllHeld() end
        hoverHidden = not over
    end

    -- Visibility's Mouseover mode parks the real Bar Opacity in _savedBarAlpha
    -- (mouseoverAlpha reads 0 then), so that is the resting alpha to start from.
    local base
    if s.mouseoverEnabled and s._savedBarAlpha ~= nil then
        base = s._savedBarAlpha
    else
        base = s.mouseoverAlpha or 1
    end

    local target = base
    if EAB_VTABLE.Hover.CustomFadeConditionMet(barKey, s) then
        target = s.fadeMaxAlpha
        if target == nil then target = 1 end
    end
    if hoverHidden then target = 0 end
    if target < 0 then target = 0 elseif target > 1 then target = 1 end

    if state and not force and state.customFadeTarget == target then return true end
    if state then state.customFadeTarget = target end

    local current = _fadeAlpha[frame] or 1
    if current == target then return true end
    StopFade(frame, current)
    if animate and abs(current - target) >= 0.01 then
        -- Fade Out Time also covers the mouseover hide, as Fade In Time covers the reveal.
        local duration = (target > current) and (s.fadeInSpeed or 0.15) or (s.fadeOutSpeed or 0.15)
        if duration < 0.01 then duration = 0.01 end
        FadeTo(frame, target, duration)
    else
        StopFade(frame, target)
    end
    if barKey == "MainBar" then SyncPagingAlpha(target) end
    return true
end

function EAB:RefreshCustomFadeGate()
    local any = false
    if self.db and self.db.profile and self.db.profile.bars then
        for _, info in ipairs(ALL_BARS) do
            if EAB_VTABLE.Hover.HasCustomFade(self.db.profile.bars[info.key]) then
                any = true
                break
            end
        end
    end
    self._anyCustomFade = any
    if any then
        self:EnsureAdvancedFadeHooks()
        if not self._advancedFadeUpdaterRegistered then
            EllesmereUI.RegisterVisibilityUpdater(self._advancedFadeUpdater)
            self._advancedFadeUpdaterRegistered = true
        end
    elseif self._advancedFadeUpdaterRegistered then
        EllesmereUI.UnregisterVisibilityUpdater(self._advancedFadeUpdater)
        self._advancedFadeUpdaterRegistered = nil
    end
    return any
end

function EAB:RefreshCustomFadeForBar(barKey, animate)
    self:RefreshCustomFadeGate()
    return EAB_VTABLE.Hover.RefreshCustomFadeBar(barKey, animate, true)
end

function EAB:RefreshAllCustomFade(animate, force)
    local any = self:RefreshCustomFadeGate()
    if not any and not force then return end
    for _, info in ipairs(ALL_BARS) do
        local s = self.db.profile.bars[info.key]
        -- Only bars with a condition checked; force repaints even a bar whose
        -- last target still stands, never a native bar.
        if EAB_VTABLE.Hover.AdvancedFadeEnabled(s) then
            EAB_VTABLE.Hover.RefreshCustomFadeBar(info.key, animate, force and true or false)
        end
    end
end

-- The one-time handoff when a bar is left with no condition checked: stops an
-- Advanced Fade still in flight and paints the alpha the mouseover fade would
-- show this instant. No saved Visibility or Opacity setting is touched.
function EAB_VTABLE.Hover.ReleaseAdvancedFadeBar(barKey)
    local s = EAB_VTABLE.Hover.GetSettings(barKey)
    if not s then return end
    local frame = EAB_VTABLE.Hover.CustomFadeFrame(barKey)
    if not frame then return end

    local state = hoverStates[barKey]
    local over = EAB_VTABLE.Hover.AdvancedFadeHovered(state)
    if not over and EAB.db.profile.mouseoverShowAll then
        over = ns.AnyMouseoverBarHovered()
    end
    if not over then over = EAB_VTABLE.Hover.ModifierShowAllHeld() end
    local target, wantsHover = EAB_VTABLE.Hover.RestingAlpha(barKey, s)
    if wantsHover and over then target = s._savedBarAlpha or 1 end
    local skyAlpha = EAB_VTABLE.Hover.SkyridingOverrideAlpha(barKey, s)
    if skyAlpha ~= nil then target = skyAlpha end

    StopFade(frame, target)
    if state then
        state.customFadeTarget = nil
        if s.mouseoverEnabled and over then
            state.fadeDir = "in"
        elseif s.mouseoverEnabled and target == 0 then
            state.fadeDir = "out"
        else
            state.fadeDir = nil
        end
    end
    if barKey == "MainBar" then SyncPagingAlpha(target) end
end

-- A change to a bar's conditions (or a copy of them) rebuilds no Visibility
-- driver and writes no other setting: a first condition arms the layer's
-- hooks, a bar left with none runs the one-time alpha handoff above.
function EAB:RefreshAdvancedFadeEnabled(changed)
    if type(changed) == "string" then
        local s = self.db.profile.bars[changed]
        if s and not EAB_VTABLE.Hover.AdvancedFadeEnabled(s) then
            EAB_VTABLE.Hover.ReleaseAdvancedFadeBar(changed)
        end
    elseif type(changed) == "table" then
        for _, barKey in ipairs(changed) do
            local s = self.db.profile.bars[barKey]
            if s and not EAB_VTABLE.Hover.AdvancedFadeEnabled(s) then
                EAB_VTABLE.Hover.ReleaseAdvancedFadeBar(barKey)
            end
        end
    end

    self:RefreshCustomFadeGate()

    -- While a bar still has a condition, the mouseover refresh runs and its
    -- post-hook layers the Advanced Fade onto those bars; with none left
    -- anywhere the handoff above was all there was to do.
    if self._anyCustomFade then
        self:RefreshMouseover()
    end
end

-- The alpha a bar RESTS at while the cursor is not on it, plus whether that resting state
-- is a hover gate. Single source of truth for every alpha writer here, so a fade-out
-- cannot land on a different verdict than the visibility refresh would. mouseoverEnabled
-- is STATIC (true whenever mouseover is selected at all, any Match Mode), so it can only
-- answer "is the hover mechanism wired"; VisWantsMouseover answers "is it gating now".
-- Under Match All a mouseover bar rests at 0 also while its conditions fail: the driver
-- hides it then, and shows it in combat with no alpha pass of ours before it is on screen.
-- _savedBarAlpha is load-bearing: ApplyMode parks mouseoverAlpha at 0 and stashes the real
-- value there while a mouseover selection is stored, so the shown branch would paint 0.
-- On the vtable, not a chunk local.
function EAB_VTABLE.Hover.RestingAlpha(barKey, s)
    s = s or EAB_VTABLE.Hover.GetSettings(barKey)
    if not s then return 1, false end
    local wantsHover
    if s.mouseoverEnabled and EllesmereUI.VisWantsMouseover then
        wantsHover = EllesmereUI.VisWantsMouseover(s, "barVisibility", nil, EllesmereUI.VIS_CAPS_DEFAULT)
            or (s.visibilityMatch ~= "any" and s.barVisibility == "mouseover"
                and not EllesmereUI.VisOverrideValue(s))
    else
        wantsHover = s.mouseoverEnabled
    end
    if wantsHover then
        if EAB_VTABLE.Hover.ModifierShowAllHeld() then
            return s._savedBarAlpha or 1, true
        end
        return 0, true
    end
    return s._savedBarAlpha or s.mouseoverAlpha or 1, false
end

-- Fade ONE bar in, no broadcast. The fadeDir memo makes repeat calls while
-- already fading/faded O(1) table reads, so a sweep across a bar's 12 buttons
-- costs 12 memo hits and one real fade. On the vtable,
-- not a chunk local.
function EAB_VTABLE.Hover.FadeInOne(barKey, state)
    local s = EAB_VTABLE.Hover.GetSettings(barKey)
    if s and s.mouseoverEnabled and state and state.fadeDir ~= "in" then
        local targetAlpha = s._savedBarAlpha or 1
        state.fadeDir = "in"
        StopFade(state.frame)
        -- The shared per-frame fader starts a show-all edge on every bar in
        -- the same frame (lockstep, no ripple).
        FadeTo(state.frame, targetAlpha, s.mouseoverSpeed or 0.15)
        if barKey == "MainBar" then SyncPagingAlpha(targetAlpha) end
    end
end

function EAB_VTABLE.Hover.FadeIn(barKey, state)
    EAB_VTABLE.Hover.FadeInOne(barKey, state)
    -- "Show All Bars on Mouseover": bring other bars along, all starting THIS
    -- frame in lockstep. Cheap because every fade rides the shared fader (a
    -- table write per bar). Iterative, not recursive: no reentrancy latch to get stuck.
    -- Gated on THIS bar being Mouseover itself -- AttachHoverHooks wires the
    -- same OnEnter onto every bar regardless of its own visibility mode, so
    -- without this check hovering an Always-visible bar broadcast the same
    -- as hovering a real Mouseover one (tooltip promises the latter only).
    local s = EAB_VTABLE.Hover.GetSettings(barKey)
    if s and s.mouseoverEnabled and EAB.db.profile.mouseoverShowAll then
        local FadeInOne = EAB_VTABLE.Hover.FadeInOne
        for otherKey, otherState in pairs(hoverStates) do
            if otherKey ~= barKey then
                FadeInOne(otherKey, otherState)
            end
        end
    end
end

function EAB_VTABLE.Hover.FadeOut(barKey, state)
    if _gridState.shown then return end  -- keep bars visible during spell drag
    if EAB_VTABLE.Hover.ModifierShowAllHeld() then return end
    -- Spellbook/macro panel surfacing holds the bar up until the panel closes.
    if EAB_VTABLE.Hover.SpellbookHolds(barKey) then return end
    local s = EAB_VTABLE.Hover.GetSettings(barKey)
    if s and s.mouseoverEnabled and state and state.fadeDir ~= "out" then
        -- Fade back to the bar's RESTING alpha, not a hardcoded 0: under Any a passing
        -- disjunct keeps the bar visible with no hover involved, and fading it away here
        -- would leave it wrong until the next visibility refresh.
        local resting = EAB_VTABLE.Hover.RestingAlpha(barKey, s)
        state.fadeDir = "out"
        StopFade(state.frame)
        FadeTo(state.frame, resting, s.mouseoverSpeed or 0.15)
        if barKey == "MainBar" then SyncPagingAlpha(resting) end
    end
end

-- Check if any mouseover-enabled bar is currently hovered.
function ns.AnyMouseoverBarHovered()
    for otherKey, otherState in pairs(hoverStates) do
        if otherState.isHovered then
            local os = EAB_VTABLE.Hover.GetSettings(otherKey)
            if os and os.mouseoverEnabled then return true end
        end
    end
    return false
end

function EAB_VTABLE.Hover.ScheduleFadeOut(barKey, state, opts)
    opts = opts or {}

    -- The bar frame and every button hook OnLeave, so one mouse sweep across a
    -- 12-button bar lands here 12+ times. Coalesced: one pending timer per bar covers
    -- the whole sweep (same pattern as _range.slotPending in
    -- EUI_ActionBars_Range.lua) instead of a timer+closure
    -- per OnLeave each running the O(bars) hovered scan. Callback built once per state
    -- and reused; opts is stable per bar (one BuildHandlers call).
    if state.foPending then return end
    state.foPending = true
    local cb = state.foCb
    if not cb then
        cb = function()
            state.foPending = false
            if opts.isStillHovered and opts.isStillHovered(state) then
                if opts.markHoveredWhileActive then
                    state.isHovered = true
                end
                return
            end
            if state.isHovered then return end
            -- Ground truth: Enter/Leave interleaves between a bar frame and
            -- its children can leave isHovered false while the cursor never
            -- left the bar (fade flicker per twitch). One C call settles it.
            if state.frame and state.frame:IsMouseOver() then
                state.isHovered = true
                return
            end
            if _quickKeybindState.open then return end
            if opts.blockFadeOut and opts.blockFadeOut(state) then return end
            if EAB_VTABLE.Hover.ModifierShowAllHeld() then return end
            -- When showing all bars together, keep visible while any bar is hovered
            if EAB.db.profile.mouseoverShowAll and ns.AnyMouseoverBarHovered() then return end
            EAB_VTABLE.Hover.FadeOut(barKey, state)
            -- Broadcast fade-out to all other mouseover bars, lockstep
            -- (cheap via the shared fader, same as the fade-in broadcast).
            if EAB.db.profile.mouseoverShowAll then
                for otherKey, otherState in pairs(hoverStates) do
                    if otherKey ~= barKey and not otherState.isHovered then
                        EAB_VTABLE.Hover.FadeOut(otherKey, otherState)
                    end
                end
            end
        end
        state.foCb = cb
    end
    C_Timer_After(0.1, cb)
end

function EAB_VTABLE.Hover.BuildHandlers(barKey, state, opts)
    opts = opts or {}

    local function OnEnter(self)
        if opts.canEnter and not opts.canEnter(self, state) then return end
        state.isHovered = true
        EAB_VTABLE.Hover.FadeIn(barKey, state)
    end

    local function OnLeave()
        state.isHovered = false
        EAB_VTABLE.Hover.ScheduleFadeOut(barKey, state, opts)
    end

    return OnEnter, OnLeave
end

local function AttachDataBarHoverHooks(barKey)
    if hoverStates[barKey] then return end

    local frame = dataBarFrames[barKey]
    if not frame then return end

    local state = EAB_VTABLE.Hover.GetState(barKey, frame)
    local OnEnter, OnLeave = EAB_VTABLE.Hover.BuildHandlers(barKey, state)

    frame:HookScript("OnEnter", OnEnter)
    frame:HookScript("OnLeave", OnLeave)
end

local function AttachHoverHooks(barKey)
    -- Idempotency: HookScript stacks and can never be unhooked, so a second
    -- pass would permanently double every hover handler on the bar and its
    -- 12 buttons. A flag, not the state's existence: a bar skipped at load
    -- waits for its buttons (ns._eabBuildSkippedBars attaches then), and
    -- other hover code may create its state first.
    local state = hoverStates[barKey]
    if state and state.hooksAttached then return end

    local frame = barFrames[barKey]
    local buttons = barButtons[barKey]
    if not frame or not buttons or ns._eabBarNoButtons[barKey] then return end

    state = EAB_VTABLE.Hover.GetState(barKey, frame)
    state.hooksAttached = true

    local function CanEnter(self)
        -- Skip hidden empty buttons (alwaysShowButtons off)
        local s = EAB.db.profile.bars[barKey]
        if s then
            local info = BAR_LOOKUP[barKey]
            local showEmpty = info
                and EAB_VTABLE.GetEffectiveShowEmpty(barKey, info, s)
                or true
            if not showEmpty then
                if self ~= frame then
                    -- Individual button: skip a parked empty slot (our own
                    -- record, never GetAlpha: another addon may fade the button).
                    if ns._eabParked(self) then
                        return false
                    end
                else
                    -- Bar frame itself (gaps between buttons): allow only if the
                    -- cursor is within pad of a shown button that is not parked.
                    local cx, cy = GetCursorPosition()
                    local scale = frame:GetEffectiveScale()
                    cx, cy = cx / scale, cy / scale
                    local pad = (s.buttonPadding or 2) + 2
                    local nearVisible = false
                    for i = 1, #buttons do
                        local btn = buttons[i]
                        if btn and btn:IsShown() and not ns._eabParked(btn) then
                            local bl, bb, bw, bh = btn:GetRect()
                            if bl and cx >= bl - pad and cx <= bl + bw + pad and cy >= bb - pad and cy <= bb + bh + pad then
                                nearVisible = true
                                break
                            end
                        end
                    end
                    if not nearVisible then return false end
                end
            end
        end
        return true
    end

    local OnEnter, OnLeave = EAB_VTABLE.Hover.BuildHandlers(barKey, state, {
        canEnter = CanEnter,
        blockFadeOut = function()
            -- Keep bar visible while a spell flyout spawned from this bar is open.
            return GetEABFlyout():IsVisible() and GetEABFlyout():IsMouseOver()
        end,
    })

    frame:HookScript("OnEnter", OnEnter)
    frame:HookScript("OnLeave", OnLeave)
    for i = 1, #buttons do
        local btn = buttons[i]
        if btn then
            btn:HookScript("OnEnter", OnEnter)
            btn:HookScript("OnLeave", OnLeave)
        end
    end
end

do
    local function IsSkyriding()
        return (IsAdvancedFlyableArea and IsAdvancedFlyableArea() and IsFlying and IsFlying()) and true or false
    end
    EAB_VTABLE.IsSkyriding = IsSkyriding

    -- Bar 1 pages onto the vehicle/possess actions (see BuildPagingConditions,
    -- "[vehicleui][possessbar]") the same way it pages onto the skyriding
    -- bonus bar. Reuse that as a second trigger for "Always Show While
    -- Skyriding" and for the "Show Keybind Text in Vehicle" override below.
    local function IsInVehicleBar()
        return (HasVehicleActionBar and HasVehicleActionBar()) and true or false
    end
    EAB_VTABLE.IsInVehicleBar = IsInVehicleBar

    local skyEvt = CreateFrame("Frame")
    skyEvt:RegisterEvent("PLAYER_CAN_GLIDE_CHANGED")
    if EllesmereUI._hasGlidingEvent then
        skyEvt:RegisterEvent("PLAYER_IS_GLIDING_CHANGED")
    end
    skyEvt:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
    skyEvt:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
    skyEvt:RegisterEvent("PLAYER_ENTERING_WORLD")
    -- Vehicle enter/exit also flips both the skyriding-vis override (now that
    -- it covers vehicles too) and the "Show Keybind Text in Vehicle" override,
    -- so this frame refreshes fonts as well.
    skyEvt:RegisterEvent("UNIT_ENTERED_VEHICLE")
    skyEvt:RegisterEvent("UNIT_EXITED_VEHICLE")
    skyEvt:RegisterEvent("UPDATE_VEHICLE_ACTIONBAR")
    local function SkyEvtRefresh()
        if EAB.RefreshMouseover then EAB:RefreshMouseover() end
        if EAB.UpdateSkyridingVisOverride then EAB:UpdateSkyridingVisOverride() end
        if EAB.RefreshAutoCompactLayouts then EAB:RefreshAutoCompactLayouts() end
        if EAB.ApplyFonts then EAB:ApplyFonts() end
    end
    skyEvt:SetScript("OnEvent", function(_, event, unit)
        if (event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE")
            and unit and unit ~= "player" then
            return
        end
        SkyEvtRefresh()
        if event == "PLAYER_ENTERING_WORLD" then
            C_Timer_After(0, SkyEvtRefresh)
        end
    end)
end

function EAB:UpdateSkyridingVisOverride()
    local s = self.db and self.db.profile and self.db.profile.bars["MainBar"]
    -- "Always Show While Skyriding" also keeps Bar 1 fully visible while it's
    -- paged onto the vehicle/possess bar (bar 1 becoming a vehicle bar), not
    -- just while airborne on a skyriding mount.
    local active = s and s.visShowSkyriding
        and (GetBonusBarOffset() == 5 or (EAB_VTABLE.IsInVehicleBar and EAB_VTABLE.IsInVehicleBar()))
    if active then
        EAB._skyridingVisForced = true
        EAB._visOverride = EAB._visOverride or {}
        if EAB._visOverride["MainBar"] ~= "always" then
            EAB._visOverride["MainBar"] = "always"
            self:RefreshRuntimeVisibility()
        end
    elseif EAB._skyridingVisForced then
        EAB._skyridingVisForced = nil
        if EAB._visOverride and EAB._visOverride["MainBar"] == "always" then
            EAB._visOverride["MainBar"] = nil
            self:RefreshRuntimeVisibility()
        end
    end
    if self.RefreshMouseover then self:RefreshMouseover() end
end

-- Sync the modifier event only when the opt-in setting and a Mouseover bar
-- are present. The existing alpha refresh also runs after profile swaps.
function EAB:RefreshModifierShowAllGate()
    local profile = self.db and self.db.profile
    local enabled = false
    if profile and profile.modifierShowAll and profile.bars then
        for _, info in ipairs(ALL_BARS) do
            local s = profile.bars[info.key]
            if s and s.mouseoverEnabled and not info.noManagedVisibility then
                enabled = true
                break
            end
        end
    end

    modifierShowAllActive = enabled
    if enabled then
        if not modifierShowAllFrame then
            modifierShowAllFrame = CreateFrame("Frame")
            modifierShowAllFrame:SetScript("OnEvent", function()
                local held = ModifierKeysHeld()
                if held == modifierWasHeld then return end
                modifierWasHeld = held
                local allHovered = EAB.db.profile.mouseoverShowAll
                    and ns.AnyMouseoverBarHovered()
                for _, info in ipairs(ALL_BARS) do
                    local s = EAB.db.profile.bars[info.key]
                    if s and s.mouseoverEnabled and not info.noManagedVisibility then
                        local state = hoverStates[info.key]
                        if state then
                            if held or allHovered or state.isHovered then
                                EAB_VTABLE.Hover.FadeInOne(info.key, state)
                            else
                                EAB_VTABLE.Hover.FadeOut(info.key, state)
                            end
                        end
                    end
                end
                if EAB._anyCustomFade then
                    EAB:RefreshAllCustomFade(true, true)
                end
            end)
        end
        modifierShowAllFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
        modifierWasHeld = ModifierKeysHeld()
    else
        if modifierShowAllFrame then
            modifierShowAllFrame:UnregisterEvent("MODIFIER_STATE_CHANGED")
        end
        modifierWasHeld = false
    end
end

-- onlyHoverGated: visit ONLY the bars whose hover gate can move on a state edge (Match
-- Any plus mouseover). The edge-driven caller passes it so a target change does not drag
-- every other bar through a StopFade/SetAlpha it cannot need.
function EAB:RefreshMouseover(onlyHoverGated)
    if not onlyHoverGated then self:RefreshModifierShowAllGate() end
    for _, info in ipairs(ALL_BARS) do
        local key = info.key
        local s = self.db.profile.bars[key]
        if s and (not onlyHoverGated or (s.mouseoverEnabled and s.visibilityMatch == "any")) then
            local frame = BarAlphaFrame(key, info)
            if frame then
                if info.noManagedVisibility then
                    -- Position-only Blizzard-owned eye (QueueStatus): EUI no longer
                    -- controls its visibility, so never fade or alpha-hide it --
                    -- force full opacity regardless of stale mouseover settings.
                    StopFade(frame, 1)
                elseif key == "MainBar" and EAB._skyridingVisForced then
                    -- Bonusbar-5 visibility override active ("Always Show
                    -- While Skyriding"): show fully, bypassing whatever the
                    -- saved mouseover/visibility setting says.
                    local skyAlpha = s._savedBarAlpha or s.mouseoverAlpha or 1
                    StopFade(frame, skyAlpha)
                    local state = hoverStates[key]
                    if state then state.fadeDir = "in" end
                    SyncPagingAlpha(skyAlpha)
                elseif s.mouseoverEnabled then
                    if info.isDataBar then
                        AttachDataBarHoverHooks(key)
                    end
                    -- Ensure extra bars have hover hooks attached (may not have been
                    -- set up at load time if mouseover was disabled then)
                    if info.visibilityOnly and not info.isDataBar and not info.isBlizzardMovable then
                        ns.AttachExtraBarHoverHooks(info)
                    end
                    local state = hoverStates[key]
                    -- A bar the cursor is sitting on keeps what the hover gave it. This
                    -- used to be safe by accident (the function only ran on settings
                    -- changes); it now also runs on combat/group/mount edges, where
                    -- repainting would yank a hovered bar invisible mid-hover.
                    if not (state and state.isHovered) and not EAB_VTABLE.Hover.SpellbookHolds(key) then
                        if s.visShowSkyriding and ((EAB_VTABLE.IsSkyriding and EAB_VTABLE.IsSkyriding())
                            or (key == "MainBar" and EAB_VTABLE.IsInVehicleBar and EAB_VTABLE.IsInVehicleBar())) then
                            -- Skip the fade-to-0 while airborne on a skyriding mount, or
                            -- while Bar 1 is paged onto the vehicle bar: show at the
                            -- bar's hovered alpha as if moused-over.
                            local skyAlpha = s._savedBarAlpha or 1
                            StopFade(frame, skyAlpha)
                            if state then state.fadeDir = "in" end
                            if key == "MainBar" then SyncPagingAlpha(skyAlpha) end
                        else
                            local resting = EAB_VTABLE.Hover.RestingAlpha(key, s)
                            StopFade(frame, resting)
                            if state then state.fadeDir = (resting == 0) and "out" or nil end
                            if key == "MainBar" then SyncPagingAlpha(resting) end
                        end
                    end
                else
                    StopFade(frame, s.mouseoverAlpha or 1)
                    local state = hoverStates[key]
                    if state then state.fadeDir = nil end
                    if key == "MainBar" then SyncPagingAlpha(s.mouseoverAlpha or 1) end
                end
            end
        end
    end
end

-- The Advanced Fade hooks are installed once, the first time a bar has a
-- condition checked; a session whose bars never pick one runs the alpha
-- functions above with no hook on them at all.
function EAB:EnsureAdvancedFadeHooks()
    if self._advancedFadeHooksInstalled then return end
    self._advancedFadeHooksInstalled = true

    hooksecurefunc(EAB, "ApplyBarOpacity", function(_, barKey)
        if EAB._anyCustomFade then
            EAB_VTABLE.Hover.RefreshCustomFadeBar(barKey, false, true)
        end
    end)

    hooksecurefunc(EAB_VTABLE.Hover, "FadeInOne", function(barKey)
        if EAB._anyCustomFade then
            EAB_VTABLE.Hover.RefreshCustomFadeBar(barKey, true, true)
        end
    end)

    hooksecurefunc(EAB_VTABLE.Hover, "FadeOut", function(barKey)
        if EAB._anyCustomFade then
            EAB_VTABLE.Hover.RefreshCustomFadeBar(barKey, true, true)
        end
    end)

    hooksecurefunc(EAB, "RefreshMouseover", function(self)
        if self._anyCustomFade then
            self:RefreshAllCustomFade(false, true)
        end
    end)

    self._advancedFadeUpdater = function()
        if EAB._anyCustomFade then
            EAB:RefreshAllCustomFade(true, false)
        end
    end
end

-- Entry points the files after this one re-import by name.
I.hoverStates, I.AttachDataBarHoverHooks, I.AttachHoverHooks = hoverStates, AttachDataBarHoverHooks, AttachHoverHooks
