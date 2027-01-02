if EUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (EllesmereUI_ClientGate.lua)
-------------------------------------------------------------------------------
--  EllesmereUIDamageMeters_SpellHistory.lua
--  Standalone spell history tracker.  Two independent display modes:
--    - Icon strip: horizontal/vertical row of spell icons (grows configurable)
--    - Bar window: standalone window matching DM bar styling
--  Zero overhead when both features are disabled (no events registered).
-------------------------------------------------------------------------------
local _, ns = ...
local EUI = EllesmereUI

-------------------------------------------------------------------------------
--  Constants
-------------------------------------------------------------------------------
local MAX_HISTORY       = 80
local BAR_TEX           = "Interface\\Buttons\\WHITE8X8"
local ICON_POOL_SIZE    = 40
local BAR_POOL_SIZE     = 40

-- Default interrupted/failed color for Spell History bars and icons
local CLR_STOPPED       = { 0.859, 0.255, 0.255 }  -- #DB4141

-- Translated as a row is painted: the language files load after this one.
local function OutcomeText(status)
    local word = status == "failed" and EllesmereUI.L("Failed")
        or status == "interrupted" and EllesmereUI.L("Interrupted")
    return word and "|cffdb4141" .. word .. "|r" or nil
end

-------------------------------------------------------------------------------
--  DB defaults
-------------------------------------------------------------------------------
local SH_DEFAULTS = {
    iconEnabled     = false,
    iconGCDSwipe    = false,
    iconGCDSwipeEdge = false,
    iconInterruptionFreeze = true,
    iconInterruptedColor = { r = 0.859, g = 0.255, b = 0.255 },
    iconInterruptedUseAccent = false,
    barEnabled      = false,
    growDirection   = "LEFT",
    iconSize        = 36,
    iconZoom        = 0.08,
    iconFadeTime    = 0,
    iconSpacing     = 1,
    iconCount       = 5,
    iconOpacity     = 1,
    iconAnimation   = "none",  -- none, slide, fly, row, rowfly
    iconCenterRow   = false,
    maxBars         = 5,
    hideTopBar      = false,
    barWidth        = 300,
    barLocked       = false,
    barPos          = nil,
    iconPos         = nil,
    barColorUseClass  = false,
    barColorUseAccent = false,
    barColor        = { r = 0.298, g = 0.565, b = 0.494 },  -- #4C907E
    barOpacity      = 1,
    spellHistoryBarTexture = "match",
    textSize        = 11,
    textColorUseAccent = false,
    textColor       = { r = 1, g = 1, b = 1 },
    shBarHeight     = 20,
    bgR = 0, bgG = 0, bgB = 0, bgAlpha = 0.25,
    iconHideInDungeon    = false,
    iconHideInRaid       = false,
    iconHideInDelve      = false,
    iconHideInPvP        = false,
    iconHideOutOfInstance = false,
    barHideInDungeon     = false,
    barHideInRaid        = false,
    barHideInDelve       = false,
    barHideInPvP         = false,
    barHideOutOfInstance = false,
    iconStrata      = "MEDIUM",
    barStrata       = "MEDIUM",
}

-------------------------------------------------------------------------------
--  Shared history buffer (newest at index 1)
-------------------------------------------------------------------------------
local _history = {}
local _pendingCasts = {}

-------------------------------------------------------------------------------
--  Helpers
-------------------------------------------------------------------------------
local floor, format, min, max = math.floor, string.format, math.min, math.max
local GetTime = GetTime

-- Spell info cache: spellID -> { name, iconID } (never changes for a given ID)
local _spellInfoCache = {}

-------------------------------------------------------------------------------
--  Item-use spell cache
--  spellID -> { name, icon, itemID }
--  Trinkets, potions, healthstones etc. fire the exact same
--  UNIT_SPELLCAST_SUCCEEDED event as a normal spell cast, just with the
--  item's on-use spellID. That spellID is not "known" via IsPlayerSpell, so
--  without this cache it gets filtered out as noise. Rebuilt from bags +
--  equipped slots whenever they change, so it stays valid even after a
--  consumable is used up and removed from the bag.
-------------------------------------------------------------------------------
local _itemSpellCache = {}

local function CacheItemSpell(itemID)
    if not itemID then return end
    local spellName, spellID = C_Item.GetItemSpell(itemID)
    if spellID then
        local info = _spellInfoCache[spellID] or (C_Spell and C_Spell.GetSpellInfo(spellID))
        if info then _spellInfoCache[spellID] = info end
        local icon = (info and info.iconID) or C_Item.GetItemIconByID(itemID)
        _itemSpellCache[spellID] = { name = spellName, icon = icon, itemID = itemID }
    end
end

local function ScanItemSpells()
    for bag = 0, 4 do
        local slots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, (slots or 0) do
            CacheItemSpell(C_Container.GetContainerItemID(bag, slot))
        end
    end
    for slot = 1, 19 do
        CacheItemSpell(GetInventoryItemID("player", slot))
    end
end

-- Cached DB accessor; defaults are merged once at init, not per-call
local _shDB
local function DB()
    if _shDB then return _shDB end
    local d = ns.EDM.DB()
    if not d.spellHistory then d.spellHistory = {} end
    local sh = d.spellHistory
    for k, v in pairs(SH_DEFAULTS) do
        if sh[k] == nil then sh[k] = v end
    end
    _shDB = sh
    return sh
end

local function SetFont(fs, size) EllesmereUI.ApplyModuleFont(fs, nil, size, "damageMeters") end

-- Icon size is a coordinate value like the window width and icon spacing, so it
-- keeps its proportion at any UI scale; only snapped onto the pixel grid.
local function SnapSize(val)
    local PP = EUI and EUI.PP
    if PP and PP.Snap then return PP.Snap(val or 0) end
    return val or 0
end

local function GetBarTexturePath()
    local dmCfg = ns.EDM.DB()
    local sh = DB()
    local key = sh.spellHistoryBarTexture
    if not key or key == "match" then
        key = (dmCfg and dmCfg.barTexture) or "none"
    end
    local texTable = _G._EDM_BarTextures
    if texTable then return EUI.ResolveTexturePath(texTable, key, BAR_TEX) end
    return BAR_TEX
end

local function GetAccentRGB()
    if ns.DMAccentRGB then return ns.DMAccentRGB() end
    local EG = EUI.ELLESMERE_GREEN
    if EG then return EG.r, EG.g, EG.b end
    return EUI.DEFAULT_ACCENT_R or 12/255, EUI.DEFAULT_ACCENT_G or 210/255, EUI.DEFAULT_ACCENT_B or 157/255
end

local function OutcomeColor(status)
    if status == "failed" or status == "interrupted" then
        return CLR_STOPPED[1], CLR_STOPPED[2], CLR_STOPPED[3]
    end
    local sh = DB()
    if sh.barColorUseClass then
        local _, classFile = UnitClass("player")
        local cc = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile] and EUI.GetClassColor(classFile)
        if cc then return cc.r, cc.g, cc.b end
    end
    if sh.barColorUseAccent then return GetAccentRGB() end
    local c = sh.barColor
    return c and c.r or 0.298, c and c.g or 0.565, c and c.b or 0.494
end

-- Resolve spell override (base -> active override) for correct name/icon
local function ResolveOverride(sid)
    if C_Spell and C_Spell.GetOverrideSpell then
        local ov = C_Spell.GetOverrideSpell(sid)
        if ov and ov ~= 0 and ov ~= sid then return ov end
    end
    local ov = C_SpellBook.FindSpellOverrideByID(sid)
    if ov and ov ~= 0 and ov ~= sid then return ov end
    return sid
end

local function FormatCastTime(entry)
    if entry.isInstant then return "" end
    local status = entry.status
    -- Active cast: show elapsed time counting up
    if status == "casting" or status == "channeling" then
        local elapsed = GetTime() - entry.startTime
        if elapsed > 0 then return format("%.1f", elapsed) end
        return ""
    end
    -- Completed/failed: show total duration
    if entry.castDuration and entry.castDuration > 0 then return format("%.1fs", entry.castDuration) end
    return ""
end

-- Build right-side text without allocating a temp table each time
local function BuildRightText(entry)
    local castStr = FormatCastTime(entry)
    local outcomeStr = OutcomeText(entry.status)
    -- Outcome (Interrupted/Failed) replaces target; otherwise show target.
    -- Enemy names in M+ are secret values but FontStrings can display them.
    local target = entry.target
    local isSecret = target and issecretvalue and issecretvalue(target)
    local hasTarget = target and (isSecret or target ~= "")
    -- Strip realm suffix for non-secret names (secret values pass through to FontString as-is)
    if hasTarget and not isSecret and not outcomeStr and Ambiguate then
        target = Ambiguate(target, "short")
    end
    local rightPart = outcomeStr or (hasTarget and target) or nil
    local result
    if castStr ~= "" and rightPart then
        result = castStr .. "  " .. rightPart
    elseif castStr ~= "" then
        result = castStr
    elseif rightPart then
        result = rightPart
    else
        result = ""
    end
    return result
end

-------------------------------------------------------------------------------
--  Forward declarations (defined after UI code)
-------------------------------------------------------------------------------
local RefreshBarWindow
local BuildIconStrip
local RefreshGCDSwipe
local FreezeIconSwipe
local ShiftIconSwipes
local StartCastAnim

-------------------------------------------------------------------------------
--  History management
-------------------------------------------------------------------------------
local function RefreshViews()
    local sh = DB()
    if sh.iconEnabled  then BuildIconStrip() end
    if sh.barEnabled   then RefreshBarWindow() end
end

local function PushEntry(entry)
    if ShiftIconSwipes then ShiftIconSwipes() end
    table.insert(_history, 1, entry)
    if #_history > MAX_HISTORY then _history[#_history] = nil end
    RefreshViews()
end

local _pendingTargets = {}  -- castGUID -> target name (from UNIT_SPELLCAST_SENT)
local _activeChannelSpell = nil  -- spellID of currently channeling spell (suppress tick SUCCEEDEDs)
local _activeChannelKey = nil  -- pending key even when CHANNEL_START has no castGUID
local _channelSerial = 0
local _knownOverrides = {}  -- spellID -> true for override spells that pass IsSpellInSpellBook

-- A spellID can have several consecutive channel casts. Identify each cast
-- by its GUID or native cast bar ID, not by its spellID. The start timestamp
-- is a fallback for clients that do not provide either identifier.
local function SameChannelCast(entry, castGUID, castBarID, startMS)
    if castGUID and entry.castGUID then
        return castGUID == entry.castGUID
    end
    if castBarID and entry.castBarID then
        return castBarID == entry.castBarID
    end
    if startMS and entry.channelStartMS
       and (not issecretvalue or (not issecretvalue(startMS) and not issecretvalue(entry.channelStartMS))) then
        return startMS == entry.channelStartMS
    end
    return false
