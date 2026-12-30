if EUI_CLIENT_BLOCKED then return end
-------------------------------------------------------------------------------
-- Persistent, event-driven reminders for permanent combat pets. Retail only;
-- the QoL profile owns settings and Unlock Mode owns the position.
-------------------------------------------------------------------------------
local _, ns = ...
local EllesmereUI = _G.EllesmereUI
if EllesmereUI.IS_FOREVER then return end

local UNLOCK_KEY = "EUI_PetStatusText"
local BOX_W, BOX_H = 260, 40
local SACRIFICE_TALENT, SACRIFICE_AURA = 108503, 196099
local FELGUARD_SPELL, DEMONOLOGY_SPEC = 30146, 266
local DEFAULTS = {
    enabled = false, size = 22, font = "__global", outline = "OUTLINE", shadow = false,
    missing = true, dead = true, passive = true, sacrifice = true, wrong = false,
    missingText = "PET MISSING", deadText = "PET DEAD",
    passiveText = "PET PASSIVE", sacrificeText = "SACRIFICE PET", wrongText = "WRONG PET",
    missingColor = { r = 1, g = 0.82, b = 0 },
    deadColor = { r = 1, g = 0.2, b = 0.2 },
    passiveColor = { r = 1, g = 0.65, b = 0.15 },
    sacrificeColor = { r = 1, g = 0.82, b = 0 },
    wrongColor = { r = 1, g = 0.65, b = 0.15 },
}
local PET_CLASSES = {
    HUNTER = { spell = 883 },
    WARLOCK = { spell = 688 },
    DEATHKNIGHT = { spell = 46584, spec = 252 },
    MAGE = { spell = 31687, spec = 64 },
}
local _, playerClass = UnitClass("player")
local petInfo = PET_CLASSES[playerClass]
local db, anchor, text, ev, pending
local enabled, preview, trackedDead, registered = false, false, false, false
local lastDeadState
local issecretvalue = issecretvalue or function() return false end

local function Profile()
    if not db then db = EllesmereUI.Lite.NewDB("EllesmereUIQoLDB") end
    return db.profile
end

local function Get(key)
    local t = Profile().petStatusText
    local v = t and t[key]
    if v ~= nil then return v end
    local default = DEFAULTS[key]
    if type(default) == "string" and key:sub(-4) == "Text" then
        return EllesmereUI.L(default)
    end
    return default
end

local function Settings()
    local p = Profile()
    if not p.petStatusText then p.petStatusText = {} end
    return p.petStatusText
end

-- Do not branch on an unreadable unit value, including a secret boolean.
local function PlainBool(v)
    if issecretvalue(v) or type(v) ~= "boolean" then return nil end
    return v
end

local function Known(id)
    if not (C_SpellBook and C_SpellBook.IsSpellKnown) then return nil end
    local known = PlainBool(C_SpellBook.IsSpellKnown(id))
    if known == true then return true end
    if C_SpellBook.IsSpellInSpellBook then
        local inBook = PlainBool(C_SpellBook.IsSpellInSpellBook(id, Enum.SpellBookSpellBank.Player, false))
        if inBook == true then return true end
        if inBook == nil then return nil end
    end
    return known
end

local function SacrificeAura()
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
    local aura = C_UnitAuras.GetPlayerAuraBySpellID(SACRIFICE_AURA)
    if issecretvalue(aura) then return nil end
    if type(aura) == "table" then return true end
    -- A restricted lookup may return no values even with the aura present.
    -- Never interpret such a miss as proof that sacrifice is needed.
    if C_Secrets and C_Secrets.ShouldSpellAuraBeSecret then
        if PlainBool(C_Secrets.ShouldSpellAuraBeSecret(SACRIFICE_AURA)) ~= false then return nil end
    elseif C_Secrets and C_Secrets.ShouldAurasBeSecret then
        if PlainBool(C_Secrets.ShouldAurasBeSecret()) ~= false then return nil end
    end
    return false
end

local function ReadDead()
    local exists = PlainBool(UnitExists("pet"))
    if exists == nil then return nil, nil end
    if not exists then return false, trackedDead end
    local dead = PlainBool(UnitIsDeadOrGhost("pet"))
    if dead ~= nil then trackedDead = dead end
    return true, dead
end

local function Passive()
    -- Match the pet command itself, not the token flag or visibility of the
    -- pet bar. The EUI pet bar can be hidden while the command is still active.
    for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
        local name, texture, _, active = GetPetActionInfo(i)
        local passiveName = not issecretvalue(name) and type(name) == "string"
            and (name == "PET_MODE_PASSIVE" or name == PET_MODE_PASSIVE)
        local passiveTexture = not issecretvalue(texture) and texture == "PET_PASSIVE_TEXTURE"
        if passiveName or passiveTexture then
            return PlainBool(active)
        end
    end
end

local function WrongPet(spec)
    if playerClass ~= "WARLOCK" or spec ~= DEMONOLOGY_SPEC or not Get("wrong") then return false end
    if Known(FELGUARD_SPELL) ~= true then return false end
    local _, family = UnitCreatureFamily("pet")
    if issecretvalue(family) or type(family) ~= "number" or family <= 0 then return false end
    -- Same numeric family IDs used by Aura Buff Reminders, including the
    -- cosmetic Wrathguard variant. Do not rely on localized demon names.
    return family ~= 29 and family ~= 104
