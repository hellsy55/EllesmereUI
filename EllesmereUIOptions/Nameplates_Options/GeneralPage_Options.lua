if EUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (EllesmereUI_ClientGate.lua)
-------------------------------------------------------------------------------
--  Nameplates_Options\GeneralPage_Options.lua
--  Nameplates options: the General page, shown as the Extras tab
--  (BuildGeneralPage). Definitions only; the shared helpers come from
--  ns._NPO_OptEnv (filled by EUI_Nameplates_Options.lua).
-------------------------------------------------------------------------------
local ns = EllesmereUI._ModuleNS["EllesmereUINameplates"]
if not ns then return end  -- module disabled: no options page

-- The options page frame pool (EllesmereUI_FramePool.lua): frames made under a
-- pooled page part are handed back to the page's next build.
local CreateFrame = EllesmereUI._Pool.CreateFrame

---------------------------------------------------------------------------
--  General page (Spacing, Extra Aura Options, Extras); two-column DualRow layout where possible
---------------------------------------------------------------------------
local function BuildGeneralPage(pageName, parent, yOffset)
    local env = ns._NPO_OptEnv
    local DB, DBVal, defaults, GetNPOptOutline = env.DB, env.DBVal, env.defaults, env.GetNPOptOutline
    local npDispelGlowDesc, npPandemicGlowDesc, pcall, PP = env.npDispelGlowDesc, env.npPandemicGlowDesc, env.pcall, env.PP
    local RefreshAllAuras, SECTION_AURA, SECTION_ENEMY_NP, SECTION_MISC = env.RefreshAllAuras, env.SECTION_AURA, env.SECTION_ENEMY_NP, env.SECTION_MISC
    local SearchWords, SliderLabel, UpdatePreview = env.SearchWords, env.SliderLabel, env.UpdatePreview
    local W = EllesmereUI.Widgets
    local y = yOffset
    local _, h

    -- No preview on General tab
    EllesmereUI:ClearContentHeader()

    -- Enable per-row center divider for the dual-column layout
    parent._showRowDivider = true

    -----------------------------------------------------------------------
    --  ENEMY NAMEPLATE SPACING
    -----------------------------------------------------------------------
    _, h = W:SectionHeader(parent, SECTION_ENEMY_NP, y);  y = y - h

    local stackingRow
    stackingRow, h = W:DualRow(parent, y,
        { type="dropdown", text="Stacking Nameplates",
          values={ __placeholder = "..." }, order={ "__placeholder" },
          getValue=function() return "__placeholder" end,
          setValue=function() end },
        { type="slider", text="Stacked Nameplate Spacing",
          trackWidth=130,
          min=50, max=200, step=5,
          getValue=function() return DBVal("stackSpacingScale") or defaults.stackSpacingScale end,
          setValue=function(v)
            DB().stackSpacingScale = v
            ns.RefreshStackingBounds()
          end });  y = y - h

    -- Replace the placeholder dropdown with a multi-select checkbox dropdown; Enemy and Friendly stacking are independent toggles over the Midnight stacking bitfield. Friendly locks out while EUI isn't managing friendly plates (Blizzard owns that bit then).
    if not EllesmereUI._prebuilding then
        local leftRgn = stackingRow._leftRegion
        if leftRgn._control then leftRgn._control:Hide() end
        local stackItems = {
            { key = "enemy",    label = "Enemy Nameplates" },
            { key = "friendly", label = "Friendly Nameplates",
              lockedFn = function() return DBVal("showFriendlyPlayers") == false end },
        }
        local cbDD, cbDDRefresh = EllesmereUI.BuildVisOptsCBDropdown(
            leftRgn, 170, leftRgn:GetFrameLevel() + 2,
            stackItems,
            function(k)
                if k == "enemy" then return DBVal("stackingEnabled") ~= false end
                if k == "friendly" then return DBVal("stackingFriendly") == true end
                return false
            end,
            function(k, v)
                if k == "enemy" then DB().stackingEnabled = v
                elseif k == "friendly" then DB().stackingFriendly = v end
                ns.RefreshStackingMotion()
            end, nil, nil, nil, nil, nil, { undo = true })
        PP.Point(cbDD, "RIGHT", leftRgn, "RIGHT", -20, 0)
        leftRgn._control = cbDD
        EllesmereUI.RegisterWidgetRefresh(cbDDRefresh)
    end

    local hitboxRow
    hitboxRow, h = W:DualRow(parent, y,
        { type="slider", text="Hitbox Size X",
          min=50, max=250, step=5,
          getValue=function() return DBVal("hitboxScaleX") or defaults.hitboxScaleX end,
          setValue=function(v)
            DB().hitboxScaleX = v
            ns.RefreshHitboxSize()
          end },
        { type="slider", text="Hitbox Size Y",
          min=50, max=250, step=5,
          getValue=function() return DBVal("hitboxScaleY") or defaults.hitboxScaleY end,
          setValue=function(v)
            DB().hitboxScaleY = v
            ns.RefreshHitboxSize()
          end });  y = y - h

    local clickableCastBarCfg =
        { type="toggle", text="Clickable Cast Bar",
          getValue=function() return DBVal("clickableCastBar") == true end,
          setValue=function(v)
            DB().clickableCastBar = v
            ns.RefreshHitboxSize()
            -- An open hitbox overlay follows the new click area.
            if ns._hitboxOverlayShown and ns.SetHitboxOverlayShown then ns.SetHitboxOverlayShown(true) end
          end,
          tooltip="Extends the clickable hitbox of enemy nameplates down over the cast bar, so clicking the cast bar targets the unit.\n\nWhile this is on, Blizzard's own nameplates (friendly plates and names, including inside instances) sit lower." }

    -- Eyeball toggle on Hitbox Size X: translucent overlay on real enemy nameplates marking the clickable area, for visual slider tuning; runtime-only, auto-hides when the panel closes. None in the search pre-build: it indexes nothing, and the row is a stand-in there.
    if not EllesmereUI._prebuilding then
        local EYE_VISIBLE   = EllesmereUI.EYE_VISIBLE_ICON
        local EYE_INVISIBLE = EllesmereUI.EYE_INVISIBLE_ICON
        local leftRgn = hitboxRow._leftRegion
        local eyeBtn = CreateFrame("Button", nil, leftRgn)
        eyeBtn:SetSize(26, 26)
        eyeBtn:SetPoint("RIGHT", leftRgn._lastInline or leftRgn._control, "LEFT", -8, 0)
        eyeBtn:SetFrameLevel(leftRgn:GetFrameLevel() + 5)
        EllesmereUI.SetGlyphAlpha(eyeBtn, 0.4)
        leftRgn._lastInline = eyeBtn
        EllesmereUI.OrderInlineAddon(leftRgn, eyeBtn, "preview")
        local eyeTex = eyeBtn:CreateTexture(nil, "OVERLAY")
        eyeTex:SetAllPoints()
        local function RefreshEyeIcon()
            eyeTex:SetTexture(ns._hitboxOverlayShown and EYE_INVISIBLE or EYE_VISIBLE)
        end
        RefreshEyeIcon()
        eyeBtn:SetScript("OnClick", function()
            if ns.SetHitboxOverlayShown then ns.SetHitboxOverlayShown(not ns._hitboxOverlayShown) end
            RefreshEyeIcon()
        end)
        eyeBtn:SetScript("OnEnter", function(self)
            EllesmereUI.SetGlyphAlpha(self, 0.7)
            EllesmereUI.ShowWidgetTooltip(self, "Show/Hide Hitbox Overlay", { width = 175 })
        end)
        eyeBtn:SetScript("OnLeave", function(self)
            EllesmereUI.SetGlyphAlpha(self, 0.4)
            EllesmereUI.HideWidgetTooltip()
        end)
        -- Auto-hide the overlay when the options panel closes (hook once).
        if not ns._hitboxOverlayCloseHook and EllesmereUI._mainFrame then
            ns._hitboxOverlayCloseHook = true
            EllesmereUI._mainFrame:HookScript("OnHide", function()
                if ns._hitboxOverlayShown and ns.SetHitboxOverlayShown then
                    ns.SetHitboxOverlayShown(false)
                end
            end)
        end
    end

    -- Stacking Speed | Top/Bottom Screen Insets: CVars Blizzard restored in 12.1.5,
    -- so each slider exists only on a client that has its CVar. Stacking Speed
    -- remains a pure CVar passthrough; screen insets save to the nameplates
    -- profile when changed so they survive sessions. Unset insets leave the
    -- client's CVar untouched. Speed reads as a percent of the client's own
    -- default; the insets as a percent of the screen's height (raw values if
    -- the client's default is not a fraction).
    do
        local function CVarDefault(name) return tonumber(C_CVar.GetCVarDefault(name)) end
        -- Keep the left slot occupied even when CVars vary by client. The
        -- first available CVar (usually Stacking Speed) fills the right slot.
        local cvarRows = { clickableCastBarCfg }
        if C_CVar.GetCVarInfo("nameplateMotionSpeed") then
            cvarRows[#cvarRows + 1] = { type="slider", text="Stacking Speed",
                min=25, max=400, step=5,
                getValue=function()
                    local def, cur = CVarDefault("nameplateMotionSpeed"), tonumber(GetCVar("nameplateMotionSpeed"))
                    if not (def and def > 0 and cur) then return 100 end
                    return math.floor(cur / def * 100 + 0.5)
                end,
                setValue=function(v)
                    if InCombatLockdown() then return end
                    local def = CVarDefault("nameplateMotionSpeed")
                    if not (def and def > 0) then return end
                    ns.KeepNameplateCVar("nameplateMotionSpeed", def * v / 100)
                end }
        end
        if C_CVar.GetCVarInfo("nameplateTopInset") then
            local def = CVarDefault("nameplateTopInset")
            local frac = not def or def <= 1
            cvarRows[#cvarRows + 1] = { type="slider", text="Top Screen Inset",
                min=0, max=frac and 50 or math.max(100, math.ceil((def or 0) * 4)), step=1,
                getValue=function()
                    local cur = tonumber(GetCVar("nameplateTopInset")) or 0
                    if frac then return math.floor(cur * 100 + 0.5) end
                    return cur
                end,
                setValue=function(v)
                    if InCombatLockdown() then return end
                    local value = frac and v / 100 or v
                    if EllesmereUI.SetCVar("nameplateTopInset", value, "EllesmereUINameplates") then
                        DB()["nameplateTopInset"] = value
                    end
                end,
                tooltip="How far from the top of the screen nameplates stop. 0 lets them reach the edge." }
        end
        if C_CVar.GetCVarInfo("nameplateBottomInset") then
            local def = CVarDefault("nameplateBottomInset")
            local frac = not def or def <= 1
            cvarRows[#cvarRows + 1] = { type="slider", text="Bottom Screen Inset",
                min=0, max=frac and 50 or math.max(100, math.ceil((def or 0) * 4)), step=1,
                getValue=function()
                    local cur = tonumber(GetCVar("nameplateBottomInset")) or 0
                    if frac then return math.floor(cur * 100 + 0.5) end
                    return cur
                end,
                setValue=function(v)
                    if InCombatLockdown() then return end
                    local value = frac and v / 100 or v
                    if EllesmereUI.SetCVar("nameplateBottomInset", value, "EllesmereUINameplates") then
                        DB()["nameplateBottomInset"] = value
                    end
                end,
                tooltip="How far from the bottom of the screen nameplates stop. 0 lets them reach the edge." }
        end
        -- Pair the conditional CVars without introducing a blank row between
        -- Clickable Cast Bar and Stacking Speed; only the final row may be open.
        for i = 1, #cvarRows, 2 do
            _, h = W:DualRow(parent, y, cvarRows[i], cvarRows[i + 1] or EllesmereUI.BlankRowCfg());  y = y - h
        end
    end

    _, h = W:Spacer(parent, y, 20);  y = y - h

    -----------------------------------------------------------------------
    --  EXTRA AURA OPTIONS
    -----------------------------------------------------------------------
    _, h = W:SectionHeader(parent, SECTION_AURA, y);  y = y - h

    local maxDbfOriginal = DBVal("maxDebuffs") or defaults.maxDebuffs
    local maxDbfPendingPopup
    local maxDbfCfg =
        { type="slider", text="Max Debuffs", min=1, max=10, step=1,
          getValue=function() return DBVal("maxDebuffs") or defaults.maxDebuffs end,
          setValue=function(v)
            DB().maxDebuffs = v
            -- 12.1 containers raise/lower the group's frame cap live via SetAuraGroupMaxFrameCount inside the reload's cfg pass.
            if ns.NPC_ReloadAll then
                ns.NPC_ReloadAll()
                return
            end
            -- Legacy pools are sized at plate creation: show the reload popup once after the slider drag ends (debounced).
            if v ~= maxDbfOriginal then
                if maxDbfPendingPopup then maxDbfPendingPopup:Cancel() end
                maxDbfPendingPopup = C_Timer.NewTimer(0.5, function()
                    maxDbfPendingPopup = nil
                    if (DB().maxDebuffs or defaults.maxDebuffs) ~= maxDbfOriginal then
                        EllesmereUI:ShowConfirmPopup({
                            title = "Reload Required",
                            message = "Changing Max Debuffs requires a UI reload to take effect.",
                            confirmText = "Reload Now",
                            cancelText = "Later",
                            reload    = true,
                        })
                    end
                end)
            end
          end }
    local debuffRow1
        debuffRow1, h = W:DualRow(parent, y, maxDbfCfg,
        { type="toggle", text="Show Buff / Debuff Tooltips",
          tooltip="The plate behind a hovered icon will not highlight or take mouseover targeting.",
          getValue=function() return DBVal("showAuraTooltips") == true end,
          setValue=function(v)
            DB().showAuraTooltips = v
            if ns.NPC_ReloadAll then ns.NPC_ReloadAll() end
          end });  y = y - h
    -- Enemy Buff Filter (replaces the retired Show All Enemy Buffs toggle;
    -- npEnemyBuffFilter, default "important", "showall" on WoW Forever; the
    -- old key is an inert orphan). UNION semantics: Important = important OR
    -- dispellable (two engine groups); Dispellable = dispellable only; Show
    -- All = every buff; the removed "all" value reads back as important.
    -- The Dispel Glow never changes the filters -- it is just the style the
    -- dispellable group wears, so every shown dispellable buff glows when a
    -- style is set.
    local buffFilterDropdown = { type="dropdown", text="Enemy Buff Filter",
        tooltip = "Which enemy buffs show on nameplates. Important shows the buffs Blizzard flags for enemy nameplates plus anything dispellable; Only Dispellable shows just the buffs that can be dispelled, purged or soothed; Show All shows every buff. With a Dispel Glow style set, every dispellable buff shown glows.",
        values = { important = "Important", dispellable = "Only Dispellable", showall = "Show All" },
        order = { "important", "dispellable", "showall" },
        getValue = function()
            local m = DBVal("npEnemyBuffFilter")
            if m == "dispellable" or m == "showall" then return m end
            return "important"
        end,
        setValue = function(v)
            DB().npEnemyBuffFilter = v
            -- Applies live: RefreshAllAuras drives the container reload;
            -- its cfg pass re-drives both buff group filter strings and
            -- parks/unparks the plain remainder group.
            RefreshAllAuras()
            UpdatePreview()
            C_Timer.After(0, function() EllesmereUI:RefreshPage() end)
        end }

    _, h = W:SectionHeader(parent, "SOURCE NAME SETTINGS", y); y = y - h
    do
        local sourceCogBtn, sourceCogShow
        local sourceRow
        sourceRow, h = W:DualRow(parent, y,
            { type="toggle", text="Show Source Name",
              tooltip="Show the aura caster's name next to nameplate debuff icons. Names come from the game, not EUI nicknames.",
              getValue=function() return DBVal("debuffShowSourceName") == true end,
              setValue=function(v)
                  DB().debuffShowSourceName = v
                  if ns.NPC_ReloadAll then ns.NPC_ReloadAll() end
                  if not v and sourceCogShow and sourceCogShow._popupFrame then
                      sourceCogShow._popupFrame:Hide()
                  end
                  if sourceCogBtn and sourceCogBtn._euiCogState then sourceCogBtn._euiCogState() end
              end },
            buffFilterDropdown); y = y - h
        -- "Dispellable By Me" (retail only, off by default): narrows Important and Only Dispellable to your group's dispels.
        if not EllesmereUI.IS_FOREVER then
            EllesmereUI.BuildInlineCog(sourceRow._rightRegion, {
                disabled = function() return DBVal("npEnemyBuffFilter") == "showall" end,
                disabledTooltip = "Requires Enemy Buff Filter set to Important or Only Dispellable", rawTooltip = true,
                title = "Enemy Buff Filter",
                rows = {
                    { type = "toggle", label = "Dispellable By Me",
                      tooltip = "With Important or Only Dispellable, count only the buffs you or your group can dispel, purge or soothe as dispellable, instead of every dispellable buff.",
                      get = function() return DBVal("npEnemyBuffDispelByMe") == true end,
                      set = function(v)
                          DB().npEnemyBuffDispelByMe = v or nil
                          RefreshAllAuras()
                          UpdatePreview()
                      end },
                },
            })
        end

        sourceCogBtn, sourceCogShow = EllesmereUI.BuildInlineCog(sourceRow._leftRegion, {
            title = "Source Name Settings",
            disabled = function() return DBVal("debuffShowSourceName") ~= true end,
            disabledTooltip = "Enable Show Source Name to edit its settings.",
            rows = {
                { type="dropdown", label="Name Position",
                  values={ top="Top", bottom="Bottom", left="Left", right="Right",
                           topleft="Top Left", topright="Top Right", bottomleft="Bottom Left",
                           bottomright="Bottom Right", center="Center" },
                  order={ "top", "bottom", "left", "right", "topleft", "topright",
                          "bottomleft", "bottomright", "center" },
                  get=function() return DBVal("debuffSourceNamePosition") or "bottom" end,
                  set=function(v)
                      DB().debuffSourceNamePosition = v
                      if ns.NPC_ReloadAll then ns.NPC_ReloadAll() end
                  end },
                { type="slider", label="Name Font Size", min=6, max=30, step=1,
                  get=function() return DBVal("debuffSourceNameFontSize") or 11 end,
                  set=function(v)
                      DB().debuffSourceNameFontSize = v
                      if ns.NPC_ReloadAll then ns.NPC_ReloadAll() end
                  end },
                { type="slider", label="Name X-Offset", min=-100, max=100, step=1,
                  get=function() return DBVal("debuffSourceNameOffsetX") or 0 end,
                  set=function(v)
                      DB().debuffSourceNameOffsetX = v
                      if ns.NPC_ReloadAll then ns.NPC_ReloadAll() end
                  end },
                { type="slider", label="Name Y-Offset", min=-100, max=100, step=1,
                  get=function() return DBVal("debuffSourceNameOffsetY") or 0 end,
                  set=function(v)
                      DB().debuffSourceNameOffsetY = v
                      if ns.NPC_ReloadAll then ns.NPC_ReloadAll() end
                  end },
            },
        })
    end

    local GO = EllesmereUI.GlowOptions

    -- --- Pandemic Glow -------------------------------------------------
    -- Style with its color swatches and cog, the preview in the right half.
    -- Not on WoW Forever, which has no pandemic window (ns.NP_PANDEMIC_NONE).
    if not ns.NP_PANDEMIC_NONE then
    local panDesc = npPandemicGlowDesc
    local panRow
    panRow, h = W:DualRow(parent, y,
        GO.DropdownSpec(panDesc, "Pandemic Glow Style",
            "Show a glow on your debuffs while they can be refreshed without losing any duration."),
        { type="label", text="Pandemic Glow Preview" });  y = y - h
    GO.AttachInline(panRow._leftRegion, panDesc)

    if not EllesmereUI._prebuilding then
        -- A pandemic debuff of the player's class (Rip, Moonfire, Festering
        -- Wound, Vampiric Touch / Shadow Word: Pain, Agony, Rupture), any of
        -- them otherwise; the first the client knows from a random start.
        local BY_CLASS = {
            DRUID = { 1079, 8921 }, DEATHKNIGHT = { 194310 }, PRIEST = { 34914, 589 },
            WARLOCK = { 980 }, ROGUE = { 1943 },
        }
        local pool = BY_CLASS[select(2, UnitClass("player"))] or { 1079, 8921, 194310, 34914, 980, 1943 }
        local icon = 136197
        local start = math.random(#pool)
        for i = 0, #pool - 1 do
            local info = C_Spell.GetSpellInfo(pool[(start + i - 1) % #pool + 1])
            if info and info.iconID then icon = info.iconID; break end
        end
        local rightRgn = panRow._rightRegion
        GO.BuildPreview(rightRgn, panDesc, { anchor = rightRgn, point = "RIGHT", relPoint = "RIGHT", x = -20, icon = icon })
        -- The preview's label dims with it while no glow is picked.
        local previewLabel = rightRgn._label
        local function DimPreviewLabel()
            previewLabel:SetAlpha(GO.Renders(panDesc) and 1 or 0.3)
        end
        EllesmereUI.RegisterWidgetRefresh(DimPreviewLabel)
        DimPreviewLabel()

        -- Apply to all: the CDM pandemic sync (only while that module is loaded).
        if EllesmereUI.ApplyPandemicGlowToAll then
            EllesmereUI.BuildSyncIcon({
                region = panRow._leftRegion,
                tooltip = "Apply this pandemic glow to all CDM bars and tracking bars. A surface that can't show a style uses its closest match.",
                isSynced = function()
                    return EllesmereUI.IsPandemicGlowSyncedToAll(
                        EllesmereUI.PandemicPayloadFromNameplate(DB()), { skipNameplates = true })
                end,
                onClick = function()
                    EllesmereUI.ApplyPandemicGlowToAll(
                        EllesmereUI.PandemicPayloadFromNameplate(DB()), { skipNameplates = true })
                    C_Timer.After(0, function() EllesmereUI:RefreshPage() end)
                end,
           
                alwaysAvailable = true,
                multiApply = EllesmereUI.PandemicMultiApply({ skipNameplates = true },
                    function() return EllesmereUI.PandemicPayloadFromNameplate(DB()) end, function() C_Timer.After(0, function() EllesmereUI:RefreshPage() end) end),
            })
        end
    end
    end -- not NP_PANDEMIC_NONE

    -- --- Dispellable Buff Glow ----------------------------------------
    local dispelDesc = npDispelGlowDesc
    local dispelGlowDropdown = GO.DropdownSpec(dispelDesc, "Dispel Glow Style")
    -- Enemy Buff Filter (replaces the retired Show All Enemy Buffs toggle;
    -- npEnemyBuffFilter, default "important", "showall" on WoW Forever; the
    -- old key is an inert orphan). UNION semantics: Important = important OR
    -- dispellable (two engine groups); Dispellable = dispellable only; Show
    -- All = every buff; the removed "all" value reads back as important.
    -- On retail, the cog's Dispellable By Me narrows "dispellable" in
    -- Important and Dispellable to the group's own dispels.
    -- The Dispel Glow never changes the filters -- it is just the style the
    -- dispellable group wears, so every shown dispellable buff glows when a
    -- style is set.
    local buffFilterDropdown = { type="dropdown", text="Enemy Buff Filter",
        tooltip = "Important shows buffs Blizzard flags for enemy plates plus dispellable ones.",
        values = { important = "Important", dispellable = "Only Dispellable", showall = "Show All" },
        order = { "important", "dispellable", "showall" },
        getValue = function()
            local m = DBVal("npEnemyBuffFilter")
            if m == "dispellable" or m == "showall" then return m end
            return "important"
        end,
        setValue = function(v)
            DB().npEnemyBuffFilter = v
            -- Applies live: RefreshAllAuras drives the container reload;
            -- its cfg pass re-drives both buff group filter strings and
            -- parks/unparks the plain remainder group.
            RefreshAllAuras()
            UpdatePreview()
            C_Timer.After(0, function() EllesmereUI:RefreshPage() end)
        end }
    local dispelGlowRow
    dispelGlowRow, h = W:DualRow(parent, y,
        buffFilterDropdown, dispelGlowDropdown);  y = y - h

    GO.AttachInline(dispelGlowRow._rightRegion, dispelDesc)

    -- "Dispellable By Me" (retail only, off by default): Important and Only Dispellable count only your group's dispels.
    if not EllesmereUI.IS_FOREVER then
        EllesmereUI.BuildInlineCog(dispelGlowRow._leftRegion, {
            disabled = function() return DBVal("npEnemyBuffFilter") == "showall" end,
            disabledTooltip = "Requires Enemy Buff Filter set to Important or Only Dispellable", rawTooltip = true,
            title = "Enemy Buff Filter",
            rows = {
                { type = "toggle", label = "Dispellable By Me",
                  tooltip = "Counts only buffs you or your group can dispel.",
                  get = function() return DBVal("npEnemyBuffDispelByMe") == true end,
                  set = function(v)
                      DB().npEnemyBuffDispelByMe = v or nil
                      RefreshAllAuras()
                      UpdatePreview()
                  end },
            },
        })
    end

    _, h = W:Spacer(parent, y, 20);  y = y - h

    -----------------------------------------------------------------------
    --  EXTRAS
    -----------------------------------------------------------------------
    _, h = W:SectionHeader(parent, SECTION_MISC, y);  y = y - h

    -- Row 1: Scale Nameplate on Cast | Hide Enemy Name While Casting
    local exCastRow
    exCastRow, h = W:DualRow(parent, y,
        { type="slider", text="Scale Nameplate On Cast",
          trackWidth=110,
          min=50, max=200, step=5,
          getValue=function() return DBVal("castScale") or defaults.castScale end,
          setValue=function(v)
            DB().castScale = v
          end },
        { type="toggle", text="Hide Enemy Name While Casting",
          getValue=function() return DBVal("hideEnemyNameWhileCasting") == true end,
          setValue=function(v)
            DB().hideEnemyNameWhileCasting = v
            ns.RefreshAllSettings()
            UpdatePreview()
          end });  y = y - h
    -- "(Percent)" suffix on the cast scale slider
    if not EllesmereUI._prebuilding then
        local leftFrame = exCastRow._leftRegion
        if leftFrame then
            local suffixFS = leftFrame:CreateFontString(nil, "OVERLAY")
            suffixFS:SetFont(EllesmereUI.EXPRESSWAY, 11, GetNPOptOutline())
            suffixFS:SetTextColor(1, 1, 1, 0.35)
            local sliderLabel = SliderLabel(leftFrame, "Scale Nameplate On Cast")
            if sliderLabel then
                suffixFS:SetPoint("LEFT", sliderLabel, "RIGHT", 5, -1)
            else
                suffixFS:SetPoint("LEFT", leftFrame, "LEFT", 180, -1)
            end
            suffixFS:SetText(EllesmereUI.L("(Percent)"))
        end
    end

    -- Row 2: Name Raid Marker (target marker shown directly before the enemy name; size lives on inline cog) | Experimental: Cast Lockout as CC Icon.
    local nameRaidMarkerRow
    nameRaidMarkerRow, h = W:DualRow(parent, y,
        { type="toggle", text="Name Raid Marker",
          tooltip="Uses its own size, not the Core Positions raid marker slot.",
          getValue=function() return DBVal("nameRaidMarkerEnabled") == true end,
          setValue=function(v)
            DB().nameRaidMarkerEnabled = v
            ns.RefreshAllSettings()
            UpdatePreview()
            EllesmereUI:RefreshPage()
          end },
        { type = "toggle", text = "Experimental: Cast Lockout as CC Icon",
          tooltip = "The duration shown is a generic 4 seconds for all classes.",
          getValue = function() return DBVal("showCastLockoutAsCrowdControl") == true end,
          setValue = function(v)
              DB().showCastLockoutAsCrowdControl = v
              RefreshAllAuras()
          end });  y = y - h

    do
        local function nameRaidMarkerOff() return DBVal("nameRaidMarkerEnabled") ~= true end
        local rgn = nameRaidMarkerRow._leftRegion
        EllesmereUI.BuildInlineCog(rgn, {
            disabled = nameRaidMarkerOff,
            disabledTooltip = "Name Raid Marker",
            title = "Name Raid Marker",
            rows = {
                { type="slider", label="Size", min=6, max=32, step=1,
                  get=function() return DBVal("nameRaidMarkerSize") or defaults.nameRaidMarkerSize end,
                  set=function(v)
                    DB().nameRaidMarkerSize = v
                    ns.RefreshAllSettings()
                    UpdatePreview()
                  end },
            },
        })
    end

    -- Row 3: Out of Combat Opacity | Line of Sight Opacity
    _, h = W:DualRow(parent, y,
        { type="slider", text="Out of Combat Opacity",
          tooltip="Fades enemies not in combat with anyone. Your target is never faded.",
          min=0, max=100, step=1,
          getValue=function() return DBVal("outOfCombatAlpha") or 100 end,
          setValue=function(v)
            DB().outOfCombatAlpha = v
            if ns.NT_RefreshSetting then ns.NT_RefreshSetting() end
          end },
        -- Line of Sight Opacity: pure CVar passthrough (like Lag Tolerance). Nothing stored in our DB -- getValue reflects the live CVar, setValue only writes on slider move; combat-guarded, mirrors SetCVarSafe.
        { type="slider", text="Line of Sight Opacity",
          min=0, max=1, step=0.01,
          getValue=function() return tonumber(GetCVar("nameplateOccludedAlphaMult")) or 0 end,
          setValue=function(v)
            if InCombatLockdown() then return end
            EllesmereUI.SetCVar("nameplateOccludedAlphaMult", v, "EllesmereUINameplates")
          end });  y = y - h

    -- Row 4: Range Check (custom cutoff in the inline cog) | Out of Range Opacity
    local rangeCheckRow
    rangeCheckRow, h = W:DualRow(parent, y,
        { type="dropdown", text="Range Check",
          values={ disabled="Disabled", auto="Auto (Class/Spec)", custom="Custom" },
          order={ "disabled", "auto", "custom" },
          tooltip="Custom uses the range set in the cog beside this option.",
          getValue=function() return DBVal("outOfRangeMode") or defaults.outOfRangeMode end,
          setValue=function(v)
            local prev = DBVal("outOfRangeMode") or defaults.outOfRangeMode
            local function ApplyMode(mode)
                DB().outOfRangeMode = mode
                if mode == "custom" and DB().outOfRangeCustomRange == nil then
                    DB().outOfRangeCustomRange = EllesmereUI.Range_GetAttackCutoff()
                end
                if ns.RangeText_Apply then ns.RangeText_Apply() end
                EllesmereUI:RefreshPage()
            end
            -- Performance confirm on the disabled -> enabled edge only:
            -- the sweep range-checks every visible nameplate continuously.
            if prev == "disabled" and v ~= "disabled" then
                EllesmereUI:ShowConfirmPopup({
                    title = "Out of Range Opacity",
                    message = "This feature runs continuous range checks against every visible enemy nameplate. It is one of the more expensive features in EllesmereUI and can measurably increase CPU usage in crowded areas.",
                    confirmText = "Enable",
                    cancelText = "Cancel",
                    -- Enable records the pick as its own step; the click
                    -- itself wrote nothing.
                    undoOwnStep = true,
                    onConfirm = function()
                        EllesmereUI._UndoDo(rangeCheckRow._leftRegion, nil, nil, true, function()
                            if ns.RangeText_Apply then ns.RangeText_Apply() end
                        end, function() ApplyMode(v) end)
                    end,
                    onCancel = function() EllesmereUI:RefreshPage() end,
                })
                return
            end
            ApplyMode(v)
          end },
        { type="slider", text="Out of Range Opacity",
          min=0, max=100, step=1,
          disabled=function() return (DBVal("outOfRangeMode") or defaults.outOfRangeMode) == "disabled" end,
          disabledTooltip="Range Check: Auto or Custom",
          getValue=function() return DBVal("outOfRangeAlpha") or defaults.outOfRangeAlpha end,
          setValue=function(v)
            DB().outOfRangeAlpha = v
            if ns.RangeText_Apply then ns.RangeText_Apply() end
          end });  y = y - h

    -- Inline cog on Range Check: the custom cutoff lives here.
    do
        local function customOff()
            return (DBVal("outOfRangeMode") or defaults.outOfRangeMode) ~= "custom"
        end
        local rgn = rangeCheckRow._leftRegion
        EllesmereUI.BuildInlineCog(rgn, {
            disabled = customOff,
            disabledTooltip = "Range Check: Custom",
            title = "Range Check",
            rows = {
                { type="slider", label="Custom Range", min=5, max=50, step=5,
                  disabled=customOff,
                  disabledTooltip="Range Check: Custom",
                  get=function()
                      return DBVal("outOfRangeCustomRange") or EllesmereUI.Range_GetAttackCutoff()
                  end,
                  set=function(v)
                    DB().outOfRangeCustomRange = v
                    if ns.RangeText_Apply then ns.RangeText_Apply() end
                  end },
            },
        })
    end

    -- Row 5: Execute Pulse Glow | Hide Enemy Nameplates out of Combat
    _, h = W:DualRow(parent, y,
        { type="toggle", text="Execute Pulse Glow",
          tooltip="Pulses a red glow below 30% health.",
          getValue=function() return DBVal("lowHpGlow") == true end,
          setValue=function(v)
            DB().lowHpGlow = v
            ns.RefreshAllSettings()
          end },
        { type="toggle", text="Hide Enemy Nameplates out of Combat",
          tooltip="Same game setting as the Show Enemy Name Plates keybind.",
          getValue=function() return DBVal("hideEnemyPlatesOOC") == true end,
          setValue=function(v)
            DB().hideEnemyPlatesOOC = v
            if ns.ApplyOOCPlates then ns.ApplyOOCPlates() end
          end });  y = y - h

    -- Row 6: Minor Enemy Scale | Non-Elite Enemy Scale. Global Search also finds
    -- both by the section and the row they are known under.
    local function TypeScaleCfg(label, key, tip)
        SearchWords(label, SECTION_MISC, tip, "TARGET AND FOCUS EFFECTS", "Scale Target Nameplate")
        return { type="slider", text=label, tooltip=tip, trackWidth=110, min=25, max=125, step=5,
            getValue=function() return DBVal(key) or defaults[key] end,
            setValue=function(v)
                DB()[key] = v
                if ns.NP_RefreshTypeScaleSetting then ns.NP_RefreshTypeScaleSetting() end
            end }
    end
    _, h = W:DualRow(parent, y,
        TypeScaleCfg("Minor Enemy Scale (Percent)", "minorEnemyScale",
            "Applies to minor and trivial enemies."),
        TypeScaleCfg("Non-Elite Enemy Scale (Percent)", "nonEliteEnemyScale",
            "Applies to non-elite enemies in dungeons only."));  y = y - h

    local function HidePetsCfg(kind, label, key, cvar)
        return { type = "toggle", text = label,
            tooltip = "Hide these pet nameplates in and out of combat.",
            getValue = function()
                local show = DBVal(key)
                if show == nil then show = C_CVar.GetCVarBool(cvar) end
                return show ~= true
            end,
            setValue = function(hide)
                DB()[key] = not hide
                if ns.ApplyPetCVars then ns.ApplyPetCVars(kind) end
                if kind == "friendly" then
                    if ns.UpdateFriendlyNameplateSystem then ns.UpdateFriendlyNameplateSystem() end
                    if ns.NPO_FriendlyPreviewUpdate then ns.NPO_FriendlyPreviewUpdate() end
                end
            end }
    end
    _, h = W:DualRow(parent, y,
        HidePetsCfg("friendly", "Hide Friendly Pet Nameplates", "showFriendlyPets", "nameplateShowFriendlyPets"),
        HidePetsCfg("enemy", "Hide Enemy Pet Nameplates", "showEnemyPets", "nameplateShowEnemyPets"));  y = y - h

    -- Row 7: Show Enemy Pet Nameplates | the class option, if any. Hide Copies
    -- of Blood Plague (Blood Death Knight only) and Show Sunder Armor (WoW Forever
    -- warriors only) are not built at all for anyone else -- each only affects
    -- that class's debuff.
    local classCfg
    do
        local _, classFile = UnitClass("player")
        local specIdx = C_SpecializationInfo.GetSpecialization()
        local specID = specIdx and C_SpecializationInfo.GetSpecializationInfo(specIdx)
        if classFile == "DEATHKNIGHT" and specID == 250 then
            classCfg = { type="toggle", text="Hide Copies of Blood Plague",
                  tooltip="Shows one Blood Plague instead of one per copy.",
                  getValue=function() return DBVal("hideBloodPlagueCopies") ~= false end,
                  setValue=function(v)
                    DB().hideBloodPlagueCopies = v
                    if ns.NPC_ReloadAll then ns.NPC_ReloadAll() end
                  end }
        elseif EllesmereUI.IS_FOREVER and classFile == "WARRIOR" then
            classCfg = { type="toggle", text="Show Sunder Armor",
                  tooltip="Includes stacks applied by other warriors.",
                  getValue=function() return DBVal("showSunderArmor") == true end,
                  setValue=function(v)
                    DB().showSunderArmor = v
                    if ns.NPC_ReloadAll then ns.NPC_ReloadAll() end
                  end }
        end
    end
    SearchWords("Hide Enemy Pet Nameplates", SECTION_MISC, "Show Enemy Pet Nameplates", "OTHER NAMEPLATES")
    if classCfg then
        _, h = W:DualRow(parent, y, classCfg, EllesmereUI.BlankRowCfg());  y = y - h
    end

    -----------------------------------------------------------------------
    -- AUTO-ENABLE: every toggle is opt-in; the cog owns its environment rules.
    -----------------------------------------------------------------------
    _, h = W:Spacer(parent, y, 20); y = y - h
    _, h = W:SectionHeader(parent, "AUTO-ENABLE", y); y = y - h
    local modes = {
        { id="combat", label="Combat",
          tooltip="Automatically controls enemy and friendly nameplates, Blizzard friendly health bars, and Always Show Nameplates separately in and out of combat. Combat settings take priority over location-based rules.", items={
            { "enemyCombat", "Enemy Nameplates in Combat" },
            { "enemyOOC", "Enemy Nameplates out of Combat" },
            { "friendlyCombat", "Friendly Nameplates in Combat" },
            { "friendlyOOC", "Friendly Nameplates out of Combat" },
            { "healthCombat", "Hide Blizzard Healthbars in Combat" },
            { "healthOOC", "Hide Blizzard Healthbars out of Combat" },
            { "alwaysCombat", "Always Show Nameplates in Combat" },
            { "alwaysOOC", "Always Show Nameplates out of Combat" },
        } },
        { id="raidParty", label="Raid and Party",
          tooltip="Optionally hide enemy pet and totem nameplates in dungeons and raids. Outside those instances, the normal EUI nameplate preferences apply.", items={
            { "pets", "Hide Enemy Pets" }, { "totems", "Hide Enemy Totems" },
        } },
        { id="friendly", label="Friendly Nameplates",
          tooltip="Automatically show or hide friendly player nameplates in dungeons, raids, PvP, major cities, and the open world. Combat rules take priority while enabled." },
        { id="enemy", label="Enemy Nameplates",
          tooltip="Automatically show or hide enemy nameplates based on your location. Combat rules take priority while enabled." },
        { id="stacking", label="Stacking Nameplates",
          tooltip="Automatically enable or disable enemy nameplate stacking for each environment. When disabled, the manual EUI stacking preference is used." },
        { id="always", label="Always Show Nameplates",
          tooltip="Automatically change the Always Show Nameplates setting based on your location. Combat rules take priority while enabled." },
    }
    local areas = { { "party", "In Dungeons" } }
    if not EllesmereUI.IS_FOREVER then
        areas[#areas + 1] = { "delve", "In Delves" }
    end
    areas[#areas + 1] = { "raid", "In Raids" }
    areas[#areas + 1] = { "arena", "In Arena / Battlegrounds" }
    areas[#areas + 1] = { "cities", "In Major Cities" }
    areas[#areas + 1] = { "world", "In Open World" }
    for i = 3, 6 do modes[i].items = areas end
    for i = 1, #modes, 2 do
        local left, right = modes[i], modes[i + 1]
        local row
        row, h = W:DualRow(parent, y,
            { type="toggle", text=left.label, tooltip=left.tooltip,
              getValue=function() return ns.NP_AutoValue(left.id, "enabled") end,
              setValue=function(v)
                  ns.NP_AutoSet(left.id, "enabled", v)
                  EllesmereUI:RefreshPage()
              end },
            { type="toggle", text=right.label, tooltip=right.tooltip,
              getValue=function() return ns.NP_AutoValue(right.id, "enabled") end,
              setValue=function(v)
                  ns.NP_AutoSet(right.id, "enabled", v)
                  EllesmereUI:RefreshPage()
              end }); y = y - h
        do
            for _, entry in ipairs({ { left, row._leftRegion }, { right, row._rightRegion } }) do
                local cat, rgn = entry[1], entry[2]
                local rows = {}
                for j = 1, #cat.items do
                    local key, label = cat.items[j][1], cat.items[j][2]
                    rows[#rows + 1] = { type="toggle", label=label,
                        get=function() return ns.NP_AutoValue(cat.id, key) end,
                        set=function(v) ns.NP_AutoSet(cat.id, key, v) end }
                end
                EllesmereUI.BuildInlineCog(rgn, {
                    title=cat.label, rows=rows,
                    -- Combat's long labels require extra space beside the toggles.
                    minWidth=cat.id == "combat" and 355 or nil,
                })
            end
        end
    end

    return math.abs(y)
end

-- Used by EUI_Nameplates_Options.lua
ns.NPO_BuildGeneralPage = BuildGeneralPage