end

-- Capture the native duration object while the cast is active.  It can safely
-- carry Midnight secret timing values straight into a Cooldown widget.
local function ReadSwipeDuration(isChannel, isEmpowered)
    if isEmpowered and UnitEmpoweredChannelDuration then
        return UnitEmpoweredChannelDuration("player")
    end
    if isChannel and UnitChannelDuration then
        return UnitChannelDuration("player")
    end
    if not isChannel and UnitCastingDuration then
        return UnitCastingDuration("player")
    end
end

-- Healthstones and potions cast spells outside the spellbook, so the known-spell
-- filter lets exactly their cast ids through: the ids the shared consumables
-- catalogue lists (EllesmereUI.CONSUMABLES) plus each of its items' use spell.
-- Each id maps to the item whose icon its entry shows (a use spell's own icon
-- is often a generic one). An item the client has not cached yet adds its
-- spell once its data arrives, through a listener held only while one is
-- pending. Built when tracking first turns on.
local _consumableSpells = {}
local BuildConsumableSpells
do
    local built, pending, loader = false, {}, nil
    local function AddUseSpell(itemID)
        local _, sid = C_Item.GetItemSpell(itemID)
        if sid and not _consumableSpells[sid] then _consumableSpells[sid] = itemID end
    end
    local function AddItem(itemID)
        if C_Item.IsItemDataCachedByID(itemID) then AddUseSpell(itemID) else pending[itemID] = true end
    end
    BuildConsumableSpells = function()
        if built then return end
        built = true
        -- WoW Forever offers only the Healthstone family, with that client's stones.
        local fv = EUI.IS_FOREVER == true
        for key, fam in pairs(EUI.CONSUMABLES) do
            if not fv or key == "healthstone" then
                local ids = fam.spellIDs
                if ids then for i = 1, #ids do _consumableSpells[ids[i]] = fam.itemID end end
                AddItem(fam.itemID)
                local alts = fv and EUI.FOREVER_HEALTHSTONES or fam.altItemIDs
                if alts then for i = 1, #alts do AddItem(alts[i]) end end
            end
        end
        if not next(pending) then return end
        loader = CreateFrame("Frame")
        loader:SetScript("OnEvent", function(self, _, itemID, success)
            if not pending[itemID] then return end
            pending[itemID] = nil
            if success then AddUseSpell(itemID) end
            if not next(pending) then self:UnregisterAllEvents() end
        end)
        loader:RegisterEvent("ITEM_DATA_LOAD_RESULT")
        for itemID in pairs(pending) do C_Item.RequestLoadItemDataByID(itemID) end
    end
end

-- An entry's icon: a consumable's item icon, else the spell's.
local function EntryIcon(spellID, info)
    local itemID = spellID and _consumableSpells[spellID]
    return itemID and C_Item.GetItemIconByID(itemID) or (info and info.iconID)
end

-- The castGUID of the consumable use the player last sent (UNIT_SPELLCAST_SENT).
-- One use can report a second cast, an effect it triggers, which is never
-- sent: a consumable cast not sent right after a consumable entry is that
-- same use, so it adds no entry.
local _sentConsumable = nil

local function FinishPending(castGUID, status)
    _pendingTargets[castGUID] = nil
    local entry = _pendingCasts[castGUID]
    if not entry then return end
    -- Don't downgrade a success (server accepted) to failed/interrupted (client race)
    if entry.status == "success" then _pendingCasts[castGUID] = nil; return end
    -- Pause the existing native swipe before changing the entry status.
    -- The cast's start/end times may be protected, but Cooldown:SetPaused
    -- can preserve the exact visual progress without reading those values.
    local shouldFreeze = status == "interrupted" or status == "failed"
        or (entry.isChannel and not entry.isEmpowered)
    if shouldFreeze and DB().iconInterruptionFreeze ~= false and FreezeIconSwipe then
        entry.swipeNativeFrozen = FreezeIconSwipe(entry)
    end
    -- The bar's numerical fallback is independent of the icon setting.
    local now = GetTime()
    if status == "interrupted" or status == "failed" then
        local startTime, endTime = entry.startTime, entry.endTime
        if type(startTime) == "number" and type(endTime) == "number"
           and (not issecretvalue or (not issecretvalue(startTime) and not issecretvalue(endTime))) then
            local dur = endTime - startTime
            if dur > 0 then
                local fraction = max(0, min(1, (now - startTime) / dur))
                entry.fillProgress = entry.isChannel and (1 - fraction) or fraction
                if DB().iconInterruptionFreeze ~= false then
                    entry.swipeFreezeFraction = fraction
                end
            end
        end
    end
    entry.status = status
    entry.finishedAt = now
    entry.endTime = now
    if entry.startTime then entry.castDuration = entry.endTime - entry.startTime end
    _pendingCasts[castGUID] = nil
    RefreshViews()
end

-------------------------------------------------------------------------------
--  Event-driven spell tracking
--  Events are only registered when at least one feature is enabled.
-------------------------------------------------------------------------------
local _eventsActive = false
local eventFrame = CreateFrame("Frame")