end

local function Status()
    if not petInfo then return end
    if PlainBool(IsMounted()) ~= false or PlainBool(UnitOnTaxi("player")) ~= false
       or PlainBool(UnitInVehicle("player")) ~= false or PlainBool(UnitHasVehicleUI("player")) ~= false
       or PlainBool(UnitIsDeadOrGhost("player")) ~= false then return end
    local index = C_SpecializationInfo.GetSpecialization()
    if issecretvalue(index) or type(index) ~= "number" or index <= 0 then return end
    local spec = C_SpecializationInfo.GetSpecializationInfo(index)
    if issecretvalue(spec) or type(spec) ~= "number" then return end
    if petInfo.spec and spec ~= petInfo.spec then return end
    -- Match the Retail pet-capable Marksmanship talent used by Aura Buff Reminders.
    if playerClass == "HUNTER" and spec == 254 and Known(1223323) ~= true then return end

    local sacrifice = false
    if playerClass == "WARLOCK" then
        sacrifice = Known(SACRIFICE_TALENT)
        if sacrifice == nil then return end
        if sacrifice then
            local aura = SacrificeAura()
            if aura == nil then return end
            if aura then trackedDead = false; return end
        end
    end
    local exists, dead = ReadDead()
    if exists then lastDeadState = dead else lastDeadState = nil end
    if exists == nil or dead == nil then return end
    if sacrifice then
        -- The talent changes the desired end state. A living demon without the
        -- buff needs sacrifice, not a passive-pet warning. A lost/dead demon
        -- without the buff needs a summon before it can be sacrificed.
        if exists and not dead then return "sacrifice" end
        return "missing"
    end
    -- Summon-spell eligibility matters for a missing pet, not for the
    -- posture of a living pet (e.g. a different learned Warlock summon).
    if not exists and Known(petInfo.spell) ~= true
       and not (playerClass == "WARLOCK" and spec == DEMONOLOGY_SPEC and Known(FELGUARD_SPELL) == true) then return end
    if dead then return "dead" end
    if not exists then return "missing" end
    if WrongPet(spec) then return "wrong" end
    if Get("passive") and Passive() == true then return "passive" end
end

local function ApplyPos()
    if not anchor then return end
    local pos = Get("pos")
    anchor:ClearAllPoints()
    if pos then
        anchor:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x, pos.y)
    else
        anchor:SetPoint("CENTER", UIParent, "CENTER", 0, -100)
    end
end

local function Paint(key)
    if not key then text:Hide(); return end
    local message, color = Get(key .. "Text"), Get(key .. "Color")
    text:SetText(message)
    text:SetTextColor(color.r, color.g, color.b)
    text:Show()
end

local function Update()
    if not enabled or not anchor then return end
    if preview then Paint("missing"); return end
    -- A client API changing its secrecy contract must not freeze an old alert.
    local ok, key = pcall(Status)
    if not ok or not key or not Get(key) then text:Hide(); return end
    Paint(key)
end

local function Flush()
    pending = nil
    Update()
end

local function Queue()
    if enabled and not pending then pending = C_Timer.NewTimer(0.15, Flush) end
end

local function RefreshAuraEvent()
    if playerClass ~= "WARLOCK" then return end
    local ok, known = pcall(Known, SACRIFICE_TALENT)
    if ok and known == true then
        ev:RegisterUnitEvent("UNIT_AURA", "player")
    else
        ev:UnregisterEvent("UNIT_AURA")
    end
end

local function OnEvent(_, event)
    if event == "PLAYER_SPECIALIZATION_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        trackedDead, lastDeadState = false, nil
        RefreshAuraEvent()
    elseif event == "SPELLS_CHANGED" or event == "TRAIT_CONFIG_UPDATED" then
        RefreshAuraEvent()
    elseif event == "UNIT_HEALTH" then
        -- Health traffic can be frequent. Only a change in death state needs
        -- a new reminder evaluation; capture death before UNIT_PET removes it.
        local ok, exists, dead = pcall(ReadDead)
        if not ok then dead = nil end
        if not exists then dead = nil end
        if lastDeadState == dead then return end
        lastDeadState = dead
    elseif event == "UNIT_PET" then
        local ok, _, dead = pcall(ReadDead)
        if ok then lastDeadState = dead else lastDeadState = nil end
    end
    Queue()
end

local function OnUnlock(active)
    preview = active == true
    Update()
end

-- Compare both profiles even if only one has registered its live mover.
EllesmereUI._compareUnlockElements = EllesmereUI._compareUnlockElements or {}
EllesmereUI._compareUnlockElements.PetStatusText = function()
    local root = EllesmereUI.CompareProfileRoot()
    local profile = db and db.profile or root and root.addons and root.addons.EllesmereUIQoL
    local opts = profile and profile.petStatusText
    if not opts or opts.enabled ~= true then return { { key = UNLOCK_KEY, off = true } } end
    local pos = opts.pos
    return { { key = UNLOCK_KEY, label = "Pet Status Text", own = true, w = BOX_W, h = BOX_H,
        point = pos and pos.point or "CENTER", relPoint = pos and (pos.relPoint or pos.point) or "CENTER",
        x = pos and pos.x or 0, y = pos and pos.y or -100 } }
