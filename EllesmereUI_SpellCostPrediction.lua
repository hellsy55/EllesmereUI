if EUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (EllesmereUI_ClientGate.lua)
-------------------------------------------------------------------------------
-- EllesmereUI_SpellCostPrediction.lua
-- Spell Cost Prediction: Forever mana and native 12.2 power costs.
--
-- While a spell with a cast time is cast, the mana it will spend is drawn on
-- the bar in a distinct color, like Blizzard's player frame. Forever is mana
-- only; XPTR uses the native cost for the displayed power type. The segment is a StatusBar at
-- the fill's leading edge, filling back over it, in a holder that clips to
-- the bar (secret-safe: max mana and the cost only reach SetMinMaxValues and
-- SetValue, never a compare or arithmetic). It is laid out on each cast
-- start, and on a power-type change mid-cast (UNIT_DISPLAYPOWER: a form drop
-- brings mana back), from the bar's live texture, orientation and reverse
-- fill, so texture swaps, fill direction and shape masks need no hooks. The
-- cast is matched by castGUID (a START with none, as casting from a form
-- sends, takes the running cast's ID from UnitCastingInfo; events first heard
-- mid-cast adopt the running cast the same way): its own end event clears it;
-- any other end event
-- (SUCCEEDED included: an instant or a failed press during it) clears it only
-- once UnitCastingInfo reports no cast running, the rule of Blizzard's own
-- player frame. A cast whose end event never arrives stays drawn until the
-- next end event, the next cast start or the bar hiding.
--
-- Hosts ("uf" Unit Frames player power bar, "erb" Resource Bars power bar)
-- Attach their StatusBar while their option is on and the bar can show, and
-- Detach it otherwise. Hosts call Attach on every rebuild: a cast in flight
-- is drawn again when the attach is new or an input of its last draw moved
-- (the bar's fill or texture, direction, level, the color, the mask), and is
-- left as drawn otherwise. A host passes one callback table, built once:
--   PowerType(bar)   the power type the bar shows (a secret one draws nothing)
--   Color(bar)       r, g, b, a of the segment
--   Mask(bar)        optional: the bar's shape mask for the segment's fill
-- The segment sits one level above the bar: a frame at the bar's own level is
-- covered by its fill.
-- SCP.Color(s) is the shared color rule: s.powerCostColor, else Blizzard's
-- mana prediction color.
-- Cost: nothing is built before the first Attach; the cast events are
-- registered only while an attached host bar is visible (OnShow/OnHide of
-- our own bars), and hiding the last one drops them with any segment shown.
-------------------------------------------------------------------------------

local EllesmereUI = _G.EllesmereUI
if not EllesmereUI then return end
local NATIVE = EllesmereUI.IS_122 and UnitPredictedPowerCost and UnitPowerAfterPredictedCost
if not (EllesmereUI.IS_FOREVER or NATIVE) then return end

local MANA = Enum.PowerType.Mana
local WHITE = "Interface\\Buttons\\WHITE8X8"
local EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_SUCCEEDED", "UNIT_DISPLAYPOWER" }

local hosts = {}   -- key -> host record while attached
local built = {}   -- bar -> host record (kept across detach)
local ev           -- the event frame, built on the first Attach
local listening = false
local castGUID, castSpell  -- the cast-time cast in flight
local castSeq = 0          -- bumped on every cast start; a draw stamps it
local castCost             -- its mana cost (may be secret)
local costRead = false     -- castCost holds this cast's read

local SCP = {}
EllesmereUI.SpellCostPrediction = SCP
SCP.Native = not not NATIVE
if NATIVE then
    EVENTS[#EVENTS + 1] = "UNIT_POWER_FREQUENT"
    EVENTS[#EVENTS + 1] = "UNIT_MAXPOWER"
    EVENTS[#EVENTS + 1] = "UNIT_SPELLCAST_DELAYED"
end

-- Custom color, else Blizzard's mana prediction color, else a light blue.
function SCP.Color(s)
    if NATIVE and s then
        if s.powerCostColorMode == "class" then
            local _, token = UnitClass("player")
            local c = token and EllesmereUI.GetClassColor(token)
            if c then return c.r, c.g, c.b end
        elseif s.powerCostColorMode == "accent" then
            return EllesmereUI.ResolveActiveAccent()
        end
    end
    local c = s and s.powerCostColor
    if c then return c.r, c.g, c.b end
    local b = POWERBAR_PREDICTION_COLOR_MANA
    if b and b.GetRGB then return b:GetRGB() end
    return 0.40, 0.70, 1
end

-- Separate native overlay settings from the legacy Forever host. The shared
-- gradient painter owns the endpoints and resets the flat texture on mode changes.
local function OverlayColor(h, tex, solid, r, g, b, a)
    local cfg = NATIVE and h.cb.Settings and h.cb.Settings()
    local dir = cfg and cfg.powerCostGradientEnabled and (cfg.powerCostGradientDir or "HORIZONTAL")
    local e = cfg and cfg.powerCostGradientColor
    if solid then
        EllesmereUI.Gradient.Solid(tex, dir, r, g, b, a,
            e and e.r or 1, e and e.g or 1, e and e.b or 1, a)
    elseif dir then
        EllesmereUI.Gradient.Repaint(tex, dir, r, g, b, a,
            e and e.r or 1, e and e.g or 1, e and e.b or 1, a)
    else
        EllesmereUI.Gradient.Forget(tex)
        EllesmereUI.Gradient.Flat(tex, r, g, b, a)
    end
end

-- Only an attached, opted-in Resource Bars host may publish a predicted text
-- value. Never compare, divide or clamp a secret number in Lua.
function SCP.TextValue(key, ptype)
    local h = NATIVE and hosts[key]
    if h and h.textActive and h.textPower == ptype then
        return h.textValue, h.textFraction
    end
end

-- A plain SavedVariables template wraps the existing prediction display only.
-- Escape every literal percent; the one supported placeholder becomes a format
-- argument. Color codes are generated from plain settings, never secret data.
-- Cache per settings table, so an unchanged template does not allocate on ticks.
local textFormats

function SCP.TextFormat(cfg, valueFormat)
    if not textFormats then textFormats = setmetatable({}, { __mode = "k" }) end
    local template = cfg.predictedSpendingTextFormat
    if type(template) ~= "string" then template = "%predictText" end
    local c = cfg.predictedSpendingTextCustomColor and cfg.predictedSpendingTextColor
    if type(c) ~= "table" then c = nil end
    local r, g, b = c and c.r, c and c.g, c and c.b
    local surround = cfg.predictedSpendingSurroundCustomColor and cfg.predictedSpendingSurroundColor
    if type(surround) ~= "table" then surround = nil end
    local sr, sg, sb = surround and surround.r, surround and surround.g, surround and surround.b
    local memo = textFormats[cfg]
    if memo and memo.template == template and memo.r == r and memo.g == g and memo.b == b
        and memo.sr == sr and memo.sg == sg and memo.sb == sb and memo.kind == valueFormat then
        return memo.fmt
    end
    local source = template
    local token = "%predictText"
    local f = template:find(token, 1, true)
    -- A missing placeholder cannot silently erase the prediction.
    if not f then template = token; f = 1 end
    -- Only one value argument: later occurrences are literal text.
    local function Escape(text) return (text:gsub("%%", "%%%%")) end
    local function Colored(text, red, green, blue)
        if text == "" or type(red) ~= "number" or type(green) ~= "number" or type(blue) ~= "number" then
            return text
        end
        local function Byte(v) return math.floor(math.max(0, math.min(1, v)) * 255 + 0.5) end
        return string.format("|cff%02x%02x%02x", Byte(red), Byte(green), Byte(blue)) .. text .. "|r"
    end
    local prefix = Colored(Escape(template:sub(1, f - 1)), sr, sg, sb)
    local suffix = Colored(Escape(template:sub(f + #token)), sr, sg, sb)
    local fmt = prefix .. Colored(valueFormat, r, g, b) .. suffix
    textFormats[cfg] = { template = source, r = r, g = g, b = b,
        sr = sr, sg = sg, sb = sb, kind = valueFormat, fmt = fmt }
    return fmt
end

-- A value may be secret: forward it to the native formatter, not Lua arithmetic.
function SCP.PaintText(fs, cfg, valueFormat, value)
    local fmt = SCP.TextFormat(cfg, valueFormat)
    fs:SetFormattedText(fmt, value)
end

local function SetTextPrediction(h, active, ptype, value, fractional)
    local changed = (not not h.textActive) ~= active or (active and
        (h.textPower ~= ptype or h.textFraction ~= fractional or
         issecretvalue(value) or issecretvalue(h.textValue) or h.textValue ~= value))
    h.textActive, h.textPower, h.textValue, h.textFraction = active, ptype, value, fractional
    if changed and h.cb and h.cb.TextChanged then h.cb.TextChanged() end
end

local function PredictText(h, ptype, raw, scale)
    local cfg = NATIVE and h.cb.Settings and h.cb.Settings()
    if not (cfg and cfg.predictedSpendingText and (not h.cb.TextEnabled or h.cb.TextEnabled(cfg))) then
        SetTextPrediction(h, false)
        return
    end
    local value, fractional
    if h.cb.Fractional and h.cb.Fractional() and type(raw) == "number" and not issecretvalue(raw) then
        value = raw / scale
        fractional = value ~= math.floor(value)
    else
        value = UnitPowerAfterPredictedCost("player", ptype)
    end
    if type(value) ~= "number" then SetTextPrediction(h, false); return end
    if not issecretvalue(value) and value < 0 then value = 0; fractional = false end
    SetTextPrediction(h, true, ptype, value, fractional)
end

-- The mana cost of the cast in flight, read once per cast (the first host
-- that draws it reads it for the rest).
local function CastCost()
    if not costRead then
        costRead = true
        castCost = nil
        local costs = castSpell and C_Spell.GetSpellPowerCost(castSpell)
        if costs then
            for i = 1, #costs do
                local c = costs[i]
                if not issecretvalue(c.type) and c.type == MANA then
                    castCost = c.cost
                    break
                end
            end
        end
    end
    return castCost
end

-- Draw or hide the current cast cost, and stamp the host inputs for Stale.
local function Hide(h)
    if h.seg then h.seg:Hide() end
    if h.nativeLayer then h.nativeLayer.frame:Hide() end
    if h.pipLayers then
        for _, layer in pairs(h.pipLayers) do layer.frame:Hide() end
    end
    h.drawn = nil
    if h.textActive then SetTextPrediction(h, false) end
end

-- A prediction is an interval inside a fixed, inset resource rectangle.
-- Plain values use explicit offsets, not the native fill texture's snapped
-- corners. Only secret values need the two invisible native edge drivers.
local function LayoutSpan(layer, w, hgt)
    local paint = layer.paint
    paint:ClearAllPoints()
    if w <= 0 or hgt <= 0 then paint:Hide(); return end
    local frame = layer.frame
    local lo, hi = layer.lo, layer.hi
    if lo then
        -- Fractions were computed exclusively from readable power values.
        -- Anchor both corners to the same fixed rectangle, including thickness.
        if layer.vert then
            if layer.rev then
                paint:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -lo * hgt)
                paint:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, -hi * hgt)
            else
                paint:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, lo * hgt)
                paint:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, hi * hgt)
            end
        elseif layer.rev then
            paint:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -lo * w, 0)
            paint:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -hi * w, 0)
        else
            paint:SetPoint("TOPLEFT", frame, "TOPLEFT", lo * w, 0)
            paint:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", hi * w, 0)
        end
    else
        -- The drivers have the same fixed bounds. Only their leading edge
        -- determines the longitudinal extent; never inherit their thickness.
        local cf, rf = layer.current:GetStatusBarTexture(), layer.remaining:GetStatusBarTexture()
        if layer.vert then
            paint:SetWidth(w)
            if layer.rev then
                paint:SetPoint("TOP", rf, "BOTTOM", 0, 0)
                paint:SetPoint("BOTTOM", cf, "BOTTOM", 0, 0)
            else
                paint:SetPoint("BOTTOM", rf, "TOP", 0, 0)
                paint:SetPoint("TOP", cf, "TOP", 0, 0)
            end
        else
            paint:SetHeight(hgt)
            if layer.rev then
                paint:SetPoint("RIGHT", rf, "LEFT", 0, 0)
                paint:SetPoint("LEFT", cf, "LEFT", 0, 0)
            else
                paint:SetPoint("LEFT", rf, "RIGHT", 0, 0)
                paint:SetPoint("RIGHT", cf, "RIGHT", 0, 0)
            end
        end
    end
    paint:Show()
end

local function CreateSpan(owner, roundedOwner)
    local frame = CreateFrame("Frame", nil, owner)
    frame:EnableMouse(false)
    frame:SetClipsChildren(true)
    frame:Hide()
    local paint = CreateFrame("Frame", nil, frame)
    paint:EnableMouse(false)
    local fill = paint:CreateTexture(nil, "OVERLAY")
    fill:SetAllPoints(paint)
    fill:SetColorTexture(1, 1, 1, 1)
    EllesmereUI.PP.DisablePixelSnap(fill)
    if EllesmereUI.RoundedAttach then
        EllesmereUI.RoundedAttach(roundedOwner, fill)
        if owner ~= roundedOwner and owner._fill then EllesmereUI.RoundedAttach(owner, fill) end
    end
    local layer = { frame = frame, paint = paint, fill = fill }
    -- Our own inset frame follows its owner's size, including animated builds.
    -- No polling and no layout work while the prediction is hidden.
    frame:SetScript("OnSizeChanged", function(self, w, hgt)
        if self:IsShown() and layer.ready then LayoutSpan(layer, w, hgt) end
    end)
    return layer
end

local function SetSpan(layer, owner, lower, upper, current, remaining, vert, rev, level, mask, plain)
    local frame = layer.frame
    layer.ready = nil
    local pixel = EllesmereUI.PP.perfect / owner:GetEffectiveScale()
    -- Leave a physical-pixel safety margin across the fill axis, and a smaller
    -- margin at segment joins. Keep both axes inside even when scaled.
    local xInset = pixel * (vert and 0.75 or 0.25)
    local yInset = pixel * (vert and 0.25 or 0.75)
    if layer.xInset ~= xInset or layer.yInset ~= yInset then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", owner, "TOPLEFT", xInset, -yInset)
        frame:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", -xInset, yInset)
        layer.xInset, layer.yInset = xInset, yInset
    end
    frame:SetFrameLevel(level)
    layer.paint:SetFrameLevel(level)
    layer.vert, layer.rev = vert, rev
    if plain then
        local span = upper - lower
        layer.lo = math.max(0, math.min(1, (remaining - lower) / span))
        layer.hi = math.max(0, math.min(1, (current - lower) / span))
        if layer.current then layer.current:Hide(); layer.remaining:Hide() end
        if layer.hi <= layer.lo then frame:Hide(); return false end
    else
        layer.lo, layer.hi = nil, nil
        if not layer.current then
            local function Driver()
                local sb = CreateFrame("StatusBar", nil, frame)
                sb:SetAllPoints(frame)
                sb:SetStatusBarTexture(WHITE)
                EllesmereUI.PP.DisablePixelSnap(sb:GetStatusBarTexture())
                sb:SetStatusBarColor(1, 1, 1, 0)
                return sb
            end
            layer.current, layer.remaining = Driver(), Driver()
        end
        local c, rem = layer.current, layer.remaining
        local dir = vert and "VERTICAL" or "HORIZONTAL"
        c:SetOrientation(dir); rem:SetOrientation(dir)
        c:SetReverseFill(rev); rem:SetReverseFill(rev)
        c:SetMinMaxValues(lower, upper); rem:SetMinMaxValues(lower, upper)
        c:SetValue(current); rem:SetValue(remaining)
        c:Show(); rem:Show()
    end
    if layer.mask ~= mask then
        if layer.mask then layer.fill:RemoveMaskTexture(layer.mask) end
        if mask then layer.fill:AddMaskTexture(mask) end
        layer.mask = mask
    end
    layer.ready = true
    frame:Show()
    LayoutSpan(layer, frame:GetWidth(), frame:GetHeight())
    return true
end

-- Stay above the resource fill (including active threshold bands), but below
-- the row's separator and stock bevel. The old fixed +12/+1 covered chrome.
local function PipLevel(pip)
    local level = pip:GetFrameLevel() + 1
    local function Above(bar)
        if bar and bar:IsShown() then level = math.max(level, bar:GetFrameLevel() + 1) end
    end
    Above(pip._secretBar); Above(pip._secretThreshBar); Above(pip._bandResetBar)
    if pip._bandBars then
        for i = 1, #pip._bandBars do Above(pip._bandBars[i]) end
    end
    local row = pip:GetParent()
    local function Below(chrome)
        if chrome and chrome:IsShown() then level = math.min(level, chrome:GetFrameLevel() - 1) end
    end
    Below(row._erbSep); Below(row._blizzShadeFrame)
    return math.max(pip:GetFrameLevel(), level)
end

local function ShowPips(h, ptype, cost)
    local pips, n, orientation = h.cb.Pips()
    if not pips or not n or n < 1 then Hide(h); return end
    local scale = UnitPowerDisplayMod(ptype)
    if issecretvalue(scale) or type(scale) ~= "number" or scale < 1 then Hide(h); return end
    local current = UnitPower("player", ptype, true)
    local remaining = UnitPowerAfterPredictedCost("player", ptype, true)
    if type(current) ~= "number" or type(remaining) ~= "number" then Hide(h); return end
    local plain = not issecretvalue(current) and not issecretvalue(remaining)
    local r, g, b, a = h.cb.Color(h.bar)
    h.pipLayers = h.pipLayers or {}
    local vert = orientation ~= "HORIZONTAL"
    local rev = vert and orientation ~= "VERTICAL_UP"
    for i = 1, n do
        local pip = pips[i]
        local spending = not plain or math.min(i * scale, current) > math.max((i - 1) * scale, remaining)
        if spending and pip and pip:IsShown() then
            local layer = h.pipLayers[i]
            if not layer then
                layer = CreateSpan(pip, pip:GetParent())
                h.pipLayers[i] = layer
            end
            if SetSpan(layer, pip, (i - 1) * scale, i * scale, current, remaining,
                vert, rev, PipLevel(pip), pip._blizzMask, plain) then
                OverlayColor(h, layer.fill, true, r, g, b, a)
            end
        elseif h.pipLayers[i] then h.pipLayers[i].frame:Hide() end
    end
    for i, layer in pairs(h.pipLayers) do
        if i > n then layer.frame:Hide() end
    end
    h.drawn = castSeq
    PredictText(h, ptype, remaining, scale)
end

local function ShowNativeBar(h, ptype)
    local power = h.bar
    local current = UnitPower("player", ptype)
    local remaining = UnitPowerAfterPredictedCost("player", ptype)
    local upper = UnitPowerMax("player", ptype)
    if type(current) ~= "number" or type(remaining) ~= "number" or type(upper) ~= "number" then Hide(h); return end
    local plain = not issecretvalue(current) and not issecretvalue(remaining) and not issecretvalue(upper)
    if not issecretvalue(upper) and upper <= 0 then Hide(h); return end
    local layer = h.nativeLayer
    if not layer then
        layer = CreateSpan(power, power:GetParent())
        h.nativeLayer = layer
    end
    local vert = power:GetOrientation() == "VERTICAL"
    local rev = power:GetReverseFill() and true or false
    local mask = h.cb.Mask and h.cb.Mask(power)
    if SetSpan(layer, power, 0, upper, current, remaining, vert, rev,
        power:GetFrameLevel() + 1, mask, plain) then
        local r, g, b, a = h.cb.Color(power)
        -- Keep the continuous bar's texture, but never use its moving fill
        -- corners for positioning. Re-seat the path when the gradient turns off.
        local pfill = power:GetStatusBarTexture()
        local path = pfill and pfill:GetTexture() or WHITE
        local cfg = h.cb.Settings()
        local gradient = cfg and cfg.powerCostGradientEnabled and true or false
        if layer.path ~= path or layer.gradient ~= gradient then
            layer.fill:SetTexture(path)
            EllesmereUI.PP.DisablePixelSnap(layer.fill)
            layer.path, layer.gradient = path, gradient
        end
        OverlayColor(h, layer.fill, false, r, g, b, a)
    end
    h.drawn = castSeq
    PredictText(h, ptype)
end

local function Show(h)
    local power, seg, cb = h.bar, h.seg, h.cb
    h.drawn = nil
    local ptype = cb.PowerType(power)
    if issecretvalue(ptype) or type(ptype) ~= "number" then Hide(h); return end
    local cost
    if NATIVE then cost = UnitPredictedPowerCost("player", ptype)
    elseif ptype == MANA then cost = CastCost() end
    if type(cost) == "nil" or (not issecretvalue(cost) and (not cost or cost <= 0)) then
        Hide(h); return
    end
    if cb.Pips then ShowPips(h, ptype, cost); return end
    if NATIVE and cb.Settings then ShowNativeBar(h, ptype); return end
    local pfill = power:GetStatusBarTexture()
    if not pfill then Hide(h); return end
    if not seg then
        local clip = CreateFrame("Frame", nil, power)
        clip:SetAllPoints(power)
        clip:SetClipsChildren(true)
        seg = CreateFrame("StatusBar", nil, clip)
        h.seg = seg
    end
    local level = power:GetFrameLevel() + 1
    seg:GetParent():SetFrameLevel(level)
    seg:SetFrameLevel(level)
    -- Same texture as the bar's fill (a swap mints a new segment fill object).
    local path = pfill:GetTexture() or WHITE
    if h.texPath ~= path then
        h.texPath = path
        seg:SetStatusBarTexture(path)
        local fill = seg:GetStatusBarTexture()
        if fill then
            EllesmereUI.PP.DisablePixelSnap(fill)
        end
    end
    local fill = seg:GetStatusBarTexture()
    local mask = cb.Mask and cb.Mask(power) or nil
    if fill then
        -- AddMaskTexture is additive: the mask the last draw seated comes
        -- off first (a no-op on a new fill object), then the current one.
        if h.mask then pcall(fill.RemoveMaskTexture, fill, h.mask) end
        if mask then pcall(fill.AddMaskTexture, fill, mask) end
    end
    h.mask = mask
    -- Two points on the fill's leading edge span the bar's thickness; the
    -- segment runs the bar's full length from there and fills back over the
    -- fill (reverse of the bar's own direction), clipped at the bar's end.
    local rev = power:GetReverseFill() and true or false
    local vert = power:GetOrientation() == "VERTICAL"
    local rot = power:GetRotatesTexture() and true or false
    seg:ClearAllPoints()
    if vert then
        if rev then
            seg:SetPoint("BOTTOMLEFT", pfill, "BOTTOMLEFT", 0, 0)
            seg:SetPoint("BOTTOMRIGHT", pfill, "BOTTOMRIGHT", 0, 0)
        else
            seg:SetPoint("TOPLEFT", pfill, "TOPLEFT", 0, 0)
            seg:SetPoint("TOPRIGHT", pfill, "TOPRIGHT", 0, 0)
        end
        seg:SetHeight(power:GetHeight())
    else
        if rev then
            seg:SetPoint("TOPLEFT", pfill, "TOPLEFT", 0, 0)
            seg:SetPoint("BOTTOMLEFT", pfill, "BOTTOMLEFT", 0, 0)
        else
            seg:SetPoint("TOPRIGHT", pfill, "TOPRIGHT", 0, 0)
            seg:SetPoint("BOTTOMRIGHT", pfill, "BOTTOMRIGHT", 0, 0)
        end
        seg:SetWidth(power:GetWidth())
    end
    seg:SetOrientation(vert and "VERTICAL" or "HORIZONTAL")
    seg:SetRotatesTexture(rot)
    seg:SetReverseFill(not rev)
    local r, g, b, a = cb.Color(power)
    seg:SetStatusBarColor(r, g, b, a)
    seg:SetMinMaxValues(0, UnitPowerMax("player", ptype))
    seg:SetValue(cost)
    seg:Show()
    h.drawn = castSeq
    h.pfill, h.rev, h.vert, h.rot = pfill, rev, vert, rot
    h.r, h.g, h.b, h.a = r, g, b, a
end

-- True when a repeat Attach must draw the cast again: this cast is not the
-- one drawn, or an input of that draw moved (the bar's fill object or
-- texture, its direction or level, the color, the mask).
local function Stale(h)
    if NATIVE and h.cb.Settings then return true end
    if h.cb.Pips then return true end
    if h.drawn ~= castSeq or not h.seg or not h.seg:IsShown() then return true end
    local bar, cb = h.bar, h.cb
    local pfill = bar:GetStatusBarTexture()
    if pfill ~= h.pfill or (pfill:GetTexture() or WHITE) ~= h.texPath
       or (bar:GetReverseFill() and true or false) ~= h.rev
       or (bar:GetOrientation() == "VERTICAL") ~= h.vert
       or (bar:GetRotatesTexture() and true or false) ~= h.rot
       or bar:GetFrameLevel() + 1 ~= h.seg:GetFrameLevel()
       or (cb.Mask and cb.Mask(bar) or nil) ~= h.mask then
        return true
    end
    local r, g, b, a = cb.Color(bar)
    return r ~= h.r or g ~= h.g or b ~= h.b or a ~= h.a
end

local function HideAll()
    for _, h in pairs(hosts) do
        Hide(h)
    end
end

local function OnEvent(_, event, _, guid, spellID)
    -- A form change mid-cast (mana returns) draws the cast on the new type.
    if event == "UNIT_DISPLAYPOWER" or (NATIVE and (event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER" or event == "UNIT_SPELLCAST_DELAYED")) then
        if type(castGUID) ~= "nil" then
            local powerEvent = event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER"
            for _, h in pairs(hosts) do
                local token = powerEvent and h.cb.PowerToken and h.cb.PowerToken()
                if h.bar:IsVisible() and (not token or issecretvalue(guid) or type(guid) ~= "string" or token == guid) then Show(h) end
            end
        end
        return
    end
    if event == "UNIT_SPELLCAST_START" then
        -- Casting from a form fires a second START with no castGUID: take the
        -- running cast's ID so its own end event still clears it. A START
        -- that names no running cast leaves the stored one as it is.
        if type(guid) == "nil" then
            guid = select(7, UnitCastingInfo("player"))
            if type(guid) == "nil" then return end
        end
        castGUID, castSpell, costRead = guid, spellID, false
        castSeq = castSeq + 1
        for _, h in pairs(hosts) do
            if h.bar:IsVisible() then Show(h) end
        end
        return
    end
    local cur = castGUID
    if type(cur) == "nil" then return end
    -- The stored cast's own end clears it. Another cast's end event (an instant
    -- or a failed press during it) keeps the segment while a cast is still
    -- running; a secret GUID is never compared and takes the same test.
    if (issecretvalue(guid) or issecretvalue(cur) or guid ~= cur)
       and type((UnitCastingInfo("player"))) ~= "nil" then
        return
    end
    castGUID, castSpell, castCost = nil, nil, nil
    HideAll()
end

-- Cast events are heard while at least one attached host bar is visible;
-- when the last one hides or detaches they are dropped along with the cast.
local function Listen()
    local on = false
    for _, h in pairs(hosts) do
        if h.bar:IsVisible() then on = true; break end
    end
    if on == listening then return end
    listening = on
    if on then
        for i = 1, #EVENTS do ev:RegisterUnitEvent(EVENTS[i], "player") end
        -- Heard from mid-cast on (a host that attaches when a form drop
        -- brings mana back): the cast already running is the one drawn.
        local _, _, _, _, _, _, id, _, sid = UnitCastingInfo("player")
        if type(id) ~= "nil" then
            castGUID, castSpell, costRead = id, sid, false
            castSeq = castSeq + 1
        end
    else
        ev:UnregisterAllEvents()
        castGUID, castSpell, castCost = nil, nil, nil
        HideAll()
    end
end

-- Hooked once on each host bar (our own StatusBars). A bar that is not
-- attached returns at once; a bar shown mid-cast draws the cast.
local function OnHostShow(bar)
    local h = built[bar]
    if hosts[h.key] == h then
        Listen()
        if type(castGUID) ~= "nil" then Show(h) end
    end
end

local function OnHostHide(bar)
    local h = built[bar]
    if hosts[h.key] == h then Hide(h); Listen() end
end

-- A resize during a cast (a style pass, a scale change) keeps the segment's
-- length in step with the bar.
local function OnHostSize(bar, w, hgt)
    local h = built[bar]
    local seg = h.seg
    if seg and hosts[h.key] == h and seg:IsShown() then
        if h.vert then seg:SetHeight(hgt) else seg:SetWidth(w) end
    end
end

-- The host's option is on and its bar can show. cb is the host's callback
-- table (see the header). Visibility edges after the first attach reach
-- Listen through the bar's OnShow/OnHide.
function SCP.Attach(key, bar, cb)
    local h = built[bar]
    if not h then
        if not ev then
            ev = CreateFrame("Frame")
            ev:SetScript("OnEvent", OnEvent)
        end
        h = { bar = bar }
        built[bar] = h
        bar:HookScript("OnShow", OnHostShow)
        bar:HookScript("OnHide", OnHostHide)
        bar:HookScript("OnSizeChanged", OnHostSize)
    end
    local old = hosts[key]
    local fresh = old ~= h or h.cb ~= cb
    if fresh then
        if old and old ~= h then Hide(old) end
        h.cb, h.key = cb, key
        hosts[key] = h
        Listen()
    end
    -- A cast already in flight is laid out again when this attach is new or
    -- the rebuild behind it moved an input of the last draw.
    if type(castGUID) ~= "nil" and bar:IsVisible() and (fresh or Stale(h)) then Show(h) end
end

function SCP.Detach(key)
    local h = hosts[key]
    if not h then return end
    hosts[key] = nil
    Hide(h)
    Listen()
end