local function OnSpellEvent(_, event, unit, ...)
    -- Cooldown values may be secret in Midnight. Pass the duration object
    -- directly to the widget; never inspect startTime or duration in Lua.
    if event == "SPELL_UPDATE_COOLDOWN" then
        if RefreshGCDSwipe then RefreshGCDSwipe() end
        return
    end
    if event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
        ScanItemSpells()
        return
    end
    if unit ~= "player" then return end

    -- UNIT_SPELLCAST_SENT has unique args: unit, target, castGUID, spellID
    if event == "UNIT_SPELLCAST_SENT" then
        local target, castGUID2, sentSpellID = ...
        if castGUID2 and target then
            _pendingTargets[castGUID2] = target
        end
        if castGUID2 and sentSpellID and _consumableSpells[sentSpellID] then
            _sentConsumable = castGUID2
        end
        return
    end

    local castGUID, spellID = ...

    if event == "UNIT_SPELLCAST_START" then
        local name, _, _, startMS, endMS, _, castID = UnitCastingInfo("player")
        if not name or not spellID then return end
        -- On WoW Forever a cast out of a form can fire a START with no castGUID:
        -- the running cast's ID stands in, and a cast already pending adds no entry.
        castGUID = castGUID or castID
        if castGUID and _pendingCasts[castGUID] then return end
        spellID = ResolveOverride(spellID)
        local info = _spellInfoCache[spellID]
        if not info then info = C_Spell and C_Spell.GetSpellInfo(spellID); if info then _spellInfoCache[spellID] = info end end
        local entry = {
            spellID      = spellID,
            spellName    = name,
            icon         = EntryIcon(spellID, info),
            target       = castGUID and _pendingTargets[castGUID],
            startTime    = (startMS or 0) / 1000,
            endTime      = (endMS or 0) / 1000,
            castDuration = ((endMS or 0) - (startMS or 0)) / 1000,
            status       = "casting",
            castGUID     = castGUID,
            isInstant    = false,
            isChannel    = false,
            swipeDuration = ReadSwipeDuration(false, false),
            consumable   = _consumableSpells[spellID] and true or nil,
            timestamp    = GetTime(),
        }
        if castGUID then _pendingCasts[castGUID] = entry end
        PushEntry(entry)
        StartCastAnim()

    elseif event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_EMPOWER_START" then
        -- CHANNEL_START and EMPOWER_START can describe the same cast. A new
        -- channel of the same spell, however, must create its own entry.
        if castGUID and _pendingCasts[castGUID] then return end
        local eventCastBarID = select(3, ...)
        local name, _, _, startMS, endMS, _, _, chanSpellID, isEmpowered, _, infoCastBarID = UnitChannelInfo("player")
        local sid = ResolveOverride(chanSpellID or spellID)
        if not name then return end
        local castBarID = eventCastBarID or infoCastBarID
        local activeEntry = _activeChannelKey and _pendingCasts[_activeChannelKey]
        if activeEntry then
            if SameChannelCast(activeEntry, castGUID, castBarID, startMS) then return end
            FinishPending(_activeChannelKey, "failed")
        end
        local info = sid and _spellInfoCache[sid]
        if not info and sid then info = C_Spell and C_Spell.GetSpellInfo(sid); if info then _spellInfoCache[sid] = info end end
        local entry = {
            spellID      = sid,
            spellName    = name,
            icon         = EntryIcon(sid, info),
            target       = castGUID and _pendingTargets[castGUID],
            startTime    = (startMS or 0) / 1000,
            endTime      = (endMS or 0) / 1000,
            castDuration = ((endMS or 0) - (startMS or 0)) / 1000,
            status       = "channeling",
            isInstant    = false,
            isChannel    = true,
            castGUID     = castGUID,
            castBarID    = castBarID,
            channelStartMS = startMS,
            isEmpowered  = isEmpowered == true or event == "UNIT_SPELLCAST_EMPOWER_START",
            swipeDuration = ReadSwipeDuration(true, isEmpowered == true or event == "UNIT_SPELLCAST_EMPOWER_START"),
            consumable   = sid and _consumableSpells[sid] and true or nil,
            timestamp    = GetTime(),
        }
        _activeChannelSpell = sid
        if not castGUID then
            _channelSerial = _channelSerial + 1
        end
        _activeChannelKey = castGUID or ("channel-" .. _channelSerial)
        _pendingCasts[_activeChannelKey] = entry
        PushEntry(entry)
        StartCastAnim()

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- Channels can report SUCCEEDED for individual ticks, including
        -- shortly after CHANNEL_STOP. A late tick must not fill a cancelled
        -- channel or insert a duplicate instant cast into history.
        local resolvedID = ResolveOverride(spellID)
        if _activeChannelSpell and resolvedID == _activeChannelSpell then return end
        for hi = 1, min(#_history, 5) do
            local he = _history[hi]
            if he.isChannel and he.spellID == resolvedID and he.finishedAt
               and GetTime() - he.finishedAt < 0.75 then
                return
            end
        end
        if castGUID and _pendingCasts[castGUID] then
            FinishPending(castGUID, "success")
        else
            -- The cast is over, so its target goes, one frame later: a channel's
            -- SUCCEEDED can fire before its CHANNEL_START, which still reads it.
            if castGUID and _pendingTargets[castGUID] then
                C_Timer.After(0, function() _pendingTargets[castGUID] = nil end)
            end
            -- Skip channeled spell ticks (SUCCEEDED fires per tick during a channel)
            if _activeChannelSpell and spellID == _activeChannelSpell then return end
            for hi = 1, min(#_history, 3) do
                local he = _history[hi]
                if he.isEmpowered and he.spellID == spellID
                   and he.status == "success" and GetTime() - he.timestamp < 5 then
                    return
                end
            end
            -- Skip internal/system spells (LOGINEFFECT, DNT, etc.)
            -- IsSpellKnown catches most, but override/transform spells (e.g.
            -- Lightsmith armaments) fail it. Fall back to IsSpellInSpellBook
            -- and cache the result (that API is flaky on repeated calls).
            local consumable = _consumableSpells[spellID] and true or nil
            if not C_SpellBook.IsSpellKnown(spellID) and not _itemSpellCache[spellID] then
                if not _knownOverrides[spellID] then
                    if C_SpellBook.IsSpellInSpellBook(spellID, Enum.SpellBookSpellBank.Player, true) then
                        _knownOverrides[spellID] = true
                    elseif not consumable then
                        return
                    end
                end
            end
            if consumable then
                if castGUID and castGUID == _sentConsumable then
                    _sentConsumable = nil
                elseif _history[1] and _history[1].consumable then
                    return
                end
            end
            spellID = ResolveOverride(spellID)
            -- Latency race: INTERRUPTED/FAILED can fire before SUCCEEDED at
            -- the end of a cast.  The pending entry is already consumed and
            -- sitting in _history with a wrong status.  Scan recent history
            -- and fix it instead of creating a duplicate.
            local dominated = false
            -- Check pending casts first (different/nil castGUID race)
            for gid, pe in pairs(_pendingCasts) do
                if pe.spellID == spellID then
                    FinishPending(gid, "success")
                    dominated = true
                    break
                end
            end
            -- Check recent history (INTERRUPTED already consumed the entry)
            if not dominated then
                for hi = 1, min(#_history, 5) do
                    local he = _history[hi]
                    if not he.isChannel and he.spellID == spellID and he.castGUID == castGUID
                       and (he.status == "interrupted" or he.status == "failed") then
                        he.status = "success"
                        he.fillProgress = nil
                        he.swipeFreezeFraction = nil
                        he.swipeNativeFrozen = nil
                        dominated = true
                        RefreshViews()
                        break
                    end
                end
            end
            if not dominated then
                local itemInfo = _itemSpellCache[spellID]
                local info = spellID and _spellInfoCache[spellID]
                if not info and spellID then info = C_Spell and C_Spell.GetSpellInfo(spellID); if info then _spellInfoCache[spellID] = info end end
                local name = (info and info.name) or (itemInfo and itemInfo.name)
                local icon = (info and info.iconID) or (itemInfo and itemInfo.icon)
                if not name then return end
                PushEntry({
                    spellID      = spellID,
                    spellName    = name,
                    icon         = EntryIcon(spellID, info) or icon,
                    target       = castGUID and _pendingTargets[castGUID],
                    startTime    = GetTime(),
                    endTime      = GetTime(),
                    castDuration = 0,
                    status       = "success",
                    isInstant    = true,
                    isChannel    = false,
                    isItem       = itemInfo ~= nil,
                    consumable   = consumable,
                    timestamp    = GetTime(),
                })
            end
        end

    elseif event == "UNIT_SPELLCAST_DELAYED"
        or event == "UNIT_SPELLCAST_CHANNEL_UPDATE"
        or event == "UNIT_SPELLCAST_EMPOWER_UPDATE" then
        local entry = (castGUID and _pendingCasts[castGUID])
            or (_activeChannelKey and _pendingCasts[_activeChannelKey]
                and _pendingCasts[_activeChannelKey].isChannel and _pendingCasts[_activeChannelKey])
        if entry then
            local isChannel = entry.isChannel
            local newDuration = ReadSwipeDuration(isChannel, entry.isEmpowered)
            if newDuration then entry.swipeDuration = newDuration end
            -- Only the icon swipe needs a refresh: rebuilding a history row
            -- here would re-trigger icon animations during pushback.
            if RefreshGCDSwipe then RefreshGCDSwipe() end
        end

    elseif event == "UNIT_SPELLCAST_EMPOWER_STOP" then
        local key = (castGUID and _pendingCasts[castGUID] and castGUID) or _activeChannelKey
        local entry = key and _pendingCasts[key]
        if entry and entry.isEmpowered then
            local complete = select(3, ...)
            local canRead = not issecretvalue or not issecretvalue(complete)
            FinishPending(key, canRead and complete and "success" or "failed")
        end
        _activeChannelSpell, _activeChannelKey = nil, nil

    elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_FAILED_QUIET" then
        local key = castGUID or _activeChannelKey
        if key then FinishPending(key, "failed") end

    elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
        local key = castGUID or _activeChannelKey
        if key then FinishPending(key, "interrupted") end

    elseif event == "UNIT_SPELLCAST_STOP" then
        if not castGUID then return end
        local entry = _pendingCasts[castGUID]
        if entry and entry.status == "casting" then
            local gid = castGUID
            C_Timer.After(0, function()
                if _pendingCasts[gid] and _pendingCasts[gid].status == "casting" then
                    FinishPending(gid, "failed")
                end
            end)
        end

    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        local stopCastBarID = select(4, ...)
        local key = (castGUID and _pendingCasts[castGUID] and castGUID) or _activeChannelKey
        local entry = key and _pendingCasts[key]
        -- A delayed STOP for the previous channel must not end its successor.
        if entry and (castGUID or stopCastBarID)
           and not SameChannelCast(entry, castGUID, stopCastBarID) then return end
        if entry and entry.isChannel and not entry.isEmpowered then
            -- A prematurely stopped channel is a cancellation, not a
            -- completed cast. Empowered releases are handled by EMPOWER_STOP.
            local endedEarly = false
            local endTime = entry.endTime
            if not entry.isEmpowered and type(endTime) == "number"
               and (not issecretvalue or not issecretvalue(endTime)) then
                endedEarly = GetTime() + 0.10 < endTime
            end
            FinishPending(key, endedEarly and "failed" or "success")
        end
        if key == _activeChannelKey then
            _activeChannelSpell, _activeChannelKey = nil, nil
        end
    end
end

local function RegisterEvents()
    if _eventsActive then return end
    BuildConsumableSpells()
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")  -- player only (was global, fired for all units)
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_FAILED_QUIET", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_STOP", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_UPDATE", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_DELAYED", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_EMPOWER_START", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_EMPOWER_UPDATE", "player")
    eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_EMPOWER_STOP", "player")
    eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
    eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    if DB().iconEnabled and DB().iconGCDSwipe then
        eventFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    end
    eventFrame:SetScript("OnEvent", OnSpellEvent)
    _eventsActive = true
    ScanItemSpells()
end

local function UnregisterEvents()
    if not _eventsActive then return end
    eventFrame:UnregisterAllEvents()
    eventFrame:SetScript("OnEvent", nil)
    _eventsActive = false
end

-------------------------------------------------------------------------------
--  Instance visibility check
-------------------------------------------------------------------------------
local function ShouldHide(hideInDungeon, hideInRaid, hideInDelve, hideInPvP, hideOutOfInstance)
    -- Always visible while configuring or positioning the element.
    if ns._optionsOpen or EUI._unlockActive then return false end
    -- Show/hide all windows hotkey. Both displays rebuild themselves on every cast, so
    -- the check belongs here rather than in a one-off hide from ns.ApplyDMToggleState.
    if ns._toggleHidden and ns.EDM.DB().toggleIncludeSpellHistory then return true end
    local _, iType = IsInInstance()
    if hideInDungeon and iType == "party" then return true end
    if hideInRaid and iType == "raid" then return true end
    if hideInDelve and EUI.IsInDelve() then return true end
    if hideInPvP and (iType == "pvp" or iType == "arena") then return true end
    if hideOutOfInstance and (iType == "none" or iType == nil) then return true end
    return false
end

-------------------------------------------------------------------------------
--  ICON STRIP  (standalone movable frame)
-------------------------------------------------------------------------------
local _iconContainer
local _iconStrip
local _iconPool = {}
local _lastAnimatedEntry
local _outgoingIcon
local _lastIconCount = 0      -- tracks visible count for minimal loop
local _iconLayoutKey = ""     -- tracks settings that affect icon layout (skip repositioning if unchanged)

local ANIM_DUR = 0.5
local ANIM_SLIDE_PX = 6

-- The saved iconPos is the TOPLEFT of the newest icon in a full row, matching
-- every existing profile.  The container spans the full row (the live row while
-- linked to another element); a shorter row keeps the newest icon on that spot,
-- or is centered with Center Row on.
local function IconStripGeometry(count)
    local sh = DB()
    local iconSz = SnapSize(sh.iconSize or 24)
    local gap = sh.iconSpacing or 1
    local dir = sh.growDirection or "LEFT"
    count = max(1, count or sh.iconCount or 5)
    local span = count * iconSz + (count - 1) * gap
    local horizontal = dir == "LEFT" or dir == "RIGHT"
    local width = horizontal and span or iconSz
    local height = horizontal and iconSz or span
    local leftOffset = dir == "LEFT" and (span - iconSz) or 0
    local upOffset = dir == "UP" and (span - iconSz) or 0
    return iconSz, gap, dir, width, height, leftOffset, upOffset
end

local function PositionIconContainer(count)
    if not _iconContainer or not _iconStrip then return end
    local iconSz, _, _, width, height, leftOffset, upOffset = IconStripGeometry(count)

    _iconContainer:SetSize(width, height)
    _iconStrip:ClearAllPoints()
    _iconStrip:SetAllPoints(_iconContainer)

    -- The shared anchor system owns placement while its link places this element.
    if EUI.UnlockAnchorPlaces("EDM_IconHistory", _iconContainer) then return end

    local pos = DB().iconPos
    local firstLeft, firstTop
    if pos and pos.x and pos.y then
        firstLeft, firstTop = pos.x, pos.y
    else
        firstLeft = UIParent:GetWidth() * 0.5 - iconSz * 0.5
        firstTop = UIParent:GetHeight() * 0.5 + iconSz * 0.5
    end
    _iconContainer:ClearAllPoints()
    _iconContainer:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT",
        firstLeft - leftOffset, firstTop + upOffset)
end

local function SaveIconPositionFromFrame(count)
    if not _iconContainer then return end
    local left, top = _iconContainer:GetLeft(), _iconContainer:GetTop()
    if not left or not top then return end
    local _, _, _, _, _, leftOffset, upOffset = IconStripGeometry(count)
    DB().iconPos = { x = left + leftOffset, y = top - upOffset }
end

local function StartIconDrag(btn)
    local anchored = EUI.IsUnlockAnchored and EUI.IsUnlockAnchored("EDM_IconHistory")
    if btn == "LeftButton" and IsShiftKeyDown() and _iconContainer and not anchored then
        _iconContainer._dragging = true
        _iconContainer:StartMoving()
    end
end

local function StopIconDrag()
    if not _iconContainer then return end
    _iconContainer._dragging = nil
    _iconContainer:StopMovingOrSizing()
    SaveIconPositionFromFrame(_iconContainer._layoutCount)
    -- Shift may have been released during drag; disable mouse now.
    if not IsShiftKeyDown() then
        _iconStrip:EnableMouse(false)
        for _, ic in ipairs(_iconPool) do ic.frame:EnableMouse(false) end
    end
end

-------------------------------------------------------------------------------
--  Fade-out clock (iconFadeTime > 0): each icon expires individually once
--  its cast is older than the configured time, fading to zero over FADE_DUR.
--  Event-driven -- nothing runs while no icon is inside its fade window:
--    * out of combat, ONE one-shot timer is armed for the moment the next
--      icon begins fading; while an icon is actively fading, a throttled
--      OnUpdate driver (hidden when idle) repaints the strip;
--    * in combat everything is parked, so the history stays readable
--      through a fight. PLAYER_REGEN_ENABLED credits each entry the time
--      it spent in combat (per-entry base: icons cast mid-fight are
--      credited only their own in-combat lifetime) and restarts the clock.
-------------------------------------------------------------------------------
local FADE_DUR = 1.5
local _fadeTimer    -- one-shot C_Timer.NewTimer for the next fade start
local _fadeDriver   -- throttled OnUpdate frame, shown only while fading
local _fadeEvents   -- REGEN watcher, created on first use
local _combatStart

local function FadeBase(e)
    return e._fadeBase or e.timestamp or 0
end

local function StopFadeClock()
    if _fadeTimer then _fadeTimer:Cancel(); _fadeTimer = nil end
    if _fadeDriver then _fadeDriver:Hide() end
end

-- Arms exactly one of: the fast driver (an icon is mid-fade) or a one-shot timer for
-- the next fade start. Out-of-combat only; entries are newest first, so effective ages
-- grow with the index and the scan can stop at the first fully-faded entry.
local function ScheduleFade(fadeTime, maxIcons)
    StopFadeClock()
    local n = min(#_history, maxIcons)
    if n == 0 then return end
    local now = GetTime()
    local fading = false
    local nextIn
    for i = 1, n do
        local age = now - FadeBase(_history[i])
        if age < fadeTime then
            local d = fadeTime - age
            if not nextIn or d < nextIn then nextIn = d end
        elseif age < fadeTime + FADE_DUR then
            fading = true
            break
        else
            break
        end
    end
    if fading then
        if not _fadeDriver then
            _fadeDriver = CreateFrame("Frame")
            _fadeDriver:Hide()
            local acc = 0
            _fadeDriver:SetScript("OnUpdate", function(_, dt)
                acc = acc + dt
                if acc < 0.05 then return end
                acc = 0
                BuildIconStrip()
            end)
        end
        _fadeDriver:Show()
    elseif nextIn then
        _fadeTimer = C_Timer.NewTimer(nextIn + 0.02, BuildIconStrip)
    end
end

local function EnsureFadeEvents()
    if _fadeEvents then return end
    _fadeEvents = CreateFrame("Frame")
    if InCombatLockdown() then _combatStart = GetTime() end
    _fadeEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
    _fadeEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
    _fadeEvents:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            _combatStart = GetTime()
            StopFadeClock()
        else
            local cs = _combatStart
            _combatStart = nil
            if (DB().iconFadeTime or 0) <= 0 then return end
            local now = GetTime()
            cs = cs or now
            for i = 1, #_history do
                local e = _history[i]
                local base = FadeBase(e)
                e._fadeBase = base + (now - max(cs, base))
            end
            BuildIconStrip()
        end
    end)
end

-- The strip origin is the saved newest-icon position. Centering fills
-- the unused space on both sides within the configured footprint.
local function IconOffset(slot, count, footprint, dir, step)
    local offset = (slot - 1 + (footprint - count) * 0.5) * step
    if dir == "LEFT" then return -offset, 0 end
    if dir == "RIGHT" then return offset, 0 end
    if dir == "DOWN" then return 0, -offset end
    return 0, offset
end

local function MoveIcon(ic, x, y, scale)
    ic.x, ic.y = x, y
    ic.frame:SetScale(scale)
    ic.frame:SetPoint("CENTER", _iconStrip, "CENTER", x / scale, y / scale)
end

local function SnapIcon(ic, x, y)
    ic.frame:SetScript("OnUpdate", nil)
    ic.tx, ic.ty, ic.blend = x, y, 1
    MoveIcon(ic, x, y, 1)
    ic.frame:SetAlpha(ic.opacity)
end

-- Share the update callback across icons. Each tween keeps its own state.
local function StepIconAnimation(frame, dt)
    local ic = frame.ic
    ic.elapsed = ic.elapsed + dt
    local remaining = 1 - min(ic.elapsed / ANIM_DUR, 1)
    local ease = 1 - remaining * remaining * remaining
    MoveIcon(ic, ic.startX + (ic.tx - ic.startX) * ease,
        ic.startY + (ic.ty - ic.startY) * ease,
        ic.startScale + (ic.endScale - ic.startScale) * ease)
    ic.blend = ic.startBlend + (ic.endBlend - ic.startBlend) * ease
    frame:SetAlpha(ic.opacity * ic.blend)
    if remaining == 0 then
        frame:SetScript("OnUpdate", nil)
        if ic.endBlend == 0 then frame:Hide() end
    end
end

local function AnimateIcon(ic, x, y, tx, ty, scale, endScale, blend, endBlend)
    local frame = ic.frame
    ic.tx, ic.ty, ic.blend = tx, ty, blend
    ic.startX, ic.startY = x, y
    ic.startScale, ic.endScale = scale, endScale
    ic.startBlend, ic.endBlend = blend, endBlend
    ic.elapsed = 0
    frame:SetAlpha(ic.opacity * blend)
    MoveIcon(ic, x, y, scale)
    frame:SetScript("OnUpdate", StepIconAnimation)
end

local function MakeIcon(parent)
    local ic = {}
    ic.frame = CreateFrame("Frame", nil, parent)
    ic.frame.ic = ic
    ic.frame:EnableMouse(false)
    -- Shift+drag on any icon moves the entire strip
    ic.frame:SetScript("OnMouseDown", function(_, btn)
        StartIconDrag(btn)
    end)
    ic.frame:SetScript("OnMouseUp", StopIconDrag)
    local bg = ic.frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.4)
    ic.bg = bg
    ic.tex = ic.frame:CreateTexture(nil, "ARTWORK")
    ic.tex:SetAllPoints()
    local z = DB().iconZoom or 0.08
    ic.tex:SetTexCoord(z, 1 - z, z, 1 - z)
    ic.frame:Hide()
    return ic