end

local function RegisterMover()
    if registered then return end
    registered = true
    EllesmereUI:RegisterUnlockElements({ EllesmereUI.MakeUnlockElement({
        key = UNLOCK_KEY, label = "Pet Status Text", group = "Quality of Life", order = 731,
        noResize = true,
        isHidden = function() return Get("enabled") ~= true end,
        getFrame = function() return enabled and anchor or nil end,
        getSize = function() return BOX_W, BOX_H end,
        savePos = function(_, point, relPoint, x, y)
            if not point then return end
            Settings().pos = { point = point, relPoint = relPoint or point, x = x, y = y }
            if not EllesmereUI._unlockActive then ApplyPos() end
        end,
        loadPos = function()
            local pos = Get("pos")
            if pos then return { point = pos.point, relPoint = pos.relPoint or pos.point, x = pos.x, y = pos.y } end
        end,
        clearPos = function()
            local t = Profile().petStatusText
            if t then t.pos = nil end
            ApplyPos()
        end,
        applyPos = ApplyPos,
    }) }, "EllesmereUIQoL")
end

local function Build()
    anchor = CreateFrame("Frame", nil, UIParent)
    anchor:SetSize(BOX_W, BOX_H)
    anchor:SetFrameStrata("HIGH")
    anchor:EnableMouse(false)
    text = anchor:CreateFontString(nil, "OVERLAY")
    text:SetPoint("CENTER")
    text:Hide()
    ev = CreateFrame("Frame")
    ev:SetScript("OnEvent", OnEvent)
    ApplyPos()
    RegisterMover()
end

local function Style()
    local key, outline = Get("font"), Get("outline")
    local path = key == "__global" and EllesmereUI.GetFontPath("extras") or EllesmereUI.ResolveFontName(key)
    local flags = (outline == "OUTLINE" and EllesmereUI.SlugFlag("OUTLINE, SLUG"))
        or (outline == "THICKOUTLINE" and EllesmereUI.SlugFlag("THICKOUTLINE, SLUG")) or ""
    EllesmereUI.PrimeFontShadow(text, Get("shadow") == true)
    text:SetFont(path, Get("size"), flags)
end

local function StartEvents()
    ev:RegisterUnitEvent("UNIT_PET", "player")
    ev:RegisterUnitEvent("UNIT_HEALTH", "pet")
    ev:RegisterUnitEvent("UNIT_FLAGS", "pet")
    ev:RegisterUnitEvent("PLAYER_SPECIALIZATION_CHANGED", "player")
    ev:RegisterUnitEvent("UNIT_ENTERED_VEHICLE", "player")
    ev:RegisterUnitEvent("UNIT_EXITED_VEHICLE", "player")
    RefreshAuraEvent()
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
    ev:RegisterEvent("PLAYER_DEAD")
    ev:RegisterEvent("PLAYER_ALIVE")
    ev:RegisterEvent("PLAYER_UNGHOST")
    ev:RegisterEvent("SPELLS_CHANGED")
    ev:RegisterEvent("TRAIT_CONFIG_UPDATED")
    ev:RegisterEvent("PET_BAR_UPDATE")
    ev:RegisterEvent("PET_BAR_UPDATE_USABLE")
    ev:RegisterEvent("PET_UI_UPDATE")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
end

local function Refresh()
    local want = Get("enabled") == true
    if want then
        local wasEnabled = enabled
        enabled = true
        if not anchor then Build() end
        Style()
        anchor:Show()
        if not EllesmereUI._unlockActive then
            ApplyPos()
            if EllesmereUI.ReapplyOwnAnchor then EllesmereUI.ReapplyOwnAnchor(UNLOCK_KEY) end
        end
        if not wasEnabled then
            trackedDead, lastDeadState = false, nil
            if petInfo then StartEvents() end
            EllesmereUI:RegisterUnlockModeListener(UNLOCK_KEY, OnUnlock)
        end
        Update()
    elseif enabled then
        enabled, preview, trackedDead, lastDeadState = false, false, false, nil
        if pending then pending:Cancel(); pending = nil end
        ev:UnregisterAllEvents()
        EllesmereUI:UnregisterUnlockModeListener(UNLOCK_KEY)
        anchor:Hide()
        text:Hide()
    end
end

ns.PST_Get = Get
ns.PST_Refresh = Refresh
EllesmereUI._applyPetStatusText = Refresh
function ns.PST_Set(key, value)
    Settings()[key] = value
    Refresh()
end
function ns.PST_Reset()
    Profile().petStatusText = nil
    if EllesmereUIDB.unlockAnchors then EllesmereUIDB.unlockAnchors[UNLOCK_KEY] = nil end
    Refresh()
    ApplyPos()
end