end

-- Every visible cast/channel entry owns its own native Cooldown overlay.
-- Instant spells continue to display the normal GCD on the newest icon.
-- Stopped casts pause their existing native Cooldown before the event refresh;
-- this also works when Midnight protects the cast's timing values.
local function EnsureIconSwipe(ic)
    if ic.gcd then return ic.gcd end
    local gcd = CreateFrame("Cooldown", nil, ic.frame, "CooldownFrameTemplate")
    gcd:SetAllPoints(ic.frame)
    gcd:SetFrameLevel(ic.frame:GetFrameLevel() + 1)
    gcd:SetDrawBling(false)
    gcd:SetHideCountdownNumbers(true)
    gcd:SetSwipeColor(0, 0, 0, 0.65)
    gcd:Hide()
    ic.gcd = gcd
    return gcd
end

-- Preserve the swipe's exact rendered progress without accessing protected
-- timing values. The live Cooldown frame keeps its own paused clock.
FreezeIconSwipe = function(entry)
    for _, ic in ipairs(_iconPool) do
        if ic._swipeEntry == entry and ic._swipeMode == "cast" and ic.gcd then
            ic.gcd:SetPaused(true)
            return true
        end
    end
    return false
end

-- The history is newest-first. Move Cooldown widgets with their entries so
-- a frozen swipe stays at the same point when subsequent spells are added.
ShiftIconSwipes = function()
    local count = #_iconPool
    if count == 0 then return end
    local last = _iconPool[count]
    local spare = last.gcd
    for i = count, 2, -1 do
        local ic, previous = _iconPool[i], _iconPool[i - 1]
        ic.gcd, ic._swipeMode, ic._swipeEntry, ic._swipeDuration =
            previous.gcd, previous._swipeMode, previous._swipeEntry, previous._swipeDuration
        if ic.gcd then
            ic.gcd:SetParent(ic.frame)
            ic.gcd:ClearAllPoints()
            ic.gcd:SetAllPoints(ic.frame)
        end
    end
    local first = _iconPool[1]
    first.gcd, first._swipeMode, first._swipeEntry, first._swipeDuration =
        spare, nil, nil, nil
    if first.gcd then
        first.gcd:SetParent(first.frame)
        first.gcd:ClearAllPoints()
        first.gcd:SetAllPoints(first.frame)
        first.gcd:Hide()
    end
end

RefreshGCDSwipe = function()
    local sh = DB()
    if not (sh.iconEnabled and sh.iconGCDSwipe) then
        for _, ic in ipairs(_iconPool) do
            if ic.gcd then ic.gcd:Hide() end
            ic._swipeEntry, ic._swipeMode, ic._swipeDuration = nil, nil, nil
        end
        return
    end
    local shown = min(#_history, sh.iconCount or 5, ICON_POOL_SIZE)
    for i, ic in ipairs(_iconPool) do
        local entry = i <= shown and _history[i] or nil
        if entry and ic.frame:IsShown() then
            local state = entry.status
            local active = state == "casting" or state == "channeling"
            local frozen = sh.iconInterruptionFreeze ~= false
                           and (entry.swipeNativeFrozen or
                               ((state == "failed" or state == "interrupted")
                                and entry.swipeFreezeFraction ~= nil))
            local duration = active and entry.swipeDuration or nil
            local mode
            if active and duration then
                mode = "cast"
            elseif frozen then
                mode = "frozen"
            elseif i == 1 and C_Spell and C_Spell.GetSpellCooldownDuration then
                mode = "gcd"
            end
            if mode then
                local gcd = EnsureIconSwipe(ic)
                gcd:SetDrawEdge(sh.iconGCDSwipeEdge == true)
                gcd:SetEdgeColor(1, 1, 1, 0.95)
                if mode == "cast" then
                    if ic._swipeEntry ~= entry or ic._swipeMode ~= mode
                       or ic._swipeDuration ~= duration then
                        gcd:SetPaused(false)
                        gcd:SetCooldownFromDurationObject(duration)
                    end
                    gcd:SetAlpha(1)
                    gcd:Show()
                elseif mode == "frozen" then
                    if entry.swipeNativeFrozen and ic._swipeEntry == entry then
                        -- Retain the live Cooldown's exact paused position.
                        gcd:SetPaused(true)
                        gcd:SetAlpha(1)
                        gcd:Show()
                    elseif type(entry.swipeFreezeFraction) == "number" then
                        -- Rebuild only with a valid numerical snapshot.
                        local canShow = C_DurationUtil and C_DurationUtil.CreateDuration
                        if ic._swipeEntry ~= entry or ic._swipeMode ~= mode then
                            local f = max(0.001, min(0.999, entry.swipeFreezeFraction))
                            local now = GetTime()
                            local snapshot = C_DurationUtil and C_DurationUtil.CreateDuration
                                and C_DurationUtil.CreateDuration()
                            if snapshot then
                                snapshot:SetTimeSpan(now - f * 10, now + (1 - f) * 10)
                                gcd:SetPaused(false)
                                gcd:SetCooldownFromDurationObject(snapshot)
                                gcd:SetPaused(true)
                            end
                            canShow = snapshot ~= nil
                        end
                        gcd:SetAlpha(1)
                        if canShow then gcd:Show() else gcd:Hide() end
                    else
                        -- The native snapshot was lost and has no safe fallback.
                        gcd:Hide()
                    end
                else
                    local gcdDuration = C_Spell.GetSpellCooldownDuration(61304)
                    if gcdDuration then
                        gcd:SetPaused(false)
                        gcd:SetCooldownFromDurationObject(gcdDuration)
                        gcd:Show()
                        -- IsZero may be secret: let Blizzard resolve the alpha.
                        gcd:SetAlphaFromBoolean(gcdDuration:IsZero(), 0, 1)
                    else
                        gcd:Hide()
                    end
                end
            elseif ic.gcd then
                ic.gcd:Hide()
            end
            ic._swipeEntry = entry
            ic._swipeMode = mode
            ic._swipeDuration = duration
        else
            if ic.gcd then ic.gcd:Hide() end
            ic._swipeEntry, ic._swipeMode, ic._swipeDuration = nil, nil, nil
        end
    end
end

-- Preview icons: random spells from the player's action bars
local _previewIcons
local function GetPreviewIcons()
    if _previewIcons then return _previewIcons end
    _previewIcons = {}
    -- Pull from action bars first (most recognizable spells)
    for slot = 1, 120 do
        local actionType, id = GetActionInfo(slot)
        if actionType == "spell" and id and id > 0 then
            local tex = C_ActionBar.GetActionTexture(slot)
            if tex then
                -- Deduplicate
                local dup = false
                for _, t in ipairs(_previewIcons) do
                    if t == tex then dup = true; break end
                end
                if not dup then
                    _previewIcons[#_previewIcons + 1] = tex
                    if #_previewIcons >= 10 then break end
                end
            end
        end
    end
    -- Fallback if action bars returned nothing
    if #_previewIcons == 0 then
        _previewIcons = { 134400, 134400, 134400 }
    end
    return _previewIcons
end

BuildIconStrip = function()
    local sh = DB()
    if not sh.iconEnabled or ShouldHide(sh.iconHideInDungeon, sh.iconHideInRaid, sh.iconHideInDelve, sh.iconHideInPvP, sh.iconHideOutOfInstance) then
        if _iconContainer then _iconContainer:Hide() end
        StopFadeClock()
        return
    end

    if not _iconContainer then
        _iconContainer = CreateFrame("Frame", "EllesmereUIDMIconHistoryFrame", UIParent)
        _iconContainer:SetFrameStrata("MEDIUM")
        _iconContainer:SetFrameLevel(10)
        _iconContainer:SetClampedToScreen(true)
        _iconContainer:SetMovable(true)
        _iconContainer:EnableMouse(false)

        _iconStrip = CreateFrame("Frame", "EllesmereUIDMIconStrip", _iconContainer)
        _iconStrip:SetFrameStrata("MEDIUM")
        _iconStrip:SetFrameLevel(10)
        _iconStrip:EnableMouse(false)
        _iconStrip:SetScript("OnMouseDown", function(_, btn) StartIconDrag(btn) end)
        _iconStrip:SetScript("OnMouseUp", StopIconDrag)
        -- Click-through unless shift is held (strip + all icon children).
        -- The Shift watch is registered only while the strip is visible; each
        -- show re-reads Shift so a press or release made while hidden is not missed.
        local modFrame = CreateFrame("Frame")
        local function SetShiftMouse(on)
            -- Don't disable mouse mid-drag; let OnMouseUp end it naturally
            if not on and _iconContainer._dragging then return end
            _iconStrip:EnableMouse(on)
            for _, ic in ipairs(_iconPool) do
                ic.frame:EnableMouse(on)
            end
        end
        modFrame:SetScript("OnEvent", function(_, _, key, down)
            if key == "LSHIFT" or key == "RSHIFT" then SetShiftMouse(down == 1) end
        end)
        _iconContainer:SetScript("OnShow", function()
            modFrame:RegisterEvent("MODIFIER_STATE_CHANGED")
            SetShiftMouse(IsShiftKeyDown() and true or false)
        end)
        _iconContainer:SetScript("OnHide", function()
            modFrame:UnregisterEvent("MODIFIER_STATE_CHANGED")
        end)
        -- Starts hidden so the first Show below runs the OnShow registration.
        _iconContainer:Hide()
        -- Per-icon backgrounds (created in MakeIcon) travel with each icon
        -- during animation. No strip-level background needed.
    end

    -- Strata: applied every refresh (not just on creation) so the options
    -- panel updates it live without a reload.
    local iconStrata = sh.iconStrata or "MEDIUM"
    if _iconStrip._cachedStrata ~= iconStrata then
        _iconStrip._cachedStrata = iconStrata
        _iconStrip:SetFrameStrata(iconStrata)
    end

    local iconSz = SnapSize(sh.iconSize or 24)
    local gap = sh.iconSpacing or 1
    local dir = sh.growDirection or "LEFT"
    local iconZoom = sh.iconZoom or 0.08
    -- Only Spell History icons use this configurable tint. Bar colours and
    -- outcome text keep their original red, independent of the icon setting.
    local stoppedR, stoppedG, stoppedB = CLR_STOPPED[1], CLR_STOPPED[2], CLR_STOPPED[3]
    if sh.iconInterruptedUseAccent and EUI.ResolveActiveAccent then
        stoppedR, stoppedG, stoppedB = EUI.ResolveActiveAccent()
    else
        local c = sh.iconInterruptedColor
        if c then
            stoppedR = c.r or stoppedR
            stoppedG = c.g or stoppedG
            stoppedB = c.b or stoppedB
        end
    end

    local maxIcons = sh.iconCount or 5
    local histCount = min(#_history, maxIcons)

    -- Combat freezes the same visibility and opacity clock used outside
    -- combat, so expired history does not return on the first cast.
    local fadeTime = sh.iconFadeTime or 0
    local fadeNow
    if fadeTime > 0 then
        EnsureFadeEvents()
        local inCombat = InCombatLockdown()
        fadeNow = inCombat and (_combatStart or GetTime()) or GetTime()
        for i = 1, histCount do
            if fadeNow - FadeBase(_history[i]) >= fadeTime + FADE_DUR then
                histCount = i - 1
                break
            end
        end
        if not inCombat then ScheduleFade(fadeTime, maxIcons) end
    else
        StopFadeClock()
    end

    -- Unlock Mode always reserves the configured maximum footprint. Live
    -- history and fade state may change the icon contents, but never the mover
    -- size while the user is positioning it. The options preview keeps its
    -- existing behavior and does not backfill slots vacated by faded icons.
    local showPreview = EUI._unlockActive or (ns._optionsOpen and histCount < maxIcons
        and not (fadeTime > 0 and #_history > 0))
    local count = showPreview and maxIcons or histCount

    local center = sh.iconCenterRow == true
    local footprint = center and maxIcons or count
    local step = iconSz + gap
    local animation = sh.iconAnimation or "slide"
    local rowAnimation = animation == "row" or animation == "rowfly"
    local fly = animation == "fly" or animation == "rowfly"
    local previousCount = _lastIconCount
    local iconAlpha = sh.iconOpacity or 1
    local layoutKey = iconSz .. "|" .. gap .. "|" .. dir .. "|" .. maxIcons
        .. "|" .. tostring(center) .. "|" .. animation
    local layoutChanged = layoutKey ~= _iconLayoutKey
    local newEntry = _history[1]
    local newCast = histCount > 0 and newEntry ~= _lastAnimatedEntry
    local canShift = rowAnimation and not showPreview and not layoutChanged
        and _iconContainer:IsShown()
    local shifted = canShift and newCast and previousCount > 0
        and _iconPool[1]._cachedEntry == _history[2]

    if count > 0 and (layoutChanged or _iconContainer._layoutCount ~= footprint) then
        _iconContainer._layoutCount = footprint
        PositionIconContainer(footprint)
    end
    _iconLayoutKey = layoutKey

    if count > 0 then
        while #_iconPool < ICON_POOL_SIZE do
            _iconPool[#_iconPool + 1] = MakeIcon(_iconStrip)
        end
    end

    if _outgoingIcon and (layoutChanged or showPreview or count == 0) then
        _outgoingIcon.frame:SetScript("OnUpdate", nil)
        _outgoingIcon.frame:Hide()
    end
    local last = shifted and count <= previousCount and _iconPool[previousCount]
    if last and last._cachedEntry and last._cachedEntry.icon then
        if not _outgoingIcon then _outgoingIcon = MakeIcon(_iconStrip) end
        local ghost = _outgoingIcon
        ghost.frame:SetSize(iconSz, iconSz)
        ghost.tex:SetTexCoord(iconZoom, 1 - iconZoom, iconZoom, 1 - iconZoom)
        ghost.tex:SetTexture(last._cachedEntry.icon)
        ghost.tex:SetVertexColor(last._cachedStoppedR or 1, last._cachedStoppedG or 1,
            last._cachedStoppedB or 1, 1)
        ghost.opacity = last.opacity
        ghost.frame:Show()
        local tx, ty = IconOffset(previousCount + 1, count, footprint, dir, step)
        AnimateIcon(ghost, last.x, last.y, tx, ty, last.frame:GetScale(),
            fly and 1.35 or 1, last.blend, 0)
    end
    -- The whole pool, not just the visible slots: icons that appear later
    -- (more casts) are never re-laid out, so they'd stay unsized.
    if layoutChanged then
        for _, ic in ipairs(_iconPool) do
            ic.frame:SetSize(iconSz, iconSz)
            ic.frame:SetAlpha(iconAlpha)
            ic._fading = nil
        end
    end

    for i = max(count, previousCount), 1, -1 do
        local ic = _iconPool[i]
        if i <= count then
            if ic._cachedZoom ~= iconZoom then
                ic._cachedZoom = iconZoom
                ic.tex:SetTexCoord(iconZoom, 1 - iconZoom, iconZoom, 1 - iconZoom)
            end
            if ic.size ~= iconSz then
                ic.size = iconSz
                ic.frame:SetSize(iconSz, iconSz)
            end
            ic.opacity = iconAlpha

            if i <= histCount then
                local entry = _history[i]
                -- Only update texture/color when entry changes
                if ic._cachedEntry ~= entry then
                    ic._cachedEntry = entry
                    if entry.icon then ic.tex:SetTexture(entry.icon) end
                    ic._cachedStatus = nil
                end
                local st = entry.status
                local stopped = st == "failed" or st == "interrupted"
                -- Changing the selected swatch must immediately update history
                -- entries even when their spell and outcome have not changed.
                if ic._cachedStatus ~= st or (stopped and
                        (ic._cachedStoppedR ~= stoppedR
                         or ic._cachedStoppedG ~= stoppedG
                         or ic._cachedStoppedB ~= stoppedB)) then
                    ic._cachedStatus = st
                    if stopped then
                        ic.tex:SetVertexColor(stoppedR, stoppedG, stoppedB, 1)
                        ic._cachedStoppedR, ic._cachedStoppedG, ic._cachedStoppedB = stoppedR, stoppedG, stoppedB
                    else
                        ic.tex:SetVertexColor(1, 1, 1, 1)
                        ic._cachedStoppedR, ic._cachedStoppedG, ic._cachedStoppedB = nil, nil, nil
                    end
                    ic.tex:SetAlpha(1)
                end
                if fadeNow then
                    local elapsed = max(0, fadeNow - FadeBase(entry) - fadeTime)
                    ic.opacity = iconAlpha * max(0, 1 - elapsed / FADE_DUR)
                end
            else
                if not ic._isPreview then
                    ic._isPreview = true
                    ic._cachedEntry = nil
                    local previews = GetPreviewIcons()
                    local pIdx = ((i - 1) % #previews) + 1
                    ic.tex:SetTexture(previews[pIdx])
                    ic.tex:SetVertexColor(1, 1, 1, 1)
                    ic.tex:SetAlpha(0.75)
                end
            end
            if i <= histCount then ic._isPreview = nil end
            local tx, ty = IconOffset(i, count, footprint, dir, step)
            local wasShown = ic.frame:IsShown()
            ic.frame:Show()

            local previous = shifted and i > 1 and i <= previousCount + 1 and _iconPool[i - 1]
            if previous and previous._cachedEntry == _history[i] then
                AnimateIcon(ic, previous.x, previous.y, tx, ty, previous.frame:GetScale(),
                    1, previous.blend, 1)
            elseif i == 1 and newCast and animation ~= "none" and (canShift or not rowAnimation) then
                local sx, sy = tx, ty
                if not fly then
                    local dx, dy = IconOffset(0, count, footprint, dir, rowAnimation and step or ANIM_SLIDE_PX)
                    local ox, oy = IconOffset(1, count, footprint, dir, rowAnimation and step or ANIM_SLIDE_PX)
                    sx, sy = tx + dx - ox, ty + dy - oy
                end
                AnimateIcon(ic, sx, sy, tx, ty, fly and 1.35 or 1, 1,
                    rowAnimation and 0 or 0.5, 1)
            elseif canShift and wasShown and (ic.tx ~= tx or ic.ty ~= ty) then
                AnimateIcon(ic, ic.x, ic.y, tx, ty, ic.frame:GetScale(), 1, ic.blend, 1)
            elseif not wasShown or layoutChanged or ic.tx ~= tx or ic.ty ~= ty then
                SnapIcon(ic, tx, ty)
            else
                ic.frame:SetAlpha(ic.opacity * ic.blend)
            end
        else
            if ic.gcd then ic.gcd:Hide() end
            ic.frame:SetScript("OnUpdate", nil)
            ic.frame:Hide()
        end
    end
    _lastIconCount = count
    if newCast then _lastAnimatedEntry = newEntry end
    if count == 0 then
        _iconContainer:Hide()
        return
    end

    _iconStrip:Show()
    _iconContainer:Show()
    RefreshGCDSwipe()
end

-- First-class Unlock Mode element.  The frame spans every configured icon in
-- preview mode, giving the strip the same labeled placement box as Combat Timer.
ns.MakeIconHistoryUnlockElement = function(MK)
    local function UnlockGeometry()
        return IconStripGeometry(DB().iconCount or 5)
    end
    return MK({
        key   = "EDM_IconHistory",
        label = "Icon History",
        group = "Damage Meters",
        order = 657,
        noResize = true,
        noAnchorTarget = true,
        -- Self-positioning: noInitHook delegates both the login apply and every
        -- resize re-apply to applyPos below, which converts the legacy
        -- newest-icon TOPLEFT in iconPos (PositionIconContainer).
        noInitHook = true,
        getFrame = function() return _iconContainer end,
        getSize = function()
            local _, _, _, width, height = UnlockGeometry()
            return width, height
        end,
        isHidden = function() return not DB().iconEnabled end,
        savePos = function(_, point, relPoint, x, y)
            -- Unlock Mode stores registered elements as CENTER/CENTER offsets.
            -- Convert that full-container center back to the legacy first-icon
            -- TOPLEFT convention so old profiles and Shift-drag keep agreeing.
            local iconSz, _, dir, width, height = UnlockGeometry()
            local centerX = UIParent:GetWidth() * 0.5 + (x or 0)
            local centerY = UIParent:GetHeight() * 0.5 + (y or 0)
            local firstLeft = centerX - width * 0.5
            local firstTop = centerY + height * 0.5
            if dir == "LEFT" then firstLeft = firstLeft + width - iconSz end
            if dir == "UP" then firstTop = firstTop - height + iconSz end
            DB().iconPos = { x = firstLeft, y = firstTop }
        end,
        loadPos = function()
            local pos = DB().iconPos
            local iconSz, _, dir, width, height = UnlockGeometry()
            local firstLeft = pos and pos.x or (UIParent:GetWidth() * 0.5 - iconSz * 0.5)
            local firstTop = pos and pos.y or (UIParent:GetHeight() * 0.5 + iconSz * 0.5)
            local left = firstLeft - (dir == "LEFT" and (width - iconSz) or 0)
            local top = firstTop + (dir == "UP" and (height - iconSz) or 0)
            return {
                point = "CENTER", relPoint = "CENTER",
                x = left + width * 0.5 - UIParent:GetWidth() * 0.5,
                y = top - height * 0.5 - UIParent:GetHeight() * 0.5,
            }
        end,
        clearPos = function() DB().iconPos = nil end,
        applyPos = function()
            PositionIconContainer((EUI._unlockActive and DB().iconCount) or _iconContainer and _iconContainer._layoutCount)
        end,
    })
end

-- Compare Profiles (EUI_Profiles_Compare.lua): the strip of the profile in use.
-- DB() keeps the active profile's table and fills it with the defaults, so for
-- this one read it answers from the profile in use and writes nothing.
function ns.CompareIconHistory()
    local sh, keep = ns.EDM.DB().spellHistory or {}, _shDB
    if not sh.iconEnabled then return { key = "EDM_IconHistory", off = true } end
    _shDB = setmetatable({}, { __index = function(_, k)
        local v = sh[k]
        if v == nil then v = SH_DEFAULTS[k] end
        return v
    end })
    local ok, e = pcall(function()
        local el = ns.MakeIconHistoryUnlockElement(EUI.MakeUnlockElement)
        local w, h = el.getSize()
        local p = el.loadPosition()
        return { key = el.key, label = el.label, w = w, h = h, own = true,
            point = p.point, relPoint = p.relPoint, x = p.x, y = p.y }
    end)
    _shDB = keep
    return ok and e or nil
end

-------------------------------------------------------------------------------
--  BAR WINDOW  (standalone, matches DM window styling)
-------------------------------------------------------------------------------
local _barWin
local _barPool = {}
local _barScroll = 0
local _barFontCache = ""  -- tracks font changes to avoid per-bar SetFont calls
local _barLayoutCache = "" -- tracks layout changes (barH, spacing, texture)
local _barColorCache = {} -- tracks the row colors last painted (text r/g/b, fill r/g/b, fill alpha)
local _lastBarVisible = 0 -- tracks visible bar count for minimal loop

local function MakeHistoryBar(parent)
    local bar = {}
    bar.row = CreateFrame("Frame", nil, parent)
    bar.row:SetHeight(18)

    -- Icon anchored to row left; fill starts right of icon
    bar.icon = bar.row:CreateTexture(nil, "OVERLAY")
    bar.icon:SetSize(18, 18)
    bar.icon:SetPoint("LEFT", bar.row, "LEFT", 0, 0)
    local z = DB().iconZoom or 0.08
    bar.icon:SetTexCoord(z, 1 - z, z, 1 - z)

    bar.fill = CreateFrame("StatusBar", nil, bar.row)
    bar.fill:SetPoint("TOPLEFT", bar.icon, "TOPRIGHT", 0, 0)
    bar.fill:SetPoint("BOTTOMRIGHT", bar.row, "BOTTOMRIGHT", 0, 0)
    bar.fill:SetMinMaxValues(0, 1)
    bar.fill:SetValue(1)
    bar.fill:SetStatusBarTexture(BAR_TEX)
    -- Blizzard Style: the same track and edge as the meter's own rows
    -- (Classic WoW UI rows stay plain).
    if ns.DMStyle() == "blizzard" then
        bar._bg = bar.row:CreateTexture(nil, "BACKGROUND")
        ns.DMApplyBlizzBarBg(bar)
    end

    local tf = CreateFrame("Frame", nil, bar.fill)
    tf:SetAllPoints(bar.fill)
    tf:SetFrameLevel(bar.fill:GetFrameLevel() + 2)

    local sh = DB()
    local fs = sh.textSize or 11

    bar.label = tf:CreateFontString(nil, "OVERLAY")
    bar.label:SetPoint("LEFT", bar.icon, "RIGHT", 4, 0)
    bar.label:SetJustifyH("LEFT")
    bar.label:SetWordWrap(false)
    SetFont(bar.label, fs)

    bar.rightText = tf:CreateFontString(nil, "OVERLAY")
    bar.rightText:SetPoint("RIGHT", tf, "RIGHT", -3, 0)
    bar.rightText:SetJustifyH("RIGHT")
    bar.rightText:SetWordWrap(false)
    SetFont(bar.rightText, fs)

    bar.label:SetPoint("RIGHT", bar.rightText, "LEFT", -4, 0)

    bar.row:Hide()
    return bar
end

local MEDIA       = "Interface\\AddOns\\EllesmereUIDamageMeters\\Media\\"
local RESIZE_ICON = "Interface\\AddOns\\EllesmereUI\\media\\icons\\resize_element.png"
local MIN_W, MIN_H = 150, 80

local function BuildBarWindow()
    local sh = DB()
    local dmCfg = ns.EDM.DB()
    if not sh.barEnabled or ShouldHide(sh.barHideInDungeon, sh.barHideInRaid, sh.barHideInDelve, sh.barHideInPvP, sh.barHideOutOfInstance) then
        if _barWin then _barWin:Hide() end
        return
    end

    if not _barWin then
        local frame = CreateFrame("Frame", "EllesmereUIDMBarHistory", UIParent)
        frame:SetClampedToScreen(true)
        frame:SetMovable(true)
        frame:SetFrameStrata("MEDIUM")
        frame:EnableMouse(false)
        frame._visSlots = 1
        frame._locked = sh.barLocked or false
        frame._isHovered = false
        _barWin = frame
        -- A cast already underway animates the moment the window shows
        -- (instance rules, hotkey, options, Alt-Z). Starts hidden so the
        -- first Show below runs it too.
        frame:SetScript("OnShow", function()
            if next(_pendingCasts) then StartCastAnim(true) end
        end)
        frame:Hide()

        frame._bg = frame:CreateTexture(nil, "BACKGROUND")
        frame._bg:SetAllPoints()

        -- Header (inside the classic box's line; flush on every other look)
        local ci = ns.DMClassicInset()
        -- (Its fixed 22, plus the Forever header band's rail under the variant.)
        local hdr = CreateFrame("Frame", nil, frame)
        hdr:SetHeight(22 + ns.DMFvRail(22))
        hdr:SetPoint("TOPLEFT", frame, "TOPLEFT", ci, -ci); hdr:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -ci, -ci)
        hdr:SetFrameLevel(frame:GetFrameLevel() + 5)
        hdr:EnableMouse(true)
        frame._hdr = hdr

        local hdrBg = hdr:CreateTexture(nil, "BACKGROUND")
        hdrBg:SetAllPoints()
        frame._hdrBg = hdrBg

        local title = hdr:CreateFontString(nil, "OVERLAY")
        title:SetPoint("LEFT", hdr, "LEFT", 6, ns.DMHdrLift(22))
        SetFont(title, 11)
        title:SetText(EllesmereUI.L("Spell History"))
        frame._title = title

        -- Header icons (right-aligned, matching DM window style)
        local ICON_A = 0.4
        local ICON_HA = 0.9
        -- Size and gap follow the style (the main window's rule at its
        -- fixed 22 base): ns.DMHdrIconSize / ns.DMHdrIconPad.
        local btnSize = ns.DMHdrIconSize(nil)
        local btnPad = ns.DMHdrIconPad()

        -- artKey: the header key whose stock-style art replaces the glyph
        -- under a stock style (ns.DM_HDR_ART); the glyph stays where none exists.
        local function MakeHdrBtn(texFile, xOff, tooltip, onClick, artKey)
            local btn = CreateFrame("Button", nil, hdr)
            btn:SetSize(btnSize, btnSize)
            btn:SetPoint("RIGHT", hdr, "RIGHT", xOff, ns.DMHdrLift(22))
            btn:SetFrameLevel(hdr:GetFrameLevel() + 2)
            local icon = btn:CreateTexture(nil, "ARTWORK")
            icon:SetAllPoints()
            btn._hdrIcon = icon
            if not ns.DMPaintHdrArt(icon, artKey) then
                icon:SetTexture(texFile)
                icon:SetDesaturated(true)
                icon:SetVertexColor(1, 1, 1, ICON_A)
            end
            btn:SetScript("OnEnter", function()
                if not ns.DMHdrHover(icon, true) then icon:SetVertexColor(1, 1, 1, ICON_HA) end
                EUI.ShowWidgetTooltip(btn, tooltip)
            end)
            btn:SetScript("OnLeave", function()
                if not ns.DMHdrHover(icon, false) then icon:SetVertexColor(1, 1, 1, ICON_A) end
                EUI.HideWidgetTooltip()
            end)
            btn:SetScript("OnClick", function()
                EUI.HideWidgetTooltip()
                onClick(btn)
            end)
            btn._icon = icon
            return btn
        end

        -- Btn 1 (rightmost): Settings
        MakeHdrBtn(MEDIA .. "dm_settings.png", -(btnPad + 2), "Settings", function()
            -- Folded to the mini window: fall through to ShowModule, which unfolds it.
            if ns._optionsOpen and not EUI._panelCollapsed then
                EUI:Hide()
                return
            end
            if EUI.ShowModule then
                EUI:ShowModule("EllesmereUIDamageMeters")
                C_Timer.After(0, function()
                    -- An override editing session keeps Damage Meters locked: another module stays open.
                    if EUI:GetActiveModule() == "EllesmereUIDamageMeters" then
                        EUI:SelectPage("Spell History")
                    end
                end)
            end
        end, "settings")

        -- Btn 2: Lock/Unlock
        local lockBtnHdr = MakeHdrBtn(
            frame._locked and (MEDIA .. "dm_locked_top.png") or (MEDIA .. "dm_unlock_top.png"),
            -(btnSize + btnPad * 2 + 2), frame._locked and "Locked" or "Unlocked",
            function()
                frame._locked = not frame._locked
                DB().barLocked = frame._locked
                local ic = frame._lockBtn._icon
                if not ns.DMPaintHdrArt(ic, frame._locked and "locked" or "unlocked") then
                    ic:SetTexture(frame._locked and (MEDIA .. "dm_locked_top.png") or (MEDIA .. "dm_unlock_top.png"))
                end
            end,
            frame._locked and "locked" or "unlocked"
        )
        frame._lockBtn = lockBtnHdr
        lockBtnHdr:SetScript("OnEnter", function()
            if not ns.DMHdrHover(lockBtnHdr._icon, true) then lockBtnHdr._icon:SetVertexColor(1, 1, 1, ICON_HA) end
            EUI.ShowWidgetTooltip(lockBtnHdr, frame._locked and "Locked" or "Unlocked")
        end)

        -- Btn 3: Resize (width drag)
        local resizeBtnHdr = MakeHdrBtn(MEDIA .. "dm_width_resize.png", -(btnSize * 2 + btnPad * 3 + 2), "Resize Width", function() end, "resize")
        -- Override: drag to resize width
        local resizeStartX, resizeStartW
        local resizeFrame = CreateFrame("Frame")
        resizeFrame:Hide()
        local function StopResize()
            frame._resizing = false
            resizeFrame:Hide()
            DB().barWidth = floor(frame:GetWidth() + 0.5)
        end
        resizeFrame:SetScript("OnUpdate", function()
            if not frame._resizing then return end
            -- A grip hidden mid-drag (hotkey, visibility rules) gets no OnMouseUp.
            if not IsMouseButtonDown("LeftButton") then StopResize(); return end
            local cx = GetCursorPosition()
            local es = frame:GetEffectiveScale()
            frame:SetWidth(max(MIN_W, resizeStartW + (cx / es - resizeStartX)))
        end)
        resizeBtnHdr:SetScript("OnMouseDown", function(_, btn)
            if btn ~= "LeftButton" or frame._locked then return end
            local left, top = frame:GetLeft(), frame:GetTop()
            if left and top then
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            end
            local cx = GetCursorPosition()
            resizeStartX = cx / frame:GetEffectiveScale()
            resizeStartW = frame:GetWidth()
            frame._resizing = true
            resizeFrame:Show()
        end)
        resizeBtnHdr:SetScript("OnMouseUp", function(_, btn)
            if btn ~= "LeftButton" or not frame._resizing then return end
            StopResize()
        end)

        -- Header drag
        hdr:SetScript("OnMouseDown", function(_, btn)
            if btn == "LeftButton" and not frame._locked then frame:StartMoving() end
        end)
        hdr:SetScript("OnMouseUp", function()
            frame:StopMovingOrSizing()
            local l, t = frame:GetLeft(), frame:GetTop()
            if l and t then DB().barPos = { x = l, y = t } end
        end)

        -- Content (click-through, mouse wheel only)
        local content = CreateFrame("Frame", nil, frame)
        content:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 0, 0)
        content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        content:EnableMouse(false)
        frame._content = content

        content:EnableMouseWheel(true)
        content:SetScript("OnMouseWheel", function(_, delta)
            -- Rows stop at Max Bars, so the scroll range does too.
            local maxS = max(0, min(#_history, DB().maxBars or 5) - (frame._visSlots or 1))
            local new = max(0, min(_barScroll - delta, maxS))
            if new == _barScroll then return end -- a notch that moves nothing redraws nothing
            _barScroll = new
            RefreshBarWindow()
        end)

        -- The rows follow a live accent change.
        EUI.RegAccent({ type = "callback", fn = RefreshBarWindow })
    end

    -- Strata: applied every refresh (not just on creation) so the options
    -- panel updates it live without a reload.
    local barStrata = sh.barStrata or "MEDIUM"
    if _barWin._cachedStrata ~= barStrata then
        _barWin._cachedStrata = barStrata
        _barWin:SetFrameStrata(barStrata)
    end

    -- Apply styling (bg from spell history settings, header from DM settings;
    -- the classic header shade follows this window's own color)
    ns.DMPaintWindowBg(_barWin._bg, sh.bgR or 0, sh.bgG or 0, sh.bgB or 0, sh.bgAlpha or 0.25, true)

    local hc = dmCfg.hdrBgColor
    local hR, hG, hB = hc and hc.r or 0x1B/255, hc and hc.g or 0x1B/255, hc and hc.b or 0x1B/255
    ns.DMPaintHeaderBg(_barWin._hdrBg, hR, hG, hB, dmCfg.hdrBgAlpha or 1, sh.bgR or 0, sh.bgG or 0, sh.bgB or 0)

    local tR, tG, tB
    if dmCfg.hdrTextUseAccent ~= false then tR, tG, tB = ns.DMTitleRGB()
    else local tc = dmCfg.hdrTextColor; tR = tc and tc.r or 1; tG = tc and tc.g or 1; tB = tc and tc.b or 1 end
    _barWin._title:SetTextColor(tR, tG, tB, 1)

    -- Hide/show top bar
    local hideTop = sh.hideTopBar
    local ci = ns.DMClassicInset()
    if hideTop then _barWin._hdr:Hide() else _barWin._hdr:Show() end
    _barWin._content:ClearAllPoints()
    if hideTop then
        _barWin._content:SetPoint("TOPLEFT", _barWin, "TOPLEFT", ci, -ci)
    else
        _barWin._content:SetPoint("TOPLEFT", _barWin._hdr, "BOTTOMLEFT", 0, 0)
    end
    _barWin._content:SetPoint("BOTTOMRIGHT", _barWin, "BOTTOMRIGHT", -ci, ci)

    -- Size: width from DB, height auto-calculated from maxBars (plus the
    -- classic box's inset above and below)
    local hdrH = hideTop and 0 or (22 + ns.DMFvRail(22))
    local maxBars = sh.maxBars or 5
    local _, _, stride = ns._RowMetrics(sh.shBarHeight or 18, dmCfg.barSpacing or 2, _barWin:GetEffectiveScale())
    local autoH = hdrH + maxBars * stride + ci * 2
    _barWin:SetSize(sh.barWidth or 300, autoH)
    _barWin._locked = sh.barLocked or false
    local pos = sh.barPos
    if pos and pos.x and pos.y then
        _barWin:ClearAllPoints()
        _barWin:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    elseif not _barWin._positioned then
        _barWin:ClearAllPoints()
        _barWin:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        _barWin._positioned = true
    end

    while #_barPool < BAR_POOL_SIZE do
        _barPool[#_barPool + 1] = MakeHistoryBar(_barWin._content)
    end

    _barWin:Show()
    RefreshBarWindow()
end

RefreshBarWindow = function()
    if not _barWin or not _barWin:IsShown() then return end

    local dmCfg = ns.EDM.DB()
    local sh = DB()
    local barH, barSp, stride = ns._RowMetrics(sh.shBarHeight or 18, dmCfg.barSpacing or 2, _barWin:GetEffectiveScale())
    local texPath = GetBarTexturePath()
    local fontSize = sh.textSize or 11
    local content = _barWin._content
    local frameH = content:GetHeight()
    local visSlots = max(1, floor(frameH / stride + 0.5))
    _barWin._visSlots = visSlots

    -- Text color from spell history settings
    local txR, txG, txB
    if sh.textColorUseAccent then txR, txG, txB = GetAccentRGB()
    else local tc = sh.textColor; txR = tc and tc.r or 1; txG = tc and tc.g or 1; txB = tc and tc.b or 1 end

    -- Re-apply fonts to ALL pool bars when settings change (not just visible ones)
    local fontKey = fontSize .. "|" .. EUI.GetFontPath("damageMeters") .. "|" .. EUI.GetFontOutlineFlag("damageMeters")
    local fontChanged = (fontKey ~= _barFontCache)
    if fontChanged then
        _barFontCache = fontKey
        for fi = 1, #_barPool do
            SetFont(_barPool[fi].label, fontSize)
            SetFont(_barPool[fi].rightText, fontSize)
        end
    end

    -- Precompute normal bar color outside loop (OutcomeColor calls DB per bar)
    local nR, nG, nB = OutcomeColor("success")
    local barAlpha = sh.barOpacity or 1
    local stR, stG, stB = CLR_STOPPED[1], CLR_STOPPED[2], CLR_STOPPED[3]

    local total = min(#_history, sh.maxBars or 5)
    -- The draw loop owns the scroll range: an offset left from an older window
    -- height (Spacing changed with the options open) comes back into it here.
    if _barScroll > max(0, total - visSlots) then _barScroll = max(0, total - visSlots) end
    local loopEnd = max(visSlots, _lastBarVisible)
    local barIconZoom = sh.iconZoom or 0.08

    -- Layout key: only rebuild positions/sizes when settings change
    local layoutKey = barH .. "|" .. barSp .. "|" .. texPath
    local layoutChanged = (layoutKey ~= _barLayoutCache)
    if layoutChanged then _barLayoutCache = layoutKey end

    -- Row colors: repaint the shown rows only when a color setting changes
    local cc = _barColorCache
    local colorsChanged = cc[1] ~= txR or cc[2] ~= txG or cc[3] ~= txB
        or cc[4] ~= nR or cc[5] ~= nG or cc[6] ~= nB or cc[7] ~= barAlpha
    if colorsChanged then
        cc[1], cc[2], cc[3], cc[4], cc[5], cc[6], cc[7] = txR, txG, txB, nR, nG, nB, barAlpha
    end

    for i = 1, loopEnd do
        local bar = _barPool[i]
        if not bar then break end
        local idx = _barScroll + i
        if i <= visSlots and idx <= total then
            local entry = _history[idx]

            if bar._cachedZoom ~= barIconZoom then
                bar._cachedZoom = barIconZoom
                bar.icon:SetTexCoord(barIconZoom, 1 - barIconZoom, barIconZoom, 1 - barIconZoom)
            end

            -- Layout: only on settings change or slot reuse
            if layoutChanged or bar._cachedSlot ~= i then
                bar._cachedSlot = i
                local y = -(i - 1) * stride
                bar.row:ClearAllPoints()
                bar.row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
                bar.row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
                bar.row:SetHeight(barH)
                bar.fill:SetStatusBarTexture(texPath)
                -- Blizzard Style: the stock bevel over the user's texture
                -- (none under Classic WoW UI).
                if ns.DMStyle() == "blizzard" then ns.DMApplyBlizzFill(bar.fill) end
                bar.icon:SetSize(barH, barH)
                bar._cachedEntry = nil -- force content rebuild
            end

            -- Content: only when entry changes
            if bar._cachedEntry ~= entry then
                bar._cachedEntry = entry
                if entry.icon then bar.icon:SetTexture(entry.icon); bar.icon:Show()
                else bar.icon:Hide() end
                bar.label:SetText(entry.spellName or "?")
                bar._cachedStatus = nil -- force color/fill rebuild
                bar._cachedFillDone = nil -- force fill value reset
            end

            -- Bar color: update when the status or a color setting changes
            local status = entry.status
            if colorsChanged or bar._cachedStatus ~= status then
                bar._cachedStatus = status
                local cr, cg, cb
                if status == "failed" or status == "interrupted" then
                    cr, cg, cb = stR, stG, stB
                else
                    cr, cg, cb = nR, nG, nB
                end
                bar.fill:SetStatusBarColor(cr, cg, cb, barAlpha)
            end

            -- Fill value: always set for active casts, once for finished
            if entry.fillProgress then
                bar.fill:SetValue(entry.fillProgress)
            elseif status == "casting" or status == "channeling" then
                local now = GetTime()
                local dur = entry.endTime - entry.startTime
                if dur > 0 then
                    local progress = status == "channeling"
                        and (entry.endTime - now) / dur
                        or  (now - entry.startTime) / dur
                    bar.fill:SetValue(min(max(progress, 0), 1))
                else
                    bar.fill:SetValue(1)
                end
            elseif not bar._cachedFillDone then
                bar._cachedFillDone = true
                bar.fill:SetValue(1)
            end

            -- Text color: only on settings change
            if layoutChanged or colorsChanged or not bar._cachedTxColor then
                bar._cachedTxColor = true
                bar.label:SetTextColor(txR, txG, txB, 1)
                bar.rightText:SetTextColor(txR, txG, txB, 1)
            end

            bar.rightText:SetText(BuildRightText(entry))
            bar.row:Show()
        else
            if bar then
                bar.row:Hide()
                bar._cachedSlot = nil; bar._cachedEntry = nil; bar._cachedStatus = nil
                bar._cachedFillDone = nil; bar._cachedTxColor = nil
            end
        end
    end
    _lastBarVisible = visSlots
end
ns.RefreshBarHistoryRows = RefreshBarWindow

-------------------------------------------------------------------------------
--  Active-cast fill animation
--  Only runs while there are pending (in-progress) casts to animate and the
--  bar window is visible.  Stops itself when all casts resolve or the window
--  hides; the window's OnShow restarts it.  Zero cost when idle or hidden.
-------------------------------------------------------------------------------
-- Lightweight per-frame updater: only touches fill values + right text on
-- bars with active casts.  Full RefreshBarWindow runs on PushEntry/Finish.
local _castAnimFrame = CreateFrame("Frame")
_castAnimFrame:Hide()
_castAnimFrame:SetScript("OnUpdate", function(self)
    if not next(_pendingCasts) then self:Hide(); return end
    if not _barWin or not _barWin:IsVisible() then self:Hide(); return end
    local now = GetTime()
    local visSlots = _barWin._visSlots or 5
    local scroll = _barScroll or 0
    for i = 1, min(visSlots, BAR_POOL_SIZE) do
        local idx = scroll + i
        local entry = _history[idx]
        if not entry then break end
        local status = entry.status
        if status == "casting" or status == "channeling" then
            local bar = _barPool[i]
            if bar and bar.row:IsShown() then
                local dur = entry.endTime - entry.startTime
                if dur > 0 then
                    local progress = status == "channeling"
                        and (entry.endTime - now) / dur
                        or  (now - entry.startTime) / dur
                    bar.fill:SetValue(min(max(progress, 0), 1))
                end
                bar.rightText:SetText(BuildRightText(entry))
            end
        end
    end
end)

-- onShow: called from the bar window's OnShow, which already means it is visible.
StartCastAnim = function(onShow)
    if onShow or (_barWin and _barWin:IsVisible()) then _castAnimFrame:Show() end
end
local function StopCastAnim()  _castAnimFrame:Hide() end

-------------------------------------------------------------------------------
--  Public API
-------------------------------------------------------------------------------
function ns.ApplySpellHistory()
    local sh = DB()
    local active = sh.iconEnabled or sh.barEnabled

    -- Dynamic event registration: zero overhead when disabled
    if active then RegisterEvents() else UnregisterEvents(); StopCastAnim() end
    -- The player-spell event subscriptions are shared with Bar History; only
    -- keep the additional cooldown listener when the icon swipe needs it.
    if _eventsActive then
        if sh.iconEnabled and sh.iconGCDSwipe then
            eventFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
        else
            eventFrame:UnregisterEvent("SPELL_UPDATE_COOLDOWN")
        end
    end

    if sh.iconEnabled then BuildIconStrip()
    elseif _iconContainer then
        for _, ic in ipairs(_iconPool) do
            if ic.gcd then ic.gcd:Hide() end
        end
        _iconContainer:Hide()
    end

    if sh.barEnabled then BuildBarWindow()
    elseif _barWin then _barWin:Hide() end

    -- Keep disabled cost at zero: only subscribe to unlock transitions while
    -- Icon History itself is enabled.
    if sh.iconEnabled and not ns._iconUnlockListenerRegistered and EUI.RegisterUnlockModeListener then
        ns._iconUnlockListenerRegistered = true
        local function OnUnlock()
            if DB().iconEnabled then BuildIconStrip() end
        end
        EUI:RegisterUnlockModeListener("EDM_IconHistory", OnUnlock, OnUnlock)
    elseif not sh.iconEnabled and ns._iconUnlockListenerRegistered and EUI.UnregisterUnlockModeListener then
        EUI:UnregisterUnlockModeListener("EDM_IconHistory")
        ns._iconUnlockListenerRegistered = nil
    end
end

function ns.RefreshSpellHistoryProfile()
    _shDB = nil
    _iconLayoutKey = ""
    ns.ApplySpellHistory()
end

-------------------------------------------------------------------------------
--  Init (deferred to PLAYER_LOGIN so DM DB is ready)
-------------------------------------------------------------------------------
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(0.1, function()
        _shDB = nil  -- force defaults merge on first access
        ns.ApplySpellHistory()
    end)
end)

-- Re-evaluate visibility when entering/leaving instances; refresh preview on spec change
local zoneFrame = CreateFrame("Frame")
zoneFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
zoneFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
zoneFrame:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
zoneFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_SPECIALIZATION_CHANGED" then _previewIcons = nil end
    if ns.ApplySpellHistory then ns.ApplySpellHistory() end
end)
