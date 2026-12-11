if EUI_CLIENT_BLOCKED then return end -- pre-12.1 client failsafe (EllesmereUI_ClientGate.lua)
-------------------------------------------------------------------------------
--  EUI__General_Options.lua -- Global Settings module (CVar-based settings
--  shared by all EllesmereUI addons).
--
--  Default-application policy: EUI preferred defaults apply ONLY while
--  C_CVar.GetCVarInfo shows the CVar still at Blizzard's default (untouched
--  by player/other addon). Widgets always read the live CVar to stay in sync.
-------------------------------------------------------------------------------
local ADDON_NAME = ...

-- Options page pool (EllesmereUI_FramePool.lua): frames made here on a pool
-- host are reset and dressed again by the next build instead of made anew;
-- elsewhere this is CreateFrame.
local CreateFrame = EllesmereUI._Pool.CreateFrame

-------------------------------------------------------------------------------
--  Page / section names
-------------------------------------------------------------------------------
-- Style, Glows, Fonts, Numbers and Colors are Appearance tabs (EUI_Appearance_Options.lua),
-- and the Textures cards sit on its Bars and Windows tabs.
local PAGE_GENERAL      = "General"
local PAGE_GAMEPAD    = "Gamepad"   -- controller settings page; body lives in EUI_Gamepad_Options.lua
local PAGE_PROFILES    = "Profiles"
local PAGE_PRESETS     = "Presets"   -- navigation tab over the presets subpage of the profiles page
local PAGE_WHATSNEW    = "Patch Notes"
local PAGE_LEGENDS     = "EUI Legends" -- the last Global Settings tab (suite builds only)
-- Reset ALL, the module resets and Uninstall EUI: tabs before EUI Legends; bodies in EUI_ResetUninstall_Options.lua.
local PAGE_RESET       = "Reset Settings"
local PAGE_UNINSTALL   = "Uninstall"

-- Profiles/Patch Notes are their own sidebar pages, not tabs under Global Settings. Keys match the sidebar buttons in EllesmereUI_Panel.lua.
local PROFILES_KEY     = "_EUIProfiles"
local PATCHNOTES_KEY   = "_EUIPatchNotes"

-- Standalone single-module builds rename the host addon to contain "Standalone". The What's New tab is suite-only, so it is never added to the page list there.
local IS_STANDALONE = type(ADDON_NAME) == "string" and ADDON_NAME:find("Standalone") ~= nil

-------------------------------------------------------------------------------
--  Combat Text Font: the dropdown both Global Settings > General > COMBAT and
--  the Appearance Text tab's GLOBAL FONT show (EllesmereUI._CombatTextFontCfg,
--  a new cfg and list per call, as each dropdown keeps its own). The engine
--  reads DAMAGE_TEXT_FONT once at login (EllesmereUIDB.fctFont, applied by
--  EllesmereUI_Startup.lua), so a pick asks for a logout.
-------------------------------------------------------------------------------
local FCT_FONT_DIR = "Interface\\AddOns\\EllesmereUI\\media\\fonts\\"
local function CombatTextFontList()
    local values = {
        _menuOpts = EllesmereUI.FONT_MENU_OPTS,
        ["default"]                                = { text = "Blizzard Default", font = "Fonts\\FRIZQT__.TTF" },
        [FCT_FONT_DIR .. "EUI Highway.ttf"]         = { text = EllesmereUI.FontDisplayName("Expressway"), font = FCT_FONT_DIR .. "EUI Highway.ttf" },
        [FCT_FONT_DIR .. "EUI Geometric.ttf"]        = { text = EllesmereUI.FontDisplayName("Avant Garde"), font = FCT_FONT_DIR .. "EUI Geometric.ttf" },
        [FCT_FONT_DIR .. "EUI Grotesk Bold.ttf"]         = { text = EllesmereUI.FontDisplayName("Arial Bold"), font = FCT_FONT_DIR .. "EUI Grotesk Bold.ttf" },
        [FCT_FONT_DIR .. "Poppins.ttf"]            = { text = "Poppins",               font = FCT_FONT_DIR .. "Poppins.ttf" },
        [FCT_FONT_DIR .. "FiraSans Medium.ttf"]    = { text = "Fira Sans Medium",      font = FCT_FONT_DIR .. "FiraSans Medium.ttf" },
        [FCT_FONT_DIR .. "EUI Highway Caps.ttf"]    = { text = EllesmereUI.FontDisplayName("Expressway CAPS"), font = FCT_FONT_DIR .. "EUI Highway Caps.ttf" },
        [FCT_FONT_DIR .. "Arial Narrow.ttf"]       = { text = EllesmereUI.FontDisplayName("Arial Narrow"), font = FCT_FONT_DIR .. "Arial Narrow.ttf" },
        [FCT_FONT_DIR .. "Changa.ttf"]             = { text = "Changa",                font = FCT_FONT_DIR .. "Changa.ttf" },
        [FCT_FONT_DIR .. "Cinzel Decorative.ttf"]  = { text = "Cinzel Decorative",     font = FCT_FONT_DIR .. "Cinzel Decorative.ttf" },
        [FCT_FONT_DIR .. "Exo.otf"]                = { text = "Exo",                   font = FCT_FONT_DIR .. "Exo.otf" },
        [FCT_FONT_DIR .. "FiraSans Bold.ttf"]      = { text = "Fira Sans Bold",        font = FCT_FONT_DIR .. "FiraSans Bold.ttf" },
        [FCT_FONT_DIR .. "FiraSans Light.ttf"]     = { text = "Fira Sans Light",       font = FCT_FONT_DIR .. "FiraSans Light.ttf" },
        [FCT_FONT_DIR .. "EUI Geometric Black.ttf"]     = { text = EllesmereUI.FontDisplayName("Future X Black"), font = FCT_FONT_DIR .. "EUI Geometric Black.ttf" },
        [FCT_FONT_DIR .. "EUI Narrow Heavy.ttf"] = { text = EllesmereUI.FontDisplayName("Gotham Narrow Ultra"), font = FCT_FONT_DIR .. "EUI Narrow Heavy.ttf" },
        [FCT_FONT_DIR .. "EUI Narrow Sans.ttf"]      = { text = EllesmereUI.FontDisplayName("Gotham Narrow"), font = FCT_FONT_DIR .. "EUI Narrow Sans.ttf" },
        [FCT_FONT_DIR .. "Russo One.ttf"]          = { text = "Russo One",             font = FCT_FONT_DIR .. "Russo One.ttf" },
        [FCT_FONT_DIR .. "Ubuntu.ttf"]             = { text = "Ubuntu",                font = FCT_FONT_DIR .. "Ubuntu.ttf" },
        [FCT_FONT_DIR .. "Homespun.ttf"]           = { text = "Homespun",              font = FCT_FONT_DIR .. "Homespun.ttf" },
        [FCT_FONT_DIR .. "EUI Poster Caps.ttf"]           = { text = EllesmereUI.FontDisplayName("HWT Artz"), font = FCT_FONT_DIR .. "EUI Poster Caps.ttf" },
        ["Fonts\\FRIZQT__.TTF"]                    = { text = "Friz Quadrata",         font = "Fonts\\FRIZQT__.TTF" },
        ["Fonts\\ARIALN.TTF"]                      = { text = "Arial",                 font = "Fonts\\ARIALN.TTF" },
        ["Fonts\\MORPHEUS.TTF"]                    = { text = "Morpheus",              font = "Fonts\\MORPHEUS.TTF" },
        ["Fonts\\skurri.ttf"]                      = { text = "Skurri",                font = "Fonts\\skurri.ttf" },
    }
    local order = {
        "default",
        FCT_FONT_DIR .. "EUI Highway.ttf",
        FCT_FONT_DIR .. "EUI Geometric.ttf",
        FCT_FONT_DIR .. "EUI Grotesk Bold.ttf",
        FCT_FONT_DIR .. "Poppins.ttf",
        FCT_FONT_DIR .. "FiraSans Medium.ttf",
        FCT_FONT_DIR .. "EUI Highway Caps.ttf",
        "---",
        FCT_FONT_DIR .. "Arial Narrow.ttf",
        FCT_FONT_DIR .. "Changa.ttf",
        FCT_FONT_DIR .. "Cinzel Decorative.ttf",
        FCT_FONT_DIR .. "Exo.otf",
        FCT_FONT_DIR .. "FiraSans Bold.ttf",
        FCT_FONT_DIR .. "FiraSans Light.ttf",
        FCT_FONT_DIR .. "EUI Geometric Black.ttf",
        FCT_FONT_DIR .. "EUI Narrow Heavy.ttf",
        FCT_FONT_DIR .. "EUI Narrow Sans.ttf",
        FCT_FONT_DIR .. "Russo One.ttf",
        FCT_FONT_DIR .. "Ubuntu.ttf",
        FCT_FONT_DIR .. "Homespun.ttf",
        FCT_FONT_DIR .. "EUI Poster Caps.ttf",
        "Fonts\\FRIZQT__.TTF",
        "Fonts\\ARIALN.TTF",
        "Fonts\\MORPHEUS.TTF",
        "Fonts\\skurri.ttf",
    }
    for i = #order, 2, -1 do
        local k = order[i]
        if k ~= "---" and not EllesmereUI.CombatTextFontCoversLocale(k) then
            table.remove(order, i)
        end
    end
    if order[#order] == "---" then order[#order] = nil end
    EllesmereUI.AppendSharedMediaFonts(values, order)
    return values, order
end

function EllesmereUI._CombatTextFontCfg()
    local values, order = CombatTextFontList()
    return { type="dropdown", text="Combat Text Font",
        tooltip="Requires a re-log or restart of WoW.",
        tooltipOpts={ color={1, 0.3, 0.3} },
        values = values, order = order,
        -- All three keys derive from v. A glyph-restricted client shows
        -- "default" for a stored font that misses its glyphs: undo would clear it.
        undoReload = not EllesmereUI.LocaleGlyphFont(GetLocale()),
        getValue=function()
            local v = EllesmereUI.CurrentFontPath(EllesmereUIDB and EllesmereUIDB.fctFont)
            return v and EllesmereUI.CombatTextFontCoversLocale(v) and v or "default"
        end,
        setValue=function(v)
            if not EllesmereUIDB then EllesmereUIDB = {} end
            if v == "default" then
                EllesmereUIDB.fctFont = nil
                EllesmereUIDB.fctFontPath = nil
                EllesmereUIDB.fctFontPathFor = nil
            else
                EllesmereUIDB.fctFont = v
                -- smf: keys cache their resolved path for the next login's
                -- early window; see ApplyCombatTextFont in Startup.
                local e = v:match("^smf:") and values[v]
                EllesmereUIDB.fctFontPath = e and e.font
                EllesmereUIDB.fctFontPathFor = e and v
            end
            EllesmereUI:ShowConfirmPopup({
                title   = "Logout Required",
                message = "Combat text font changes require a logout to character select to take effect. This is a WoW engine limitation.",
                confirmText = "Okay",
                cancelText  = "Later",
            })
        end }
end

-------------------------------------------------------------------------------
--  Shared CDM spell-layout export flow (full-profile AND per-addon export).
--  Asks to bundle the CDM spell layout (bar assignments + per-spell settings);
--  Yes opens the spec picker, then calls exportFn(includeCDM, cdmSpecs).
--  Exports ONLY on explicit "No" or a completed picker pick -- escaping
--  either popup produces NO export.
-------------------------------------------------------------------------------
function EllesmereUI.RunCDMSpellExportFlow(activeName, exportFn)
    local function pickThenExport()
        local specs = {}
        local sp = EllesmereUIDB and EllesmereUIDB.spellAssignments
            and EllesmereUIDB.spellAssignments.profiles
            and EllesmereUIDB.spellAssignments.profiles[activeName]
            and EllesmereUIDB.spellAssignments.profiles[activeName].specProfiles
        local n = EllesmereUI.IS_FOREVER and 0 or ((GetNumSpecializations and GetNumSpecializations()) or 0)
        for i = 1, n do
            local specID = GetSpecializationInfo and GetSpecializationInfo(i)
            if specID then
                local key = tostring(specID)
                local d = sp and sp[key]
                specs[#specs + 1] = {
                    key = key,
                    checked = (d and type(d.barSpells) == "table" and next(d.barSpells) ~= nil) and true or false,
                }
            end
        end
        -- WoW Forever: one row, the store key the player's class uses.
        if EllesmereUI.IS_FOREVER then
            local id = EllesmereUI.ForeverClassSpec(nil, EllesmereUI.SpecHasStringEntry, sp or {}, true)
            if id then
                local key = tostring(id)
                local d = sp and sp[key]
                specs[1] = {
                    key = key,
                    checked = (d and type(d.barSpells) == "table" and next(d.barSpells) ~= nil) and true or false,
                }
            end
        end
        EllesmereUI:ShowCDMSpecPickerPopup({
            title         = EllesmereUI.L("Export CDM Spells"),
            foreverAllKeys = true,
            subtitle      = EllesmereUI.L("This can't change which spells the user tracks in Blizzard's CDM.\nIt's recommended to also share your Blizzard CDM layout for any spec you choose here."),
            subtitleColor = { 1, 0.82, 0.2 },
            subtitleAtBottom = true,
            confirmText   = EllesmereUI.L("Export"),
            specs         = specs,
            onConfirm     = function(selectedSpecs) exportFn(true, selectedSpecs) end,
            onCancel      = function() end,  -- cancel / Esc / click-off: just close, NO export
        })
    end
    EllesmereUI:ShowConfirmPopup({
        title       = EllesmereUI.L("Include CDM Spell Layout?"),
        message     = EllesmereUI.L("Include your Cooldown Manager spell layout (which spells sit on which bars) plus all per-spell settings for any specs you choose."),
        confirmText = EllesmereUI.L("Yes"),
        cancelText  = EllesmereUI.L("No"),
        onConfirm   = function() pickThenExport() end,
        onCancel    = function() exportFn(false, nil) end,  -- "No": export WITHOUT layout
        onDismiss   = function() end,  -- Esc / click-off: just close, NO export
    })
end

-------------------------------------------------------------------------------
--  EUI LEGENDS content.
--  The block between the GENERATED DONORS markers is written by the
--  update-donors.ps1 dev tool from the internal donor list: change the list
--  and rerun the tool instead of editing the block by hand.
--    season      : "spring" / "summer" / "fall" / "winter" (page accents)
--    seasonYear  : the season's year
--    topSeasonal : rank-ordered top three donors this season (1st, 2nd, 3rd)
--    donors      : the all-time donor wall, numbered in this order
--  The staff table below the block is edited by hand:
--    staff       : grouped team sections ({ group, members } tables)
-------------------------------------------------------------------------------
-- BEGIN GENERATED DONORS
EllesmereUI._LEGENDS = {
    season      = "winter",
    seasonYear  = "2026",
    topSeasonal = { "Khardi", "ThatFireBoi" },
    donors = {
        "Thias", "StickyMittens", "Xeno", "Delasteve",
        "Toxik", "Lily", "Pelleas", "Khardi",
        "Kulia", "GamingGrammers", "Cartridgebros", "Ani",
        "Lurn", "fizzle_crunk", "Tzahal", "Venalis",
        "Natasi", "Drekonus", "Quiim", "Ferniss",
        "Keato03", "Capa", "e_luvin", "ccpoppin1",
        "Arjax", "Excelvior", "Marple_V", "shy_x00",
        "Vall", "Collie", "arxTank",
    },
}
-- END GENERATED DONORS
EllesmereUI._LEGENDS.staff = {
    { group = "Support Leads", members = {
        "Burne", "Mudd", "Kulia", "Dookie", "Lily",
    } },
    { group = "Support Team", members = {
        "Mantis", "Kned", "Zylann", "Svart", "Meza",
        "Tzahal", "Spaze", "Terrible", "Mohkan", "Groukh",
        "Freschi", "Twilight", "Bierbauch",
    } },
    { group = "Major Bugfix/Feature Contributors", members = {
        "Glyalith", "Derek", "JuJu", "Kneeul", "Kiri",
        "Stoley", "Stormspren", "Xanax", "DNL",
        "Svart", "Nnoggie",
        "Filpet96", "Snsei987", "JensBaumannDev", "Absol3m",
        "SamJin98", "RedAces", "liamcooper", "uNBEx", "natty",
        "Ricoder92", "0x963D", "Barbiero", "Lyrex", "Delasteve",
        "andybergon", "TF0rd", "Stanzilla", "Caedis", "PapaPixels",
        "ericellb", "takiguru", "Laxxzz", "defnotjec", "Zankyo",
        "Hasenburg", "eXhausted", "thoriphes", "jlauner", "msromike",
        "cassidymichael", "jixinliu666", "Cawfee", "Jetro974", "RoakStatic",
        "zanthor", "denis-makula", "brokencrown", "Tzahal", "Aelexe",
        "grant-shoemaker", "mariusch", "Nialoshaar", "lkshrk", "PeluxGit",
        "tekert", "friberg1991", "steakbbq", "suhteevah", "kk-on-gh",
        "marco-bic", "nizar-zouaoui", "tester617", "Zac", "Delwing",
        "galaxai",
    } },
    { group = "Multi-language Support Contributors", members = {
        "LoChinAn", "Crazyyoungs", "Barbiero", "Dlarge", "labrie75",
        "tenngoxars", "Shiyan66666", "Absol3m", "alvaro1929", "LordSoth79",
    } },
}

-- Seasonal accents: a palette (first entry leads, coloring the Seasonal Legend
-- spotlight) and the drift of the small particles in its column. dir -1 falls,
-- dir 1 rises; size/dur are {min, max} ranges; spin is total degrees.
EllesmereUI._LEGENDS_SEASONS = {
    spring = { name = "Spring", dir = -1, size = { 4, 7 }, dur = { 11, 15 }, spin = 200, alpha = 0.50,
        colors = { { 1.00, 0.70, 0.82 }, { 0.98, 0.86, 0.91 }, { 0.66, 0.88, 0.55 } } },
    summer = { name = "Summer", dir = 1, size = { 3, 4 }, dur = { 8, 11 }, spin = 45, alpha = 0.60,
        colors = { { 1.00, 0.84, 0.34 }, { 1.00, 0.64, 0.40 }, { 1.00, 0.93, 0.62 } } },
    fall   = { name = "Fall", dir = -1, size = { 5, 8 }, dur = { 10, 14 }, spin = 320, alpha = 0.55,
        colors = { { 0.96, 0.58, 0.20 }, { 0.84, 0.34, 0.15 }, { 0.98, 0.78, 0.30 }, { 0.70, 0.42, 0.18 } } },
    winter = { name = "Winter", dir = -1, size = { 3, 5 }, dur = { 12, 17 }, spin = 90, alpha = 0.60,
        colors = { { 0.72, 0.86, 1.00 }, { 0.90, 0.95, 1.00 }, { 0.62, 0.74, 0.95 } } },
}

-- Weighted pick for the options header's thanks line, in percent: the
-- Seasonal Legend and the All-Time Legend 25 each, the two #2s 10 each, the
-- two #3s 5 each, and every other all-time donor an even share of the last
-- 20. A name holding two spots adds both up; a spot nobody holds drops out and
-- the others scale up to fill it.
local _thanksNames, _thanksWeights, _thanksIndex = {}, {}, {}
-- Adds w to a name's chance, listing the name the first time.
local function AddThanks(who, w)
    if not who or who == "" then return end
    local i = _thanksIndex[who]
    if i then
        _thanksWeights[i] = _thanksWeights[i] + w
    else
        i = #_thanksNames + 1
        _thanksNames[i], _thanksWeights[i], _thanksIndex[who] = who, w, i
    end
end
function EllesmereUI._PickLegendsThanks()
    local data = EllesmereUI._LEGENDS
    if not data then return nil end
    local names, weights, index = _thanksNames, _thanksWeights, _thanksIndex
    wipe(names); wipe(weights); wipe(index)
    local top, donors = data.topSeasonal or {}, data.donors or {}
    AddThanks(top[1], 25); AddThanks(donors[1], 25)
    AddThanks(top[2], 10); AddThanks(donors[2], 10)
    AddThanks(top[3], 5);  AddThanks(donors[3], 5)
    -- Every other all-time donor (one holding none of the spots above) shares
    -- the last 20 evenly: count them first (false marks one counted but not
    -- listed yet), then list each once.
    local rest = 0
    for i = 1, #donors do
        local who = donors[i]
        if who and who ~= "" and index[who] == nil then index[who] = false; rest = rest + 1 end
    end
    for i = 1, #donors do
        if index[donors[i]] == false then AddThanks(donors[i], 20 / rest) end
    end
    local count = #names
    if count == 0 then return nil end
    local total = 0
    for i = 1, count do total = total + weights[i] end
    local roll = math.random() * total
    for i = 1, count do
        roll = roll - weights[i]
        if roll <= 0 then return names[i] end
    end
    return names[count]
end

-- Language-picker font: each entry is entirely one script (the CJK stock fonts
-- also cover the trailing "(Korean)"-style Latin text), so a plain per-entry
-- font from the locale system's own glyph table beats a multi-script family.
local function LP_FontFor(locale)
    local fn = EllesmereUI.LocaleGlyphFont
    return (fn and fn(locale)) or (EllesmereUI.MEDIA_PATH .. "fonts\\EUI Highway.ttf")
end

-------------------------------------------------------------------------------
--  Patch-notes content for the What's New page (newest first). Entry `nav`
--  deep-links via NavigateToElementSettings(module, page, section, preSelect, highlight).
-------------------------------------------------------------------------------
EllesmereUI._WHATSNEW_PATCHES = {
    {
        -- A mini patch: no hero cards and no thank-you line.
        version = "10.1.2",
        releaseDate = "11/12/2026",
        mini = true,
        features = {
            {
                module  = "Forever Essentials",
                forever = true,
                title   = "Hide Blizzard's Leave Button",
                desc    = "The Flight Timer's early exit can hide Blizzard's leave button while you fly",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "Travel", section = "DISPLAY", highlight = "Early Exit Button" } or nil,
            },
            {
                module  = "Forever Essentials",
                forever = true,
                title   = "Equip Pole",
                desc    = "The Fishing Key can leave your pole in your bags instead of equipping it",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "FISHING", highlight = "Fishing Key" } or nil,
            },
            {
                module  = "Bags",
                forever = true,
                title   = "Gold by Faction",
                desc    = "The gold summaries can list only your current faction's characters",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBags", page = "Bags", section = "EXTRAS", highlight = "Gold Tracking and History" } or nil,
            },
        },
        fixes = {
            { module = "Blizzard Skins+", text = "Glow and Shadow borders on the Game Menu, Ready Check, popups and right-click menus now round their corners as set." },
            { module = "Cooldown Manager", forever = true, text = "Decimals now show on an Arcane Blast Tracking Bar." },
            { module = "Nameplates", text = "The border and cast bar border now keep the opacity set on their color." },
            { module = "Player Aura Bars", forever = true, text = "With an imbue and an oil or stone on a weapon, every row of the Buffs bar now starts at the bar's edge." },
            { module = "Raid & Party Frames", retail = true, ptr = true, text = "The Health Bar Color indicator shows its color again on the 12.2 PTR instead of white." },
            { module = "Raid & Party Frames", forever = true, text = "Raid frames now show groups 7 and 8, so 40-player raids show in full." },
            { module = "Localization", text = "Korean translations updated." },
        },
    },
    {
        -- A mini patch: no hero cards and no thank-you line.
        version = "10.1.1",
        releaseDate = "10/12/2026",
        mini = true,
        features = {
            {
                module = "Raid & Party Frames",
                title  = "Heal Prediction on Pets",
                desc   = "Heal Prediction can now show on pet frames too: pick Players, Pets or both",
                nav    = { module = "EllesmereUIRaidFrames", page = "Frames", section = "HEALTH BAR", highlight = "Heal Prediction" },
            },
        },
        fixes = {
            { module = "Blizzard Skins+", forever = true, text = "The World Refresh Timer no longer shows Blizzard's backdrop when it is already up at login." },
            { module = "Blizzard Skins+", forever = true, text = "The Equipment Manager's icon picker no longer crops its icons to the center and follows the character sheet's Icon Zoom." },
            { module = "Cooldown Manager", retail = true, ptr = true, text = "Buff durations no longer disappear in combat outside instances on the 12.2 PTR." },
            { module = "Cooldown Manager", forever = true, text = "Frigid Power Glow now explains when Show Glows Only in Combat keeps it hidden outside combat." },
            { module = "Localization", text = "Brazilian Portuguese, Spanish and Traditional Chinese translations updated." },
        },
    },
    {
        -- A mini patch: no hero cards and no thank-you line.
        version = "10.1",
        releaseDate = "10/12/2026",
        mini = true,
        features = {
            {
                -- No setting row: the own-drawn icons and bars, 12.2 PTR only (behind EllesmereUI.IS_122).
                module = "Cooldown Manager",
                retail = true,
                ptr    = true,
                title  = "Now Works on the 12.2 PTR",
                desc   = "Cooldowns, buffs, Tracking Bars and totems now work on the 12.2 PTR, Mythic+ and raids included, with every per-spell setting kept",
            },
        },
        fixes = {
            { module = "Appearance", text = "The Window Skins row says it follows only the corner radius, and the Windows preview shows the Window Skins' own border." },
            { module = "Bags", text = "Another character's bags no longer shrink to a thin strip when the sidebar is closed, under Auto-Size with the Compact display and on WoW Forever." },
            { module = "Blizzard Skins+", text = "The Auction House search box and Filter button borders no longer stretch into tall strips after another addon hides the auction house and brings it back." },
            { module = "Blizzard Skins+", text = "Window Skins borders now round with the window's Corner Radius from the first open, and Corner Radius is grayed out on border styles that cannot round." },
            { module = "Blizzard Skins+", forever = true, text = "The Auction House Bid button no longer overlaps Buyout, the bid's copper box takes the window skin, and its silver and copper coins show again." },
            { module = "Cooldown Manager", text = "Audio Effect on CD Ready now plays when the cooldown ends, and only once." },
            { module = "Cooldown Manager", text = "Keybinds no longer show another macro's key when two macros share a name." },
            { module = "Forever Essentials", forever = true, text = "Loot Feed amounts no longer run past the frame, and silver and copper line up from row to row." },
            { module = "General", retail = true, ptr = true, text = "Several errors on the 12.2 PTR are fixed." },
            { module = "Nameplates", text = "The class resource border's Thickness now works on Circle, Diamond, Hexagon and Shield pips." },
            { module = "Nameplates", forever = true, text = "Units 10 or more levels above you now show their level instead of ?? on nameplates, unit frames, raid frames and tooltips." },
            { module = "Player Aura Bars", forever = true, text = "The Debuffs bar's preview shows real debuff icons instead of question marks." },
            { module = "Quest Tracker", forever = true, text = "Current Zone Only and the Zone sort now go by the quests in your own zone, and a quest stays listed after its local objective is done until you leave the zone." },
            { module = "Quest Tracker", forever = true, text = "With Show Toggle on Quests Header on, the header stays when the filters hide every quest, and clicking a quest only the EUI tracker lists opens its Quest Details." },
            { module = "Quickdraw", text = "Menus opened while holding right-click to turn the camera can now be used, and the camera keeps turning after the menu closes while the button is still held." },
            { module = "Quickdraw", text = "Macro entries now show the cooldown and charges of what they cast." },
            { module = "Localization", text = "Brazilian Portuguese, German, Korean, Spanish and Traditional Chinese translations updated." },
        },
    },
    {
        -- A mini patch: no hero cards and no thank-you line.
        version = "10.0.9",
        releaseDate = "08/12/2026",
        mini = true,
        features = {
            {
                -- The cog on Slot Count Format, in EXTRAS on the Bags page (both clients).
                module = "Bags",
                title  = "Slot Count in Footer",
                desc   = "The bag window's slot count can show in the footer instead of the header, from the cog on Slot Count Format",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "EXTRAS", highlight = "Slot Count Format" },
            },
        },
        fixes = {
            { module = "Action Bars", text = "A bar that pages on one spec only no longer stays on that page after a spec swap." },
            { module = "Bags", text = "Gold Tracking and History no longer needs the Syndicator addon: EllesmereUI records each character's gold itself again, and the reset and remove-a-character actions are back. Characters it has not recorded yet show the balance Syndicator has for them until you next log into them." },
            { module = "Blizzard Skins+", text = "A character removed from the Mail Alt List now comes back when you next log into it, even with Blizzard Skins+ turned off on that character." },
            { module = "Blizzard Skins+", text = "The macro window's New and Exit buttons no longer overlap." },
            { module = "Blizzard Skins+", forever = true, text = "The friends list tooltip shows a friend's other online characters, as Blizzard's does." },
            { module = "Data Bars", text = "The Travel block's settings can also turn on Prioritize Favorite Hearthstones." },
            { module = "Forever Essentials", forever = true, text = "Show Waypoints in the World no longer jumps around the screen in a dungeon or battleground where the game gives no distance: the marker waits until it does." },
            { module = "Nameplates", text = "Target, Focus and Hover patterns, shields and cast tints no longer show a pixel row under the health bar." },
            { module = "Quest Tracker", text = "Bonus objectives in a hidden quest tracker no longer take mouse clicks." },
            { module = "Quest Tracker", forever = true, text = "Switching to a profile that uses the other quest tracker now asks for a reload." },
            { module = "Quickdraw", text = "Cooldown timers stay inside the entry border, drawn in the Quickdraw font." },
        },
    },
    {
        version = "10.0.8",
        releaseDate = "07/12/2026",
        thanks = true,
        heroes = {
            {
                -- The Offline (Alt) Bags & Bank toggle closes the Layout section on the Bags page.
                module = "Bags",
                title  = "Offline (Alt) Bags & Bank",
                desc   = "With the Syndicator addon, see other characters' bags, banks and gold, and the warband bank, from anywhere, gold tooltips included. Bags no longer keeps its own copy of your inventories, and Tooltip Item Counts is removed.",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "LAYOUT", highlight = "Offline (Alt) Bags & Bank" },
            },
        },
        features = {
            {
                -- The Add Custom Consumable row of CONSUMABLES on the reminders page (WoW Forever only; PR #3844).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Custom Consumables",
                desc    = "Add any consumable by item ID, show each consumable or custom spell reminder only solo, in a party, raid or instance, and track Critical Strike elixirs",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "CONSUMABLES", highlight = "Add Custom Consumable" } or nil,
            },
            {
                -- No setting row: a category's right-click menu in the bag window (both clients; PR #3739).
                module = "Bags",
                title  = "Keep Gear per Character",
                desc   = "Each character can keep its own weapons and armor in a category, set from the category's right-click menu, while everything else stays shared",
            },
            {
                -- The Protect entry of the Top Bar Icons row in EXTRAS on the Bags page (both clients; PR #3852).
                module = "Bags",
                title  = "Protected Items",
                desc   = "Turn on Protect in Top Bar Icons to keep items from being sold, destroyed, traded or mailed by mistake: click them in its mode or Ctrl-right-click them",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "EXTRAS", highlight = "Top Bar Icons" },
            },
            {
                -- The Flight Map card on the Window Skins page (both clients; PR #3839).
                module = "Blizzard Skins+",
                title  = "Flight Map Window Skin",
                desc   = "The flight master's map can take the EllesmereUI window look: a new Flight Map card on Window Skins",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins" },
            },
            {
                -- The Blizzard Quest Log Styling row of the Map & Quest Log card on the Window Skins page (WoW Forever only).
                module  = "Blizzard Skins+",
                forever = true,
                title   = "Blizzard Quest Log Styling",
                desc    = "The map's quest log look from before 10.0 is back as an option on the Map & Quest Log card",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins" } or nil,
            },
            {
                -- The Sidebar Icons row of ICONS on the Chat Sidebar page (both clients; PR #3795).
                module = "Chat",
                title  = "Communities Sidebar Icon",
                desc   = "A Communities icon for the chat sidebar shows how many people are online in the communities you pick, and opens the Communities window",
                nav    = { module = "EllesmereUIChat", page = "Sidebar", section = "ICONS", highlight = "Sidebar Icons" },
            },
            {
                -- The Reset on New Instance row of DISPLAY on the Damage Meters page (both clients; PR #3806).
                module = "Damage Meters",
                title  = "Reset on New Instance",
                desc   = "Damage Meters can clear their data when you enter a new instance, automatically or after asking you",
                nav    = { module = "EllesmereUIDamageMeters", page = "Damage Meters", section = "DISPLAY", highlight = "Reset on New Instance" },
            },
            {
                -- The EUI Buttons row of DISPLAY on the Global Settings General page (both clients; PR #3808).
                module = "General",
                title  = "Reload UI Button on the Pause Menu",
                desc   = "The pause menu can show an EUI Reload UI button under the EllesmereUI buttons: untick Hide Reload UI Menu Button in EUI Buttons",
                nav    = { module = "_EUIGlobal", page = "General", section = "DISPLAY", highlight = "EUI Buttons" },
            },
            {
                -- The Thousands Separators row of FULL NUMBERS on the Appearance Text tab (both clients; PR #3805).
                module = "General",
                title  = "Thousands Separators",
                desc   = "Custom texts can show full numbers with thousands separators (832,846), and a new Blizzard Precision reads numbers like Blizzard's own unit frames",
                nav    = { module = "_EUIAppearance", page = "Text", section = "FULL NUMBERS", highlight = "Thousands Separators" },
            },
            {
                -- The Show Communities row of MINIMAP & QOL BUTTONS on the Minimap page (both clients; PR #3794).
                module = "Minimap",
                title  = "Communities Tooltip",
                desc   = "The Friends Online tooltip can add a section for each community you pick, showing who is online",
                nav    = { module = "EllesmereUIMinimap", page = "Minimap", section = "MINIMAP & QOL BUTTONS", highlight = "Show Communities" },
            },
            {
                -- The Auto Turn In Quests row of EXTRAS; the toggle sits in its cog (both clients, both
                -- Quest Tracker pages on WoW Forever; PR #3846).
                module = "Quest Tracker",
                title  = "Pick Item Turn-Ins",
                desc   = "Auto Turn In can also hand in repeatable item turn-ins, such as cloth donations, when you carry their items: in the Auto Turn In Settings cog",
                nav    = EllesmereUI.IS_FOREVER and { module = "EllesmereUIQuestTracker", page = "EUI Quest Tracker", section = "EXTRAS", highlight = "Auto Turn In Quests" } or { module = "EllesmereUIQuestTracker", page = "Quest Tracker", section = "EXTRAS", highlight = "Auto Turn In Quests" },
            },
            {
                -- The Action Info row of APPEARANCE on the Quickdraw page (both clients; PR #3832).
                module = "Quickdraw",
                title  = "Action Info",
                desc   = "Show Action Text Label is now Action Info: None, Action Text, or Tooltip, which shows the selected action's tooltip beside it",
                nav    = { module = "EllesmereUIQuickdraw", page = "Quickdraw", section = "APPEARANCE", highlight = "Action Info" },
            },
            {
                -- The Default Action row of ACTION MENU SETUP on the Quickdraw page (hand-built row: section
                -- only; both clients; PR #3763).
                module = "Quickdraw",
                title  = "Default Action",
                desc   = "Choose the action a menu fires when you release its key without pointing at another one",
                nav    = { module = "EllesmereUIQuickdraw", page = "Quickdraw", section = "ACTION MENU SETUP" },
            },
            {
                -- No page row: the Add Action Menu's preset chooser (both clients; PR #3834).
                module = "Quickdraw",
                title  = "Pets Preset",
                desc   = "The Add Action Menu has a Pets preset: your warlock demons or hunter Call Pet slots in one menu",
            },
            {
                -- The Status Icon row of INDICATORS on the Frames (Raid) page; the icons sit in its cog (both clients; PR #3740).
                module = "Raid & Party Frames",
                title  = "Other Phase and Party Icons",
                desc   = "New status icons show when a group member is in another phase or in an instance group of their own, with the reason on hover",
                nav    = { module = "EllesmereUIRaidFrames", page = "Frames", section = "INDICATORS", highlight = "Status Icon" },
            },
        },
        fixes = {
            { module = "Action Bars", text = "Spells that share Swiftmend's button through paging keep their unusable and out-of-range colors, and Swiftmend itself now shows the out-of-range color." },
            { module = "AuraBuff Reminders", text = "Consumable reminder icons for items with charges now show the charges left across all copies instead of the number of copies." },
            { module = "AuraBuff Reminders", forever = true, text = "The Well Fed reminder now lists smoothies beside cooked food." },
            { module = "AuraBuff Reminders", forever = true, text = "New Show Spell Ranks option in the Action Picker cog: turn it off to always cast the highest rank you know." },
            { module = "Bags", text = "OneBag's Sort finishes much faster and no longer stops partway with gaps or items out of order after new items were added to sorted bags." },
            { module = "Bags", text = "Sorting MultiBag, the bank or the warband bank takes far less work while the items move." },
            { module = "Bags", text = "Sort Items in All Items and category views now also moves crafting reagents into the reagent bag, leaving items you assigned to a category where they are." },
            { module = "Bags", text = "An item dropped on the sidebar's Pinned Items is now pinned instead of switching the view." },
            { module = "Bags", text = "Other characters' bags and banks now color item levels and common item borders the same way as your own bags." },
            { module = "Bags", text = "The offline bank in the Bags window now shows OneBag and MultiBag like your bags, and can show empty slots." },
            { module = "Bags", forever = true, text = "Sort Items now fills quivers, ammo pouches, soul bags and profession bags with their own items and packs them." },
            { module = "Blizzard Skins+", retail = true, text = "Character Sheet: the Omnium Folio shortcut shows only once you have unlocked the Omnium Folio." },
            { module = "Blizzard Skins+", text = "The quest window no longer sometimes shows Blizzard's plain text on quests from objects and items on the ground." },
            { module = "Blizzard Skins+", retail = true, text = "The vendor window's Repair, Repair All, Guild Repair and Sell Junk icons no longer show a gray frame." },
            { module = "Blizzard Skins+", forever = true, text = "Character sheet: the off hand's enchant now sits just above its slot, with its item level under it, instead of floating above the bracer slot." },
            { module = "Blizzard Skins+", forever = true, text = "The character sheet now uses side tabs with the Gamepad interface style, so the controller bar no longer covers them." },
            { module = "Blizzard Skins+", forever = true, text = "The dungeon check boxes in the List Yourself tab now update as soon as you click them." },
            { module = "Blizzard Skins+", forever = true, text = "Opening the Skills tab of the character sheet in combat no longer causes a Lua error." },
            { module = "Blizzard Skins+", forever = true, text = "The character sheet's tab labels are no longer cut off on Chinese clients." },
            { module = "Chat", text = "Replying to a Battle.net whisper in a battleground or Mythic+ no longer makes the chat input box error or turn transparent with Input on Top." },
            { module = "Chat", text = "New Line Spacing option (Font Settings cog): add up to 10 pixels between chat lines; clicking names and links stays lined up." },
            { module = "Cooldown Manager", text = "Changing Smooth Bars now takes effect right away on every Tracking Bar, with no reload needed." },
            { module = "Cooldown Manager", text = "A cooldown set to Replace with Buff no longer keeps its Proc Glow after the buff ends, and the buff shown in its place shows only its own glows." },
            { module = "Cooldown Manager", text = "Inside dungeons, raids and other instances, Tracking Bars set to Stack Based Bar now fill, count and change color by the exact stack count, and Glow at Stacks and Bar Glows set to At Stacks follow it too." },
            { module = "Cooldown Manager", forever = true, text = "Healing Potion and Mana Potion in the Potions & Healthstone menu, each showing the highest rank in your bags." },
            { module = "Data Bars", text = "The Hearthstone line in the Travel tooltip is now translated." },
            { module = "Data Bars", text = "Clickable tooltip rows (hearthstones, teleports, toys) now line up with their text when the tooltip Font Size Scale is changed." },
            { module = "Forever Essentials", forever = true, text = "Show Waypoints in the World no longer floods Lua errors in battlegrounds." },
            { module = "Forever Essentials", forever = true, text = "New Quest Item Sparkles option (General): lootable quest objects sparkle as on retail, whatever your outline mode, and keep doing so after a graphics preset change." },
            { module = "Forever Essentials", forever = true, text = "The Fishing Key reels in again in battlegrounds and other places where the game hides what you are targeting." },
            { module = "General", text = "With a spec override in the profile, a change made in the options panel to a setting only a conditional override changes no longer goes back when the panel closes, the spec changes or the profile switches." },
            { module = "Group Finder", text = "The icon border Custom Color has an opacity slider, and Appearance no longer always lists Group Finder as differing from the shared look." },
            { module = "Group Finder", retail = true, text = "A premade group's tooltip no longer repeats its lines when Shift, Ctrl or Alt is pressed while another tooltip addon is loaded." },
            { module = "Minimap", text = "New Prioritize Favorite Hearthstones option (M+ Portals Scale cog): random hearthstones in the portal flyouts, Quickdraw and the Data Bars Travel block use your Toy Box favorites. Shadeweaver's Hearthstone is now included." },
            { module = "Mythic+ Tools", retail = true, text = "The timer and forces bar borders no longer get cut off with textured border styles or larger border offsets." },
            { module = "Nameplates", text = "After a duel or a Mind Control, the player's nameplate switches back to the friendly name-only plate with its friend color, name format and subtitle, also when it left the screen during the duel." },
            { module = "Nameplates", text = "The Target, Focus and Hover textures no longer show a stray line of pixels below the health bar." },
            { module = "Nameplates", forever = true, text = "Unticking Blizzard's Friendly Players name option now sticks instead of turning itself back on at every reload." },
            { module = "Quality of Life", text = "Guild Chat Privacy Cover no longer lets guild chat show through while the Communities window fades in with Relaxed Animations." },
            { module = "Quality of Life", retail = true, text = "Auto Open Containers no longer opens warbound containers such as the Talebound rewards while Exclude Warbound Containers is on." },
            { module = "Quality of Life", forever = true, text = "Target Distance Text and the out-of-range checks no longer flood the server with item requests, which caused lag spikes." },
            { module = "Quest Tracker", text = "Auto Accept no longer keeps opening a repeatable item turn-in you lack the items for when the NPC offers another you can complete." },
            { module = "Quest Tracker", forever = true, text = "With Dim Completed Objectives on, quest titles, recipe titles and quest timers no longer stay faded after the list changes." },
            { module = "Quickdraw", text = "Macros that cast only spells this character does not know no longer show in the macro pickers, nor in menus with Hide Unavailable Actions on (Click Casting's macro lists too)." },
            { module = "Raid & Party Frames", text = "A translucent party health bar no longer turns nearly solid under a Health Bar Overlay portrait at low Overlay Opacity, and Dark Mode no longer darkens the face." },
            { module = "Resource Bars", text = "Power Text can use its own font, picked in the Power Text cog." },
            { module = "Resource Bars", forever = true, text = "Swing Timer: a Hunter's Ranged bar now restarts on each melee hit, as Auto Shot does." },
            { module = "Unit Frames", forever = true, text = "Spell Cost Prediction no longer leaves the mana cost stuck on the power bar after casting from Bear or Cat Form, and shows it once the bar switches to mana mid-cast (Resource Bars too)." },
            { module = "Localization", text = "Korean and Brazilian Portuguese translations updated." },
            { module = "Localization", text = "Undo, Restore and other shared words keep their usual translation while Simple Loot Council is loaded." },
        },
    },
    {
        -- A mini patch: no hero cards and no thank-you line.
        version = "10.0.7",
        releaseDate = "03/12/2026",
        mini = true,
        features = {
            {
                -- The Fire Mage Fire Blast Bar row of CLASS RESOURCE BAR (retail Fire mages only; the
                -- row is not built for other specs, so they land on the page without a highlight).
                module = "Resource Bars",
                retail = true,
                title  = "Fire Mage Fire Blast Bar",
                desc   = "Fire mages can show Fire Blast charges as class resource pips, with an optional recharge timer",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIResourceBars", page = "Class, Power and Health Bars", section = "CLASS RESOURCE BAR", highlight = "Fire Mage Fire Blast Bar" } or nil,
            },
        },
        fixes = {
            { module = "Blizzard Skins+", text = "Opening a quest that rewards or requires money no longer causes a Lua error." },
            { module = "Blizzard Skins+", retail = true, text = "World map quest log: campaign headers keep Blizzard's own look." },
            { module = "Minimap", text = "A cropped minimap (Rectangular, or a WoW Forever square with its title bar) keeps the game's arrows for distant map and quest icons inside the map." },
            { module = "Nameplates", text = "Name Only: the guild line under a friendly player's name no longer jitters while the nameplate moves." },
            { module = "Quest Tracker", text = "Unlock Mode: the quest tracker's Width and Height are greyed out and point you to Blizzard's Edit Mode, which controls its size." },
            { module = "Unit Frames", text = "With an EllesmereUI Player frame, a Pet frame set to Blizzard Default no longer disappears: it shows the EllesmereUI pet frame, since Blizzard's pet frame only exists alongside Blizzard's player frame." },
        },
    },
    {
        version = "10.0.6",
        releaseDate = "02/12/2026",
        thanks = true,
        features = {
            {
                -- The Separate 5th Bag Slot Counter row of EXTRAS on the Bags page (WoW Forever only).
                module  = "Bags",
                forever = true,
                title   = "Separate 5th Bag Slot Counter",
                desc    = "Count the fifth bag apart from your other bags in the header, with its own free slots and bag type",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBags", page = "Bags", section = "EXTRAS", highlight = "Separate 5th Bag Slot Counter" } or nil,
            },
            {
                -- The Border row of APPEARANCE on the Chat Bubbles page; Corner Radius is the cog beside it (both clients).
                module = "Blizzard Skins+",
                title  = "Chat Bubble Corner Radius",
                desc   = "Round the chat bubbles' corners, and while Chat Bubbles is on, Appearance > Windows and its themes style them too",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Chat Bubbles", section = "APPEARANCE", highlight = "Border" },
            },
            {
                -- The Keyboard Shortcuts row of SEARCH on the Global Settings General page (both clients; PR #3765).
                module = "General",
                title  = "Undo Covers More",
                desc   = "Undo now also covers hand-built color swatches, the gradient picker, Appearance controls, confirm prompts, Custom Text and actions like adding a bar or glow, and switching the selected bar or unit keeps the history",
                nav    = { module = "_EUIGlobal", page = "General", section = "SEARCH", highlight = "Keyboard Shortcuts" },
            },
            {
                -- UNLOCK MODE & CLICK TO EDIT ANYTHING on the Global Settings General page (both clients).
                module = "General",
                title  = "Click to Edit Player Aura Bars",
                desc   = "Click to Edit Anything highlights whole Player Aura Bars bars, and Blizzard's own buffs and debuffs when they show, opening Player Aura Bars",
                nav    = { module = "_EUIGlobal", page = "General", section = "UNLOCK MODE & CLICK TO EDIT ANYTHING" },
            },
            {
                -- The Include All Profiles row of BACKUPS on the Global Settings General page (both clients; PR #3782).
                module = "Profiles",
                title  = "Backup Sizes",
                desc   = "The Backups page shows each backup's size and says when your settings are too large to back up; Include All Profiles now also works with automatic backups off",
                nav    = { module = "_EUIGlobal", page = "General", section = "BACKUPS", highlight = "Include All Profiles" },
            },
            {
                -- The Frame Spacing row of FRAME DISPLAY on the Frames (Raid) page (both clients; PR #3767).
                module = "Raid & Party Frames",
                title  = "Wider Frame Spacing",
                desc   = "Frame Spacing and Group Spacing now go up to 50, leaving room for buffs and debuffs between frames",
                nav    = { module = "EllesmereUIRaidFrames", page = "Frames", section = "FRAME DISPLAY", highlight = "Frame Spacing" },
            },
            {
                -- No setting: the Italian locale (PR #3783).
                module = "Localization",
                title  = "Italian Translation",
                desc   = "EllesmereUI is now translated into Italian",
            },
        },
        fixes = {
            { module = "Action Bars", text = "The Queue Status mover in Unlock Mode now matches the eye's Edit Mode Size." },
            { module = "AuraBuff Reminders", text = "Opening Icon Shape with a Border Style other than Solid no longer causes a Lua error." },
            { module = "AuraBuff Reminders", text = "Weapon reminders now recognize fist weapons, bows and guns, so the Weightstone reminder shows for a fist weapon." },
            { module = "AuraBuff Reminders", forever = true, text = "Target Tracking shows in combat again for hunters whose profile kept an old In Combat setting that hid it." },
            { module = "AuraBuff Reminders", forever = true, text = "Raid Buffs no longer offers In Combat under Where to Show and stays hidden in combat, where those buffs cannot be read." },
            { module = "Blizzard Skins+", text = "Merchant window: the Show As List view shows item names and prices again, lines up with the grid view with a slim scroll bar, and the class filter sits beside the search box." },
            { module = "Blizzard Skins+", text = "Merchant window: prices no longer leave empty space for coins they don't use, and prices and quest reward money no longer show their amounts cut off with \"...\"." },
            { module = "Blizzard Skins+", text = "Merchant window: item rows no longer overlap when another addon shows more items per page." },
            { module = "Blizzard Skins+", text = "The first NPC dialog window after a reload no longer shows its options out of line with their icons." },
            { module = "Blizzard Skins+", forever = true, text = "Character sheet: the off-hand enchant no longer overlaps the bracer enchant, and long enchant names are cut short, on the first open after login." },
            { module = "Cooldown Manager", text = "A Replace with Buff icon no longer hides, fades or glows from its spell's On Cooldown effects while the buff is up." },
            { module = "Damage Meters", retail = true, text = "Default Spec Icons show spec icons again in combat instead of class icons." },
            { module = "Data Bars", text = "A renamed bar's Unlock Mode mover shows its new name right away." },
            { module = "Forever Essentials", forever = true, text = "The Fishing Key now accepts mouse buttons such as Mouse 4 and Mouse 5." },
            { module = "General", text = "Searching for a setting inside a checklist (like Talking Head) now jumps to and highlights its row." },
            { module = "Group Finder", forever = true, text = "Ticking a language under Choose Languages no longer leaves dark bars over the menu, and the Activity Filter no longer flickers on a tick." },
            { module = "Mythic+ Tools", text = "The Battle Res icon's border corners no longer slip behind the recharge swipe." },
            { module = "Nameplates", text = "Enemy nameplates no longer draw twice, show another mob's health or debuffs, or leave a stale bar over another NPC." },
            { module = "Nameplates", retail = true, text = "Friendly players from other realms show their bare name again instead of \"(*)\"; Show Realm Names in the Friendly Nameplate Settings adds the realm." },
            { module = "Profiles", text = "Reset ALL no longer turns off Automatic Backups and the other backup settings." },
            { module = "Quest Tracker", forever = true, text = "Hovering a quest item button now shows only the item's tooltip, without the quest's tooltip overlapping it." },
            { module = "Raid & Party Frames", forever = true, text = "Wild Growth is now part of the Buff Manager's Core Healing Buffs." },
            { module = "Unit Frames", text = "A translucent health bar no longer turns nearly solid under a Health Bar Overlay portrait at low Overlay Opacity." },
            { module = "Localization", retail = true, text = "The options show the language picked in EUI Options Language again instead of English." },
            { module = "Localization", text = "Spanish, Korean and Traditional Chinese translations updated." },
        },
    },
    {
        -- A mini patch: no hero cards and no thank-you line.
        version = "10.0.5",
        releaseDate = "02/12/2026",
        features = {
            {
                -- The Portrait Mode row of PORTRAIT on the Main Frames page (both clients); the party frames'
                -- Portrait Mode on Raid & Party Frames' Party page offers the same mode.
                module = "Unit Frames",
                title  = "Health Bar Overlay Portraits",
                desc   = "A new Portrait Mode shows the 3D portrait inside the filled part of the health bar, on the player, target, focus, boss and party frames",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "PORTRAIT", highlight = "Portrait Mode" },
            },
        },
        fixes = {
            { module = "Action Bars", text = "With Always Show Buttons off, empty slots now show while you drag a spell or item in combat, and what you place on one shows right away instead of looking empty until combat ends." },
            { module = "Action Bars", text = "After a reload in combat, the action bars keep their look (borders, button style, icon crop) instead of showing Blizzard's default buttons until combat ends." },
            { module = "Action Bars", forever = true, text = "While mind controlling with the Gnomish Mind Control Cap, the pet bar shows its command icons instead of blank buttons." },
            { module = "Blizzard Skins+", text = "Merchant window: other addons' marks on vendor items (transmog icons, known-item tints, upgrade arrows) show at every vendor again; pages hold Blizzard's 10 items unless you search, sort or expand." },
            { module = "Blizzard Skins+", text = "Merchant window: when another addon replaces the vendor's item grid, the reskin keeps only the window's look and leaves the layout to that addon." },
            { module = "Blizzard Skins+", text = "Merchant window: a button another addon puts on Blizzard's Sell Junk button is no longer stretched across the footer." },
            { module = "Blizzard Skins+", forever = true, text = "Character sheet: a wand's or other ranged weapon's item level no longer shows far to the right of the weapon slots on the first open." },
            { module = "Cooldown Manager", text = "Keybinds on cooldown icons show the key for your current stance or form when a spell sits on several stance or form bars under different keys." },
            { module = "General", text = "The setup wizard's layouts now place the Battle.net toast above the chat and, on WoW Forever, the world refresh timer above the toast." },
            { module = "General", text = "A shortened setting name no longer shows in full over its controls when you hover the setting." },
            { module = "Nameplates", text = "With Name | Level, a long name is shortened so the level always shows in full." },
            { module = "Player Aura Bars", text = "Turning Use Blizzard Buffs back off now hides Blizzard's buff and debuff frames again right away." },
            { module = "Player Aura Bars", text = "Filters you add in Edit Filters are turned on when you close the popup, and All Buffs or Has Duration is unchecked so they show." },
            { module = "Player Aura Bars", text = "Hovering a dimmed Show box in a Buffs bar's Filters list now tells you to uncheck All Buffs or Has Duration to show only specific filters." },
            { module = "Player Aura Bars", text = "The bar preview in the options shows only the icons the bar can actually show, instead of filling the rest of the bar with red X's." },
            { module = "Player Aura Bars", forever = true, text = "The Buffs bar's preview shows real buff icons instead of question marks." },
        },
    },
    {
        -- A mini patch: no hero cards and no thank-you line.
        version = "10.0.4",
        releaseDate = "01/12/2026",
        features = {
            {
                -- The Blizzard Quest Styling row of the Quest card on the Window Skins page (both clients).
                module = "Blizzard Skins+",
                title  = "Blizzard Quest Styling",
                desc   = "The quest window's look from before 10.0 is back as an option on the Quest card. Off by default",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins" },
            },
            {
                -- The Rounded Buttons row of BLIZZARD POPUPS & MENUS on the Tooltips, Menus & Popups page (both clients).
                module = "Blizzard Skins+",
                title  = "Rounded Buttons",
                desc   = "Turn off the rounded corners of the buttons in skinned windows and Blizzard popups",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Tooltips, Menus & Popups", section = "BLIZZARD POPUPS & MENUS", highlight = "Rounded Buttons" },
            },
            {
                -- The Frigid Power Glow and Frigid Power Audio rows of the Ice Barrier icon's menu (WoW Forever Mages).
                module  = "Cooldown Manager",
                forever = true,
                title   = "Frigid Power Glow",
                desc    = "Mages: the Ice Barrier icon can glow while Frigid Power is down, always, in dungeons and raids or in combat, with a sound as it runs out. Set it in the icon's menu, off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUICooldownManager", page = "CDM Bars" } or nil,
            },
            {
                -- No setting: the roll buttons' tooltips on the Loot Roll Frame (both clients).
                module = "Quality of Life",
                title  = "Rolls on the Roll Buttons",
                desc   = "The Need, Greed and Transmog tooltips on the Loot Roll Frame show each player's roll beside their name",
                nav    = { module = "EllesmereUIQoL", page = "Loot", section = "ROLL RESULTS" },
            },
        },
        fixes = {
            { module = "Bags", text = "Opening the bags with Relaxed Animations on no longer stutters." },
            { module = "Blizzard Skins+", text = "Items you cannot use are tinted red again in the merchant window, with their quality border, as before 10.0." },
            { module = "Blizzard Skins+", text = "The quest and gossip windows' buttons are the standard skinned window buttons again, a little larger and in your font." },
            { module = "Blizzard Skins+", text = "Popup buttons now take the Element & Text Color every time a popup shows." },
            { module = "Blizzard Skins+", text = "Fixed quest windows from objects on the ground sometimes showing dark, overlapping text." },
            { module = "Blizzard Skins+", text = "Button borders in skinned windows and popups no longer look slightly blurry at some UI scales." },
            { module = "Blizzard Skins+", text = "The popup preview on the Tooltips & Menus page no longer draws its borders slightly blurry." },
            { module = "Blizzard Skins+", forever = true, text = "Fixed a Lua error from the quest window skin with the Gamepad interface style." },
            { module = "Blizzard Skins+", forever = true, text = "Fixed a Lua error when opening the character window in combat." },
            { module = "Blizzard Skins+", forever = true, text = "The Collections window's tabs stay in their side strip, and the accent underline shows on the open tab." },
            { module = "Chat", text = "Tabs of chat windows you create now sit level with the General and Combat Log tabs." },
            { module = "Quality of Life", text = "Loot Roll Frame: holding Shift over an item's icon now compares it with your equipped gear." },
            { module = "Quality of Life", forever = true, text = "Loot Roll Frame: two items rolling at once no longer show each other's picks." },
            { module = "Quest Tracker", forever = true, text = "Collapsing and expanding zones and quests no longer stutters with Relaxed Animations." },
            { module = "Raid & Party Frames", text = "Square buff indicators now follow Corner Radius, and buff, debuff and dispel colors stay inside a rounded frame's corners." },
            { module = "Raid & Party Frames", text = "The threat border now follows a rounded frame's corners." },
            { module = "Raid & Party Frames", text = "A debuffed pet's frame now shows its health instead of a full bar in the debuff's color." },
        },
    },
    {
        -- A milestone release: its banner (patch.milestone, EUI_WhatsNew_Options.lua) holds the four
        -- heroes as the usual hero cards; the site lists them as usual. A hero's `tile` line is no
        -- longer shown in game (the cards show its desc).
        version = "10.0",
        releaseDate = "01/12/2026",
        thanks = true,
        milestone = {
            eyebrow     = "A MILESTONE UPDATE",
            title       = "EllesmereUI",
            titleAccent = "10.0",
            desc        = "Our biggest update yet: new customizations for every module, calmer motion, an easier way to every setting, and a guided start for new players.",
            -- The release video (EllesmereUI_VideoGuides.lua): the name of the constant.
            url         = "RELEASE10_VIDEO_URL",
        },
        heroes = {
            {
                -- The Appearance section's Theme tab (both clients).
                title = "Appearance",
                desc  = "A new Appearance section sets the look of every module in one place: icon shapes, bar textures, window borders, fonts and colors. Its Theme tab restyles everything in one click, and My Custom Setup brings your own look back.",
                tile  = "Themes, icons, bars, windows, fonts and colors for every module, set in one place.",
                nav   = { module = "_EUIAppearance", page = "Theme" },
            },
            {
                -- The Appearance section's Motion tab (both clients).
                title = "Relaxed Animations",
                desc  = "Windows, menus and tooltips fade in and out, bars fill smoothly and numbers count up. Pick Relaxed on the Appearance Motion tab and choose which animations you want; off by default.",
                tile  = "Soft fades, smooth bars and gentle motion. Pick the animations you want.",
                nav   = { module = "_EUIAppearance", page = "Motion" },
            },
            {
                -- Starts the mode, as its sidebar row does (both clients).
                title   = "Click to Edit Anything",
                desc    = "Hover anything EllesmereUI shows to highlight it, then click it to open its settings. Start it from its sidebar row, a keybind or /euiedit, with or without the options window open.",
                tile    = "Click anything on screen to open its settings. Click here to try it.",
                onClick = function() EllesmereUI._ClickToEditFromSidebar() end,
            },
            {
                -- Opens Create New with only its setup wizard side, the copy
                -- side greyed out (both clients; owner 2026-12-01).
                title   = "Setup Wizard",
                desc    = "New installs start with a short setup wizard: pick your modules, style, motion, theme, layout and window skinning. One reload at the end applies it all.",
                tile    = "New installs pick their modules, style, motion and layout in a few steps. Click here to set up a new profile with it.",
                onClick = function()
                    if EllesmereUI._ShowNewProfilePopup then EllesmereUI._ShowNewProfilePopup({ wizardOnly = true }) end
                end,
            },
        },
        features = {
            {
                -- The Retail Bag Skin row of MICRO MENU & BAGS on the Menu, Bags & Rep Bars page (WoW Forever only).
                module  = "Action Bars",
                forever = true,
                title   = "Retail Bag Skin",
                desc    = "The bag bar can take retail's look: a round backpack, smaller round bag slots and the arrow that collapses them",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIActionBars", page = "Menu, Bags & Rep Bars", section = "MICRO MENU & BAGS", highlight = "Retail Bag Skin" } or nil,
            },
            {
                -- The CONSUMABLES section of the Auras, Buffs & Consumables page (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Elixirs Reminder",
                desc    = "Consumables can remind you of a missing Spell Power, Mana Regen, Health Regen, Healing Done, Attack Power or school damage elixir",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "CONSUMABLES" } or nil,
            },
            {
                -- The SELF BUFFS section of the Auras, Buffs & Consumables page (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Hunter's Mark Reminder",
                desc    = "Out of combat, an unmarked enemy target shows a Hunter's Mark reminder you can click to cast",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "SELF BUFFS" } or nil,
            },
            {
                -- The RAID BUFFS section of the Auras, Buffs & Consumables page (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Shadow Protection Reminder",
                desc    = "Raid Buffs can remind you to cast Shadow Protection on your group",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "RAID BUFFS" } or nil,
            },
            {
                -- The Expand Merchant UI row of the Merchant card's MERCHANT OPTIONS (both clients).
                module = "Blizzard Skins+",
                title  = "Merchant Window Redesign",
                desc   = "The merchant window gets search, sorting and a larger grid",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "MERCHANT OPTIONS", highlight = "Expand Merchant UI" },
            },
            {
                -- The Border Style row of GLOBAL SETTINGS on the Window Skins page (both clients).
                module = "Blizzard Skins+",
                title  = "Window Skins Global Settings",
                desc   = "One set of border, background and bar style settings for every reskinned window",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "GLOBAL SETTINGS", highlight = "Border Style" },
            },
            {
                -- The Window Skins page, where the Item Text card is (both clients).
                module = "Blizzard Skins+",
                title  = "Item Text Skin",
                desc   = "Books, letters and other readable items get the window skin",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins" },
            },
            {
                -- The Window Skins page, where the Quest card is (both clients).
                module = "Blizzard Skins+",
                title  = "Quest Window Redesign",
                desc   = "The quest window is redesigned with reward cards, and the quest and gossip windows get new footer buttons and a text size setting",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins" },
            },
            {
                -- The Window Skins page, where the World Map card is (WoW Forever only).
                module  = "Blizzard Skins+",
                forever = true,
                title   = "Quest Log Redesign",
                desc    = "The world map's quest log takes the quest tracker's look and quest cards, and its quest details get reward cards",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins" } or nil,
            },
            {
                -- The Window Skins page, where the Pause Menu card is (both clients).
                module = "Blizzard Skins+",
                title  = "Skinned Game Menu",
                desc   = "The game menu is a window skin with a card of its own, with the window frame and buttons",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins" },
            },
            {
                -- The Character Sheet card's CORE OPTIONS on the Window Skins page (WoW Forever only).
                module  = "Blizzard Skins+",
                forever = true,
                title   = "New Character Sheet Look",
                desc    = "The character sheet has a new look with tabs along the bottom, and the inspect window matches it",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "CORE OPTIONS" } or nil,
            },
            {
                -- The World Refresh Timer card on the Window Skins page; its box is in Unlock Mode (WoW Forever only).
                module  = "Blizzard Skins+",
                forever = true,
                title   = "World Refresh Timer",
                desc    = "The world refresh countdown takes the window skin, moves in Unlock Mode, and always stays on screen, even with your chat at the top",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins" } or nil,
            },
            {
                -- Textured Background sits in the Bar Texture cog, BAR LAYOUT on the Tracking Bars page (both clients).
                module = "Cooldown Manager",
                title  = "Textured Background",
                desc   = "A Tracking Bar's background can show the bar texture too, tinted by its Background Color",
                nav    = { module = "EllesmereUICooldownManager", page = "Tracking Bars", section = "BAR LAYOUT", highlight = "Bar Texture" },
            },
            {
                -- Has Data is a condition of the window's visibility list on the Damage Meters page (both clients).
                module = "Damage Meters",
                title  = "Has Data Visibility",
                desc   = "Show a window only while its meter type and segment have rows, or hide it while they do",
                nav    = { module = "EllesmereUIDamageMeters", page = "Damage Meters" },
            },
            {
                -- The Most Valuable Quest Reward row of GENERAL on the Forever Essentials General page (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Best Value Reward",
                desc    = "Most Valuable Quest Reward can mark the best reward with a Best Value label or the money bag",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "GENERAL", highlight = "Most Valuable Quest Reward" } or nil,
            },
            {
                -- The Unit Frames HEALTH BAR section, one of the many rows with a gradient swatch (both clients).
                module = "General",
                title  = "Gradients",
                desc   = "Most bars, backgrounds and borders can blend between two colors: click the gradient swatch beside a color to pick both ends and the direction",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "HEALTH BAR" },
            },
            {
                -- The Appearance section's Icons tab, which sets the corners of every module (both clients).
                module = "General",
                title  = "Corners, Crops and Borders Everywhere",
                desc   = "Action bars, cast bars, class resources, nameplate auras, meters, popups, menus and more can round their corners, with new crop and border color options",
                nav    = { module = "_EUIAppearance", page = "Icons" },
            },
            {
                -- The Debug Mode card at the top of the Global Settings General page (both clients).
                module = "General",
                title  = "Debug Mode",
                desc   = "Turn your other addons off for this character to test EUI alone, and copy every Lua error it saves",
                nav    = { module = "_EUIGlobal", page = "General" },
            },
            {
                -- Nothing to open: the search box on every module page (both clients).
                module = "General",
                title  = "Search Inside Cogs",
                desc   = "A module page's search box also finds settings inside a row's cog, by the row's own words too (\"icon zoom\"), and the cog's dot pulses while the result is highlighted",
            },
            {
                -- The Unlock Mode Keybind row of UNLOCK MODE & CLICK TO EDIT ANYTHING on the General page (both clients).
                module = "General",
                title  = "Unlock Mode and Click to Edit Keybinds",
                desc   = "Bind keys to Unlock Mode and Click to Edit Anything on the General page",
                nav    = { module = "_EUIGlobal", page = "General", section = "UNLOCK MODE & CLICK TO EDIT ANYTHING", highlight = "Unlock Mode Keybind" },
            },
            {
                -- The Keyboard Shortcuts row of SEARCH on the Global Settings General page (both clients; PR #3751).
                module = "General",
                title  = "Undo in the Options",
                desc   = "An Undo button in the options window steps back through your last changes, and Escape closes the open menu or popup before the window; optional Ctrl+Z, Ctrl+Y and Ctrl+F shortcuts",
                nav    = { module = "_EUIGlobal", page = "General", section = "SEARCH", highlight = "Keyboard Shortcuts" },
            },
            {
                -- Group Finder's one page on WoW Forever (WoW Forever only).
                module  = "Group Finder",
                forever = true,
                title   = "Looking For Group Window",
                desc    = "Group Finder works in the Looking For Group window, with its own group list, dungeon squares and directions to every dungeon entrance",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIGroupFinder", page = "Premade Search" } or nil,
            },
            {
                -- The Smooth Health Bars row of HEALTH AND CAST BAR on the Nameplates Display page (both clients).
                module = "Nameplates",
                title  = "Smooth Health Bars",
                desc   = "Enemy nameplate health bars can slide smoothly to their new values",
                nav    = { module = "EllesmereUINameplates", page = "Display", section = "HEALTH AND CAST BAR", highlight = "Smooth Health Bars" },
            },
            {
                -- The toggle sits in the Cast Color cog, CAST COLORS AND EFFECTS on the Display page (both clients).
                module = "Nameplates",
                title  = "Interrupt on CD Color Toggle",
                desc   = "A toggle in the Cast Color cog turns off the cast bar tint shown while your interrupt is on cooldown",
                nav    = { module = "EllesmereUINameplates", page = "Display", section = "CAST COLORS AND EFFECTS", highlight = "Cast Color" },
            },
            {
                -- The toggle sits in the first row's cog of FRIENDLY PLAYERS on the Friendly Plates page (both clients).
                module = "Nameplates",
                title  = "Markers In Front of Nameplates",
                desc   = "Friendly players' raid markers can draw above every nameplate",
                nav    = { module = "EllesmereUINameplates", page = "Friendly Plates", section = "FRIENDLY PLAYERS", highlight = "Friendly Nameplate Style" },
            },
            {
                -- The Icon Style and Icon Side rows in the Quest Objective Text part of a Core Positions slot's cog (both clients).
                module = "Nameplates",
                title  = "Quest Objective Icon Style and Side",
                desc   = "The quest objective type icon can use EllesmereUI's own art, a skull for kill objectives, and sit left of the count",
                nav    = { module = "EllesmereUINameplates", page = "Display", section = "CORE POSITIONS" },
            },
            {
                -- The Waypoint Arrival row of CELEBRATION TRIGGERS on the Party Mode page (both clients).
                module = "Party Mode",
                title  = "Waypoint Arrow and Arrival",
                desc   = "The Waypoint Arrow joins Spinning, and a new Waypoint Arrival celebration trigger",
                nav    = { module = "EllesmereUIPartyMode", page = "Party Mode", section = "CELEBRATION TRIGGERS", highlight = "Waypoint Arrival" },
            },
            {
                -- The Create New button on the Profiles page of Profiles & Presets (both clients).
                module = "Profiles",
                title  = "New Profiles from the Setup Wizard",
                desc   = "Create New can copy your current profile or start a fresh one through the setup wizard, with the same starting look a new install gets",
                nav    = { module = "_EUIProfiles", page = "Profiles" },
            },
            {
                -- The BACKUPS section on the Global Settings General page; the list is the Backups card on Profiles (both clients).
                module = "Profiles",
                title  = "Automatic Backups",
                desc   = "Turn on backups taken after an update and before a reset, import, profile delete or sync, then restore any of them from the Profile Backups card on the Profiles page",
                nav    = { module = "_EUIGlobal", page = "General", section = "BACKUPS", highlight = "Enable Automatic Backups" },
            },
            -- Level Up Toast PAUSED (owner 2026-12-01, coming back later): the feature is
            -- out of the QoL TOC and its row is commented out, so its card is too.
            -- {
            --     -- The Level Up Toast row of GENERAL on the Quality of Life page (both clients).
            --     module = "Quality of Life",
            --     title  = "Level Up Toast",
            --     desc   = "A calm toast with your new level and what it gave you replaces Blizzard's level-up banner; it can be turned off in Quality of Life",
            --     nav    = { module = "EllesmereUIQoL", page = "QoL", section = "GENERAL", highlight = "Level Up Toast" },
            -- },
            {
                -- The Waypoint Arrow row of WAYPOINTS, at the bottom of the Quality of Life page (both clients).
                module = "Quality of Life",
                title  = "Waypoint Arrow",
                desc   = "An optional movable arrow pointing to your tracked quest, map pin or corpse, with the distance under it",
                nav    = { module = "EllesmereUIQoL", page = "QoL", section = "WAYPOINTS", highlight = "Waypoint Arrow" },
            },
            {
                -- The Shifter page (both clients).
                module = "Quality of Life",
                title  = "Shifter Battleground Windows",
                desc   = "The battleground scoreboard and end-of-match window move with Shift+drag and zoom with Shift+scroll",
                nav    = { module = "EllesmereUIQoL", page = "Shifter" },
            },
            {
                -- The Hide Row row of ROLL RESULTS on Quality of Life's Loot page (both clients).
                module = "Quality of Life",
                title  = "Loot Roll Hide Row",
                desc   = "Hide Row picks when a loot roll leaves the list after you pick: at once on a Pass and after the roll ends otherwise (the default), always after the roll ends, or at once on any pick",
                nav    = { module = "EllesmereUIQoL", page = "Loot", section = "ROLL RESULTS", highlight = "Hide Row" },
            },
            {
                -- The Hide Unavailable Roll Options row of ROLL RESULTS on Quality of Life's Loot page (both clients).
                module = "Quality of Life",
                title  = "Hide Unavailable Roll Options",
                desc   = "The Loot Roll Frame can hide the roll buttons an item does not allow instead of graying them out",
                nav    = { module = "EllesmereUIQoL", page = "Loot", section = "ROLL RESULTS", highlight = "Hide Unavailable Roll Options" },
            },
            {
                -- No setting: the roll buttons' tooltips on the Loot Roll Frame (both clients).
                module = "Quality of Life",
                title  = "Who Picked, on the Roll Buttons",
                desc   = "Hovering Need, Greed, Transmog or Pass on the Loot Roll Frame lists who picked it",
                nav    = { module = "EllesmereUIQoL", page = "Loot", section = "ROLL RESULTS" },
            },
            {
                -- The Header Line row of DISPLAY: the EUI Quest Tracker page on WoW Forever, the Quest Tracker page on retail.
                module = "Quest Tracker",
                title  = "Header Line Opacity",
                desc   = "The Header Line has an Opacity setting in its cog",
                nav    = EllesmereUI.IS_FOREVER and { module = "EllesmereUIQuestTracker", page = "EUI Quest Tracker", section = "DISPLAY", highlight = "Header Line" } or { module = "EllesmereUIQuestTracker", page = "Quest Tracker", section = "DISPLAY", highlight = "Header Line" },
            },
            {
                -- The EUI Quest Tracker page; the cards have no setting (WoW Forever only).
                module  = "Quest Tracker",
                forever = true,
                title   = "Quest Hover Cards",
                desc    = "Hovering a quest shows a card with its objectives, your group's progress and its rewards",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIQuestTracker", page = "EUI Quest Tracker" } or nil,
            },
            {
                -- The Quest Icons row of QUEST LIST on the EUI Quest Tracker page (WoW Forever only).
                module  = "Quest Tracker",
                forever = true,
                title   = "Quest Icons",
                desc    = "Quest icons can use Blizzard's style, a progress ring that fills as you go, or none",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIQuestTracker", page = "EUI Quest Tracker", section = "QUEST LIST", highlight = "Quest Icons" } or nil,
            },
            {
                -- The EUI Quest Tracker page (WoW Forever only).
                module  = "Quest Tracker",
                forever = true,
                title   = "EUI Quest Tracker Upgrades",
                desc    = "Collapse arrows on every quest, zone names that fold, a Pinned group, a Header Line below the header and rounded Quest Details",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIQuestTracker", page = "EUI Quest Tracker" } or nil,
            },
            {
                -- The Quickdraw page (both clients).
                module = "Quickdraw",
                title  = "Custom Icons",
                desc   = "Custom macros and nested menus can have their own icon, and Shift + right-click edits them",
                nav    = { module = "EllesmereUIQuickdraw", page = "Quickdraw" },
            },
            {
                -- The Show Blizzard's Totem Bar row of BLIZZARD'S TOTEM BAR on the Totem Bar page (WoW Forever only).
                module  = "Resource Bars",
                forever = true,
                title   = "Show Blizzard's Totem Bar",
                desc    = "Shamans can hide Blizzard's totem bar",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIResourceBars", page = "Totem Bar", section = "BLIZZARD'S TOTEM BAR", highlight = "Show Blizzard's Totem Bar" } or nil,
            },
            {
                -- Show Totem Duration sits in the Timer Settings cog on Show Timer, CALL TOTEM BAR on the Totem Bar page (WoW Forever only).
                module  = "Resource Bars",
                forever = true,
                title   = "Call Totem Bar Totem Duration",
                desc    = "Each element slot of the Call Totem Bar can show how long its totem has left, then the spell's cooldown once the totem is gone",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIResourceBars", page = "Totem Bar", section = "CALL TOTEM BAR", highlight = "Show Timer" } or nil,
            },
            {
                -- Font Outline sits in each totem bar's Timer Settings cog on Show Timer, on the Totem Bar page (both clients).
                module = "Resource Bars",
                title  = "Totem Timer Font Outline",
                desc   = "The Totem Bar timers can use their own font outline",
                nav    = { module = "EllesmereUIResourceBars", page = "Totem Bar" },
            },
            {
                -- Health Missing # is a value of the health text dropdowns on the Main Frames page (both clients).
                module = "Unit Frames",
                title  = "Health Missing Text",
                desc   = "Health texts and the Bottom Text Bar can show how much health is missing, also as [hp:missing] in Custom text",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "HEALTH BAR", highlight = "Left Text" },
            },
            {
                -- Smooth Power Bars sits in the Power Bar Fill cog on Power Bar Height, POWER BAR on the Main Frames page; the Mini Frames pages have it too (both clients).
                module = "Unit Frames",
                title  = "Smooth Power Bars",
                desc   = "Power bars can fill smoothly as power changes, as Smooth Health Bars does for health",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "POWER BAR", highlight = "Power Bar Height" },
            },
        },
        fixes = {
            { module = "Action Bars", text = "Advanced Fade's Fade Out Time now also applies when a Mouseover bar fades out as the cursor leaves it." },
            { module = "Action Bars", text = "The paging arrows and page keys change Action Bar 1's buttons in forms, stances and stealth again when the bar has a paging option set; a page switched to by hand stays until you return to page 1, as on Blizzard's bar." },
            { module = "Action Bars", retail = true, text = "With patch 12.1.7, the Queue Status eye stays where you placed it and a hidden Bag Bar stays hidden after a loading screen." },
            { module = "Action Bars", text = "Clicks on the empty part of a collapsed Bag Bar now reach the world behind it." },
            { module = "AuraBuff Reminders", forever = true, text = "Weapon Stones and Oils now finds oils kept in a profession bag in the fifth bag slot." },
            { module = "AuraBuff Reminders", forever = true, text = "The Scrolls and Elixirs settings menu turns on as soon as a stat is ticked." },
            { module = "Bags", forever = true, text = "The bank's bag slots popup now lets you buy the next bag slot." },
            { module = "Bags", text = "Changing Window Scale no longer moves the bag and bank windows." },
            { module = "Bags", text = "Bags the mailbox opened close again when you close the mailbox." },
            { module = "Bags", text = "The New Custom Category popup now has a close button." },
            { module = "Bags", text = "Bank items now show their equipment set name while Show Set Name on Gear is on." },
            { module = "Blizzard Skins+", text = "Tooltips from addon minimap buttons, the Settings panel and the quest log now show the EllesmereUI tooltip look from the first hover after a reload, instead of Blizzard's border." },
            { module = "Blizzard Skins+", retail = true, text = "The character sheet shows your character as it opens, instead of a moment after the window." },
            { module = "Blizzard Skins+", text = "Opening the talents, spellbook and other skinned windows no longer stutters." },
            { module = "Blizzard Skins+", forever = true, text = "The Mail Alt List forgets a friend's character not seen online for 90 days." },
            { module = "Blizzard Skins+", forever = true, text = "The List Self button in the Looking For Group window now looks disabled until you pick a category and activity." },
            { module = "Blizzard Skins+", forever = true, text = "The character sheet's stats list shows buffed and lowered stats in their section's color, instead of Blizzard's green and red." },
            { module = "Blizzard Skins+", text = "Buttons in skinned windows have a softer pixel border, and window and popup buttons have rounded corners with a lighter hover kept inside them." },
            { module = "Blizzard Skins+", text = "The tooltip's Font Size Scale is now Text Size Scale in the Blizzard Tooltip section, where the other tooltip settings are." },
            { module = "Blizzard Skins+", retail = true, text = "The Mail, Professions Book and Collections skins and the character and inspect sheets' square item icons work with patch 12.1.7's reworked windows." },
            { module = "Chat", text = "The Chat Menu sidebar icon now opens the chat menu on the Blizzard and Classic styles, and dims with a note while another chat tab is selected." },
            { module = "Chat", text = "An Accent Color panel border follows accent color changes right away." },
            { module = "Cooldown Manager", text = "Also Show Below now shows a buff that reached its last seconds in combat as soon as combat ends." },
            { module = "Cooldown Manager", text = "Self-linked cooldowns (for example Death Wish and Reckless Swings on WoW Forever) no longer stay grey in combat while ready." },
            { module = "Cooldown Manager", text = "Tracking Bars in a group stack without gaps again: bars for spells you have not learned give up their spot, and bars for custom spell IDs keep theirs only while the buff is up (always in keys and raids)." },
            { module = "Cooldown Manager", text = "Glow at Stacks on a target debuff (for example Sunder Armor) now lights as soon as the target reaches the stack count, instead of seconds late or after a target swap." },
            { module = "Cooldown Manager", text = "The hints at the bottom of the Tracking Bars Currently Editing menu fit inside the menu in every language, and the drag hint shows only when a bar has somewhere to go." },
            { module = "Damage Meters", text = "Spec and class icons on meter bars are zoomed in a little more by default." },
            { module = "Forever Essentials", forever = true, text = "Show Solo Player Zones is now Show Player Zones in LFG." },
            { module = "Forever Essentials", forever = true, text = "Map Markers shows the dungeon entrances in Stranglethorn Vale, Dustwallow Marsh, Azshara, Un'Goro Crater and The Riverglades, which were missing." },
            { module = "Forever Essentials", forever = true, text = "Loot Feed: Feral Combat skill-ups now show the skill's real maximum instead of 1." },
            { module = "General", text = "Our own tooltips now match your game tooltip settings: background, border, rounded corners and font size." },
            { module = "General", text = "Spell and item icons no longer go blank in scrolling dropdown lists, such as the Extra Spells lists, the Quickdraw picker and the Cooldown Manager spell picker." },
            { module = "General", text = "Checkbox and reorderable dropdown lists no longer close while you drag their scrollbar or a row past the list's edge." },
            { module = "General", text = "Pressing Escape over a module's Sync popup in the sidebar, or over the Create/Update Sync Group confirm, now closes only that popup instead of the whole settings window, and both popups have a close button." },
            { module = "General", text = "A conditional override now applies to a setting a spec override also changes while you play a spec outside that spec override's group; before, any spec override of a setting kept every conditional override off it." },
            { module = "General", forever = true, text = "An empty custom friends group keeps its header, so you can still rename, recolor, move or delete it." },
            { module = "General", forever = true, text = "The Macro Factory's Food and Drink macros now use Enriched Manna Biscuits." },
            { module = "General", text = "In Unlock Mode, dragging an element starts right away, and the Cast Bar snaps by its outline's real edges." },
            { module = "General", text = "In Unlock Mode, an element grabbed by its hover panel outside its own outline can now be dragged flush to the screen edge." },
            { module = "General", text = "In Unlock Mode, Element Options opens the settings of the Raid Frames and the Player Cast Bar again." },
            { module = "General", text = "In Unlock Mode, the GCD Bar, Swing Timer, Totem Bars and Arcane Soul Helper now have Element Options in their cog menu." },
            { module = "General", text = "A font from a SharedMedia addon no longer sometimes falls back to the game's standard font on unit frame and name texts after starting the game." },
            { module = "General", text = "Auto-Accept Friend Invites works with patch 12.1.7's invites, and accepts invites on WoW Forever again." },
            { module = "Group Finder", retail = true, text = "Fixed a Lua error in the applicant list while you are in a listed group you do not lead." },
            { module = "Group Finder", retail = true, text = "With patch 12.1.7, the voice filter word finds groups that list Discord or another voice mode, and Start a Group's voice chat dropdown takes the window's look." },
            { module = "Minimap", text = "The friends tooltip on the minimap now closes as soon as you move away, while you can still move onto it to whisper or invite." },
            { module = "Minimap", text = "An Accent Color border keeps its opacity when the accent color changes." },
            { module = "Minimap", retail = true, text = "With patch 12.1.7, Blizzard's hidden zone text above the minimap no longer opens the world map when clicked after a loading screen." },
            { module = "Mythic+ Tools", text = "Cast Bars with a custom size no longer sit off their spot after a reload while Where to Show keeps them hidden." },
            { module = "Nameplates", text = "With Class Resource Position Bottom and the cast bar moved above the health bar, the class resource no longer jumps up to the cast bar while the target casts." },
            { module = "Nameplates", text = "Fixed a Lua error in arenas when an opponent's away/busy status or guild changed while friendly Status Tags or the guild line were on." },
            { module = "Nameplates", text = "The Friendly Nameplate Style, Nameplate Stacking and Show Enemy Pet Nameplates now follow a profile switch, an import or a Conditional Override without a reload." },
            { module = "Profiles", text = "Importing a full account string no longer brings the sender's version along, which could mark the patch notes as new." },
            { module = "Quality of Life", text = "The loot roll Bar Texture list now includes your SharedMedia textures." },
            { module = "Quality of Life", text = "The Loot Roll Frame now picks up rolls another addon makes for you, such as a loot council addon passing for the raid." },
            { module = "Quality of Life", text = "The Loot Roll Frame's roll list now opens only while you hover the timer bar, not the item name above it." },
            { module = "Quality of Life", text = "The Loot Roll Frame is now 400 wide with 44 px icons by default, down from 500 and 48; a size you set yourself stays." },
            { module = "Quality of Life", text = "The Loot Roll Frame's timer text is now white at size 11 by default." },
            { module = "Quality of Life", text = "With the Shifter on, a moved window opened during combat now goes to its saved spot and size once combat ends." },
            { module = "Quality of Life", forever = true, text = "The Legacy window's challenge list no longer goes blank while the Shifter is on." },
            { module = "Quest Tracker", forever = true, text = "Clicking a quest in the EUI Quest Tracker opens Quest Details, or the quest log with the new Quest Click Behavior option; fold a quest with its arrow or Ctrl-click." },
            { module = "Quest Tracker", forever = true, text = "The EUI Quest Tracker always shows its quest focus buttons and stays on screen." },
            { module = "Quest Tracker", forever = true, text = "Picking the EllesmereUI or WoW Forever look turns on the EUI Quest Tracker." },
            { module = "Quest Tracker", forever = true, text = "Quest Details shows the quest's level and its side line in the quest's difficulty color, no longer darkened." },
            { module = "Quest Tracker", forever = true, text = "The quest timer bar in the EUI Quest Tracker no longer changes width every second." },
            { module = "Quest Tracker", forever = true, text = "With Group Quests by Zone on, the first zone name no longer sits cramped under the Quests header." },
            { module = "Quest Tracker", forever = true, text = "Right-clicking a quest in the EUI Quest Tracker now offers Open Quest Log, Quest Details has an Open Quest Log button beside its close button, and Remove Focus now reads Unfocus." },
            { module = "Quest Tracker", forever = true, text = "Announce Progress no longer errors on objectives whose text has singular and plural forms (French and other clients)." },
            { module = "Raid & Party Frames", text = "Hovercast keys, the mouse wheel included, no longer stop working after your bindings refresh with the cursor on a frame, or when moving off a frame onto a unit on a key a frame binding also uses." },
            { module = "Raid & Party Frames", forever = true, text = "Light's Vigil and Oath of Light are in the Buff Manager's Core Healing Buffs and spell lists." },
            { module = "Raid & Party Frames", text = "The Buff and Debuff Manager sidebars now list their Overrides at the bottom, dim an override that cannot apply to your current spec with the reason, and no longer drop you back to your base settings when you click the override in effect." },
            { module = "Raid & Party Frames", text = "On the Buff and Debuff Manager pages, the locked Overrides button now says what ends the lock, such as leaving your raid group or the battleground." },
            { module = "Raid & Party Frames", text = "The Buff and Debuff Manager pages now show the settings of the override in effect, Base Icons included, instead of your base settings beside its tiles." },
            { module = "Resource Bars", text = "Switching targets in combat no longer shows \"Interface action failed because of an AddOn\" when a secure frame is anchored to a Resource Bar." },
            { module = "Resource Bars", text = "While the options search is in use, the Threshold & Hash Lines editor now opens right under its section, and opening one editor closes any other." },
            { module = "Unit Frames", text = "Hovering the pet, Target of Target or Focus Target frame now reveals it together with its Player, Target or Focus frame when that frame uses Mouseover visibility." },
            { module = "Unit Frames", text = "A Mouseover Player frame now also fades in on hover while you are in a vehicle." },
            { module = "Unit Frames", text = "The animated Rested Indicator no longer draws behind the player frame's border." },
            { module = "Unit Frames", forever = true, text = "Under a Mouseover Player frame, a hunter's pet happiness icon now fades in on hover, so its tooltip and Click to Feed work." },
            { module = "Unit Frames", forever = true, text = "Leader of the Pack no longer leaves extra icons in Player Aura Bars when druids move in and out of range." },
            { module = "Unit Frames", text = "Escape closes the Buff Blacklist popup instead of the options window behind it, and the popup has a close button." },
            { module = "Localization", text = "Brazilian Portuguese, German, Korean, Simplified Chinese, Spanish and Traditional Chinese translations updated." },
        },
    },
    {
        version = "9.9.6",
        releaseDate = "27/11/2026",
        thanks = true,
        features = {
            {
                -- The Well Fed row of CONSUMABLES on the Auras, Buffs & Consumables page; the click is on the
                -- reminder itself, with no setting of its own (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Click Well Fed to Eat",
                desc    = "Clicking the Well Fed reminder eats a buff food from your bags: your Action Picker pick, else the food you last ate, else the best one you can eat",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "CONSUMABLES", highlight = "Well Fed" } or nil,
            },
            {
                -- The Show Average Item Level row of CORE OPTIONS in the Character Sheet card on the Window Skins
                -- page; the inspect sheet's twin sits in INSPECT SHEET (WoW Forever only).
                module  = "Blizzard Skins+",
                forever = true,
                title   = "Show Average Item Level",
                desc    = "The character sheet shows your average item level under Blizz Default too, and the character and inspect sheets each gain a Show Average Item Level toggle",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "CORE OPTIONS", highlight = "Show Average Item Level" } or nil,
            },
            {
                -- The Tracking Bars page: Custom Cooldown ID is an entry of a bar's spell picker, under Custom
                -- Buff ID (both clients).
                module = "Cooldown Manager",
                title  = "Custom Cooldown ID",
                desc   = "Tracking Bars can follow the cooldown of any spell by its ID: pick Custom Cooldown ID in a bar's spell picker",
                nav    = { module = "EllesmereUICooldownManager", page = "Tracking Bars" },
            },
            {
                -- The CDM Bars page: Proc Glow and Max Charges Glow are rows of the menu of a spell added by ID
                -- (both clients).
                module = "Cooldown Manager",
                title  = "Glows for Custom Spells",
                desc   = "Spells added by ID now glow on procs like tracked spells, and their menu gains Proc Glow and Max Charges Glow",
                nav    = { module = "EllesmereUICooldownManager", page = "CDM Bars" },
            },
            {
                -- The CDM Bars page: Hidden (Until Castable) and Hidden Until Castable (Shift Icons) are values of
                -- Cooldown State Effect in an icon's menu (both clients).
                module = "Cooldown Manager",
                title  = "Hidden Until Castable",
                desc   = "A new Cooldown State Effect shows an icon only while its spell can be cast right now: usable, off cooldown and with enough resources. Works on spells added by ID too",
                nav    = { module = "EllesmereUICooldownManager", page = "CDM Bars" },
            },
            {
                -- The Enable Flight Timer row of FLIGHT TIMER on the Forever Essentials Travel page; the learning
                -- has no setting of its own (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Flight Times That Learn",
                desc    = "After you fly a route once, the flight timer and the flight map tooltip show its real time",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "Travel", section = "FLIGHT TIMER", highlight = "Enable Flight Timer" } or nil,
            },
            {
                -- The Player Aura Bars page of Unit Frames: both sliders sit in the Duration Text cog of a bar's
                -- Duration row (both clients).
                module = "Player Aura Bars",
                title  = "Decimals Below and Color Below",
                desc   = "A bar's Duration Text cog can show tenths of a second, and change the text's color, once an aura has only a few seconds left",
                nav    = { module = "EllesmereUIUnitFrames", page = "Player Aura Bars" },
            },
        },
        fixes = {
            { module = "AuraBuff Reminders", forever = true, text = "Raid Buffs reminders no longer count caster talent specs, such as Restoration druids or Holy paladins, as missing Battle Shout when their addons share their spec." },
            { module = "AuraBuff Reminders", forever = true, text = "The reminder row now shows Raid Buffs first, then Self Buffs, then Consumables." },
            { module = "AuraBuff Reminders", forever = true, text = "Divine Spirit reminders, and the Missing Buffs Spirit icon on Raid & Party Frames, no longer count warriors and rogues." },
            { module = "Cooldown Manager", text = "Tracking Bars for custom buff IDs now show their fill, timer and stacks in dungeon and raid combat, also for buffs Blizzard's Cooldown Manager does not track. The game draws these bars, so they show no corner radius, threshold colors, tick marks or Pandemic Glow." },
            { module = "Cooldown Manager", text = "On buff bars with Always Show Buffs or Keep Buffs in Same Place, a custom spell ID now shows in its place in the bar's order instead of at the end." },
            { module = "Cooldown Manager", text = "Spells added by ID now show their charges like spells from Blizzard's Cooldown Manager, with no Show Charges checkbox, and keep showing the recharge while a charge is in hand." },
            { module = "Cooldown Manager", text = "Tracking Bars with Charge Hash Lines now show the Stack Threshold color." },
            { module = "Cooldown Manager", text = "Tracking Bars with Decimals on now show tenths of a second in Mythic+ and raid combat too." },
            { module = "Forever Essentials", forever = true, text = "The flight timer now follows flights the server speeds up partway, so it reaches 0:00 as you land." },
            { module = "General", text = "Spell ID on Tooltip now shows on spells with charges in Mythic+ and raid combat." },
            { module = "Minimap", text = "Hovering the mail icon no longer causes an error when a recent sender is unknown." },
            { module = "Minimap", text = "With the round Blizzard Style map at the top of the screen, the zone bar and its zone name now stay on screen." },
            { module = "Raid & Party Frames", text = "Pet frames now show debuffs, dispel highlights and Buff Manager indicators." },
            { module = "Localization", text = "German, Korean, Simplified Chinese and Traditional Chinese translations updated." },
        },
    },
    {
        -- A mini patch: no hero cards and no thank-you line.
        version = "9.9.5",
        releaseDate = "26/11/2026",
        features = {
            {
                -- The Demonic Sacrifice row (warlocks) of SELF BUFFS on the Auras, Buffs & Consumables page; its cog
                -- picks the demon (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Demonic Sacrifice",
                desc    = "Self Buffs reminds a warlock with Demonic Sacrifice when its buff is missing; the icon summons the demon, then sacrifices it. Off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "SELF BUFFS", highlight = "Demonic Sacrifice" } or nil,
            },
            {
                -- The Where to Show row of SELF BUFFS on the Auras, Buffs & Consumables page (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Self Buffs and Consumables",
                desc    = "The reminders are split into Self Buffs and Consumables, each with its own Where to Show and sound, and weapon imbues or poisons are now separate from weapon stones and oils",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "SELF BUFFS", highlight = "Where to Show" } or nil,
            },
            {
                -- The Show Item Level for Items row, last in BLIZZARD TOOLTIP on the Tooltips, Menus & Popups page;
                -- its cog holds the modifier, position, color, compare and bags options (WoW Forever only).
                module  = "Blizzard Skins+",
                forever = true,
                title   = "Item Level on Item Tooltips",
                desc    = "Weapon and armor tooltips can show their item level, with an optional difference from what you have equipped. Off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Tooltips, Menus & Popups", section = "BLIZZARD TOOLTIP", highlight = "Show Item Level for Items" } or nil,
            },
            {
                -- The Clickable Cast Bar row of NAMEPLATE SPACING on the Nameplates General page (both clients).
                module = "Nameplates",
                title  = "Clickable Cast Bar",
                desc   = "Enemy nameplates can include the cast bar in their click area, so clicking a cast bar targets the unit. Off by default",
                nav    = { module = "EllesmereUINameplates", page = "General", section = "NAMEPLATE SPACING", highlight = "Clickable Cast Bar" },
            },
            {
                -- Hide Your Pet sits in the cog of the Hide Self row, FRAMES on the Party page (both clients).
                module = "Raid & Party Frames",
                title  = "Hide Your Pet",
                desc   = "With Hide Self on, a new option in its cog hides your own pet from the party pets too. Off by default",
                nav    = { module = "EllesmereUIRaidFrames", page = "Party", section = "FRAMES", highlight = "Hide Self" },
            },
            {
                -- Custom is a value of the Health Text dropdown, HEALTH BAR on the Class, Power and Health Bars page
                -- (Power Text's twin in POWER BAR; both clients).
                module = "Resource Bars",
                title  = "Custom Health and Power Text",
                desc   = "Health Text and Power Text gain a Custom option: write your own text with tags such as [hp:abr] or [pp:pct]%",
                nav    = { module = "EllesmereUIResourceBars", page = "Class, Power and Health Bars", section = "HEALTH BAR", highlight = "Health Text" },
            },
        },
        fixes = {
            { module = "AuraBuff Reminders", forever = true, text = "With no Firestone or Spellstone in your bags, the warlock's weapon reminder now casts Create Firestone or Create Spellstone first; the next click applies the stone." },
            { module = "Cooldown Manager", text = "Also Show Below accepts up to an hour (3600 seconds), so long buffs can show again in their last minutes." },
            { module = "Cooldown Manager", forever = true, text = "Soulstone has its own item entry under Potions & Healthstone, which shows the stone's cooldown; the Soulstone Resurrection spell, which never showed one, is no longer offered for cooldown and utility bars." },
            { module = "General", text = "Resolved an issue with various fonts displaying incorrectly." },
            { module = "Quality of Life", text = "Self Combat Text shows the damage that gets through a partial absorb, block or resist (for example \"-1,234 (567 Absorbed)\"), as Blizzard's own combat text does, instead of only \"Absorb\"." },
            { module = "Quest Tracker", text = "The Wowhead Link popup's Close button closes it again after the link was cut or deleted from the box." },
            { module = "Unit Frames", text = "Cast bar textures with a gradient or pattern are no longer squeezed into the filled part: the texture stays in place as the cast fills." },
            { module = "Unit Frames", text = "Under Blizzard Style and WoW Forever Style the cast bar background no longer shows in the empty icon slot when the cast icon is moved with its offsets." },
            { module = "Unit Frames", text = "The options preview draws a detached power bar above or below the frame as the live frame does, following the Detached Power Bar strata." },
            { module = "Localization", text = "Traditional Chinese, Portuguese (Brazil) and Spanish translations updated." },
        },
    },
    {
        -- An extension of 9.9.3, released a day after it: no fixes or thank-you line of its
        -- own, and 9.9.3's card opens with this one (`openNext`, read only while it is newest).
        version = "9.9.4",
        releaseDate = "25/11/2026",
        openNext = true,
        heroes = {
            {
                -- The Enable Loot Roll Frame row of LOOT ROLLS on Quality of Life's Loot page (both clients).
                module = "Quality of Life",
                title  = "Loot Roll Frame",
                desc   = "Group loot rolls show as one compact, movable list in place of Blizzard's popups: roll from the list, and see how many picked each choice, who won, and everyone's rolls on hover. Off by default.",
                nav    = { module = "EllesmereUIQoL", page = "Loot", section = "LOOT ROLLS", highlight = "Enable Loot Roll Frame" },
            },
        },
    },
    {
        version = "9.9.3",
        releaseDate = "24/11/2026",
        thanks = true,
        heroes = {
            {
                -- The Corner Radius cog on Border Size: the CDM Bars page's ICON DISPLAY (the link), Tracking Bars,
                -- the aura Border Size of Unit Frames, Raid & Party Frames and Player Aura Bars, and Apply Radius to
                -- Auras in the nameplate Corner Radius cog (both clients). No module prefix: the card spans five modules.
                title = "Rounded Icons",
                desc  = "A Corner Radius cog on Border Size rounds your icons, their border and cooldown swipe: auras on Unit Frames, Raid & Party Frames, Player Aura Bars and nameplates, and the Cooldown Manager. Solid borders only, off by default.",
                nav   = { module = "EllesmereUICooldownManager", page = "CDM Bars", section = "ICON DISPLAY", highlight = "Border Size" },
            },
            {
                -- The Show Waypoints in the World row of WORLD MAP on the Forever Essentials General page (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Show Waypoints in the World",
                desc    = "A marker over your tracked quest or map pin in the world, with its distance and the time to get there, and an arrow at the screen edge while it is out of sight. Off by default.",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "WORLD MAP", highlight = "Show Waypoints in the World" } or nil,
            },
        },
        features = {
            {
                -- The Set Sections cog on the Split Set Gear by Set row, CATEGORIES on the Bags page (both clients).
                module = "Bags",
                title  = "Set Sections",
                desc   = "Split Set Gear by Set has a Set Sections cog: show each set as its own section in the bags, or nest the sets under Item Set Gear in the bank",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "CATEGORIES", highlight = "Split Set Gear by Set" },
            },
            {
                -- Show Icon Divider is a row of the Icon Settings cog on the Show Icon row, DISPLAY on the Tracking
                -- Bars page (both clients).
                module = "Cooldown Manager",
                title  = "Tracking Bar Icon Divider",
                desc   = "Show Icon Divider draws a line in the bar's border style between the spell icon and the fill, in the Icon Settings cog",
                nav    = { module = "EllesmereUICooldownManager", page = "Tracking Bars", section = "DISPLAY", highlight = "Show Icon" },
            },
            {
                -- The Test Bars button at the end of DISPLAY on the Damage Meters page (both clients).
                module = "Damage Meters",
                title  = "Test Bars",
                desc   = "A Test Bars button fills your meter windows with sample bars, so you can see your appearance changes without a fight",
                nav    = { module = "EllesmereUIDamageMeters", page = "Damage Meters", section = "DISPLAY", highlight = "Test Bars" },
            },
            {
                -- The Fishing Key row of FISHING on the Forever Essentials General page (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Mouse Wheel Fishing Key",
                desc    = "The Fishing Key can now be a mouse wheel direction, with or without Shift, Ctrl or Alt",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "FISHING", highlight = "Fishing Key" } or nil,
            },
            {
                -- The condition picker of a conditional group, from the Overrides tab of Profiles & Presets in its
                -- Conditional Overrides mode (both clients).
                module = "General",
                title  = "Raid Group Condition",
                desc   = "Conditional Overrides can now apply while you are in a raid group, in the open world or inside a dungeon; the Raid condition is now named Raid (instance)",
                nav    = { module = "_EUIProfiles", page = "Overrides",
                           preSelect = function() EllesmereUI._overridesTabMode = "cond" end },
            },
            {
                -- Distance is a value of the Sort Quests dropdown, TRACKING on the Quest Tracker page (WoW Forever's
                -- custom tracker only).
                module  = "Quest Tracker",
                forever = true,
                title   = "Distance Sort",
                desc    = "Sort Quests can order the custom tracker's quests by distance, nearest first, re-sorting when you stop moving",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIQuestTracker", page = "Quest Tracker", section = "TRACKING", highlight = "Sort Quests" } or nil,
            },
            {
                -- Right and then Down is a value of the Group Growth dropdown, LAYOUT on the Frames page; Groups Before
                -- Wrap sits in its cog and in each custom raid size's cog (both clients).
                module = "Raid & Party Frames",
                title  = "Right and then Down Growth",
                desc   = "A Group Growth that fills a row of groups and starts the next row below, and Groups Before Wrap sets how many groups fill each row or column",
                nav    = { module = "EllesmereUIRaidFrames", page = "Frames", section = "LAYOUT", highlight = "Group Growth" },
            },
            {
                -- The Class Colored swatch on Border Size, DISPLAY on the Main Frames page with the Target frame
                -- selected (its Border Settings cog holds Elite / Rare); Raid & Party Frames' twin on its Frames page.
                module = "Unit Frames",
                title  = "Class Colored Borders",
                desc   = "Border Size has a Class Colored swatch beside the border color (Raid & Party Frames too), and Target and Focus can color elite and rare borders from its cog",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "DISPLAY", highlight = "Border Size",
                           preSelect = function() if EllesmereUI._setUnitFrameUnit then EllesmereUI._setUnitFrameUnit("target") end; EllesmereUI._pendingUnitSelect = "target" end },
            },
            {
                -- Level Text: Classification is a row of a level text's cog in HEALTH BAR on the Main Frames page
                -- (shown while that text shows the level); the tags are in the Custom text template's list.
                module = "Unit Frames",
                title  = "Classification Text",
                desc   = "New [classification] and [classification:abbr] text tags, and Level Text: Classification in a level text's cog adds +, R or R+ after the level",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "HEALTH BAR",
                           preSelect = function() if EllesmereUI._setUnitFrameUnit then EllesmereUI._setUnitFrameUnit("target") end; EllesmereUI._pendingUnitSelect = "target" end },
            },
            {
                -- The Bar Position row of POWER BAR on the Mini Frames page with Target of Target selected (both clients).
                module = "Unit Frames",
                title  = "Mini Frame Power Bars",
                desc   = "Target of Target and Focus Target can show a power bar in the EllesmereUI style; Bar Position, off by default",
                nav    = { module = "EllesmereUIUnitFrames", page = "Mini Frames", section = "POWER BAR", highlight = "Bar Position",
                           preSelect = function() if EllesmereUI._setMiniUnit then EllesmereUI._setMiniUnit("targettarget") end; EllesmereUI._pendingMiniSelect = "targettarget" end },
            },
        },
        fixes = {
            { module = "Bags", text = "With Split Set Gear by Set on, each equipment set's category no longer goes missing from the bags and the bank after logging in." },
            { module = "Bags", text = "With the new Keep Layout While Taking Items Out option (off by default), the bags and the bank keep every category in place while you sell, use or move items out." },
            { module = "Chat", retail = true, text = "New profiles start with Friends, Copy Chat, M+ Portals and Chat Menu on the sidebar." },
            { module = "Chat", forever = true, text = "New profiles start with Friends, Copy Chat, Durability and Chat Menu on the sidebar." },
            { module = "Cooldown Manager", text = "Show Item Count set to Never or Out of Combat now also hides a spell's reagent count, such as Vanish's Flash Powder." },
            { module = "Cooldown Manager", text = "Bar Glows set to At Stacks no longer light up below the chosen count." },
            { module = "Cooldown Manager", text = "Custom auras on a buff bar now follow the bar's Cooldown Swipe setting." },
            { module = "Cooldown Manager", retail = true, text = "Potions added by Custom Spell ID on a buff bar now become the potion's preset and keep their place in the bar's order." },
            { module = "Cooldown Manager", forever = true, text = "Icons of spells whose buff shares the spell's ID, such as Death Wish or Bloodthirst, no longer stay grey while the spell is ready." },
            { module = "Cooldown Manager", forever = true, text = "An Arcane Blast Tracking Bar no longer refills on every cast, and it now shows its stack count." },
            { module = "Damage Meters", text = "Pet spells in the breakdown show the pet's name, as in Blizzard's meter." },
            { module = "Damage Meters", text = "A window resized before it was ever moved now stays where it is after a reload." },
            { module = "Forever Essentials", forever = true, text = "The Loot Feed now shows coin from opened junkboxes and quest rewards as a Money row and counts it toward Gold per Hour." },
            { module = "Forever Essentials", forever = true, text = "Hovering Reset Session on the Gold per Hour Tracker now shows its Ctrl + Click hint." },
            { module = "Forever Essentials", forever = true, text = "Simplified Stats now shortens and colors the crafted item's stats on profession trainer recipes." },
            { module = "General", text = "Cropped icons in the Cooldown Manager, Action Bars, AuraBuff Reminders, Player Aura Bars and Quality of Life no longer stretch the icon art; only the top and bottom are cut." },
            { module = "General", text = "The Gotham Narrow font can now be used on Russian clients." },
            { module = "Nameplates", text = "Friendly nameplates no longer cause a Lua error when a guild or away/busy update arrives for your target's or focus's target." },
            { module = "Player Aura Bars", text = "A filter border no longer leaves square edges under a custom icon shape picked in the same session." },
            { module = "Quality of Life", text = "The Macro Factory's item macro menu shows its options in your saved priority order, and dragging a row moves the right entry." },
            { module = "Quality of Life", retail = true, text = "The Macro Factory's Food macro now finds Tranquility Bloom Tea in your bags." },
            { module = "Quest Tracker", forever = true, text = "Clicking anywhere on a quest in the tracker now works, and Open Quest Log opens every tracked quest, not only the first ones." },
            { module = "Quest Tracker", forever = true, text = "Sort Quests by Zone no longer reshuffles when you open the map: your current zone comes first, then the others A-Z." },
            { module = "Quest Tracker", forever = true, text = "Objective text no longer runs under a quest's item button." },
            { module = "Raid & Party Frames", text = "Party target frames no longer show their health fill blurring past the border at some frame sizes." },
            { module = "Raid & Party Frames", forever = true, text = "Heal Prediction is on for new profiles." },
            { module = "Resource Bars", text = "The health bar's threshold color no longer stays on the low-health color after a heal." },
            { module = "Resource Bars", forever = true, text = "Spell Cost Prediction no longer stays drawn on the mana bar after a cast ends, on the player frame's power bar too." },
            { module = "Unit Frames", text = "Target of Target, Focus Target and Pet borders now match the main frames' exact border size, with their own Width / Height Offset." },
            { module = "Localization", text = "German, Spanish, Portuguese (Brazil), Korean and Traditional Chinese translations updated." },
        },
    },
    {
        version = "9.9.2",
        releaseDate = "22/11/2026",
        thanks = true,
        features = {
            {
                -- The Scrolls and Elixirs slot of CONSUMABLES on the Auras, Buffs & Consumables page (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Scrolls and Elixirs",
                desc    = "A reminder for each stat you tick, per class, when its scroll or elixir buff is missing and you carry one; click it to use the best one for your level",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "CONSUMABLES", highlight = "Scrolls and Elixirs" } or nil,
            },
            {
                -- A submenu of Blizzard's Looking For Group window cog menu: no options row (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Choose Languages",
                desc    = "The Looking For Group window's cog menu lists the game's languages: tick one to also see groups listed in it, not only in your game's language",
            },
            {
                -- The Show Player Zones in LFG row of GENERAL on the Forever Essentials General page (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Show Solo Player Zones",
                desc    = "The Looking For Group window shows the zone of each player listed on their own; off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "GENERAL", highlight = "Show Player Zones in LFG" } or nil,
            },
            {
                -- Role Icon is a row of the Announce Group Deaths cog, ALERTS on the QoL page (both clients).
                module = "Quality of Life",
                title  = "Group Death Role Icon",
                desc   = "Announce Group Deaths can show the dead player's role icon instead of the skull, from its settings",
                nav    = { module = "EllesmereUIQoL", page = "QoL", section = "ALERTS", highlight = "Announce Group Deaths" },
            },
            {
                -- The Unspent Legacy Points Alert row of ALERTS on the QoL page (WoW Forever only).
                module  = "Quality of Life",
                forever = true,
                title   = "Unspent Legacy Points Alert",
                desc    = "On-screen text while you have Legacy points to spend; off by default, in the Alerts section",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIQoL", page = "QoL", section = "ALERTS", highlight = "Unspent Legacy Points Alert" } or nil,
            },
            {
                -- Emotes is a kind of the action picker on the Quickdraw page (both clients).
                module = "Quickdraw",
                title  = "Emotes",
                desc   = "Emotes can be added to your action menus: each fires its emote, with its command written on the icon",
                nav    = { module = "EllesmereUIQuickdraw", page = "Quickdraw" },
            },
            {
                -- Show Names is a row of the Healer Mana Display cog, EXTRAS on the Frames page (both clients).
                module = "Raid & Party Frames",
                title  = "Healer Mana Names in Parties",
                desc   = "Healer Mana Display's Show Names can now show healers' names in a party too (In Party & Raid)",
                nav    = { module = "EllesmereUIRaidFrames", page = "Frames", section = "EXTRAS", highlight = "Healer Mana Display" },
            },
            {
                -- The Hide Empty Power Bar row of POWER BAR on the Main Frames page with the Target frame selected
                -- (WoW Forever only).
                module  = "Unit Frames",
                forever = true,
                title   = "Hide Empty Power Bar",
                desc    = "On the target and focus frames, a unit with no power shows no power bar and its health bar fills the space",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "POWER BAR", highlight = "Hide Empty Power Bar",
                           preSelect = function() if EllesmereUI._setUnitFrameUnit then EllesmereUI._setUnitFrameUnit("target") end; EllesmereUI._pendingUnitSelect = "target" end } or nil,
            },
            {
                -- The Self Ping Only row of EXTRAS on the Main Frames page with the Player frame selected (both clients).
                module = "Unit Frames",
                title  = "Self Ping Only",
                desc   = "A ping anywhere on the player frame pings you, as the portrait does, instead of calling out your health",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "EXTRAS", highlight = "Self Ping Only",
                           preSelect = function() if EllesmereUI._setUnitFrameUnit then EllesmereUI._setUnitFrameUnit("player") end; EllesmereUI._pendingUnitSelect = "player" end },
            },
        },
        fixes = {
            { module = "Bags", text = "The red tint on bag and bank items now marks the recipes you cannot learn (and only those), items above your level and consumables you cannot use, right from the first open." },
            { module = "Blizzard Skins+", text = "The inspect window follows the Character Sheet's Blizz Default (Blizzard Style, Classic WoW UI): Blizzard's own window with the item level, upgrade track and enchant text beside its slots." },
            { module = "Chat", forever = true, text = "Flashing chat tabs no longer cause a Lua error." },
            { module = "Cooldown Manager", text = "Importing a profile no longer loses Cooldown Manager spells: imported spells keep their place until Blizzard's matching layout tracks them, a spec whose layout places no cooldowns keeps them on their default bars, and placed cooldowns such as Seals, Curses or Wither are no longer hidden." },
            { module = "Cooldown Manager", text = "Changes made the first time you play a spec on a profile, such as a custom buff on the Buffs bar, are no longer lost at the next reload." },
            { module = "Cooldown Manager", text = "A buff placed on a bar no longer leaves its slot empty for a moment when it ends." },
            { module = "Cooldown Manager", text = "A buff added to a cooldown bar no longer disappears while a Replace with Buff of the same spell is active." },
            { module = "Cooldown Manager", text = "A cooldown whose icon shows another spell, such as a Seal or Wither, is no longer added to a bar a second time." },
            { module = "Cooldown Manager", text = "The racial icon keeps its own settings on a character of another race." },
            { module = "Cooldown Manager", text = "Copy to Other Specs no longer turns a custom buff added to a cooldown bar into a cooldown spell without its settings." },
            { module = "Cooldown Manager", text = "Apply to Bar on a custom buff bar no longer skips buffs that have a setting of their own." },
            { module = "Cooldown Manager", text = "The Buffs bar preview in the options no longer lists buffs that sit on a cooldown bar." },
            { module = "Cooldown Manager", forever = true, text = "Buffs on cooldown bars and Replace with Buff keep their place after you train a new rank of the spell." },
            { module = "Cooldown Manager", forever = true, text = "Spells added by ID (custom spells and auras, timed custom buffs, the FocusKick interrupt) now work at any rank and show the highest rank you know, with Out of Range Coloring, cooldown state effects and Active State following it." },
            { module = "Cooldown Manager", forever = true, text = "A change in a spell's icon settings now applies at every rank of the spell instead of hiding behind settings saved for another rank." },
            { module = "General", text = "With a Combat Text Font picked, the digits of the combat text over your character are no longer spread apart." },
            { module = "Mythic+ Tools", retail = true, text = "The Target and Focus Cast Bars now show the shield icon on casts that cannot be interrupted." },
            { module = "Nameplates", text = "Friendly nameplates in Name Only no longer show a player's guild line under the next thing the plate is reused for." },
            { module = "Nameplates", text = "Friendly nameplates in Name Only no longer give unflagged players of the other faction a friendly name color." },
            { module = "Resource Bars", text = "Anchor to Cursor on the Power Bar and Class Resource now works when the bar is anchored in Unlock Mode, and bars anchored to a bar on the cursor stay in place instead of being dragged along." },
            { module = "Unit Frames", forever = true, text = "Druids with the class resource above the health bar no longer see an empty strip on the player frame outside Cat Form." },
        },
    },
    {
        version = "9.9.1",
        releaseDate = "19/11/2026",
        thanks = true,
        heroes = {
            {
                -- The Name Color row of FRIENDLY PLAYERS on the Friendly tab (page identity "Friendly Plates"); the
                -- highlight cogs, pet nameplates and Status Tags sit in the same section (both clients).
                module = "Nameplates",
                title  = "Friendly Nameplate Highlights",
                desc   = "Color friendly and neutral names by who they are to you: friends, guild, group, recent players, NPC kinds and pets. Friendly pets can get nameplates with their owner's name, NPC titles can be colored, and AFK or Do Not Disturb players can wear a tag.",
                nav    = { module = "EllesmereUINameplates", page = "Friendly Plates", section = "FRIENDLY PLAYERS", highlight = "Name Color" },
            },
            {
                -- The Dialog Keys row of GENERAL on the Quality of Life page (both clients).
                module = "Quality of Life",
                title  = "Dialog Keys",
                desc   = "Answer NPC windows from the keyboard: Space accepts, continues and completes quests or picks a gossip window's top choice, and the number keys pick a numbered choice or reward. Off by default, in Quality of Life's General section.",
                nav    = { module = "EllesmereUIQoL", page = "QoL", section = "GENERAL", highlight = "Dialog Keys" },
            },
        },
        features = {
            {
                -- Target Tracking is a hunter item of the Class Buffs dropdown in SELF BUFFS on the Auras, Buffs &
                -- Consumables page (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Hunter Target Tracking",
                desc    = "In combat, a hunter is reminded to switch to the tracking that matches their target's creature type; off by default, in the Class Buffs dropdown",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "SELF BUFFS", highlight = "Class Buffs" } or nil,
            },
            {
                -- The Class Colored Names checkbox dropdown of EXTRAS on the Chat page (both clients).
                module = "Chat",
                title  = "Class Colored Sender Names",
                desc   = "Class Colored Names is now a checklist: Name of Chatter colors who sent a line, Names in Messages colors group members named in it; untick Name of Chatter to show senders in the chat's own color",
                nav    = { module = "EllesmereUIChat", page = "Chat", section = "EXTRAS", highlight = "Class Colored Names" },
            },
            {
                -- The Dual Spec block type of the DataBars page's Add Block list (WoW Forever only; PR #3535).
                module  = "Data Bars",
                forever = true,
                title   = "Dual Spec Block",
                desc    = "A new block names your active spec by its leading talent tree, lists both specs and their points in its tooltip, and switches specs with Shift + Left or Right Click",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIDataBars", page = "DataBars" } or nil,
            },
            {
                -- Name Only in Instances is a row of the Friendly Nameplate Settings cog on the Friendly Nameplate
                -- Style row, FRIENDLY PLAYERS on the Friendly tab (both clients).
                module = "Nameplates",
                title  = "Name Only in Instances",
                desc   = "With the Nameplate friendly style, friendly players can show as names only inside dungeons, raids and battlegrounds, where Blizzard draws their plates",
                nav    = { module = "EllesmereUINameplates", page = "Friendly Plates", section = "FRIENDLY PLAYERS", highlight = "Friendly Nameplate Style" },
            },
            {
                -- Edit Tracked Auras and Only Tracked Auras sit on the Buff Filter row of BUFFS AND DEBUFFS on the
                -- Main Frames page with the Target frame selected (both clients).
                module = "Unit Frames",
                title  = "Tracked Buffs on Target and Focus",
                desc   = "The target and focus Buff Filter gets Tracked Auras: buffs a friendly unit always or never shows, or only those with Only Tracked Auras",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "BUFFS AND DEBUFFS", highlight = "Buff Filter",
                           preSelect = function() if EllesmereUI._setUnitFrameUnit then EllesmereUI._setUnitFrameUnit("target") end; EllesmereUI._pendingUnitSelect = "target" end },
            },
        },
        fixes = {
            { module = "AuraBuff Reminders", forever = true, text = "The Arcane Censer reminder now also finds the Horde's Elemental Attractor." },
            { module = "Blizzard Skins+", text = "The inspect window no longer shows the last inspected player's M+ score or item level for a player who has none." },
            { module = "Blizzard Skins+", text = "Vendor item levels now show on Blizzard's vendor window when the Merchant skin is off." },
            { module = "Blizzard Skins+", text = "With Reskin Tooltip off, progress and status bars inside tooltips keep Blizzard's look." },
            { module = "Blizzard Skins+", text = "The achievement search's full results list shows each achievement's icon again." },
            { module = "Blizzard Skins+", text = "Vendor addons can now mark the items of Expand Vendor UI and Show As List, through a new hook for addon authors." },
            { module = "Cooldown Manager", text = "Audio on Buff Loss now plays for combat potions, Bloodlust and other self-timed buffs." },
            { module = "Cooldown Manager", text = "Class colored icon borders no longer turn black when a spell's Active State Border Color ends." },
            { module = "Cooldown Manager", text = "A custom aura removed from a bar no longer keeps showing there until a reload." },
            { module = "Cooldown Manager", forever = true, text = "Icons with a Stance Bar hide no longer disappear after a druid powershift." },
            { module = "General", text = "Chat can now use Blizzard's own chat font: pick the new Blizzard Chat entry, right below Blizzard Default in every font list." },
            { module = "General", forever = true, text = "Greyed-out options now say the look's style must be off, not the game." },
            { module = "Minimap", text = "Minimap buttons of addons whose name ends in a number are now collected into the minimap button container too." },
            { module = "Nameplates", text = "Under Name Only, the guild line under a friendly player's name now takes Guild Text Size." },
            { module = "Quality of Life", forever = true, text = "The Shifter now moves and zooms the keyring window too." },
            { module = "Quality of Life", text = "Fixed a blocked action error in combat from Raid Tools' Compact Band when its width or height matches another element; the new size now applies once combat ends." },
            { module = "Raid & Party Frames", text = "Extra Height for pet frames, the Friendly Boss group and Extra Frames now goes down to -200, so they can be made much shorter." },
            { module = "Unit Frames", text = "The Text Bar's class icon now follows your target and focus, shows for players only, and hides with the Text Bar." },
            { module = "Unit Frames", text = "Power text now follows Global Settings > Numbers > Unit Style, so Western shows K and M on Chinese and Korean clients (Raid & Party Frames and Resource Bars too)." },
            { module = "Unit Frames", text = "2D portraits now show a druid's shapeshift form right away, and Mirror Portrait mirrors every player's portrait, forms included." },
            { module = "Unit Frames", text = "A greyed-out Add Text Slot now reads Every text position is full, or Every text is already shown, instead of a garbled sentence." },
            { module = "Localization", text = "German translations updated." },
        },
    },
    {
        version = "9.9",
        releaseDate = "19/11/2026",
        thanks = true,
        features = {
            {
                -- Show Sleep Timer is a row of the Sleeping Bag cog in CONSUMABLES on the Auras, Buffs & Consumables
                -- page (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Sleeping Bag Sleep Timer",
                desc    = "While you lie in your sleeping bag, the reminder counts down to three Well-Rested stacks and shows your stack count; on by default, in the Sleeping Bag cog",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "CONSUMABLES", highlight = "Sleeping Bag" } or nil,
            },
            {
                -- The Loadout Manager tab: one card per spec group plus the shared card (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Loadouts per Spec Group",
                desc    = "Each spec group keeps its own loadouts, and the loadouts you set up before stay shared by both groups",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Loadout Manager" } or nil,
            },
            {
                -- The Reagent Bag Icon row of EXTRAS on the Bags page (both clients).
                module = "Bags",
                title  = "Reagent Bag Icon",
                desc   = "Items in the reagent bag can wear a small icon of your choice, so they stand out among the same items from your other bags; off by default",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "EXTRAS", highlight = "Reagent Bag Icon" },
            },
        },
        fixes = {
            { module = "AuraBuff Reminders", forever = true, text = "Priests missing both Power Word: Fortitude and Divine Spirit now get a Raid Buffs reminder for each out of combat, each casting its own buff." },
            { module = "AuraBuff Reminders", forever = true, text = "The Loadout Manager's spec group switch no longer stops with a Lua error, and a switch held while you move or channel now starts as soon as you stop." },
            { module = "Bags", text = "The OneBag sort now moves crafting reagents from your bags into free reagent bag slots, as Blizzard's Clean Up and the MultiBag sort do." },
            { module = "Bags", forever = true, text = "A profession bag, such as a mining or herb bag, in the fifth bag slot counts toward the bag window's slot count again; a quiver, ammo pouch or soul bag there still does not." },
            { module = "Cooldown Manager", text = "Apply Name, Duration or Stacks Text to all Bars no longer leaves two texts on one spot on your other tracking bars; the text that was there is set to None, as the position dropdowns do." },
            { module = "Cooldown Manager", text = "Desaturate Off CD and Desaturate Inactive now grey or ungrey your inactive buff icons at once when you change them or switch profiles, instead of waiting for your next aura or target change." },
            { module = "Cooldown Manager", forever = true, text = "Two different spells that share a name in your game's language (such as Blood Fury and Bloodrage on Chinese clients) can now both be placed on your bars." },
            { module = "Cooldown Manager", forever = true, text = "The Anti-Clip Glow has been removed from CDM bars and Tracking Bars." },
            { module = "Forever Essentials", forever = true, text = "The flight timer's estimates now follow the current flight paths; Undercity to Kargath no longer reads about 7 seconds too long." },
            { module = "General", text = "The color picker's Hex# box no longer shows a hex you cancelled with Escape the next time a picker opens on the same color, where clicking into it applied that color." },
            { module = "General", text = "The color picker's Opacity box now shows 100 when you type a higher value, instead of keeping the number you typed." },
            { module = "Group Finder", retail = true, text = "The Start a Group button is back over an empty Premade Groups list, also when your filters leave no group." },
            { module = "Group Finder", retail = true, text = "Applicant rows follow your Row Highlight setting and status colors, as the search results do." },
            { module = "Nameplates", text = "Textured custom nameplate borders (Pixels and the other edge styles) no longer show as a grey box or a thick band on newly shown plates." },
            { module = "Nameplates", text = "Enemy nameplate buffs that are not dispellable now follow the buff row's Size and Spacing, as the dispellable ones already did, in both the Important and Show All filters." },
            { module = "Nameplates", text = "Enrage effects on enemy nameplates no longer move behind the other buffs partway through a session (after leaving a dungeon, changing specs or changing the Dispel Glow) until a reload." },
            { module = "Nameplates", text = "Target arrows beside an empty Left or Right aura row now sit as close to the bar as on the other side." },
            { module = "Quickdraw", text = "Entries in an open menu now update their dimming when combat starts or ends and when a flight path takes off or lands, and mount entries are dimmed during a flight path." },
            { module = "Resource Bars", text = "With Always Show on, the player cast bar no longer keeps a sliver of fill at its left edge after a cast or channel ends." },
            { module = "Unit Frames", text = "On boss frames, the Duration X and Duration Y sliders of Simple Buff and Simple Debuff Display move the duration text on the live boss auras again, not just in the preview." },
            { module = "Unit Frames", text = "The interrupt marker and the Interrupt Ready Mid-Cast Bar now sit on the right side of a Target, Focus or Boss cast bar with Reverse Fill on." },
            { module = "Unit Frames", text = "The stage marks of an empowered cast now sit in the right places on a cast bar with Reverse Fill on." },
            { module = "Localization", text = "Korean, Portuguese (Brazil) and Traditional Chinese translations updated." },
        },
    },
    {
        version = "9.8.9",
        releaseDate = "18/11/2026",
        thanks = true,
        heroes = {
            {
                -- The Enable Loadout Manager row of GENERAL on AuraBuff Reminders' Loadout Manager tab (both
                -- clients; on WoW Forever it works through the two dual spec groups and adds Riding).
                module = "AuraBuff Reminders",
                title  = "Automatic Gear and Talent Swaps",
                desc   = "The new Loadout Manager tab (off by default) swaps your gear and talents for each activity you pick: dungeons, raids, PvP and more.",
                nav    = { module = "EllesmereUIAuraBuffReminders", page = "Loadout Manager", section = "GENERAL", highlight = "Enable Loadout Manager" },
            },
            {
                -- The Faction/PvP Indicator row of EXTRAS on the Main Frames page with the Player frame selected;
                -- the PvP Flagged Timer row is under it, the Faction Crest in its Icon Size cog (both clients).
                module = "Unit Frames",
                title  = "Faction/PvP Indicator and PvP Flagged Timer",
                desc   = "The faction indicator is now the Faction/PvP Indicator, shown Never, When PvP Flagged, Always (Dim Unflagged) or Always, with a new Faction Crest icon style as its default. The player frame can also show how long until your PvP flag drops, beside the indicator.",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "EXTRAS", highlight = "Faction/PvP Indicator",
                           preSelect = function() if EllesmereUI._setUnitFrameUnit then EllesmereUI._setUnitFrameUnit("player") end; EllesmereUI._pendingUnitSelect = "player" end },
            },
        },
        features = {
            {
                -- The Show Swing Timer on Attacks row of BAR INTERACTIONS on the Bar Animations page (WoW Forever only).
                module  = "Action Bars",
                forever = true,
                title   = "Swing Timer on Attack Buttons",
                desc    = "Buttons holding Heroic Strike, Cleave, Maul or Raptor Strike can show your main-hand swing as a cooldown swipe; off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIActionBars", page = "Bar Animations", section = "BAR INTERACTIONS", highlight = "Show Swing Timer on Attacks" } or nil,
            },
            {
                -- The Arcane Censer row of CONSUMABLES on the Auras, Buffs & Consumables page (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Arcane Censer Reminder",
                desc    = "In dungeons, reminds you to use your Arcane Censer while Magical Awareness is missing; click the icon to use it, off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "CONSUMABLES", highlight = "Arcane Censer" } or nil,
            },
            {
                -- The Talent Reminders tab: Export | Delete on each spec's card, Export All over the cards and
                -- Import Reminders beside Add Reminder (retail only: WoW Forever has no Talent Reminders).
                module = "AuraBuff Reminders",
                retail = true,
                title  = "Share Talent Reminders",
                desc   = "Export one spec's talent reminders or all of them as a string to share, and bring someone else's in with Import Reminders",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIAuraBuffReminders", page = "Talent Reminders" } or nil,
            },
            {
                -- The Talent Reminders tab: the Loadout Manager's Activities checklist for a reminder's places and
                -- for where its Not Needed reminder shows (retail only).
                module = "AuraBuff Reminders",
                retail = true,
                title  = "Talent Reminder Activities",
                desc   = "Talent Reminders pick from the Loadout Manager's activities: Mythic dungeons, raids by difficulty, arenas, battlegrounds, Timewalking, Delves and the open world",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIAuraBuffReminders", page = "Talent Reminders" } or nil,
            },
            {
                -- The Categorize Reagent Bag Items row of CATEGORIES on the Bags page (both clients).
                module = "Bags",
                title  = "Categorize Reagent Bag Items",
                desc   = "Reagent bag items can show under their item categories, like Trade Goods, beside the same items from your other bags; off by default",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "CATEGORIES", highlight = "Categorize Reagent Bag Items" },
            },
            {
                -- The Show Recent Items row of CATEGORIES on the Bags page; Show Picked-Up Amount is the last row of
                -- its cog (both clients).
                module = "Bags",
                title  = "Recent Items: Show Picked-Up Amount",
                desc   = "Recent Items can show one entry per item with how many you picked up, such as 13+1, instead of every stack; off by default, in the Show Recent Items cog",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "CATEGORIES", highlight = "Show Recent Items" },
            },
            {
                -- The CDM Bars page: Buff Stacks is a row of the per-icon menu of the spells it applies to (both clients).
                module = "Cooldown Manager",
                title  = "Buff Stacks on Cooldown Icons",
                desc   = "A cooldown whose spell gives you a stacking buff shows that buff's stacks on its icon; turn it off per icon with Buff Stacks in the icon's menu",
                nav    = { module = "EllesmereUICooldownManager", page = "CDM Bars" },
            },
            {
                -- The Bar Glows page: Health and Require Resource are rows of a selected glow (both clients).
                module = "Cooldown Manager",
                title  = "Bar Glows: Health and Resource Conditions",
                desc   = "A Bar Glow can run only while your health is below or above a percentage, and a Glow When Usable glow can wait until you have the resource the ability costs",
                nav    = { module = "EllesmereUICooldownManager", page = "Bar Glows" },
            },
            {
                -- The Bar Glows page: Default Glow Type is the first row of its settings (both clients).
                module = "Cooldown Manager",
                title  = "Bar Glows: Default Glow Type",
                desc   = "Pick the glow type every new Bar Glow starts with; glows you already made keep their own",
                nav    = { module = "EllesmereUICooldownManager", page = "Bar Glows", highlight = "Default Glow Type" },
            },
            {
                -- The CDM Bars page: Swing Timer is a row of the per-icon menu of the on-next-swing attacks
                -- (WoW Forever only).
                module  = "Cooldown Manager",
                forever = true,
                title   = "Swing Timer on Next-Swing Attacks",
                desc    = "Heroic Strike, Cleave, Maul and Raptor Strike icons can show your main-hand swing as a cooldown swipe; off by default, in the icon's Swing Timer menu",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUICooldownManager", page = "CDM Bars" } or nil,
            },
            {
                -- The Bar Glows page: Glow Late in Swing is a row of a selected glow (WoW Forever only).
                module  = "Cooldown Manager",
                forever = true,
                title   = "Bar Glows: Glow Late in Swing",
                desc    = "A Bar Glow can wait for the last seconds of your main-hand swing, and stays off while that button's attack is already queued; off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUICooldownManager", page = "Bar Glows" } or nil,
            },
            {
                -- Always on with no setting: the line shows on the flight master's Taxi map (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Flight Time on the Map",
                desc    = "Hovering a destination on the flight map shows how long the flight takes",
            },
            {
                -- The Gathering Skill in Tooltips row of GENERAL on the Forever Essentials General page; Skinning
                -- is the one row of its cog (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Skinning Skill in Tooltips",
                desc    = "A skinnable corpse's tooltip shows the Skinning skill it needs, colored by your chance of a skill-up; off by default, in the Gathering Skill in Tooltips cog",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "GENERAL", highlight = "Gathering Skill in Tooltips" } or nil,
            },
            {
                -- The Opacity row of ACTIVE STANCE, FORM, ASPECT & AURA on the Forever Essentials General page
                -- (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Active Stance Icon Opacity",
                desc    = "The Active Stance icon has an Opacity slider, so it can sit faded on screen",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "ACTIVE STANCE, FORM, ASPECT & AURA", highlight = "Opacity" } or nil,
            },
            {
                -- The Profiles page of Profiles & Presets, where profiles are exported and imported (both clients).
                module = "Profiles",
                title  = "Screen Info in Profile Strings",
                desc   = "Exported profiles remember the resolution and UI scale they were made at, and importing one on a different screen warns that frame positions may be off",
                nav    = { module = "_EUIProfiles", page = "Profiles" },
            },
            {
                -- The Show Power Gains row of SELF COMBAT TEXT on the QoL page (both clients).
                module = "Quality of Life",
                title  = "Power Gains in Self Combat Text",
                desc   = "Self Combat Text can show your power gains, like +15 Mana or +1 Holy Power, in a color of your choice; off by default",
                nav    = { module = "EllesmereUIQoL", page = "QoL", section = "SELF COMBAT TEXT", highlight = "Show Power Gains" },
            },
            {
                -- The Show Happiness row of PET HAPPINESS on the Mini Frames page with Pet selected (WoW Forever only).
                module  = "Unit Frames",
                forever = true,
                title   = "Feed Your Pet from the Happiness Icon",
                desc    = "Left-click the pet happiness icon to pick a food from your bags and feed your pet; its tooltip also shows your pet's loyalty level",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIUnitFrames", page = "Mini Frames", section = "PET HAPPINESS", highlight = "Show Happiness",
                            preSelect = function() if EllesmereUI._setMiniUnit then EllesmereUI._setMiniUnit("pet") end; EllesmereUI._pendingMiniSelect = "pet" end } or nil,
            },
        },
        fixes = {
            { module = "Action Bars", retail = true, text = "The House Favor bar now fills from your house's current level to the next, as Blizzard's own bar does, instead of always looking nearly full past level 1." },
            { module = "AuraBuff Reminders", retail = true, text = "Reminders now hide as you walk into an inn or a city's rested area and come back as you leave it, instead of waiting for an unrelated change." },
            { module = "AuraBuff Reminders", retail = true, text = "Where to Show now counts 10-player Heroic legacy raids as Heroic Raid, not Normal/LFR Raid." },
            { module = "AuraBuff Reminders", retail = true, text = "Talent Reminders are now kept per spec and listed in a card for each spec; a reminder for a class talent was copied to every spec of its class." },
            { module = "AuraBuff Reminders", retail = true, text = "Talent Reminders for arenas and battlegrounds now work in every client language." },
            { module = "Bags", text = "Adding a category to The Armory, Adventure Prep or a group you renamed no longer renames the group to a list of its categories." },
            { module = "Bags", text = "Right-clicking a bag item twice quickly to deposit it into a bank tab no longer sends the next item that lands in that bag slot to the bank." },
            { module = "Bags", text = "With New Items Only on, Recent Items now shows only the new copy of an item that does not stack, like a third bag beside two you carried, also for copies taken from the mailbox or received in a trade." },
            { module = "Bags", text = "Merge Duplicate Items now merges identical crafted items made by different players. Gear is never merged, also outside the gear categories." },
            { module = "Bags", text = "Quest items in the bank now get the same gold border they have in the bags." },
            { module = "Bags", forever = true, text = "Taking off an equipped bag no longer lists it under Recent Items." },
            { module = "Blizzard Skins+", text = "A player's tooltip no longer stays stuck on screen when its item level loads as it fades out." },
            { module = "Blizzard Skins+", text = "With Reskin Tooltip off, unit tooltips fade out normally again instead of vanishing at once when Anchor to Cursor was left on." },
            { module = "Blizzard Skins+", text = "The text cursor shows again in Blizzard's popup text boxes, such as naming a chat window or typing DELETE." },
            { module = "Blizzard Skins+", text = "Spell ID on Tooltip with a Use Modifier key now shows the spell ID on buff and debuff tooltips while you hold the key." },
            { module = "Chat", text = "A floating chat window no longer jumps to the cursor while you resize it, its background follows a dragged tab, and a New Window keeps its background." },
            { module = "Cooldown Manager", text = "The FocusKick bar's Interrupt Spell is now kept per class, so switching characters on a shared profile no longer resets it to None or stops the focus cast sound." },
            { module = "Cooldown Manager", text = "Bar Glows on an ability now follow it when a stance, form, stealth, vehicle or override bar changes your action bar page." },
            { module = "Cooldown Manager", retail = true, text = "Remove Bar from All Specs on a custom Tracking Bar no longer deletes another spec's own bar for that spell picked from Blizzard's Cooldown Manager list." },
            { module = "Damage Meters", text = "Spell icons in the breakdown tooltip no longer show a zoomed-in corner of a class icon after an Enemy Damage Taken row was hovered." },
            { module = "Damage Meters", text = "A stray Width or Height box no longer shows on the divider of the Select Segment menu after a window's Settings menu was opened." },
            { module = "Damage Meters", text = "Rolling the mouse wheel over the Spell History bar window no longer hides your newest casts or leaves the window empty." },
            { module = "Data Bars", text = "The XP / Rep block's No Rep Tracked, Max Level and XP Off texts and the \"+ N more\" lines of the Gold, Friends and Guild tooltips now show in your language." },
            { module = "Forever Essentials", forever = true, text = "Gathering Skill in Tooltips now shows the skill on nodes whose name the game writes with another apostrophe or capitalization, such as the tin, silver and gold veins on French clients." },
            { module = "Forever Essentials", forever = true, text = "Turning the Loot Feed off and on again no longer leaves its Gold per Hour Tracker row hidden behind an empty space." },
            { module = "Forever Essentials", forever = true, text = "Classic Spellbook: a school tab clicked during a search now follows your Show All Spell Ranks and Hide Passives choices again, instead of listing every rank and passive." },
            { module = "General", text = "Unlock Mode no longer brings a faded element back to full opacity after you anchor or resize it." },
            { module = "Minimap", text = "Other addons' map pins on the top and bottom edges of a cropped minimap (the WoW Forever square with its zone text bar, and the Rectangular shape) now stay inside the map instead of hiding under the edge." },
            { module = "Minimap", text = "The Friends tooltip shows character friends in their class color on clients in a language other than English, and uses your custom class colors." },
            { module = "Minimap", text = "Minimap buttons whose names end in _MinimapButton no longer show a trailing underscore in the Ungroup Minimap Buttons list and the flyout's list view." },
            { module = "Minimap", forever = true, text = "Inviting a guild member or friend from the Friends Online tooltip, or from the Data Bars friends and guild tooltips, works again." },
            { module = "Mythic+ Tools", retail = true, text = "Cast Bars' Where to Show now counts 10-player Heroic legacy raids as Heroic Raid, not Normal/LFR Raid." },
            { module = "Mythic+ Tools", retail = true, text = "The enemy forces count's Remaining and Count + Remaining formats are translated on non-English clients." },
            { module = "Nameplates", text = "With Focus Cast Height above 100%, the next enemy to reuse your focus target's nameplate no longer keeps its taller cast bar." },
            { module = "Nameplates", text = "Under the Blizzard Style, WoW Forever and Classic WoW UI looks, the Friendly page's sample nameplates now show the look's own plate art." },
            { module = "Nameplates", forever = true, text = "Under the WoW Forever nameplate style, a group member's health bar now changes tint at once when their PvP flag turns on or off." },
            { module = "Party Mode", text = "The Rated Arena and Rated Battleground Win celebrations now follow your team's result, so they no longer start after a loss or miss a win when your team is not your faction." },
            { module = "Profiles", text = "Profile keybinds no longer switch to the wrong profile when two profile names differ only in spaces or symbols, or are written in a non-Latin script." },
            { module = "Quality of Life", text = "The Shifter no longer pulls a window back into view while another addon keeps it hidden off screen or shrunk, so such windows stop catching clicks." },
            { module = "Quality of Life", retail = true, text = "The /keys popup's No keystones found and Waiting for data... rows no longer keep a hidden teleport button from a key listed earlier." },
            { module = "Raid & Party Frames", text = "Party frames no longer sit a pixel off their spot after a fresh login until the next loading screen." },
            { module = "Resource Bars", text = "Blizzard's totem frame no longer vanishes when the Totem Bar is on for another class, and turning the Totem Bar off gives it back with its own look, no reload needed." },
            { module = "Unit Frames", text = "The Rested Indicator now draws above the player frame's border, and its ZZZ text is no longer cut off at the frame's edge." },
            { module = "Unit Frames", text = "The combat, leader and elite indicators now follow a profile switch at once, instead of keeping the previous profile's style, size and position until a reload." },
            { module = "Unit Frames", text = "Faction indicator icons on unit frames and nameplates keep their own proportions instead of being stretched square." },
            { module = "Unit Frames", forever = true, text = "A druid who has not learned Cat Form no longer has an empty combo point bar above the player frame; it appears once Cat Form is learned." },
            { module = "Localization", text = "German, Spanish, Portuguese (Brazil), Korean and Simplified Chinese translations updated." },
        },
    },
    {
        version = "9.8.8",
        releaseDate = "16/11/2026",
        mini = true,
        features = {
            {
                -- The Rested Indicator row of EXTRAS on the Main Frames page with the Player frame
                -- selected (both clients); Anchor is the first row of its cog.
                module = "Unit Frames",
                title  = "Rested Indicator on the Portrait",
                desc   = "A new Anchor choice in the Rested Indicator's settings puts the ZZZ or the animated icon on your portrait instead of the health bar",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "EXTRAS", highlight = "Rested Indicator",
                           preSelect = function() if EllesmereUI._setUnitFrameUnit then EllesmereUI._setUnitFrameUnit("player") end; EllesmereUI._pendingUnitSelect = "player" end },
            },
        },
        fixes = {
            { module = "Blizzard Skins+", text = "The inspect window's Talents and Transmog buttons are now translated." },
            { module = "Cooldown Manager", forever = true, text = "ForeverAuras is no longer listed as incompatible with the Cooldown Manager." },
            { module = "Data Bars", text = "Micro Menu buttons are now clickable across the bar's whole height and on their Guild and Friends counts, not only on the icon itself." },
            { module = "Nameplates", text = "An elite or rare mob that is also a quest mob now shows both its elite/rare mark and its quest icon, side by side; before, the quest icon replaced the mark." },
            { module = "Nameplates", text = "The raid marker on friendly nameplates now follows the X and Y offsets of its position, as it already did on enemy nameplates." },
            { module = "Quality of Life", text = "The Target Distance text, the Combat, Potion Ready, Unspent Talents and Group Death alerts, the Durability Warning and the Rested Indicator now follow your profile, with their settings and positions, instead of being shared by every profile." },
            { module = "Localization", text = "Korean and Traditional Chinese translations updated." },
        },
    },
    {
        version = "9.8.7",
        releaseDate = "15/11/2026",
        thanks = true,
        features = {
            {
                -- The Enabled Categories row of CATEGORIES on the Bags page (a deleted default category comes back
                -- there); the menus themselves open from the bag window's sidebar (both clients).
                module = "Bags",
                title  = "Category and Sidebar Menus",
                desc   = "Right-click any category, default ones included, to rename it, change its icon or delete it; right-click a sidebar view to pick which views show",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "CATEGORIES", highlight = "Enabled Categories" },
            },
            {
                -- The Bag Top Bar Icons row of EXTRAS on the Bags page (WoW Forever only).
                module  = "Bags",
                forever = true,
                title   = "Keyring Icon",
                desc    = "A new Keyring Icon in Bag Top Bar Icons opens your keyring above the bags, for when the bag bar is hidden",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBags", page = "Bags", section = "EXTRAS", highlight = "Bag Top Bar Icons" } or nil,
            },
            {
                -- The Show Item Level dropdown of CORE OPTIONS in the Character Sheet card of Window Skins (WoW
                -- Forever only).
                module  = "Blizzard Skins+",
                forever = true,
                title   = "Item Levels on the Character and Inspect Sheets",
                desc    = "Equipment slots show their item level beside the slot or inside the icon (new Show Item Level dropdown), plus your overall item level above the stats",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "CORE OPTIONS", highlight = "Show Item Level" } or nil,
            },
            {
                -- The Keyring card of Window Skins (WoW Forever only, and only while Bags is on). A card's header
                -- is found by its title and description joined by a space, so this section follows the card's
                -- desc in the options file.
                module  = "Blizzard Skins+",
                forever = true,
                title   = "Keyring Window Skin",
                desc    = "Blizzard's keyring window takes your window skin while Bags is on, with a Keyring card of its own under Window Skins",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "Keyring The keyring window: its frame, title and key slots. Skinned while EllesmereUI Bags handles your bags." } or nil,
            },
            {
                -- The Duration Size row of ICON DISPLAY on the CDM Bars page; Duration Above Glows is in its
                -- Duration Text cog (both clients).
                module = "Cooldown Manager",
                title  = "Duration Above Glows",
                desc   = "A new toggle in a bar's Duration Text settings draws the duration number above glows, so a glow no longer covers a number placed at the icon's edge",
                nav    = { module = "EllesmereUICooldownManager", page = "CDM Bars", section = "ICON DISPLAY", highlight = "Duration Size" },
            },
            {
                -- The condition picker of a conditional group, from the Overrides tab of Profiles &
                -- Presets in its Conditional Overrides mode (WoW Forever only: retail lists no such condition).
                module  = "General",
                forever = true,
                title   = "Secondary Spec Condition",
                desc    = "Conditional Overrides can now switch your settings while your secondary spec is active",
                nav     = EllesmereUI.IS_FOREVER and { module = "_EUIProfiles", page = "Overrides",
                            preSelect = function() EllesmereUI._overridesTabMode = "cond" end } or nil,
            },
            {
                -- The Cancel Mismatched Applications row of GENERAL on Group Finder's Premade Search page; the No
                -- Longer Matches status is in the Row Highlight cog of RESULTS LIST (retail only).
                module = "Group Finder",
                retail = true,
                title  = "Cancel Mismatched Applications",
                desc   = "Marks a pending application whose group no longer fits your filters (No Longer Matches) and can cancel it on your next click in the list; off by default",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIGroupFinder", page = "Premade Search", section = "GENERAL", highlight = "Cancel Mismatched Applications" } or nil,
            },
            {
                -- The In-Group Button Size row of MINIMAP & QOL BUTTONS on the Minimap page; Show as List is in
                -- its Addon Buttons cog (both clients).
                module = "Minimap",
                title  = "Addon Buttons as a List",
                desc   = "The addon button flyout can show as a one-column list with each addon's name beside its icon; off by default, in the cog on In-Group Button Size",
                nav    = { module = "EllesmereUIMinimap", page = "Minimap", section = "MINIMAP & QOL BUTTONS", highlight = "In-Group Button Size" },
            },
            {
                -- The Idle Behavior dropdown of LAYOUT on the Resource Bars Swing Timer page (WoW Forever only).
                module  = "Resource Bars",
                forever = true,
                title   = "Swing Timer: Idle Behavior",
                desc    = "Hide When Idle is now an Idle Behavior dropdown; its new Hidden per Type hides each weapon's row while that weapon is not attacking",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIResourceBars", page = "Swing Timer", section = "LAYOUT", highlight = "Idle Behavior" } or nil,
            },
        },
        fixes = {
            { module = "Action Bars", text = "Press and Hold Casting works again on Action Bar 1 when the bar has a paging rule of its own or Form Paging off, as long as the bar shows its normal page." },
            { module = "Action Bars", text = "A Mouseover bar with Show When Spellbook Is Open now stays shown the whole time the spellbook or macro panel is open, instead of hiding again after you hover it or drop a spell." },
            { module = "Action Bars", text = "After a /reload in combat, Action Bar 1 and other paged bars start on your stance or form page instead of their first page." },
            { module = "Action Bars", text = "Fixed keybind text losing its red out-of-range color when Keybind Text is turned back on or restyled, and on bars with a custom keybind color after hovering a button." },
            { module = "Action Bars", text = "The XP bar's Quest XP Overlay and Completed Quests texts no longer count hidden quest log entries, so the bands match your quests." },
            { module = "Bags", text = "Anchor to Nearest Corner is now on by default: the bag and bank windows grow and shrink toward the screen corner nearest them (turn it off in the Window Scale cog)." },
            { module = "Bags", text = "Junk Marker: marking an item now moves it into Junk right away, bank items can be marked too, every junk item shows its coin while you mark, and clicking the coin again ends marking." },
            { module = "Bags", text = "A category turned off under Enabled Categories no longer leaves an empty row or section behind." },
            { module = "Bags", text = "Creating or deleting a category no longer mixes up the saved Sort Items order of the categories after it." },
            { module = "Bags", text = "Dropping an item on a group's sidebar header now files it in the group's first enabled category." },
            { module = "Bags", text = "Compact: a group with another group beside it can now be as narrow as two slots." },
            { module = "Bags", forever = true, text = "Blizzard's keyring window no longer shows a dark layer over your keys while Bags is on." },
            { module = "Blizzard Skins+", text = "Fixed the inspect sheet's Item Level and Upgrade Track options showing as disabled while the inspect sheet was on." },
            { module = "Blizzard Skins+", forever = true, text = "Character sheet: Show Item Stats is now off until you turn it on, and Show Item Durability now works." },
            { module = "Blizzard Skins+", forever = true, text = "Fixed the character sheet's background picture behind the character model, which a game update had covered." },
            { module = "Blizzard Skins+", forever = true, text = "The inspect sheet no longer shows a Transmog button, which the game does not offer there." },
            { module = "Blizzard Skins+", forever = true, text = "The custom friends list's tooltip shows a friend's race again, as Blizzard's does." },
            { module = "Cooldown Manager", text = "A bar with more icons in a row than the options preview can show now scrolls sideways with arrows or the mouse wheel, so every icon can be clicked and dragged." },
            { module = "Cooldown Manager", text = "An icon no longer turns red from another spell's range after your cooldown list is rearranged (seen on druids with Feral Charge in Cat Form)." },
            { module = "Cooldown Manager", forever = true, text = "ForeverAuras is now listed as incompatible with the Cooldown Manager; you get the usual incompatible addon notice while both are on." },
            { module = "Data Bars", forever = true, text = "The Micro Menu's character tooltip now lists all five attributes instead of one wrong main stat." },
            { module = "Forever Essentials", forever = true, text = "Auto Uprank Spells on Bars now also replaces old ranks on the Gamepad interface style's action bars." },
            { module = "Forever Essentials", forever = true, text = "Fishing Sounds now works with your game sound turned off: you hear the bobber's splash and nothing else, and your sound goes back off when you stop fishing." },
            { module = "General", text = "The EllesmereUI button in the game menu no longer covers AddOns the first time you press Escape after logging in or reloading." },
            { module = "Minimap", text = "Addon buttons grouped in the Addon Buttons flyout now stay in their cell: dragging one no longer pulls it out, and an addon that moves its button back to the map no longer leaves an empty cell." },
            { module = "Nameplates", text = "Stacked enemy nameplates no longer react to a nameplate that was reused for another unit, which could make them bounce in crowded areas." },
            { module = "Quality of Life", text = "Fixed the Bloodlust tracker showing the faction icon instead of your own Time Warp, Fury of the Aspects or Primal Rage on some clients." },
            { module = "Quality of Life", forever = true, text = "Fixed an error from the Train All button in the Beast Training window; the button no longer shows there." },
            { module = "Raid & Party Frames", forever = true, text = "Riptide is now one of the Core Healing Buffs, all three ranks, on by default." },
            { module = "Raid & Party Frames", forever = true, text = "Missing Buffs (and AuraBuff Reminders' Raid Buffs) no longer remind you of Arcane Intellect on a member whose Elixir of Greater Intellect is stronger than the rank you can cast." },
            { module = "Unit Frames", text = "Pinging the health or power bar of the EllesmereUI player frame now calls out your health or mana, as on Blizzard's player frame. The portrait still pings your name." },
            { module = "Localization", text = "German, Spanish and Traditional Chinese translations updated, and the Export Profile and Import Profile popups now show their title and hint in your language." },
        },
    },
    {
        version = "9.8.6",
        releaseDate = "14/11/2026",
        thanks = true,
        features = {
            {
                -- The Action Picker row of DISPLAY on the Auras, Buffs & Consumables page; the food grid opens from
                -- the Well Fed reminder itself (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Pick Your Food",
                desc    = "With Action Picker on, right-click the Well Fed reminder to choose a food from your bags; the reminder then shows that food and its left click eats it",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "DISPLAY", highlight = "Action Picker" } or nil,
            },
            {
                -- The Show Recent Items row of CATEGORIES on the Bags page; New Items Only is in its cog (both
                -- clients).
                module = "Bags",
                title  = "New Items Only",
                desc   = "A new option in the Recent Items Options cog leaves out more of a stackable item you already carry; new items, gear and anything from mail or a trade still show, off by default",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "CATEGORIES", highlight = "Show Recent Items" },
            },
            {
                -- The Window Scale row of LAYOUT on the Bags page: Anchor to Nearest Corner is in its cog, Shrink
                -- and Max Height in the cog on Auto-Size to Fit beside it (both clients).
                module = "Bags",
                title  = "Window Anchor and Auto-Size Options",
                desc   = "New cogs on Window Scale and Auto-Size to Fit: the bag and bank windows can hold the screen corner nearest them, and Auto-Size can shrink to a smaller tab and take a Max Height",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "LAYOUT", highlight = "Window Scale" },
            },
            {
                -- The Pet Stable card of Window Skins (WoW Forever only). A card's header is found by its title and
                -- description joined by a space, so this section follows the card's desc in the options file.
                module  = "Blizzard Skins+",
                forever = true,
                title   = "Pet Stable Skin",
                desc    = "The hunter Pet Stable window takes the Window Skins look, with a card of its own",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "Pet Stable The hunter pet stable: pet model, XP bar, pet slots and the slot purchase row." } or nil,
            },
            {
                -- The Icon Scale row of ICON DISPLAY on the CDM Bars page; Icon Alignment is in its cog (both
                -- clients).
                module = "Cooldown Manager",
                title  = "Icon Alignment",
                desc   = "A bar with a Minimum Width or Height can place its icons at the start, middle or end of the reserved space, from the cog on Icon Scale",
                nav    = { module = "EllesmereUICooldownManager", page = "CDM Bars", section = "ICON DISPLAY", highlight = "Icon Scale" },
            },
            {
                -- The Use Auction Prices row of ITEMS on Forever Essentials' Loot page; Junk Items on the General
                -- page has the same row and cog (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Auction Price Source",
                desc    = "Use Auctionator Prices is now Use Auction Prices: Junk Items and the Loot Feed can take their prices from Auctionator or BootyBayBroker, picked in the option's cog",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "Loot", section = "ITEMS", highlight = "Use Auction Prices" } or nil,
            },
            {
                -- The Show the Game Behind the Map row of WORLD MAP on Forever Essentials' General page (WoW Forever
                -- only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Map Background Options",
                desc    = "Show the Game Behind the Map has a cog: set how dark the background stays, and let clicks and camera turns pass through it",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "WORLD MAP", highlight = "Show the Game Behind the Map" } or nil,
            },
            {
                -- The Reskin Tooltip row of BLIZZARD TOOLTIP on Blizzard Skins+' Tooltips & Menus page; Rounded
                -- Corners is in its cog (both clients).
                module = "General",
                title  = "Rounded Tooltips and Menus",
                desc   = "EllesmereUI's tooltips, right-click menus, hint callouts and the Minimap's middle-click menu now have rounded corners, and so do reskinned game tooltips with a Solid border (toggle in the new cog on Reskin Tooltip)",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Tooltips, Menus & Popups", section = "BLIZZARD TOOLTIP", highlight = "Reskin Tooltip" },
            },
            {
                -- The Remember Picks toggle of SEARCH on Global Settings > General (both clients).
                module = "General",
                title  = "Smarter Options Search",
                desc   = "The options search now finds settings inside cog popups, matches words across a setting's name, tooltip and page, and folds same-named results into one expandable row; turn on Remember Picks to rank your frequent picks higher",
                nav    = { module = "_EUIGlobal", page = "General", section = "SEARCH", highlight = "Remember Picks" },
            },
            {
                -- The Show Energy Bar row of CLASS RESOURCE on the Enemy (Display) page, built for rogues and druids
                -- (WoW Forever only).
                module  = "Nameplates",
                forever = true,
                title   = "Energy Bar",
                desc    = "Rogues and druids can show their energy as a thin bar beside the combo points on the target's nameplate; off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUINameplates", page = "Display", section = "CLASS RESOURCE", highlight = "Show Energy Bar" } or nil,
            },
            {
                -- The Enable /euipaste Command toggle of WAYPOINT COMMAND on the Quality of Life page (both
                -- clients).
                module = "Quality of Life",
                title  = "Paste Waypoints",
                desc   = "The new /euipaste command opens a window to paste a whole list of /way lines and run them in one click, with an action bar macro for it; off by default",
                nav    = { module = "EllesmereUIQoL", page = "QoL", section = "WAYPOINT COMMAND", highlight = "Enable /euipaste Command" },
            },
            {
                -- The Macro Factory card that opens the Quality of Life page (WoW Forever gains it; retail has had
                -- it). The card's own section name carries its translated description, so the jump opens the page.
                module  = "Quality of Life",
                forever = true,
                title   = "Macro Factory",
                desc    = "The Macro Factory is now available: food, drink, healthstone and potion macros that follow your level and bags, plus Warlock stone and Mage Mana Gem macros",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIQoL", page = "QoL" } or nil,
            },
        },
        fixes = {
            { module = "Action Bars", text = "A bar that was hidden at login and shown later now fades in on mouseover, takes Quick Keybind mouse binds and shows its cooldown edge without a reload." },
            { module = "Bags", text = "Collapsing the bank's sidebar no longer pushes a bank window on the right side of the screen sideways." },
            { module = "Bags", text = "Item cooldowns now show on bag slots as soon as an item is used with the bags open." },
            { module = "Bags", forever = true, text = "A quiver, ammo pouch or soul, herb or enchanting bag in the fifth bag slot no longer counts toward the bag window's slot count." },
            { module = "Blizzard Skins+", text = "Trainer window skin: the button for your next profession rank shows its hover and selected highlight again, and Quality of Life's Train All button is styled like the Train button beside it." },
            { module = "Cooldown Manager", text = "A Replace with Buff icon shows the buff's own settings again while the buff is up, such as its Buff Glow, border and duration text." },
            { module = "Cooldown Manager", forever = true, text = "Paladins: Seals now uses Blizzard's own cooldown entry, which Blizzard fixed, so the temporary Seals row in a bar's Add menu is gone; a Seals tracking bar now shows your active seal and its time left." },
            { module = "Forever Essentials", forever = true, text = "The Loot Feed shows skill-ups on the Spanish client." },
            { module = "Forever Essentials", forever = true, text = "Threat meter: the tank's Tank % now always reads 100%." },
            { module = "Group Finder", retail = true, text = "The Row Height slider and the Group Finder reset no longer raise an error." },
            { module = "Quality of Life", retail = true, text = "Bonus Roll Confirmation: confirming a roll no longer raises an error, and in combat it now tells you to confirm after combat." },
            { module = "Quality of Life", retail = true, text = "The Transparent World Map Sidebars cog has a Click Through toggle: turn it off to keep the bars catching clicks." },
            { module = "Quality of Life", forever = true, text = "Secondary Stats: Hit now includes hit from gear, and stats that cannot be read in combat keep their last value instead of showing a question mark." },
            { module = "Quest Tracker", forever = true, text = "The Custom Quest Tracker now hides when no quests or recipes are tracked." },
            { module = "Quest Tracker", forever = true, text = "Show Toggle on Quests Header now shows its filter button on the Custom Quest Tracker's header." },
            { module = "Resource Bars", text = "Cast bar: a long spell name no longer runs under the timer when Show Total Duration, the latency text or Full Craft Time is on." },
            { module = "Resource Bars", text = "After a cancelled craft batch, the next batch of the same recipe no longer shows the old batch's craft count and total on the cast bar." },
            { module = "Resource Bars", forever = true, text = "Arcane Missiles shows its cast bar tick marks at every rank, one per missile." },
            { module = "Localization", text = "Brazilian Portuguese, German, Korean, Simplified Chinese and Traditional Chinese translations updated." },
        },
    },
    {
        version = "9.8.5",
        releaseDate = "14/11/2026",
        thanks = true,
        features = {
            {
                -- The Sleeping Bag row of CONSUMABLES on the Auras, Buffs & Consumables page; Show Below is in its
                -- cog and in Well Fed's (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Show Below (Minutes)",
                desc    = "The Sleeping Bag and Well Fed reminders can also show a set number of minutes before their buff runs out, with a countdown; in each reminder's cog, off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "CONSUMABLES", highlight = "Sleeping Bag" } or nil,
            },
            {
                -- The Flag/Hide Owned Items toggle of MERCHANT OPTIONS in the Merchant card of Window Skins (both
                -- clients).
                module = "Blizzard Skins+",
                title  = "Flag/Hide Owned Items",
                desc   = "Vendor items you already have (known recipes, mounts, pets, toys) can be tinted red, and under Expand Vendor UI a button hides them; off by default",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "MERCHANT OPTIONS", highlight = "Flag/Hide Owned Items" },
            },
            {
                -- The Reskin Timer Bars toggle of BLIZZARD BARS, POPUPS & BUTTONS on the Tooltips & Menus page (both
                -- clients).
                module = "Blizzard Skins+",
                title  = "Reskin Timer Bars",
                desc   = "An optional reskin for the breath, fatigue and feign death bars, with its own colors, texture, border and name text; off by default",
                nav    = { module = "EllesmereUIBlizzardSkin", page = "Tooltips, Menus & Popups", section = "BLIZZARD BARS, POPUPS & BUTTONS", highlight = "Reskin Timer Bars" },
            },
            {
                -- The Show Alt List toggle of ALT LIST in the Mail card of Window Skins (the list is new on WoW
                -- Forever; retail has had it).
                module  = "Blizzard Skins+",
                forever = true,
                title   = "Mail Alt List",
                desc    = "The Mail card's Alt List is now available, with Guild and Friends tabs beside your own characters; off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIBlizzardSkin", page = "Blizzard Window Skins", section = "ALT LIST", highlight = "Show Alt List" } or nil,
            },
            {
                -- The Also Wake On dropdown of IDLE FADE on the Chat page (both clients).
                module = "Chat",
                title  = "Also Wake On",
                desc   = "The idle fade can also wake on emotes, loot, skill-ups, reputation, system messages, achievements or NPC speech; off by default",
                nav    = { module = "EllesmereUIChat", page = "Chat", section = "IDLE FADE", highlight = "Also Wake On" },
            },
            {
                -- The Loot History row of SOURCES on Forever Essentials' Loot page (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Loot History",
                desc    = "The Loot Feed can keep your latest rows per character, also after a reload; hold Shift and turn the mouse wheel over the feed to look back, off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "Loot", section = "SOURCES", highlight = "Loot History" } or nil,
            },
            {
                -- The Show Map Markers row of WORLD MAP on Forever Essentials' General page; the kinds are in its
                -- cog (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Map Markers by Kind",
                desc    = "Boats, zeppelins, skycutters, the tram, portals, dungeons, raids, zone exits and flight points each have their own toggle, in the cog and in the world map's filter menu",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "General", section = "WORLD MAP", highlight = "Show Map Markers" } or nil,
            },
            {
                -- The Raid Role Icons row of DISPLAY on the Premade Search page (retail only: WoW Forever has no
                -- premade group list).
                module = "Group Finder",
                retail = true,
                title  = "Raid Role Icons",
                desc   = "Raid groups can show Blizzard's own tank, healer and damage circles in place of ours",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIGroupFinder", page = "Premade Search", section = "DISPLAY", highlight = "Raid Role Icons" } or nil,
            },
            {
                -- The Row Highlight row of RESULTS LIST on the Premade Search page: its dropdown is the style;
                -- the statuses, the colors and Delisted Opacity are in its cog (retail only).
                module = "Group Finder",
                retail = true,
                title  = "Row Highlight",
                desc   = "Status Effect is now Row Highlight: a Signed Up status of its own, a None style, and delisted groups greyed out with a Delisted Opacity slider",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIGroupFinder", page = "Premade Search", section = "RESULTS LIST", highlight = "Row Highlight" } or nil,
            },
            {
                -- The Target, Focus & Hover page, one of the two new tabs with a header preview (both clients).
                module = "Nameplates",
                title  = "Settings Overhaul",
                desc   = "Nameplates' settings are regrouped into five tabs; the new Target, Focus & Hover and Friendly tabs show live previews you can click to jump to a setting, and friendly players gain a Name Color and a health percent position",
                nav    = { module = "EllesmereUINameplates", page = "Target, Focus & Hover" },
            },
            {
                -- The Friendly Nameplate Style row of FRIENDLY PLAYERS on the Friendly page; both options are in
                -- its cog (both clients).
                module = "Nameplates",
                title  = "Nameplate Size and Group Brackets",
                desc   = "The new cog on Friendly Nameplate Style sets the size of Blizzard's own nameplates, which still show for friendly players inside instances, and can put colored brackets around the names of your party and raid members",
                nav    = { module = "EllesmereUINameplates", page = "Friendly Plates", section = "FRIENDLY PLAYERS", highlight = "Friendly Nameplate Style" },
            },
            {
                -- The Cast Bar Y Offset row of HEALTH AND CAST BAR on the Enemy (Display) page; X Offset is in its
                -- cog (both clients).
                module = "Nameplates",
                title  = "Cast Bar X Offset",
                desc   = "A new cog on Cast Bar Y Offset moves the enemy cast bar left or right; the spell icon follows",
                nav    = { module = "EllesmereUINameplates", page = "Display", section = "HEALTH AND CAST BAR", highlight = "Cast Bar Y Offset" },
            },
            {
                -- The Add Friendly Boss Group row of FRIENDLY BOSS FRAMES on the Raid (Frames) page; Follow Dark
                -- Mode is in its cog (both clients).
                module = "Raid & Party Frames",
                title  = "Boss Frames Follow Dark Mode",
                desc   = "A new option in the Friendly Boss Group cog turns the friendly boss frames dark with the raid frames' Dark Mode; off, they keep Boss Health Color",
                nav    = { module = "EllesmereUIRaidFrames", page = "Frames", section = "FRIENDLY BOSS FRAMES", highlight = "Add Friendly Boss Group" },
            },
            {
                -- The Fill Color row of HEALTH BAR on the Raid (Frames) page; the thresholds are in its cog (both
                -- clients).
                module = "Raid & Party Frames",
                title  = "Gradient Thresholds",
                desc   = "With Custom Dynamic Colors, the Fill Color cog has Low and High thresholds: below Low the 0% color holds fully, above High the 100% color does",
                nav    = { module = "EllesmereUIRaidFrames", page = "Frames", section = "HEALTH BAR", highlight = "Fill Color" },
            },
            {
                -- The Fill Color row of PET FRAMES on the Party page (both clients).
                module = "Raid & Party Frames",
                title  = "Pet and Party Target Colors",
                desc   = "Pet frames have their own Fill Color and Name Color, and party targets gain Custom Dynamic Colors and a Text Color",
                nav    = { module = "EllesmereUIRaidFrames", page = "Party", section = "PET FRAMES", highlight = "Fill Color" },
            },
            {
                -- The OTHER BARS section at the end of the Cast Bar page (both clients).
                module = "Resource Bars",
                title  = "Breath, Fatigue and Countdown Bars",
                desc   = "Breath, Fatigue, Feign Death, the battleground start and group countdowns can show on bars drawn like your cast bar, each with its own color and an optional low warning; off by default",
                nav    = { module = "EllesmereUIResourceBars", page = "Cast Bar", section = "OTHER BARS" },
            },
            {
                -- The Player Aura Bars page; the VISIBILITY section is on the Buffs and the Debuffs bar (both
                -- clients).
                module = "Unit Frames",
                title  = "Buffs and Debuffs Bar Visibility",
                desc   = "The default Buffs and Debuffs bars of Player Aura Bars have a Visibility setting like other elements (in combat, mouseover, hide while mounted and more) and a Hidden Opacity slider to keep a faint bar instead of hiding it",
                nav    = { module = "EllesmereUIUnitFrames", page = "Player Aura Bars" },
            },
            {
                -- The Fill Color row of HEALTH BAR on the Mini Frames page; the boss frames have the same row (both
                -- clients).
                module = "Unit Frames",
                title  = "Mini and Boss Frame Fill Colors",
                desc   = "Target of Target, Focus Target, Pet and the boss frames can use Classic and Custom Dynamic Colors, picked from a Fill Color dropdown",
                nav    = { module = "EllesmereUIUnitFrames", page = "Mini Frames", section = "HEALTH BAR", highlight = "Fill Color" },
            },
        },
        fixes = {
            { module = "Action Bars", forever = true, text = "Empty action bar slots no longer show a stack count after logging in or reloading." },
            { module = "Bags", text = "Recipes and items that become usable through a skill rank lose their red tint without a reload." },
            { module = "Bags", text = "Other addons can now add their own views of your bags to the sidebar; junk keeps its own section." },
            { module = "Bags", text = "Sorting in OneBag now shows the items move round by round and finishes sooner." },
            { module = "Bags", text = "The gold summary on hover can now show silver and copper too: pick Only Gold, Gold and Silver, or all three in the new cog on Gold Tracking and History; WoW Forever starts on Gold and Silver." },
            { module = "Bags", forever = true, text = "The bank no longer shows warband gold or its Deposit and Withdraw buttons, which did nothing there." },
            { module = "Blizzard Skins+", text = "Lines other addons add to tooltips now match the tooltip's text size and Font Size Scale." },
            { module = "Blizzard Skins+", text = "Bags' Tooltip Item Counts is now Item Counts under Tooltip Extras on the Tooltips & Menus tab, with the other tooltip settings; your setting carries over." },
            { module = "Blizzard Skins+", text = "The Mail Alt List has a cog in its title for Sort By, Max Characters Shown and Minimum Level, and can show ignored characters again." },
            { module = "Chat", forever = true, text = "Timestamp All Messages no longer fills the chat with lines that hold only a timestamp." },
            { module = "Cooldown Manager", text = "A bar with a Minimum Width or Height now keeps its icons at the edge it grows from and leaves the spare room at the other end, instead of centering them." },
            { module = "Cooldown Manager", text = "A cooldown set to Replace with Buff follows its bar's Proc Glow again on bars where a buff was ever added with the + button." },
            { module = "Cooldown Manager", forever = true, text = "The Anti-Clip Glow now also lights instant spells and short casts, for their last 1.5 seconds; before, they never lit while you were idle." },
            { module = "Cooldown Manager", forever = true, text = "The Arcane Blast buff icon now shows its duration swipe, countdown and stack count for mages." },
            { module = "Data Bars", text = "A Broker Plugin block now shows its plugin's text when the plugin publishes it as a number (an error count, for example), instead of only its icon." },
            { module = "Forever Essentials", forever = true, text = "Gathering Skill in Tooltips now recognizes ore nodes, and the herb nodes named unlike their herb, on non-English game clients whatever EUI Options Language is set." },
            { module = "Forever Essentials", forever = true, text = "Gathering Skill in Tooltips no longer has a Minimap option: the game now keeps the minimap tooltip's text from addons." },
            { module = "General", text = "In the settings, hovering a dropdown whose value is cut off now shows the whole value." },
            { module = "General", text = "In the settings, color swatches, keybind buttons, checkboxes and drag-to-reorder lists keep sharp edges at any UI Scale and Window Scale." },
            { module = "General", text = "In Unlock Mode, Exit, Save & Exit and the - / + size buttons of the top bar explain themselves on hover." },
            { module = "General", text = "In Unlock Mode, with the top bar hidden by Hover Top Bar or Shift, its greyed - and + buttons no longer catch clicks meant for the element under them." },
            { module = "General", text = "In Unlock Mode, element borders, the Blizzard Edit Mode overlays and the Save & Exit button follow a new accent color without a reload." },
            { module = "General", text = "With Apply to All Game Text on, the range dot on Blizzard's own action buttons and the WoW Forever controller bars no longer shows as boxes." },
            { module = "Group Finder", retail = true, text = "With the Group Finder window skin off, the applicant list, the filter menus, the expressions panel and the M+ applications bar now use Blizzard's look too." },
            { module = "Group Finder", retail = true, text = "The raids tab now keeps its own filters (regions, party fit, class, role counts, expression and Sort By) instead of sharing the dungeons tab's; it starts with none set." },
            { module = "Group Finder", retail = true, text = "Raid boss tooltips in the filters name the right raid." },
            { module = "Group Finder", retail = true, text = "Group members who are not the leader can hover and right-click applicants, with a Your group is forming note under the dungeon name." },
            { module = "Minimap", text = "Right-click menu choices of addon buttons kept in the Addon Buttons flyout work again." },
            { module = "Minimap", forever = true, text = "The middle-click micro menu no longer lists Adventure Guide and Housing, which raised an error, and shows Legacy in place of Achievements." },
            { module = "Nameplates", text = "A name in the top text position is no longer cut short by a raid marker, Rare/Quest icon, Quest Objective Text or faction badge placed at the left, right or bottom of the plate." },
            { module = "Nameplates", text = "Friendly name-only plates: a pet's or NPC's plate no longer shows a nearby player's name and guild." },
            { module = "Nameplates", text = "Important Cast Glow and Cast Targets You Glow: the Modern WoW Glow style now draws Blizzard's own nameplate cast bar glow, above the nameplate's borders and around the spell icon, in place of the action bar glow that covered the spell name and timer." },
            { module = "Nameplates", text = "Under the Nameplate friendly style, the guild line under friendly player names has its own Guild Text Size, in the new cog on Subtitle Text." },
            { module = "Nameplates", forever = true, text = "Paladins' tank threat colors follow Righteous Fury again after it is recast or lost in combat." },
            { module = "Nameplates", forever = true, text = "Hunters' out-of-range check (nameplate Range Check on Auto and the crosshair's out-of-range color) now uses your shot range instead of melee range." },
            { module = "Nameplates", forever = true, text = "Pandemic Glow Style is no longer offered, since debuffs have no pandemic window there and the glow never lit." },
            { module = "Nameplates", forever = true, text = "Under the WoW Forever nameplate style, friendly players in your party or raid take Blizzard's group color on their health bar unless Health Bar Color is set to Class Color." },
            { module = "Nameplates", forever = true, text = "Nameplates no longer show at a shorter range than Blizzard's own." },
            { module = "Quality of Life", text = "A Cast Bar Circle or GCD Circle set to Attach to Cursor no longer sits in the middle of the screen after logging in." },
            { module = "Quest Tracker", forever = true, text = "Sharing a quest from the Custom Quest Tracker's menu or the Quest Details window no longer raises an error in combat: Share is greyed until combat ends." },
            { module = "Raid & Party Frames", text = "With Party Frames in Small Raids on, a battleground shows the raid frames from the start instead of only group 1 until the tenth player arrives." },
            { module = "Raid & Party Frames", text = "With Show Self Last, a member who joins your party while you are in combat no longer lands on top of your own frame." },
            { module = "Raid & Party Frames", text = "Pet frames follow Dark Mode like the frames beside them, at the Dark Mode fill opacity." },
            { module = "Resource Bars", text = "The Classic WoW UI cast bar keeps its raised spark during a cast, and the Cast Bar options preview shows the bar's style on the first visit." },
            { module = "Resource Bars", forever = true, text = "On the WoW Forever look, the cast bar's frame, spell name, timer and spark sit aligned, and a channel's latency zone no longer shows a red corner." },
            { module = "Resource Bars", forever = true, text = "Warlock channels show their tick marks on the cast bar." },
            { module = "Resource Bars", forever = true, text = "A vertical Call Totem Bar opens its totem lists beside the bar, on the side the new Flyout Direction setting picks, instead of over its own buttons." },
            { module = "Unit Frames", text = "Shift, Ctrl or Alt + left-click on a unit, raid, party, pet or boss frame targets again and a modified right-click opens the menu, with click casting on too while left-click is Target." },
            { module = "Unit Frames", text = "A boss frame no longer keeps the previous unit's name and a full bar when an add takes over its boss slot mid-fight." },
            { module = "Unit Frames", text = "The power bar background on ordinary enemies keeps your Bar Background opacity instead of turning solid gray after a reload, and stays gray after you change a setting." },
            { module = "Unit Frames", forever = true, text = "On the WoW Forever look, the cast bar frame no longer covers the spell icon's edge, and the spell name and timer sit centered." },
            { module = "Unit Frames", forever = true, text = "On the WoW Forever look, the player, target, focus and boss bars end inside the frame's rim instead of a pixel over it." },
            { module = "Unit Frames", forever = true, text = "On the WoW Forever look, the animated rest icon sits above the portrait as on Blizzard's frame, and the frame art glows gold while you are resting." },
            { module = "Unit Frames", forever = true, text = "Channeled spells show their name on cast bars instead of the word Channeling." },
            { module = "Localization", text = "Brazilian Portuguese, Korean, Russian, Spanish and Traditional Chinese translations updated for the 9.8.4 options and patch notes." },
        },
    },
    {
        version = "9.8.4",
        releaseDate = "10/11/2026",
        thanks = true,
        features = {
            {
                -- The RAID BUFFS section of the Auras, Buffs & Consumables page; the buff is a box of its
                -- grid, named by the client (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Divine Spirit",
                desc    = "Raid Buffs now reminds priests who have Divine Spirit to keep it on the group, on by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "RAID BUFFS" } or nil,
            },
            {
                -- The Sleeping Bag row of CONSUMABLES on the Auras, Buffs & Consumables page (WoW Forever
                -- only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Sleeping Bag",
                desc    = "A reminder to use your Cozy Sleeping Bag while Well-Rested is missing or under 3 stacks, below max level; off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "CONSUMABLES", highlight = "Sleeping Bag" } or nil,
            },
            {
                -- The Show Pinned Items row of CATEGORIES on the Bags page; Pins per Character is in its
                -- cog (both clients).
                module = "Bags",
                title  = "Pins per Character",
                desc   = "Each character keeps its own pinned items, starting from your current pins; turn Pins per Character off to share them again",
                nav    = { module = "EllesmereUIBags", page = "Bags", section = "CATEGORIES", highlight = "Show Pinned Items" },
            },
            {
                -- The DataBars page; Show Other Characters is in a Travel block's settings (both clients).
                module = "Data Bars",
                title  = "Other Characters' Hearthstones",
                desc   = "The Travel block's tooltip can list your other characters' hearthstones: where each is bound and when it is ready",
                nav    = { module = "EllesmereUIDataBars", page = "DataBars" },
            },
            {
                -- The Loot Rolls row of SOURCES on Forever Essentials' Loot page (WoW Forever only).
                module  = "Forever Essentials",
                forever = true,
                title   = "Loot Rolls",
                desc    = "The Loot Feed can show who won each group loot roll and with what roll, and adds your roll to items you win; off by default",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIForeverEssentials", page = "Loot", section = "SOURCES", highlight = "Loot Rolls" } or nil,
            },
            {
                -- The Class Colored Role Icons row of APPLICANT LIST on the Premade Search page (retail
                -- only: WoW Forever has no premade group list).
                module = "Group Finder",
                retail = true,
                title  = "Class Colored Role Icons",
                desc   = "Applicants' role icons can take their class color instead of the role's, off by default",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIGroupFinder", page = "Premade Search", section = "APPLICANT LIST", highlight = "Class Colored Role Icons" } or nil,
            },
            {
                -- The Show Group Notes row of DISPLAY on the Premade Search page (retail only).
                module = "Group Finder",
                retail = true,
                title  = "Group Notes",
                desc   = "Each group's note can show on a line under it in the results list, off by default",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIGroupFinder", page = "Premade Search", section = "DISPLAY", highlight = "Show Group Notes" } or nil,
            },
            {
                -- The Row Highlight row of RESULTS LIST on the Premade Search page (this release named it
                -- Status Effect): its dropdown is the style, its cog holds the statuses and the colors (retail only).
                module = "Group Finder",
                retail = true,
                title  = "Status Effect",
                desc   = "Groups you applied to can be tinted in their status color instead of underlined, with a color of your choice for each status",
                nav    = (not EllesmereUI.IS_FOREVER) and { module = "EllesmereUIGroupFinder", page = "Premade Search", section = "RESULTS LIST", highlight = "Row Highlight" } or nil,
            },
            {
                -- The Enemy Players Use Enemy Color row of ENEMY COLORS on the Nameplates Colors page (both
                -- clients).
                module = "Nameplates",
                title  = "Enemy Players Use Enemy Color",
                desc   = "Enemy players' health bars can take the Enemies color instead of their class color, off by default",
                nav    = { module = "EllesmereUINameplates", page = "Colors", section = "ENEMY COLORS", highlight = "Enemy Players Use Enemy Color" },
            },
            {
                -- CORE POSITIONS on the Nameplates Display page; the toggle is in the Quest Objective Text
                -- section of a slot's cog (both clients).
                module = "Nameplates",
                title  = "Quest Objective Type Icon",
                desc   = "Quest Objective Text can show a sword for kill objectives or a bag for item objectives beside the count, off by default",
                nav    = { module = "EllesmereUINameplates", page = "Display", section = "CORE POSITIONS" },
            },
            {
                -- The Portrait Mode row of PORTRAIT on the Main Frames page with the Player frame selected;
                -- the toggle is in its cog (both clients).
                module = "Unit Frames",
                title  = "3D Portrait Below Border",
                desc   = "A 3D portrait in a detached shape can sit inside the shape's border instead of over it (Portrait Mode cog)",
                nav    = { module = "EllesmereUIUnitFrames", page = "Main Frames", section = "PORTRAIT", highlight = "Portrait Mode",
                           preSelect = function() if EllesmereUI._setUnitFrameUnit then EllesmereUI._setUnitFrameUnit("player") end; EllesmereUI._pendingUnitSelect = "player" end },
            },
        },
        fixes = {
            { module = "Action Bars", text = "Cast Actions on Key Down now applies to key presses only: a mouse click on an action button acts when the mouse is released, as on Blizzard's bars, so dragging a button no longer uses it." },
            { module = "Action Bars", text = "A bar paged by a form, stance or modifier in its Paging settings shows the right page right after a /reload or login." },
            { module = "Action Bars", text = "Each bar can now hide its spell charges, stack counts or item counts from Text > Charge Numbers on the Bar Display page." },
            { module = "Action Bars", text = "Paging Options on the Bar Display page now turns modifier paging and target paging on separately for each bar." },
            { module = "Action Bars", forever = true, text = "A Skyriding Paging setting saved before that option was hidden no longer turns off Press and Hold Casting on Action Bar 1." },
            { module = "Bags", text = "Other addons can now add their own categories to your bags and bank; they show after your own." },
            { module = "Blizzard Skins+", forever = true, text = "Friends show their ruleset (Normal, PvP, Roleplay) after their zone on the friends list and in the friend tooltip, with their region when it is not yours." },
            { module = "Blizzard Skins+", forever = true, text = "Friends in your own region no longer get a region icon on the friends list." },
            { module = "Cooldown Manager", text = "Spells on Hidden CDs no longer show their tooltip when you hover something near your Cooldowns or Utility bar, such as the target frame." },
            { module = "Data Bars", text = "The Gold block's tooltip lists each character under its own realm or ruleset instead of putting everyone under the current one." },
            { module = "Forever Essentials", forever = true, text = "The Active Stance icon now follows a Hunter aspect or Paladin aura you switch in combat instead of catching up after the fight." },
            { module = "General", text = "With Apply to All Game Text on, the combat text over your character keeps the Combat Text Font, so it matches the numbers over enemies." },
            { module = "General", text = "Checkbox dropdowns show their checkboxes, and dropdown lists such as the Buff Manager's Extra Spells their icons, as soon as the list opens instead of staying blank until the pointer moves over them." },
            { module = "General", text = "Buttons, checkboxes, popups, cards and switches in the settings have rounded corners like the dropdowns, with crisp 1 px outlines at every Window Scale." },
            { module = "General", retail = true, text = "With Apply to All Game Text on, the Questing button in Premade Groups now uses your font like the other category buttons." },
            { module = "General", retail = true, text = "The M+ Portals menu on the Minimap and the Chat sidebar now closes when you click anywhere outside it." },
            { module = "General", forever = true, text = "The Profiles page's Assign to Spec now reads Assign to Class, and its popup asks for classes instead of specs." },
            { module = "Group Finder", retail = true, text = "Groups with a friend or guildmate in them now show their name in blue, as on Blizzard's list." },
            { module = "Group Finder", retail = true, text = "The sign-up timer now counts down from 5:00 instead of counting up." },
            { module = "Group Finder", retail = true, text = "Your Class is now a separate filter on the Dungeons and Raids tabs." },
            { module = "Group Finder", retail = true, text = "With the Group Finder window skin off, the results list, filter bar and dungeon squares now use Blizzard's look." },
            { module = "Group Finder", retail = true, text = "With Raider.IO, hovering an applicant in the applicant list shows their Raider.IO lines, and holding Shift shows their full profile beside the window." },
            { module = "Group Finder", retail = true, text = "The settings page shows sample groups and applicants at its top, updating as you change your settings, and every Group Finder option now lives there: the window's cog opens it." },
            { module = "Minimap", text = "The clock, zone text and FPS readout now draw above other addons' minimap icons instead of under them." },
            { module = "Minimap", text = "Clicking the tracking button while its menu is open now closes the menu instead of reopening it." },
            { module = "Minimap", forever = true, text = "Closing the tracking menu with the mouse under the Gamepad interface style no longer raises a blocked action error." },
            { module = "Nameplates", text = "Friendly NPC names in Name Only mode now show their raid marker, and Friendly NPC Settings can turn it off." },
            { module = "Nameplates", text = "With Simple Coloring When Not In M+ on, neutral enemies you fight take the All Enemies color outside dungeons, as hostile enemies do." },
            { module = "Quest Tracker", forever = true, text = "The Custom Quest Tracker now shows your tracked profession recipes and their reagents under a Professions header." },
            { module = "Raid & Party Frames", text = "With debuff Tooltips set to Shown on Modifier, debuffs placed outside a frame no longer leave an empty area that takes clicks for that member." },
            { module = "Raid & Party Frames", retail = true, text = "A spell ID typed into a Buff Manager indicator's Custom Spell ID, or into a filter with Add Spell ID, now tracks that exact spell alone instead of every version of the buff; Presets and Search Spells picks and the preset filters work as before, and IDs added before this update are unchanged until typed again." },
            { module = "Resource Bars", forever = true, text = "The Call Totem Bar no longer leaves its place mid-fight when you change form, mount or level up in combat." },
            { module = "Unit Frames", text = "The raid marker on the target and focus frames now follows a change of target when Show Raid Marker was turned on without a reload." },
            { module = "Unit Frames", text = "3D portraits on unit frames and party frames fade with the rest of the interface when the whole UI is faded out, instead of staying on screen." },
            { module = "Unit Frames", forever = true, text = "A druid's buffs and debuffs shown below the player frame now sit below the Mana + Form Power bar in Cat and Bear Form instead of hiding behind it." },
            { module = "Unit Frames", forever = true, text = "Player Aura Bars and raid frame filters that hold Food or Drink now show every rank of food and drink, not only the first." },
            { module = "Localization", text = "German, Korean, Russian, Spanish and Traditional Chinese translations updated for the 9.8.3 options and patch notes, with shorter Russian labels where they ran over." },
        },
    },
    {
        version = "9.8.3",
        releaseDate = "08/11/2026",
        thanks = true,
        features = {
            {
                -- The Action Picker row at the end of DISPLAY on the Auras, Buffs & Consumables page
                -- (WoW Forever only).
                module  = "AuraBuff Reminders",
                forever = true,
                title   = "Action Picker",
                desc    = "Right-click a spell group or Class Buffs reminder to pick the spell its click casts, and scroll over a spell to pick its rank",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIAuraBuffReminders", page = "Auras, Buffs & Consumables", section = "DISPLAY", highlight = "Action Picker" } or nil,
            },
            {
                -- The Bags row of the EllesmereUI and WoW Forever cards on Global Settings > Style
                -- (WoW Forever only).
                module  = "Bags",
                forever = true,
                title   = "WoW Forever Style",
                desc    = "The bags and bank take the bronze WoW Forever frame and beveled slots, on while most of your modules use the WoW Forever look",
                nav     = EllesmereUI.IS_FOREVER and { module = "_EUIGlobal", page = "Style" } or nil,
            },
            {
                -- The Health Bar Color swatch on Class Colored Health Bar, in FRIENDLY PLAYERS on the
                -- Nameplates Friendly Plates page (both clients).
                module = "Nameplates",
                title  = "Friendly Health Bar Color",
                desc   = "Friendly Nameplate Settings has a Health Bar Color for friendly players' bars while Class Colored Health Bar is off",
                nav    = { module = "EllesmereUINameplates", page = "Friendly Plates", section = "FRIENDLY PLAYERS", highlight = "Class Colored Health Bar" },
            },
            {
                -- The Forms and Talents cog on the Visibility row of LAYOUT on the Swing Timer page
                -- (WoW Forever only).
                module  = "Resource Bars",
                forever = true,
                title   = "Swing Timer Forms & Talents",
                desc    = "Show the swing timer only in chosen druid forms, or only with or without chosen talents, such as Stormstrike for Enhancement",
                nav     = EllesmereUI.IS_FOREVER and { module = "EllesmereUIResourceBars", page = "Swing Timer", section = "LAYOUT", highlight = "Visibility" } or nil,
            },
            {
                -- Show Cast Bar in CAST BAR on the Mini Frames page with Pet selected (both clients; the
                -- section is built for the EllesmereUI pet frame).
                module = "Unit Frames",
                title  = "Pet Cast Bar",
                desc   = "The Pet frame can show a cast bar for your pet's spells, off by default; move it in Unlock Mode",
                nav    = { module = "EllesmereUIUnitFrames", page = "Mini Frames", section = "CAST BAR", highlight = "Show Cast Bar",
                           preSelect = function() if EllesmereUI._setMiniUnit then EllesmereUI._setMiniUnit("pet") end; EllesmereUI._pendingMiniSelect = "pet" end },
            },
        },
        fixes = {
            { module = "Action Bars", text = "Buttons bound to keys with special characters, like those on German or Nordic keyboards, show the pressed look while the key is held." },
            { module = "Bags", text = "The built-in category groups, The Armory and Adventure Prep, show in your language." },
            { module = "Bags", text = "Sort Items in All Items and the other category views also merges partial stacks, as OneBag does." },
            { module = "Bags", text = "Offline Bank saves your bank at every banker, and items taken out there are no longer marked as new; some bankers were missed before." },
            { module = "Bags", forever = true, text = "Clicking the keyring on the bag bar opens Blizzard's keyring window again." },
            { module = "Bags", forever = true, text = "Opening the bags no longer closes the game for some characters with equipment sets." },
            { module = "Blizzard Skins+", text = "The tooltip of an aura (Player Aura Bars, unit frame auras) takes your tooltip's Border Style, Size, Color and Offsets." },
            { module = "Blizzard Skins+", text = "The Tooltips & Menus page shows a sample tooltip and popup at its top, updating as you change your settings." },
            { module = "Blizzard Skins+", retail = true, text = "The Skyriding page shows a sample bar at its top, updating as you change your settings." },
            { module = "Cooldown Manager", forever = true, text = "Importing or switching to a profile keeps its Cooldown Manager layout and shows its spells at the rank you know; profiles an earlier import got wrong are repaired at your next login, unless you have changed them since." },
            { module = "Cooldown Manager", forever = true, text = "Cooldowns Blizzard's Cooldown Manager hides by default keep their place on your bars, and the bar preview tells you how to show them in game." },
            { module = "Forever Essentials", forever = true, text = "Simplified Stats no longer hides item stats from other addons, so their gear scores and upgrade arrows show again." },
            { module = "Forever Essentials", forever = true, text = "A class-colored flight timer bar uses your custom class colors from Global Settings > Colors." },
            { module = "General", text = "Class-colored unit frame texts, unit and raid frame portrait borders and the Movement Alert use your custom class colors from Global Settings > Colors." },
            { module = "General", text = "The Global Font shows on names and tooltips on the first login after starting the game, not only after a /reload." },
            { module = "General", text = "In a settings cog, a row dragged to a new spot in a reorderable list, such as the blessing priority lists, no longer disappears behind the list." },
            { module = "General", text = "In the settings, color swatch borders stay a sharp 1 pixel after a Window Scale change, checkbox dropdowns no longer show blurred double edges at some UI scales, and the search box in dropdown lists is evenly spaced." },
            { module = "General", forever = true, text = "Characters with the same first name no longer share per-character settings such as their spec profile, bag currency order and Cooldown Manager bar sizes." },
            { module = "Minimap", text = "Other addons' minimap buttons and pins follow the square minimap's edge instead of an invisible circle." },
            { module = "Nameplates", text = "With Show Friendly NPC Nameplates on, the game's interact icon shows again over friendly NPCs and objects such as herbs, ore and mailboxes." },
            { module = "Nameplates", text = "The Display page's preview stays centered with cropped aura icons above or below the bar." },
            { module = "Nameplates", retail = true, text = "Dispellable By Me in the Enemy Buff Filter cog also works with Important: important enemy buffs still show, the rest only when your group can remove them." },
            { module = "Quality of Life", text = "Auto Open Containers waits until the bank closes at every banker; some bankers were missed before." },
            { module = "Quest Tracker", forever = true, text = "The quest tracker's right-click menu shows Wowhead Link again while Wowhead Quest Links is on." },
            { module = "Quest Tracker", forever = true, text = "Quest timer bars in the Custom Quest Tracker show their fill." },
            { module = "Quickdraw", text = "The Spells list no longer stops halfway with a Lua error when your spellbook has a flyout, such as a mage's portals." },
            { module = "Raid & Party Frames", text = "Click Casting binds the macro you picked when an account and a character macro share a name (the binding list marks character macros with (C)), and picks up a macro's new text at once when you edit, rename or delete it." },
            { module = "Raid & Party Frames", forever = true, text = "The Dispels click-cast key casts the best dispel your character knows, without a \"Spell is not ready yet\" error on every press." },
            { module = "Raid & Party Frames", forever = true, text = "Druids' Dynamic Rez, in Click Casting and in Quickdraw, casts Revive out of combat and keeps Rebirth for combat." },
            { module = "Raid & Party Frames", forever = true, text = "The Missing Buffs blessing lists no longer offer Blessing of Light, which no longer exists." },
            { module = "Resource Bars", text = "With Expand Power Bar if No Resource on, a moved power bar keeps its expanded spot after logging in instead of covering the elements below it." },
            { module = "Resource Bars", forever = true, text = "Hiding a bar or its text per form now treats Dire Bear Form as Bear Form instead of Caster." },
            { module = "Resource Bars", forever = true, text = "With Mana Bar While Shapeshifted below the Power Bar, elements linked under the Power Bar stay clear of the mana bar after a shapeshift." },
            { module = "Resource Bars", forever = true, text = "The Swing Timer keeps the row height you set on every character, also after a reload or a spec or profile switch." },
            { module = "Unit Frames", text = "A text showing the raid group number updates as soon as you move to another group." },
            { module = "Unit Frames", text = "With Vertical Fill on, Health Bar Height goes up to 400 and Bar Width down to 20, for tall, slim bars." },
            { module = "Unit Frames", text = "The options preview of the Blizzard Style, Classic WoW UI and WoW Forever frames moves the left text by its X and Y offsets, as the frames do in game." },
            { module = "Unlock Mode", text = "With Hover Top Bar on, the top bar appears only when the cursor reaches the bar itself and stays hidden while the cursor is over an element, so it no longer gets in the way of elements at the top of the screen." },
            { module = "Localization", text = "German, Korean, Brazilian Portuguese, Spanish and Traditional Chinese translations updated, including the Unlock Mode controls help, the options search and the WoW Forever class and weapon buff reminders." },
        },
    },
}

-------------------------------------------------------------------------------
--  FCT font -- handled by EllesmereUI_Startup.lua which runs earlier.
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
--  The Unlock Mode and Click to Edit Anything keys (General page): real game
--  bindings to the two commands in Bindings.xml, saved to the binding set in
--  use, so the game's own Keybindings window shows and edits the same keys.
--  A new key is noted for Uninstall EUI first, which gives it back to what it
--  did before. chord nil unbinds. Refused in combat (SaveBindings is blocked).
-------------------------------------------------------------------------------
local function BindModeKey(action, chord)
    if InCombatLockdown() then
        EllesmereUI.PrintError(EllesmereUI.L("Keybinds can't be changed in combat."))
        return
    end
    local old1, old2 = GetBindingKey(action)
    if chord then
        if chord == old1 then return end
        EllesmereUI.NoteBinding(chord, GetBindingAction(chord))
        if not SetBinding(chord, action) then
            EllesmereUI.PrintError(EllesmereUI.Lf("%1$s could not be bound.", GetBindingText(chord) or chord))
            return
        end
        -- The new key replaces the first one; a second key set in the game's
        -- Keybindings window stays.
        if old1 and old1 ~= chord then SetBinding(old1, nil) end
    else
        if not (old1 or old2) then return end
        if old1 then SetBinding(old1, nil) end
        if old2 then SetBinding(old2, nil) end
    end
    SaveBindings(GetCurrentBindingSet())
end

-- Wait for EllesmereUI to exist
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_LOGIN")
initFrame:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")

    if not EllesmereUI or not EllesmereUI.RegisterModule then return end
    local PP = EllesmereUI.PanelPP

    local GLOBAL_KEY = EllesmereUI.GLOBAL_KEY or "_EUIGlobal"
    local floor = math.floor
    local ceil  = math.ceil
    local max   = math.max

    ---------------------------------------------------------------------------
    --  CVar helpers
    ---------------------------------------------------------------------------
    local function GetCVarNum(cvar)
        return tonumber(GetCVar(cvar)) or 0
    end

    local function SetCVarSafe(cvar, value)
        if InCombatLockdown() then return end
        EllesmereUI.SetCVar(cvar, value)
    end

    -- Graphics and sound settings (Optimize My FPS and Graphics, its Restore and
    -- Increase Game Image Quality) are written as they are, not through
    -- EllesmereUI.SetCVar: Optimize keeps its own Restore, and Uninstall EUI
    -- never touches them.
    local function SetGfxCVar(cvar, value)
        if InCombatLockdown() then return end
        SetCVar(cvar, value)
    end

    --- Returns current, default as strings (nil-safe)
    local function CVarInfo(cvar)
        local cur, def = C_CVar.GetCVarInfo(cvar)
        return cur or "", def or ""
    end

    --- True while the CVar sits at Blizzard's built-in default (untouched by player or addon).
    local function IsAtBlizzardDefault(cvar)
        local cur, def = CVarInfo(cvar)
        return cur == def
    end

    ---------------------------------------------------------------------------
    --  EUI preferred defaults -- only applied when CVar == Blizzard default
    --
    --  { cvarName, euiPreferred }
    ---------------------------------------------------------------------------
    local EUI_DEFAULTS = {
        { "cameraDistanceMaxZoomFactor",                    "2.6" },
        { "ActionButtonUseKeyDown",                         "1"   },
    }

    --- Walk the table once at login and apply only where safe.
    local function ApplySmartDefaults()
        for _, entry in ipairs(EUI_DEFAULTS) do
            local cvar, preferred = entry[1], entry[2]
            if IsAtBlizzardDefault(cvar) then
                SetCVarSafe(cvar, preferred)
            end
        end
    end
    ApplySmartDefaults()

    -- Apply suppress lua errors on login (default: ON). This runs again at the
    -- first panel open of a session; Debug Mode keeps the error window on.
    if (not EllesmereUIDB or EllesmereUIDB.suppressErrors ~= false) and not EllesmereUI.DebugModeActive() then
        SetCVarSafe("scriptErrors", "0")
    end

    -- Optimized graphics settings are NOT re-applied on login: SetCVar already persists, so re-applying would override the user's manual adjustments.

    ---------------------------------------------------------------------------
    --  General page
    ---------------------------------------------------------------------------
    local function BuildGeneralPage(pageName, parent, yOffset)
        local W = EllesmereUI.Widgets
        local y = yOffset
        local _, h

        parent._showRowDivider = true

        _, h = W:Spacer(parent, y, 20);  y = y - h

        -------------------------------------------------------------------
        --  Optimized graphics CVar table + buttons (above all sections)
        -------------------------------------------------------------------
        local OPTIMIZED_CVARS = {
            { "graphicsShadowQuality",      "1" },
            { "graphicsLiquidDetail",       "0" },
            { "graphicsParticleDensity",    "5" },
            { "graphicsSSAO",              "0" },
            { "graphicsDepthEffects",       "0" },
            { "graphicsComputeEffects",     "0" },
            { "graphicsOutlineMode",        "0" },
            { "graphicsTextureResolution",  "2" },
            { "graphicsSpellDensity",       "0" },
            { "graphicsProjectedTextures",  "1" },
            { "graphicsViewDistance",        "0" },
            { "graphicsEnvironmentDetail",  "0" },
            { "graphicsGroundClutter",      "0" },
            { "RAIDsettingsEnabled",        "0" },
            { "ResampleAlwaysSharpen",      "1" },
            -- Reverb runs a full effect bus over the mix; disabling it trims audio DSP work and keeps spell/interrupt cues dry and crisp.
            { "Sound_EnableReverb",         "0" },
        }

        local function ApplyOptimizedGfx()
            -- Refused in combat, where SetGfxCVar writes nothing: a backup taken
            -- then would turn the card into Restore with nothing optimized.
            if InCombatLockdown() then return end
            if not EllesmereUIDB then EllesmereUIDB = {} end
            -- One-time store: only snapshot if no backup exists yet
            if not EllesmereUIDB.gfxBackup then
                local backup = {}
                for _, entry in ipairs(OPTIMIZED_CVARS) do
                    backup[entry[1]] = GetCVar(entry[1])
                end
                backup["Contrast"] = GetCVar("Contrast")
                EllesmereUIDB.gfxBackup = backup
            else
                -- Backfill CVars added to the list after the original snapshot so Restore covers them too.
                local backup = EllesmereUIDB.gfxBackup
                for _, entry in ipairs(OPTIMIZED_CVARS) do
                    if backup[entry[1]] == nil then
                        backup[entry[1]] = GetCVar(entry[1])
                    end
                end
            end
            for _, entry in ipairs(OPTIMIZED_CVARS) do
                SetGfxCVar(entry[1], entry[2])
            end
            local curContrast = tonumber(GetCVar("Contrast")) or 50
            if curContrast <= 55 then
                SetGfxCVar("Contrast", curContrast + 10)
            end
            local rl = EllesmereUI._widgetRefreshList
            if rl then for i = 1, #rl do rl[i]() end end
        end

        local function RestoreGfxSettings()
            if not EllesmereUIDB or not EllesmereUIDB.gfxBackup then return end
            if InCombatLockdown() then return end
            local backup = EllesmereUIDB.gfxBackup
            for _, entry in ipairs(OPTIMIZED_CVARS) do
                local saved = backup[entry[1]]
                if saved then SetGfxCVar(entry[1], saved) end
            end
            if backup["Contrast"] then SetGfxCVar("Contrast", backup["Contrast"]) end
            EllesmereUIDB.gfxBackup = nil
            local rl2 = EllesmereUI._widgetRefreshList
            if rl2 then for i = 1, #rl2 do rl2[i]() end end
        end

        -------------------------------------------------------------------
        --  TOP SECTION: one line, Optimize My FPS and Graphics | Debug Mode.
        --  While a graphics backup exists the Optimize card restores it
        --  instead. (Reset ALL, the module resets and Uninstall EUI are tabs
        --  of their own: EUI_ResetUninstall_Options.lua.)
        -------------------------------------------------------------------
        local MEDIA_ICONS = "Interface\\AddOns\\EllesmereUI\\media\\icons\\"
        -- Red for stop (Restore, Deactivate Debug Mode), EllesmereUI's own green
        -- (#0cd29d) for go (Optimize and its link): fixed, never the theme accent.
        local WARN = { r = 0.9, g = 0.3, b = 0.3 }
        local GO = { r = 0x0c / 255, g = 0xd2 / 255, b = 0x9d / 255 }
        local DEBUG_Y = { r = 1, g = 0.84, b = 0 }

        -- The first card's two forms: Optimize, or Restore while a backup exists
        -- (restore given: that form, else the current one).
        local function HasGfxBackup() return (EllesmereUIDB and EllesmereUIDB.gfxBackup) ~= nil end
        local function GfxCardContent(restore)
            if restore == nil then restore = HasGfxBackup() end
            if restore then
                return MEDIA_ICONS .. "undo.png", EllesmereUI.L("Restore My Graphics Settings"),
                    EllesmereUI.L("Put back your graphics from before optimizing.")
            end
            return MEDIA_ICONS .. "optimize.png", EllesmereUI.L("Optimize My FPS and Graphics"),
                EllesmereUI.L("Tune graphics for higher FPS and clarity.")
        end

        -- Debug Mode: yellow to turn other addons off, red to turn them back on. Both reload.
        local debugOn = EllesmereUI.DebugModeActive()
        local dbgOnTitle, dbgOnDesc = EllesmereUI.L("Activate Debug Mode"), EllesmereUI.L("Turn off all other addons to test EUI.")
        local dbgOffTitle, dbgOffDesc = EllesmereUI.L("Deactivate Debug Mode"), EllesmereUI.L("Turn your other addons back on.")
        local function ConfirmDebugMode()
            if EllesmereUI.DebugModeActive() then
                EllesmereUI:ShowConfirmPopup({
                    title       = EllesmereUI.L("Deactivate Debug Mode"),
                    message     = EllesmereUI.L("Turns your other addons back on for this character and reloads the UI."),
                    confirmText = EllesmereUI.L("Deactivate & Reload"),
                    cancelText  = EllesmereUI.L("Cancel"),
                    reload      = true,
                    onConfirm   = EllesmereUI.ExitDebugMode,
                })
                return
            end
            EllesmereUI:ShowConfirmPopup({
                title       = EllesmereUI.L("Activate Debug Mode"),
                message     = EllesmereUI.L("Turns off every addon except EUI for this character and reloads the UI, to test EUI on its own.") .. "\n\n"
                    .. EllesmereUI.L("Click Deactivate Debug Mode here to turn them back on. Addons you had already turned off stay off."),
                confirmText = EllesmereUI.L("Activate & Reload"),
                cancelText  = EllesmereUI.L("Cancel"),
                reload      = true,
                onConfirm   = EllesmereUI.EnterDebugMode,
            })
        end

        -- One line of two: Optimize (a boxed button, with its "What Does This
        -- Do?" link under it) or Restore (plain and red), and boxed Debug Mode.
        local GFX_GAP = 8

        -- "What Does This Do?": what Optimize changes. Built first, so the
        -- card's footer can take its measured height.
        local infoBtn = CreateFrame("Button", nil, parent)
        infoBtn:SetFrameLevel(parent:GetFrameLevel() + 5)
        local infoH
        do
            local EG = GO
            local infoFS = infoBtn:CreateFontString(nil, "OVERLAY")
            infoFS:SetFont(EllesmereUI.EXPRESSWAY, 12, EllesmereUI.GetFontOutlineFlag())
            infoFS:SetTextColor(EG.r, EG.g, EG.b, 0.70)
            infoFS:SetText(EllesmereUI.L("What Does This Do?"))
            infoFS:SetPoint("TOP")
            infoH = math.ceil(infoFS:GetStringHeight())
            infoBtn:SetSize(infoFS:GetStringWidth() + 10, infoH)
            infoBtn:SetScript("OnEnter", function() infoFS:SetTextColor(EG.r, EG.g, EG.b, 1) end)
            infoBtn:SetScript("OnLeave", function() infoFS:SetTextColor(EG.r, EG.g, EG.b, 0.70) end)
            -- Three parts, each its own translation.
            local CHANGES = "What we change:\n\n"
                .. "Shadow Quality - Fair (balanced quality/FPS)\n"
                .. "Liquid Detail - Disabled\n"
                .. "Particle Density - Set to Ultra (keeps important spell effects)\n"
                .. "SSAO (Ambient Occlusion) - Disabled\n"
                .. "Depth Effects - Disabled\n"
                .. "Compute Effects - Disabled\n"
                .. "Outline Mode - Disabled\n"
                .. "Texture Resolution - Set to High\n"
                .. "Spell Density - Set to Essential\n"
                .. "Projected Textures - Enabled (needed for ground effects)\n"
                .. "View Distance - Reduced to 1\n"
                .. "Environment Detail - Reduced to 1\n"
                .. "Ground Clutter - Reduced to 1\n"
                .. "Raid/Dungeon Settings - Uses same settings everywhere\n"
                .. "Resample Sharpening - Enabled (crisper image)\n"
                .. "Contrast - Boosted by +10 (if currently 55 or below)\n"
                .. "Enable Reverb - Disabled (spell and interrupt audio cues stay crisp)\n\n"
                .. "These settings prioritize frame rate and visual clarity over environmental detail. Textures stay high quality so your character and the world still look perfect."
            infoBtn:SetScript("OnClick", function()
                EllesmereUI:ShowInfoPopup({
                    title = "FPS & Graphics Optimization",
                    content = EllesmereUI.L("This feature optimizes your in-game graphics settings to give you the best combination of high FPS and visual clarity.")
                        .. "\n\n" .. EllesmereUI.L("After optimizing, the button changes to 'Restore My Graphics Settings', which reverts every change.")
                        .. "\n\n\n" .. EllesmereUI.L(CHANGES),
                })
            end)
        end

        -- "What Does This Do?" explains Optimize, so it and its gap exist only
        -- in the Optimize form: under Restore the row has no footer and the
        -- page below moves up. A click that changes the form rebuilds the
        -- page for it. Its text keeps one width for both forms.
        local showInfo = not HasGfxBackup()
        local gfxIcon, gfxTitle, gfxDesc = GfxCardContent()
        local _, altTitle, altDesc = GfxCardContent(showInfo)
        local cards
        y, cards = EllesmereUI.BuildActionCardRow(parent, y, {
            { icon = gfxIcon, title = gfxTitle, desc = gfxDesc,
              hero = showInfo, accent = showInfo and GO or WARN,
              sizeAlso = { altTitle, altDesc },
              onClick = function()
                  local had = HasGfxBackup()
                  if had then RestoreGfxSettings() else ApplyOptimizedGfx() end
                  if HasGfxBackup() ~= had then EllesmereUI:RefreshPage(true) end
              end },
            { icon = MEDIA_ICONS .. "eui-bug.png", hero = true, accent = debugOn and WARN or DEBUG_Y,
              title = debugOn and dbgOffTitle or dbgOnTitle, desc = debugOn and dbgOffDesc or dbgOnDesc,
              sizeAlso = debugOn and { dbgOnTitle, dbgOnDesc } or { dbgOffTitle, dbgOffDesc },
              onClick = ConfirmDebugMode },
        }, { inline = true, columns = 2, footer = (showInfo or EllesmereUI.DebugErrors()) and (GFX_GAP + infoH) or nil })
        local gfxCard = cards[1]
        -- Under Debug Mode: "View Saved Errors (N)" (ready to copy) on the left, "Clear Errors" on the right.
        local errs = EllesmereUI.DebugErrors()
        if errs then
            local errLink = EllesmereUI.BuildAccentLink(cards[2],
                EllesmereUI.L("View Saved Errors") .. " (" .. #errs .. ")", function()
                    EllesmereUI:ShowCopyPopup(EllesmereUI.L("Saved Errors"),
                        EllesmereUI.L("Lua errors caught while Debug Mode was on. Press Ctrl+C to copy."),
                        EllesmereUI.DebugErrorsText(), { keep = "debugErrors" })
                end, { color = { DEBUG_Y.r, DEBUG_Y.g, DEBUG_Y.b } })
            local clearLink
            clearLink = EllesmereUI.BuildAccentLink(cards[2], EllesmereUI.L("Clear Errors"), function()
                EllesmereUI.ClearDebugErrors()
                -- Nothing left to view: both links go (the page shows them again
                -- once it is built with new errors).
                if errLink then errLink:Hide() end
                if clearLink then clearLink:Hide() end
            end, { color = { WARN.r, WARN.g, WARN.b } })
            -- Text at the top, as the info link's, so all sit on one line.
            for _, link in ipairs({ errLink, clearLink }) do
                link:SetHeight(infoH)
                link.fs:ClearAllPoints()
                link.fs:SetPoint("TOP")
            end
            if errLink then PP.Point(errLink, "TOPLEFT", cards[2], "BOTTOMLEFT", 0, -GFX_GAP) end
            if clearLink then PP.Point(clearLink, "TOPRIGHT", cards[2], "BOTTOMRIGHT", 0, -GFX_GAP) end
        end
        -- The link rides the card: clearing the page search shows every
        -- top-level page frame again, which would bring it back over Restore.
        infoBtn:SetParent(gfxCard)
        infoBtn:SetFrameLevel(gfxCard:GetFrameLevel() + 5)
        infoBtn:SetShown(showInfo)
        EllesmereUI.RegisterWidgetRefresh(function() gfxCard:SetCardContent(GfxCardContent()) end)
        PP.Point(infoBtn, "TOP", gfxCard, "BOTTOM", 0, -GFX_GAP)
        y = y - 6

        -------------------------------------------------------------------
        --  DISPLAY
        -------------------------------------------------------------------
        _, h = W:SectionHeader(parent, "DISPLAY", y);  y = y - h

        y = EllesmereUI.BuildLinkRow(parent, y, "UI Accent Color and EUI Options Theme",
            EllesmereUI.APPEARANCE_KEY, "Colors", "ACCENT", "UI Accent Color")

        -- EUI Options Language (UI Scale row's right slot): options-panel display language (auto-detects the client; untranslated text falls back to English).
        local langCfg
        do
            -- _noLoc: the language list itself is never translated, so a player who booted the wrong language can always read and change it.
            local langValues = {
                _noLoc = true,
                ["auto"] = { text = EllesmereUI.L("Automatic (Client)") },
                ["enUS"] = { text = "English" },
                ["deDE"] = { text = "Deutsch" },
                ["frFR"] = { text = "Français" },
                ["esES"] = { text = "Español (EU)" },
                ["esMX"] = { text = "Español (LatAm)" },
                ["itIT"] = { text = "Italiano" },
                ["ptBR"] = { text = "Português (BR)" },
                ["ruRU"] = { text = "Русский" },
                ["koKR"] = { text = "한국어 (Korean)" },
                ["zhCN"] = { text = "简体中文 (Simplified Chinese)" },
                ["zhTW"] = { text = "繁體中文 (Traditional Chinese)" },
            }
            local langOrder = { "auto", "enUS", "deDE", "frFR", "esES", "esMX", "itIT", "ptBR", "ruRU", "koKR", "zhCN", "zhTW" }
            -- Pin each entry to the plain font its own script needs, independent
            -- of whichever display locale is currently active.
            for _, key in ipairs(langOrder) do
                langValues[key].font = LP_FontFor(key)
            end
            -- "auto"'s own text is translated, not a fixed native-script name, so
            -- its script follows the ACTIVE locale rather than its own key.
            langValues["auto"].font = LP_FontFor(EllesmereUI.LOCALE)

            local function LanguageReload()
                EllesmereUI:ShowConfirmPopup({
                    title       = "Reload Required",
                    message     = "Changing the language requires a UI reload.",
                    confirmText = "Reload Now",
                    cancelText  = "Later",
                    reload      = true,
                })
            end

            -- A non-English game client reads only its own translation file, its
            -- pair's and none other: EllesmereUILocales.toc tags each file with
            -- the client languages that load it (keep LANG_PAIR in step with its
            -- pairs). English clients read every file.
            local LANG_PAIR = { esMX = "esES", zhCN = "zhTW", zhTW = "zhCN" }
            local clientLocale = GetLocale()
            local function LanguageUnavailable(v)
                if v == "auto" or v == "enUS" or clientLocale == "enUS" or clientLocale == "enGB" then return false end
                if v == clientLocale or LANG_PAIR[clientLocale] == v then return false end
                return "Needs the game client set to English or to this language."
            end

            langCfg = { type="dropdown", text="EUI Options Language", undoReload=true,
                tooltip="Untranslated text falls back to English.",
                values=langValues, order=langOrder, disabledValues=LanguageUnavailable,
                getValue=function() return (EllesmereUIDB and EllesmereUIDB.displayLocale) or "auto" end,
                setValue=function(v)
                    if v == "auto" then v = nil end
                    if EllesmereUIDB then EllesmereUIDB.displayLocale = v end
                    LanguageReload()
                end }
        end

        -- Row 2: UI Scale | EUI Options Language (Relaxed Animations is on
        -- Appearance > Motion)
        _, h = W:DualRow(parent, y,
            { type="slider", text="UI Scale", noUndo=true,
              min=0.40, max=1.00, step=0.01,
              tooltip="0.53 and 0.71 snap to the pixel-perfect 0.5333 (1440p) and 0.7111 (1080p).",
              tooltipOnControl=true,
              getValue=function()
                if EllesmereUI._uiScaleDragVal then
                    return EllesmereUI._uiScaleDragVal
                end
                return EllesmereUIDB and EllesmereUIDB.ppUIScale or EllesmereUI.PP.PixelBestSize()
              end,
              setValue=function(v)
                if not EllesmereUIDB then EllesmereUIDB = {} end
                -- Snap 0.53 to exact pixel-perfect 0.5333... (768/1440)
                if math.abs(v - 0.53) < 0.005 then v = 0.5333333333 end
                -- Snap 0.71 to exact pixel-perfect 0.7111... (768/1080)
                if math.abs(v - 0.71) < 0.005 then v = 0.7111111111 end
                EllesmereUI._uiScaleDragVal = v
                EllesmereUIDB.ppUIScaleAuto = false
                local mf = EllesmereUI._mainFrame
                local panelScaleBefore
                if mf then panelScaleBefore = mf:GetEffectiveScale() end
                EllesmereUI.PP.SetUIScale(v)
                if mf and panelScaleBefore then
                    local newEff = UIParent:GetEffectiveScale()
                    if newEff > 0 then mf:SetScale(panelScaleBefore / newEff) end
                end
                if not EllesmereUI._uiScaleCleanup then
                    EllesmereUI._uiScaleCleanup = true
                    C_Timer.After(0, function()
                        if not EllesmereUI._sliderDragging then
                            EllesmereUI._uiScaleDragVal = nil
                            EllesmereUI:ShowConfirmPopup({
                                title = "UI Scale Changed",
                                message = "Blizzard's Edit Mode snapping may not work correctly until you reload your UI.",
                                confirmText = "Reload Now",
                                cancelText = "Later",
                                reload    = true,
                            })
                        end
                        EllesmereUI._uiScaleCleanup = false
                    end)
                end
              end },
            langCfg
        );  y = y - h

        -- Row 3: EUI Buttons (merged button toggles) | Disable Sync Icons (+ cog)
        -- "EUI Buttons" merges the Pause Menu, Unlock Mode Menu, Reload UI Menu and Minimap
        -- toggles into one checkbox-dropdown over the SAME backend variables: front-end grouping only, settings/defaults unchanged.
        local euiBtnItems = {
            { key = "pause",   label = "Hide Pause Menu Button" },
            { key = "unlock",  label = "Hide Unlock Mode Menu Button" },
            { key = "reload",  label = "Hide Reload UI Menu Button" },
            { key = "minimap", label = "Show Minimap Button" },
        }
        local euiBtnRow
        euiBtnRow, h = W:DualRow(parent, y,
            { type="dropdown", text="EUI Buttons",
              values={ ["_placeholder"]="..." }, order={ "_placeholder" },
              getValue=function() return "_placeholder" end,
              setValue=function() end },
            { type="toggle", text="Disable Sync Icons",
              getValue=function()
                  return EllesmereUIDB and EllesmereUIDB.hideSyncIcons or false
              end,
              setValue=function(v)
                  if not EllesmereUIDB then EllesmereUIDB = {} end
                  EllesmereUIDB.hideSyncIcons = v
                  if EllesmereUI._refreshAllSyncIcons then EllesmereUI._refreshAllSyncIcons() end
              end }
        );  y = y - h
        -- EUI Buttons checkbox-dropdown (left region)
        if not EllesmereUI._prebuilding then
            local rgn = euiBtnRow._leftRegion
            if rgn._control then rgn._control:Hide() end
            local cbDD, cbDDRefresh = EllesmereUI.BuildVisOptsCBDropdown(
                rgn, 210, rgn:GetFrameLevel() + 2,
                euiBtnItems,
                function(k)
                    if k == "pause" then
                        return EllesmereUIDB and EllesmereUIDB.hideGameMenuButton or false
                    elseif k == "unlock" then
                        return not EllesmereUIDB or EllesmereUIDB.hideUnlockMenuButton ~= false
                    elseif k == "reload" then
                        return not EllesmereUIDB or EllesmereUIDB.hideReloadMenuButton ~= false
                    elseif k == "minimap" then
                        return not (EllesmereUIDB and EllesmereUIDB.showMinimapButton == false)
                    end
                    return false
                end,
                function(k, v)
                    if not EllesmereUIDB then EllesmereUIDB = {} end
                    if k == "pause" then
                        EllesmereUIDB.hideGameMenuButton = v
                    elseif k == "unlock" then
                        EllesmereUIDB.hideUnlockMenuButton = v
                    elseif k == "reload" then
                        EllesmereUIDB.hideReloadMenuButton = v
                    elseif k == "minimap" then
                        EllesmereUIDB.showMinimapButton = v
                        if v then EllesmereUI.ShowMinimapButton() else EllesmereUI.HideMinimapButton() end
                    end
                end, nil, nil, nil, nil, nil, { undo = true })
            PP.Point(cbDD, "RIGHT", rgn, "RIGHT", -20, 0)
            rgn._control = cbDD
            rgn._lastInline = nil
            EllesmereUI.RegisterWidgetRefresh(cbDDRefresh)
        end
        -- Cog with "Only Hide Fully Synced" toggle on Disable Sync Icons (right region)
        do
            local rgn = euiBtnRow._rightRegion
            EllesmereUI.BuildInlineCog(rgn, {
                title = "Sync Icon Options",
                rows = {
                    { type="toggle", label="Only Hide Fully Synced",
                      get=function()
                          return EllesmereUIDB and EllesmereUIDB.hideSyncIconsOnlyFull or false
                      end,
                      set=function(v)
                          if not EllesmereUIDB then EllesmereUIDB = {} end
                          EllesmereUIDB.hideSyncIconsOnlyFull = v
                          if EllesmereUI._refreshAllSyncIcons then EllesmereUI._refreshAllSyncIcons() end
                      end },
                },
            })
        end

        _, h = W:Spacer(parent, y, 20);  y = y - h

        _, h = W:SectionHeader(parent, "UNLOCK MODE & CLICK TO EDIT ANYTHING", y);  y = y - h
        local pointAnchorRow
        pointAnchorRow, h = W:DualRow(parent, y,
            { type="toggle", text="Point Anchoring",
              tooltip="Choose exact anchor points in Unlock Mode. Saved point anchors are kept while off.",
              getValue=function() return EllesmereUIDB and EllesmereUIDB.unlockPointHandles == true end,
              setValue=function(v)
                  EllesmereUI.SetPointAnchorHandles(v)
                  EllesmereUI:RefreshPage()
              end },
            { type="dropdown", text="Overlap Cycling",
              tooltip="Scroll with the modifier to cycle overlapping frames.",
              values=EllesmereUI.UNLOCK_OVERLAP_LABELS,
              order={ "disabled", "scroll", "shiftscroll", "controlscroll", "altscroll" },
              getValue=function() return EllesmereUI.GetUnlockOverlapMethod() end,
              setValue=function(v)
                  EllesmereUIDB = EllesmereUIDB or {}
                  EllesmereUIDB.unlockOverlapMethod = v
                  if EllesmereUI.RefreshUnlockOverlapMethod then EllesmereUI.RefreshUnlockOverlapMethod() end
              end }); y = y - h
        if not EllesmereUI._prebuilding then
            EllesmereUI.BuildInlineSwatches(pointAnchorRow._leftRegion, {
                { tooltip="Connector Lines Color", hasAlpha=true,
                  getValue=function() return EllesmereUI.GetPointAnchorColor("line") end,
                  setValue=function(r,g,b,a) EllesmereUI.SetPointAnchorColor("line",r,g,b,a) end },
                { tooltip="Border Color", hasAlpha=true,
                  getValue=function() return EllesmereUI.GetPointAnchorColor("border") end,
                  setValue=function(r,g,b,a) EllesmereUI.SetPointAnchorColor("border",r,g,b,a) end },
                { tooltip="Point Color", hasAlpha=true,
                  getValue=function() return EllesmereUI.GetPointAnchorColor("point") end,
                  setValue=function(r,g,b,a) EllesmereUI.SetPointAnchorColor("point",r,g,b,a) end },
            }, {
                disabled=function() return not (EllesmereUIDB and EllesmereUIDB.unlockPointHandles == true) end,
                disabledTooltip="Point Anchoring",
            })
        end
        -- The two mode keys (BindModeKey): each shows the key the game has
        -- bound to its command now. A standalone declares no such commands
        -- (its Bindings.xml is its module's), so it has no row.
        local modeKeyRow
        if not IS_STANDALONE then
            modeKeyRow, h = W:DualRow(parent, y,
                { type="label", text="Unlock Mode Keybind" },
                { type="label", text="Click to Edit Anything Keybind" }); y = y - h
        end
        if modeKeyRow and not EllesmereUI._prebuilding then
            local function ModeKeyButton(rgn, action)
                local kbBtn, refresh = EllesmereUI.BuildKeybindButton(rgn, {
                    w = 140, h = 30, font = 13,
                    get = function() return (GetBindingKey(action)) end,
                    set = function(v)
                        BindModeKey(action, v)
                        -- A key taken from the other mode's command: both labels.
                        EllesmereUI:RefreshPage()
                    end,
                    canArm = function() return not InCombatLockdown() end,
                })
                PP.Point(kbBtn, "RIGHT", rgn, "RIGHT", -20, 0)
                EllesmereUI.RegisterWidgetRefresh(refresh)
            end
            ModeKeyButton(modeKeyRow._leftRegion, "EUI_TOGGLE_UNLOCKMODE")
            ModeKeyButton(modeKeyRow._rightRegion, "EUI_TOGGLE_CLICKTOEDIT")
        end
        _, h = W:Spacer(parent, y, 20); y = y - h

        _, h = W:SectionHeader(parent, "COMBAT", y);  y = y - h

        _, h = W:DualRow(parent, y,
            { type="slider", text="Max Camera Distance",
              min=1, max=2.6, step=0.1,
              getValue=function() return GetCVarNum("cameraDistanceMaxZoomFactor") end,
              setValue=function(v)
                v = floor(v * 10 + 0.5) / 10
                SetCVarSafe("cameraDistanceMaxZoomFactor", v)
              end },
            { type="toggle", text="Increase Game Image Quality",
              tooltip="Sharpens the image, most useful at low render scales.",
              getValue=function() return GetCVarBool("ResampleAlwaysSharpen") end,
              setValue=function(v)
                SetGfxCVar("ResampleAlwaysSharpen", v and "1" or "0")
              end });  y = y - h

        _, h = W:DualRow(parent, y,
            { type="toggle", text="Cast Actions on Key Down",
              getValue=function() return GetCVarBool("ActionButtonUseKeyDown") end,
              setValue=function(v)
                SetCVarSafe("ActionButtonUseKeyDown", v and "1" or "0")
                if _G._EAB_ApplyKeyDown then _G._EAB_ApplyKeyDown() end
              end },
            { type="slider", text="Lag Tolerance",
              tooltip="Spell queue window. Use at least 200 + your ping; if unsure, leave it at 400.",
              min=0, max=400, step=1,
              getValue=function() return GetCVarNum("SpellQueueWindow") end,
              setValue=function(v)
                SetCVarSafe("SpellQueueWindow", v)
              end });  y = y - h

        -- Combat Text (checkbox dropdown + size cog) | Combat Text Font. The
        -- dropdown is a view over the floating combat text CVars the client
        -- has; each extra only applies while the item it refines is on (the
        -- damage extras under Damage, Absorb Shields under Healing, Others'
        -- Target Effects under Target Effects).
        local function DmgOff() return not GetCVarBool("floatingCombatTextCombatDamage_v2") end
        local function HealOff() return not GetCVarBool("floatingCombatTextCombatHealing_v2") end
        local function FxOff() return not GetCVarBool("floatingCombatTextSpellMechanics_v2") end
        local dmgTip = EllesmereUI.DisabledTooltip("Damage")
        local healTip = EllesmereUI.DisabledTooltip("Healing")
        local fxTip = EllesmereUI.DisabledTooltip("Target Effects")
        local COMBAT_TEXT = {}
        for _, item in ipairs({
            { key="floatingCombatTextCombatDamage_v2",            label="Damage" },
            { key="floatingCombatTextCombatLogPeriodicSpells_v2", label="Periodic Damage",
              lockedFn=DmgOff, lockedTooltip=dmgTip, excludeFromSummaryFn=DmgOff },
            { key="floatingCombatTextPetMeleeDamage_v2",          label="Pet Melee Damage",
              lockedFn=DmgOff, lockedTooltip=dmgTip, excludeFromSummaryFn=DmgOff },
            { key="floatingCombatTextPetSpellDamage_v2",          label="Pet Spell Damage",
              lockedFn=DmgOff, lockedTooltip=dmgTip, excludeFromSummaryFn=DmgOff },
            { key="floatingCombatTextCombatHealing_v2",           label="Healing" },
            { key="floatingCombatTextCombatHealingAbsorbTarget_v2", label="Absorb Shields",
              lockedFn=HealOff, lockedTooltip=healTip, excludeFromSummaryFn=HealOff },
            { key="floatingCombatTextSpellMechanics_v2",          label="Target Effects" },
            { key="floatingCombatTextSpellMechanicsOther_v2",     label="Others' Target Effects",
              lockedFn=FxOff, lockedTooltip=fxTip, excludeFromSummaryFn=FxOff },
        }) do
            if C_CVar.GetCVarInfo(item.key) then COMBAT_TEXT[#COMBAT_TEXT + 1] = item end
        end
        local combatTextRow
        combatTextRow, h = W:DualRow(parent, y,
            { type="label", text="Combat Text" },
            EllesmereUI._CombatTextFontCfg());  y = y - h
        do
            local rgn = combatTextRow._leftRegion
            if not EllesmereUI._prebuilding then
                local cbDD, cbDDRefresh = EllesmereUI.BuildVisOptsCBDropdown(
                    rgn, 210, rgn:GetFrameLevel() + 2, COMBAT_TEXT,
                    function(key) return GetCVarBool(key) end,
                    function(key, v) SetCVarSafe(key, v and "1" or "0") end, nil, nil, nil, nil, nil, { undo = true })
                PP.Point(cbDD, "RIGHT", rgn, "RIGHT", -20, 0)
                rgn._control = cbDD
                rgn._lastInline = nil
                EllesmereUI.RegisterWidgetRefresh(cbDDRefresh)
            end
            EllesmereUI.BuildInlineCog(rgn, {
                title = "Combat Text Size",
                rows = {
                    { type="slider", label="Size", min=0.5, max=2.5, step=0.1,
                      get=function() return GetCVarNum("WorldTextScale_v2") end,
                      set=function(v)
                          v = floor(v * 10 + 0.5) / 10
                          SetCVarSafe("WorldTextScale_v2", v)
                      end },
                },
            })
        end

        -- Swiftmend Brightness Fix (Druid only): the right slot beside Round
        -- Timer Seconds Down, blank for every other class.
        local swiftmendCfg = EllesmereUI.BlankRowCfg()
        local _, playerClass = UnitClass("player")
        if playerClass == "DRUID" then
            swiftmendCfg = { type="toggle", text="Prevent Swiftmend Icon Dim",
                tooltip="Stops Swiftmend dimming based on Efflorescence.",
                getValue=function()
                    return not EllesmereUIDB or EllesmereUIDB.brightenSwiftmend ~= false
                end,
                setValue=function(v)
                    if not EllesmereUIDB then EllesmereUIDB = {} end
                    EllesmereUIDB.brightenSwiftmend = v
                    -- The action bar scan hooks on and restores tints on off.
                    if _G._EAB_ScanSwiftmend then _G._EAB_ScanSwiftmend() end
                    if v then
                        if _G._ECDM_ScanSwiftmend then _G._ECDM_ScanSwiftmend() end
                    end
                end }
        end

        -- Row 4: Round Timer Seconds Down | Prevent Swiftmend Icon Dim. Every
        -- timer keeps the formatter it was given (AuraKit reads the setting
        -- once), so a change waits for a reload.
        _, h = W:DualRow(parent, y,
            { type="toggle", text="Round Timer Seconds Down", undoReload=true,
              tooltip="Timers read 0 in their last second, like Blizzard's buffs.",
              getValue=function()
                  return EllesmereUIDB and EllesmereUIDB.timerSecondsDown == true or false
              end,
              setValue=function(v)
                  if not EllesmereUIDB then EllesmereUIDB = {} end
                  EllesmereUIDB.timerSecondsDown = v or nil
                  EllesmereUI:ShowConfirmPopup({
                      title       = "Reload Required",
                      message     = "Changing how timers round requires a UI reload.",
                      confirmText = "Reload Now",
                      cancelText  = "Later",
                      reload      = true,
                  })
              end },
            swiftmendCfg
        ); y = y - h

        _, h = W:Spacer(parent, y, 20);  y = y - h

        -- Shared nickname source selection uses the account-wide Raid Groups
        -- database. It does not change other addons' provider settings.
        _, h = W:SectionHeader(parent, "NICKNAMES", y); y = y - h
        _, h = W:DualRow(parent, y,
            { type="toggle", text="Use Raid Groups Nicknames",
              tooltip="Use only the nicknames saved in Raid Groups across EUI. Unknown characters keep their real names; NSRT, TimelineReminders and other nickname providers are ignored for display. Off uses existing provider settings.",
              getValue=function() return EllesmereUI.UseRaidGroupsNicknameSource() end,
              setValue=function(v)
                  if not EllesmereUIDB then EllesmereUIDB={} end
                  EllesmereUIDB.useRaidGroupsNicknameSource=v and true or nil
                  if EllesmereUI.RefreshRaidGroupsNicknameDisplays then
                      EllesmereUI.RefreshRaidGroupsNicknameDisplays(true)
                  end
              end },
            { type="button", text="Open Nicknames", width=210,
              disabled=function()
                  local qol=EllesmereUI._ModuleNS and EllesmereUI._ModuleNS["EllesmereUIQoL"]
                  return not (qol and qol.ShowRaidGroupsNicknamesWindow)
              end,
              disabledTooltip="Raid Groups is unavailable",
              onClick=function()
                  local qol=EllesmereUI._ModuleNS and EllesmereUI._ModuleNS["EllesmereUIQoL"]
                  if qol and qol.ShowRaidGroupsNicknamesWindow then
                      qol.ShowRaidGroupsNicknamesWindow()
                  end
              end }); y = y - h
        _, h = W:Spacer(parent, y, 20); y = y - h

        -- The options search box: results picked often rank higher.
        _, h = W:SectionHeader(parent, "SEARCH", y);  y = y - h
        _, h = W:DualRow(parent, y,
            { type="toggle", text="Remember Picks",
              getValue=function() return EllesmereUI.SearchPicksOn() end,
              setValue=function(v)
                  EllesmereUI.SetSearchPicksOn(v)
                  EllesmereUI:RefreshPage()
              end },
            { type="labeledButton", text="Pick History", buttonText="Clear", width=90,
              disabled=function() return not EllesmereUI.SearchPicksOn() end,
              disabledTooltip="Remember Picks",
              onClick=function()
                  EllesmereUI:ShowConfirmPopup({
                      title       = "Clear Pick History",
                      message     = "Forget every search result you have picked? Search ranking goes back to the default order.",
                      confirmText = "Clear",
                      cancelText  = "Cancel",
                      onConfirm   = function() EllesmereUI.ClearSearchPicks() end,
                  })
              end });  y = y - h
        -- Keyboard Shortcuts: one checkbox dropdown, each shortcut on its own
        -- (EUI_Options_Shortcuts.lua; owner 2026-12-01). No undo step.
        local shortcutRow
        shortcutRow, h = W:DualRow(parent, y,
            { type="dropdown", text="Keyboard Shortcuts",
              values={ ["_placeholder"]="..." }, order={ "_placeholder" },
              getValue=function() return "_placeholder" end,
              setValue=function() end },
            { type="slider", text="Redo History Duration (Seconds)", noUndo=true,
              min=1, max=30, step=1,
              tooltip="How long the redo history stays visible after undoing a change or reopening the history.",
              getValue=function() return EllesmereUIDB and EllesmereUIDB.redoHistorySeconds or 3 end,
              setValue=function(v)
                  if EllesmereUIDB then EllesmereUIDB.redoHistorySeconds = v end
              end });  y = y - h
        if not EllesmereUI._prebuilding then
            local rgn = shortcutRow._leftRegion
            if rgn._control then rgn._control:Hide() end
            local SHORTCUTS = {
                { key = "search", label = "Ctrl F (Search)" },
                { key = "undo",   label = "Ctrl Z (Undo)" },
                { key = "redo",   label = "Ctrl Y (Redo)" },
                { key = "batch",  label = "Shift+Click (Apply All)" },
            }
            local cbDD, cbDDRefresh = EllesmereUI.BuildVisOptsCBDropdown(
                rgn, 210, rgn:GetFrameLevel() + 2, SHORTCUTS,
                function(k) return EllesmereUI.OptionsShortcutOn(k) end,
                function(k, v) EllesmereUI.SetOptionsShortcut(k, v and true or false) end,
                nil, nil, nil, nil, nil, { undo = false })
            cbDD._ttText = "While the options window is open (not while typing in a box). Checked key shortcuts do not reach the game. Shift+click applies all available steps from the Undo or Redo button."
            PP.Point(cbDD, "RIGHT", rgn, "RIGHT", -20, 0)
            rgn._control = cbDD
            rgn._lastInline = nil
            EllesmereUI.RegisterWidgetRefresh(cbDDRefresh)
        end

        _, h = W:Spacer(parent, y, 20);  y = y - h

        -- Automatic Backups (the list lives on the Profiles page)
        local function BackupsOff() return not EllesmereUI.ProfileBackup_Enabled() end
        local function AllProfilesOn() return EllesmereUIDB and EllesmereUIDB.profileBackupsAllProfiles == true end
        _, h = W:SectionHeader(parent, "BACKUPS", y);  y = y - h
        local backupsRow
        backupsRow, h = W:DualRow(parent, y,
            { type="toggle", text="Enable Automatic Backups",
              tooltip="Saves a backup of your settings automatically:\n- after an addon update: your account settings and active profile\n- before a reset, an import, a profile delete or a sync: what it changes",
              tooltipOpts={ justify="LEFT" },
              getValue=function() return EllesmereUI.ProfileBackup_Enabled() end,
              setValue=function(v)
                  if not EllesmereUIDB then return end
                  EllesmereUIDB.profileBackupsEnabled = v and true or nil
                  -- Daily Backup at Login and Backups to Keep grey out while off
                  EllesmereUI:RefreshPage(true)
              end },
            { type="toggle", text="Include All Profiles",
              tooltip=function()
                  return EllesmereUI.Lf("Change if the backup should include every profile or only the active one. Also applies to Back up now.\n- On: every profile, with no size limit. Only the %1$d newest backups are kept, since these get large.\n- Off: only the active profile. A backup larger than 1 MB of saved data is skipped.", EllesmereUI.PROFILE_BACKUPS_MAX_ALL)
              end,
              tooltipOpts={ justify="LEFT" },
              getValue=AllProfilesOn,
              setValue=function(v)
                  if not EllesmereUIDB then return end
                  EllesmereUIDB.profileBackupsAllProfiles = v and true or nil
                  EllesmereUI:RefreshPage(true)
              end });  y = y - h
        -- Over the 1 MB limit (Profiles page > Backups shows the same):
        -- a red "(paused)" after Enable Automatic Backups, its reason on hover.
        -- Reads the size measured last this session (a backup or the Backups
        -- page), never measures: this is the first page the panel opens on.
        if not EllesmereUI._prebuilding and not BackupsOff() then
            local _, tooLarge = EllesmereUI.ProfileBackup_LastSize()
            local lbl = backupsRow and backupsRow._leftRegion and backupsRow._leftRegion._label
            if tooLarge and lbl then
                local pausedFs = EllesmereUI.MakeFont(backupsRow._leftRegion, 12, nil, 0.9, 0.3, 0.3, 1)
                pausedFs:SetPoint("LEFT", lbl, "RIGHT", 6, 0)
                pausedFs:SetText(EllesmereUI.L("(paused)"))
                local hit = CreateFrame("Frame", nil, backupsRow._leftRegion)
                hit:SetPoint("TOPLEFT", pausedFs, "TOPLEFT", -3, 4)
                hit:SetPoint("BOTTOMRIGHT", pausedFs, "BOTTOMRIGHT", 3, -4)
                hit:SetScript("OnEnter", function()
                    EllesmereUI.ShowWidgetTooltip(pausedFs, EllesmereUI.L("Too large to back up. Turn on Include All Profiles to back up anyway."))
                end)
                hit:SetScript("OnLeave", function() EllesmereUI.HideWidgetTooltip() end)
            end
        end
        _, h = W:DualRow(parent, y,
            { type="toggle", text="Daily Backup at Login",
              tooltip="At the first login of a day, back up the whole account if anything changed since the last update or daily backup.",
              disabled=BackupsOff, disabledTooltip="Enable Automatic Backups",
              getValue=function() return EllesmereUIDB and EllesmereUIDB.profileBackupsDaily == true end,
              setValue=function(v)
                  if not EllesmereUIDB then return end
                  EllesmereUIDB.profileBackupsDaily = v and true or nil
                  if not v then EllesmereUIDB.profileBackupsDailyDay = nil end
              end },
            -- Range fixed at build: Include All Profiles rebuilds the page.
            { type="slider", text="Backups to Keep",
              min=1, max=AllProfilesOn() and EllesmereUI.PROFILE_BACKUPS_MAX_ALL or EllesmereUI.PROFILE_BACKUPS_MAX, step=1,
              tooltip=function()
                  return EllesmereUI.Lf("How many backups are kept, oldest removed first. Favorites are kept on top of this. At most %1$d while Include All Profiles is on. A lower value removes the oldest at the next backup.", EllesmereUI.PROFILE_BACKUPS_MAX_ALL)
              end,
              disabled=BackupsOff, disabledTooltip="Enable Automatic Backups",
              getValue=function() return EllesmereUI.ProfileBackup_Keep() end,
              setValue=function(v)
                  if not EllesmereUIDB then return end
                  v = floor(v + 0.5)
                  EllesmereUIDB.profileBackupsKeep = (v ~= EllesmereUI.PROFILE_BACKUPS_MAX) and v or nil
              end });  y = y - h

        -- Hint line: where the list lives, with a link that opens the
        -- Profiles page and flashes its Backups card once.
        do
            local BPP = EllesmereUI.PanelPP
            local HINT_H = 24
            local hint = CreateFrame("Frame", nil, parent)
            BPP.Size(hint, parent:GetWidth() - EllesmereUI.CONTENT_PAD * 2, HINT_H)
            BPP.Point(hint, "TOPLEFT", parent, "TOPLEFT", EllesmereUI.CONTENT_PAD, y - 6)
            local hintFs = EllesmereUI.MakeFont(hint, 11, nil, 1, 1, 1, 0.45)
            BPP.Point(hintFs, "LEFT", hint, "LEFT", 0, 0)
            hintFs:SetText(EllesmereUI.L("Your backups are listed on Profiles & Presets."))
            local link = EllesmereUI.BuildAccentLink(hint, "Go to Backups", function()
                EllesmereUI:NavigateToElementSettings("_EUIProfiles", "Profiles")
                -- After the page is shown, as the deep links' highlight does.
                C_Timer.After(0.05, function()
                    if EllesmereUI._ProfilesFlashBackups then EllesmereUI._ProfilesFlashBackups() end
                end)
            end, { size = 11 })
            if link then BPP.Point(link, "LEFT", hintFs, "RIGHT", 6, 0) end
            y = y - HINT_H - 6
        end

        _, h = W:Spacer(parent, y, 20);  y = y - h

        -------------------------------------------------------------------
        -- ADDON MANAGER: opt-in, profile-aware addon enable states.
        -------------------------------------------------------------------
        local AM = EllesmereUI.AddonManager
        _, h = W:SectionHeader(parent, "ADDON MANAGER", y); y = y - h
        _, h = W:DualRow(parent, y,
            { type="toggle", text="Enable Addon Manager",
              tooltip="Choose which addons are on, by default and per character. Nothing is read or changed while this is off.",
              getValue=function() local d=AM.Store(); return d ~= nil and d.enabled == true end,
              setValue=function(v) AM.SetEnabled(v); EllesmereUI:RefreshPage() end },
            { type="button", text="Open Addon Manager", width=220,
              onClick=function() AM.Open(true) end }); y = y - h
        _, h = W:DualRow(parent, y,
            { type="dropdown", text="Open Addon Manager With",
              tooltip="Start with account-wide addon defaults or the logged-in character's overrides. Both views remain selectable in the Addon Manager window.",
              values={ character="Current Character", account="All Characters" },
              order={ "character", "account" },
              getValue=AM.GetStartView, setValue=AM.SetStartView },
            EllesmereUI.BlankRowCfg()); y = y - h
        _, h = W:Spacer(parent, y, 20); y = y - h

        -------------------------------------------------------------------
        --  DEVELOPER -- both toggles are duplicated in Quality of Life
        --  (Suppress Lua Errors) and Blizzard Skins+ (Spell ID on Tooltip):
        --  hidden here when BOTH modules are loaded, shown if either is missing so the settings stay reachable.
        -------------------------------------------------------------------
        local _devDupesAvailable = C_AddOns and C_AddOns.IsAddOnLoaded
            and C_AddOns.IsAddOnLoaded("EllesmereUIQoL")
            and C_AddOns.IsAddOnLoaded("EllesmereUIBlizzardSkin")
        if not _devDupesAvailable then
            _, h = W:SectionHeader(parent, "DEVELOPER", y);  y = y - h

            _, h = W:DualRow(parent, y,
                { type="toggle", text="Suppress Lua Errors",
                  getValue=function()
                    return not (EllesmereUIDB and EllesmereUIDB.suppressErrors == false)
                  end,
                  setValue=function(v)
                    if not EllesmereUIDB then EllesmereUIDB = {} end
                    EllesmereUIDB.suppressErrors = v
                    SetCVarSafe("scriptErrors", v and "0" or "1")
                  end },
                { type="toggle", text="Spell ID on Tooltip",
                  getValue=function()
                    return EllesmereUI.SpellIDOn()
                  end,
                  setValue=function(v)
                    if not EllesmereUIDB then EllesmereUIDB = {} end
                    EllesmereUIDB.showSpellID = v
                    -- Engine-side combat aura-ID CVar rides this setting.
                    if EllesmereUI.SyncAuraSpellIDCVar then EllesmereUI.SyncAuraSpellIDCVar() end
                  end });  y = y - h

            _, h = W:Spacer(parent, y, 20);  y = y - h
        end

        return math.abs(y)
    end

    ---------------------------------------------------------------------------
    --  Re-read live CVars on panel open: widgets call their getter on each build, so a rebuild picks up external changes (addons, /console).
    ---------------------------------------------------------------------------
    EllesmereUI:RegisterOnShow(function()
        if EllesmereUI:GetActiveModule() == GLOBAL_KEY then
            EllesmereUI:RefreshPage()
        end
    end)

    ---------------------------------------------------------------------------
    --  Enabled Addons page
    ---------------------------------------------------------------------------

    -- The profiles root (EUI_Profiles_Options.lua) sits on the scroll frame
    -- itself, beside the pages: when another page shows it is hidden and
    -- leaves the scroll frame, and nil marks it as needing a build before it
    -- shows again. The frame stays its builder's (options page pool): the
    -- next build parents it to the scroll frame again and dresses it again.
    local function CleanupProfilesRoot()
        local root = EllesmereUI._profilesRoot
        if root then
            root:Hide()
            root:SetParent(nil)
            EllesmereUI._profilesRoot = nil
        end
    end

    -- A profiles root build outside a page pass (a cached page shown again):
    -- the refreshers its previous build registered leave the live list first.
    local function RenderProfilesRoot()
        EllesmereUI._BeginRootRender("profilesRoot")
        _G._EUI_BuildProfilesPage(PAGE_PROFILES, nil, -6)
        EllesmereUI._EndRootRender("profilesRoot")
    end

    -- Profiles and Patch Notes are their own sidebar pages (registered below), and Style, Glows, Fonts, Numbers, Colors and the Textures cards are on Appearance tabs, so Global Settings owns General, plus Gamepad while a module it configures is loaded, then Reset Settings and Uninstall, and EUI Legends last (suite builds only, as Patch Notes).
    local globalPages = { PAGE_GENERAL }
    if EllesmereUI.ModuleNS("EllesmereUIActionBars") or EllesmereUI.ModuleNS("EllesmereUIUnitFrames")
       or EllesmereUI.ModuleNS("EllesmereUIResourceBars") then
        globalPages[#globalPages + 1] = PAGE_GAMEPAD
    end
    globalPages[#globalPages + 1] = PAGE_RESET
    globalPages[#globalPages + 1] = PAGE_UNINSTALL
    if not IS_STANDALONE then
        globalPages[#globalPages + 1] = PAGE_LEGENDS
    end

    EllesmereUI:RegisterModule(GLOBAL_KEY, {
        title       = "Global Settings",
        description = "General options for all EllesmereUI addons.",
        pages       = globalPages,
        -- EUI Legends, Reset Settings and Uninstall hold no settings: the inline
        -- search box shows disabled there, and the search prebuild builds neither
        -- of the last two (only their buttons, no rows).
        noSearchPages = { [PAGE_LEGENDS] = true, [PAGE_RESET] = true, [PAGE_UNINSTALL] = true },
        buildPage   = function(pageName, parent, yOffset)
            -- CleanupProfilesRoot hides/nils the LIVE _profilesRoot, not anything scoped to this pageName. An off-screen search pre-build
            -- cycles pageName through this module's pages regardless of what the player has open, so it would yank their real Profiles
            -- page away. This module's config.pages never includes PAGE_PROFILES anyway.
            if EllesmereUI._prebuilding then
                if pageName == PAGE_GENERAL then
                    return BuildGeneralPage(pageName, parent, yOffset)
                elseif pageName == PAGE_GAMEPAD then
                    return _G._EUI_BuildGamepadPage and _G._EUI_BuildGamepadPage(pageName, parent, yOffset)
                elseif pageName == PAGE_WHATSNEW then
                    return EllesmereUI._BuildWhatsNewPage(pageName, parent, yOffset)
                elseif pageName == PAGE_LEGENDS then
                    return EllesmereUI._BuildLegendsPage(pageName, parent, yOffset)
                end
                return
            end
            -- Clean up profiles root when switching to a non-Profiles tab
            if pageName ~= PAGE_PROFILES then
                CleanupProfilesRoot()
            end
            if pageName == PAGE_GENERAL then
                return BuildGeneralPage(pageName, parent, yOffset)
            elseif pageName == PAGE_GAMEPAD then
                return _G._EUI_BuildGamepadPage and _G._EUI_BuildGamepadPage(pageName, parent, yOffset)
            elseif pageName == PAGE_PROFILES then
                return _G._EUI_BuildProfilesPage(pageName, parent, yOffset)
            elseif pageName == PAGE_WHATSNEW then
                return EllesmereUI._BuildWhatsNewPage(pageName, parent, yOffset)
            elseif pageName == PAGE_RESET then
                return _G._EUI_BuildResetSettingsPage(pageName, parent, yOffset)
            elseif pageName == PAGE_UNINSTALL then
                return _G._EUI_BuildUninstallPage(pageName, parent, yOffset)
            elseif pageName == PAGE_LEGENDS then
                return EllesmereUI._BuildLegendsPage(pageName, parent, yOffset)
            end
        end,
        onPageCacheRestore = function(pageName)
            if pageName ~= PAGE_PROFILES then
                CleanupProfilesRoot()
            elseif pageName == PAGE_PROFILES and not EllesmereUI._profilesRoot then
                C_Timer.After(0, function()
                    if EllesmereUI:GetActiveModule() == GLOBAL_KEY
                       and EllesmereUI:GetActivePage() == pageName then
                        RenderProfilesRoot()
                    end
                end)
            end
        end,
        -- The Reset Settings tab: these settings sit on the account.
        resetScope  = "account",
        onReset     = function()
            -- Reset CVars to EUI preferred defaults (ignoring current state)
            for _, entry in ipairs(EUI_DEFAULTS) do
                SetCVarSafe(entry[1], entry[2])
            end
            -- Reset style/theme settings (accent color, custom theme, class-colored);
            -- Appearance's reset also clears these shared preferences.
            EllesmereUI.ResetTheme()
            -- (Custom colors, fonts, Number Format and Relaxed Animations reset
            -- with Appearance, EUI_Appearance_Options.lua.)
            -- Remember Picks off again, its pick history gone with it
            EllesmereUI.SetSearchPicksOn(false)
            -- Options keyboard shortcuts off again
            if EllesmereUIDB then
                EllesmereUIDB.optionsShortcuts = nil
                EllesmereUIDB.optionsShortcutSearch = nil
                EllesmereUIDB.optionsShortcutUndo = nil
                EllesmereUIDB.optionsShortcutRedo = nil
                EllesmereUIDB.optionsShortcutBatch = nil
                EllesmereUIDB.redoHistorySeconds = nil
            end
            EllesmereUI._ApplyOptionsShortcuts()
            -- Backups section to defaults (off); the backup list stays
            if EllesmereUIDB then
                EllesmereUIDB.profileBackupsEnabled = nil
                EllesmereUIDB.profileBackupsKeep = nil
                EllesmereUIDB.profileBackupsDaily = nil
                EllesmereUIDB.profileBackupsDailyDay = nil
                EllesmereUIDB.profileBackupsAllProfiles = nil
            end
            -- Reset panel scale to 100%
            EllesmereUI:SetPanelScale(1.0)
            -- Reset right-click targeting to default (disabled = off)
            if EllesmereUIDB then
                EllesmereUIDB.disableRightClickTarget = false
                EllesmereUIDB.disableRightClickTargetAllyCombat = false
                -- FPS + Secondary Stats are per-profile now; turn them off for the active profile (QoLExtrasSet) so the visible widgets actually clear.
                if EllesmereUI.QoLExtrasSet then
                    EllesmereUI.QoLExtrasSet("showFPS", false)
                    EllesmereUI.QoLExtrasSet("showSecondaryStats", false)
                end
                EllesmereUIDB.guildChatPrivacy = false
                EllesmereUIDB.repairWarning = nil
                if EllesmereUI.QoLExtrasSet then EllesmereUI.QoLExtrasSet("repairWarning", nil) end
                -- Reset UI scale so next reload re-snapshots from Blizzard default
                EllesmereUIDB.ppUIScale = nil
                EllesmereUIDB.ppUIScaleAuto = nil
                -- Developer settings defaults (Spell ID on Tooltip: unset = on)
                EllesmereUIDB.showSpellID = nil
                if EllesmereUI.SyncAuraSpellIDCVar then EllesmereUI.SyncAuraSpellIDCVar() end
                EllesmereUIDB.suppressErrors = true
                EllesmereUIDB.timerSecondsDown = nil
                -- Crosshair: the root is the inherited global default, reset here (per-profile overrides clear with the profile's own reset).
                -- Root off = profiles without an override inherit "None".
                EllesmereUIDB.crosshairSize = "None"
                if EllesmereUI._applyCrosshair then EllesmereUI._applyCrosshair() end
                -- Reset unlock mode layout data
                EllesmereUIDB.unlockAnchors = nil
                EllesmereUIDB.unlockWidthMatch = nil
                EllesmereUIDB.unlockHeightMatch = nil
                EllesmereUIDB.unlockWidthMatchExtra = nil
                EllesmereUIDB.unlockHeightMatchExtra = nil
                EllesmereUIDB.unlockPointHandles = nil
                EllesmereUIDB.unlockPointColors = nil
                -- QoL Features are NOT reset here; they have their own module reset
            end
            if EllesmereUI._applyRightClickTarget then
                EllesmereUI._applyRightClickTarget()
            end
            EllesmereUI._applyHideBlizzardPartyFrame()
            -- One call for both: the FPS readout may be drawn by the Secondary
            -- Stats block, so the two owners have to re-evaluate together.
            if EllesmereUI._applyFPSDisplay then
                EllesmereUI._applyFPSDisplay()
            elseif EllesmereUI._applySecondaryStats then
                EllesmereUI._applySecondaryStats()
            end
            if EllesmereUI._applyCrosshair then
                EllesmereUI._applyCrosshair()
            end
            if EllesmereUI._applyGuildChatPrivacy then
                EllesmereUI._applyGuildChatPrivacy()
            end
            -- Apply suppress errors default (on); Debug Mode keeps the error window on.
            if not EllesmereUI.DebugModeActive() then SetCVarSafe("scriptErrors", "0") end
            EllesmereUI:SelectPage(PAGE_GENERAL)
        end,
    })

    -- Profiles & Presets: its own sidebar module, reusing the profiles page builder; the profiles-root lifecycle rides the shared
    -- CleanupProfilesRoot hooks below (keyed to PROFILES_KEY). Second tab: the Overrides management list (built by EUI_SpecOverrides_ListPage.lua).
    --
    -- ONE tab, TWO pages: "Spec Overrides" and "Conditional Overrides" stay completely separate page builders with their own stores, prune
    -- passes and row logic. The tab strip shows one "Overrides" entry and a centered segmented toggle picks the builder (the same control
    -- Raid Frames uses for Simple Setup / Custom Buff Display). The mode is runtime-only, defaulting to the spec list.
    local PAGE_OVERRIDES = "Overrides"

    -- Builds the centered mode toggle, returning the vertical space used. Plain local closure on purpose: no widget row, no capture config, no saved state.
    -- The shared segmented control draws it, so it looks like every other segment switch.
    local function BuildOverridesModeToggle(parent, y)
        -- Wider than the Raid Frames pair (162): "Conditional Overrides" is a longer label than "Custom Buff Display" and must not clip.
        local BTN_W, BTN_H = 180, 31
        local seg = EllesmereUI.BuildSegmentedControl({
            parent     = parent,
            keys       = { "spec", "cond" },
            labels     = { spec = "Spec Overrides", cond = "Conditional Overrides" },
            width      = BTN_W * 2,
            square     = true,
            height     = BTN_H,
            undo       = false,
            getChecked = function(key) return (EllesmereUI._overridesTabMode or "spec") == key end,
            onToggle   = function(key)
                if (EllesmereUI._overridesTabMode or "spec") == key then return end
                EllesmereUI._overridesTabMode = key
                -- Forced: the two builders render entirely different rows.
                EllesmereUI:RefreshPage(true)
            end,
        })
        seg:SetPoint("TOP", parent, "TOP", 0, y - 14)
        seg:SetFrameLevel(parent:GetFrameLevel() + 1)
        -- 14 above + 15 below the buttons.
        return BTN_H + 29
    end

    -- FULL EXPORT tab: a warning and one button, with its own exporter (EllesmereUI.ExportFullAccountData) sharing NO code path with the
    -- Profiles tab's export flow, so nothing here changes a normal profile string.
    local PAGE_FULLEXPORT = "Full Export"

    local function BuildFullExportPage(parent, yOffset)
        local PAD = EllesmereUI.CONTENT_PAD or 40
        local y = yOffset - 10
        local width = parent:GetWidth() - PAD * 2

        -- Warning card (red-bordered, full width).
        local warn = CreateFrame("Frame", nil, parent)
        warn:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y)
        warn:SetWidth(width)
        warn:SetFrameLevel(parent:GetFrameLevel() + 2)
        local wbg = EllesmereUI.SolidTex(warn, "BACKGROUND", 0.10, 0.04, 0.04, 0.55)
        wbg:SetAllPoints()
        EllesmereUI.MakeRoundedBorder(warn, 0.8, 0.2, 0.2, 0.55, wbg)
        local wtext = EllesmereUI.MakeFont(warn, 13, nil, 1, 0.55, 0.55, 1)
        wtext:SetPoint("TOPLEFT", warn, "TOPLEFT", 16, -14)
        wtext:SetWidth(width - 32)
        wtext:SetJustifyH("LEFT")
        wtext:SetSpacing(3)
        wtext:SetText(EllesmereUI.L("This export includes cross profile settings that will overwrite the importing user's settings including Quality of Life, Hovercast and more that should typically not be shared with standard profiles. THIS IS NOT RECOMMENDED for public sharing of profiles."))
        warn:SetHeight((wtext:GetStringHeight() or 40) + 28)
        y = y - warn:GetHeight() - 40

        -- Centered export button.
        local BTN_W, BTN_H = 300, 38
        local btn = CreateFrame("Button", nil, parent)
        btn:SetSize(BTN_W, BTN_H)
        btn:SetPoint("TOP", parent, "TOP", 0, y)
        btn:SetFrameLevel(parent:GetFrameLevel() + 5)
        local DARK_BG = EllesmereUI.DARK_BG
        local bbg = EllesmereUI.SolidTex(btn, "BACKGROUND", DARK_BG.r, DARK_BG.g, DARK_BG.b, 0.92)
        bbg:SetAllPoints()
        local EG = EllesmereUI.PANEL_ACCENT or { r = 0.05, g = 0.82, b = 0.62 }
        local bbrd = EllesmereUI.MakeRoundedBorder(btn, EG.r, EG.g, EG.b, 0.5, bbg)
        local blbl = EllesmereUI.MakeFont(btn, 13, nil, EG.r, EG.g, EG.b, 1)
        blbl:SetAlpha(0.8)
        blbl:SetPoint("CENTER")
        blbl:SetText(EllesmereUI.L("Export All Data with Profile"))
        btn:SetScript("OnEnter", function()
            blbl:SetAlpha(1)
            if bbrd and bbrd.SetColor then bbrd:SetColor(EG.r, EG.g, EG.b, 0.9) end
        end)
        btn:SetScript("OnLeave", function()
            blbl:SetAlpha(0.8)
            if bbrd and bbrd.SetColor then bbrd:SetColor(EG.r, EG.g, EG.b, 0.5) end
        end)
        btn:SetScript("OnClick", function()
            local str = EllesmereUI.ExportFullAccountData()
            if str then
                EllesmereUI:ShowExportPopup(str)
            else
                EllesmereUI:ShowInfoPopup({
                    title = EllesmereUI.L("Export Failed"),
                    content = EllesmereUI.L("Could not build the export string."),
                })
            end
        end)
        y = y - BTN_H - 20

        return -y + 40
    end

    -- Runs the toggle, then the selected mode's builder. Builders return total content height measured from the ORIGINAL page top (they
    -- accumulate from the startY handed in), so the toggle's space is already included.
    local function BuildOverridesPage(parent, yOffset)
        local y = yOffset - BuildOverridesModeToggle(parent, yOffset)
        if (EllesmereUI._overridesTabMode or "spec") == "cond" then
            if EllesmereUI.Conditions_BuildListPage then
                return EllesmereUI.Conditions_BuildListPage(parent, y)
            end
        elseif EllesmereUI.SpecOverrides_BuildListPage then
            return EllesmereUI.SpecOverrides_BuildListPage(parent, y)
        end
        return 200
    end
    -- PAGE_PRESETS is a NAVIGATION tab only: the in-game browser is retired, so the tab shows the presets-website popup over the normal Profiles page.
    -- The tab builds the profiles page and flips it to the presets subpage via the pending flag consumed at the end of _G._EUI_BuildProfilesPage.
    EllesmereUI:RegisterModule(PROFILES_KEY, {
        title       = "Profiles & Presets",
        description = "Import, export, and switch EllesmereUI profiles and presets.",
        pages       = { PAGE_PROFILES, PAGE_PRESETS, PAGE_OVERRIDES, PAGE_FULLEXPORT },
        buildPage   = function(pageName, parent, yOffset)
            -- _G._EUI_BuildProfilesPage bypasses `parent` and builds onto the live shared _scrollFrame, and first checks the active profile against the
            -- current spec -- it can call SwitchProfile/RefreshAllAddons and pop a "Reload Required" confirmation. None of that is safe from a
            -- hidden indexing pass, so skip PAGE_PROFILES; it indexes on the player's first visit.
            if EllesmereUI._prebuilding then
                if pageName == PAGE_OVERRIDES then
                    -- Index the spec list only: the conditional builder is not part of the hidden pre-build pass, and the toggle is chrome.
                    if EllesmereUI.SpecOverrides_BuildListPage then
                        return EllesmereUI.SpecOverrides_BuildListPage(parent, yOffset)
                    end
                    return 200
                end
                return
            end
            if pageName == PAGE_OVERRIDES then
                CleanupProfilesRoot()
                return BuildOverridesPage(parent, yOffset)
            end
            if pageName == PAGE_FULLEXPORT then
                CleanupProfilesRoot()
                return BuildFullExportPage(parent, yOffset)
            end
            if pageName == PAGE_PRESETS then
                -- The in-game presets browser is retired: the tab opens the
                -- website popup (copyable link) over the normal Profiles page.
                if EllesmereUI.VideoGuides then EllesmereUI.VideoGuides.Show("presets_website") end
                return _G._EUI_BuildProfilesPage(PAGE_PROFILES, parent, yOffset)
            end
            return _G._EUI_BuildProfilesPage(pageName, parent, yOffset)
        end,
        onPageCacheRestore = function(pageName)
            if pageName == PAGE_FULLEXPORT then
                -- The Profiles page builds onto the SHARED profiles root, which outlives page switches, so a cached Full Export page would show
                -- profiles content layered over it. The page itself is static, so cleanup is enough -- no rebuild.
                CleanupProfilesRoot()
            elseif pageName == PAGE_OVERRIDES then
                CleanupProfilesRoot()
                -- The override list changes while the page is cached; rebuild.
                C_Timer.After(0, function()
                    if EllesmereUI:GetActiveModule() == PROFILES_KEY
                       and EllesmereUI:GetActivePage() == pageName then
                        EllesmereUI:RefreshPage(true)
                    end
                end)
            elseif pageName == PAGE_PRESETS then
                -- Retired browser: the tab shows the website popup over the
                -- normal Profiles view. An active API import session wins --
                -- re-enter it instead of hiding its import page.
                if EllesmereUI.VideoGuides then EllesmereUI.VideoGuides.Show("presets_website") end
                if EllesmereUI._profilesRoot then
                    local s = EllesmereUI._apiImportSession
                    if s and s.state ~= "done" then
                        if EllesmereUI._ProfilesConsumeApiImport then
                            EllesmereUI._ProfilesConsumeApiImport()
                        end
                    elseif EllesmereUI._ProfilesResetToMain then
                        EllesmereUI._ProfilesResetToMain()
                    end
                else
                    C_Timer.After(0, function()
                        if EllesmereUI:GetActiveModule() == PROFILES_KEY
                           and EllesmereUI:GetActivePage() == PAGE_PRESETS then
                            RenderProfilesRoot()
                        end
                    end)
                end
            elseif not EllesmereUI._profilesRoot then
                C_Timer.After(0, function()
                    if EllesmereUI:GetActiveModule() == PROFILES_KEY
                       and EllesmereUI:GetActivePage() == pageName then
                        RenderProfilesRoot()
                    end
                end)
            else
                -- Shared root is alive but the Presets tab may have left its subpage showing; the Profiles tab lands on main. An active API
                -- import session wins -- re-enter instead of hiding its page.
                local s = EllesmereUI._apiImportSession
                if s and s.state ~= "done" then
                    if EllesmereUI._ProfilesConsumeApiImport then
                        EllesmereUI._ProfilesConsumeApiImport()
                    end
                elseif EllesmereUI._ProfilesResetToMain then
                    EllesmereUI._ProfilesResetToMain()
                end
            end
        end,
    })

    -- The Presets tab is a dummy trigger: clicking it opens the website popup
    -- and must NOT become the active page (no tab underline, current page
    -- stays). All tab clicks route through SelectPage, so intercept it here;
    -- the PAGE_PRESETS buildPage/cache-restore branches above remain only as
    -- fallbacks for programmatic selects that bypass this wrapper.
    do
        local origSelectPage = EllesmereUI.SelectPage
        function EllesmereUI:SelectPage(pageName, ...)
            if pageName == PAGE_PRESETS and self.GetActiveModule
               and self:GetActiveModule() == PROFILES_KEY then
                if EllesmereUI.VideoGuides then EllesmereUI.VideoGuides.Show("presets_website") end
                return
            end
            return origSelectPage(self, pageName, ...)
        end
    end

    -- Patch Notes: a sidebar module of its own (the donor and team celebration
    -- page, EUI Legends, is the last Global Settings tab). Suite-only, never
    -- registered in standalone builds.
    if not IS_STANDALONE then
        EllesmereUI:RegisterModule(PATCHNOTES_KEY, {
            title       = "Patch Notes",
            description = EllesmereUI.L("What's new in EllesmereUI."),
            pages       = { PAGE_WHATSNEW },
            _searchPrebuild = false, -- a feed with no settings: the pass indexed nothing here
            buildPage   = function(pageName, parent, yOffset)
                return EllesmereUI._BuildWhatsNewPage(pageName, parent, yOffset)
            end,
        })

        -- Window Scale: the header's panel scale slider, left of the collapse box and
        -- centred on the close X. 5% steps from 75% to 200%: a drag shows its value
        -- live and applies on release, the mouse wheel steps one notch per tick, and
        -- every change glides with the track pinned (SetPanelScale), so the slider
        -- never slides out from under the cursor. Built on the first open.
        local scaleCtl, ScaleCtlRefresh
        local function BuildScaleControl()
            local ca = EllesmereUI._clickArea
            if scaleCtl or not ca then return end
            local MIN = EllesmereUI.PANEL_SCALE_MIN * 100
            local MAX = EllesmereUI.PANEL_SCALE_MAX * 100
            local STEP, TRACK_W, PCT_W = 5, 110, 40
            local ctl = CreateFrame("Frame", nil, ca)
            scaleCtl = ctl
            ctl:SetFrameLevel(ca:GetFrameLevel() + 20)
            ctl:SetHeight(24)
            ctl:SetPoint("RIGHT", ca, "TOPRIGHT", -110, -31)

            local pctFs = EllesmereUI.MakeFont(ctl, 13, nil, 1, 1, 1, 0.9)
            pctFs:SetWidth(PCT_W)
            pctFs:SetJustifyH("RIGHT")
            pctFs:SetPoint("RIGHT", ctl, "RIGHT", 0, 0)
            local function ShowPct(v)
                pctFs:SetText(string.format("%d%%", math.floor(v + 0.5)))
            end
            local function SavedPct()
                return ((EllesmereUIDB and EllesmereUIDB.panelScale) or 1) * 100
            end

            local pending   -- the dragged value, shown until the release applies it
            local track, valBox, refresh
            local function Apply(v)
                ShowPct(v)
                if math.abs(v - SavedPct()) < 0.01 then return end
                EllesmereUI:SetPanelScale(v / 100, track)
            end
            -- Panel chrome, not page content: the refresh the slider registers
            -- leaves the shown page's refresh list again (ScaleCtlRefresh and the
            -- accent callback below repaint it), so the page's first build
            -- registers what its later builds do.
            local pageRefresh = EllesmereUI._widgetRefreshList
            local pageRefreshN = #pageRefresh
            track, valBox, refresh = EllesmereUI.BuildSliderCore(ctl, TRACK_W, 4, 12, PCT_W, 20, 12, 0.5,
                MIN, MAX, STEP,
                function() return pending or SavedPct() end,
                function(v)
                    if EllesmereUI._sliderDragging then
                        pending = v
                        ShowPct(v)
                        return
                    end
                    pending = nil
                    Apply(v)
                end, true)
            for i = #pageRefresh, pageRefreshN + 1, -1 do pageRefresh[i] = nil end
            valBox:Hide()   -- the plain readout replaces the input box
            track:SetPoint("RIGHT", pctFs, "LEFT", -10, 0)

            local label = EllesmereUI.MakeFont(ctl, 13, nil, 1, 1, 1, 0.6)
            label:SetText(EllesmereUI.L("Window Scale"))
            label:SetPoint("RIGHT", track, "LEFT", -16, 0)
            -- The whole control takes the wheel; clicks off the track still reach the
            -- click area below (the window drag).
            ctl:SetWidth(PCT_W + 10 + TRACK_W + 16 + label:GetStringWidth())
            ctl:EnableMouseWheel(true)
            ctl:SetScript("OnMouseWheel", function(_, delta)
                if EllesmereUI._sliderDragging then return end
                if EllesmereUI:StepPanelScale(delta, track) then
                    ShowPct(SavedPct())
                    refresh()
                end
            end)

            ScaleCtlRefresh = function()
                pending = nil
                ShowPct(SavedPct())
                refresh()
            end
            ScaleCtlRefresh()
            -- Shift + mouse wheel elsewhere on the panel steps the scale too: the
            -- readout follows at once and an accent outline round the control (a
            -- padded host, our own frame) lights up and fades, so the change is easy
            -- to trace. Each step restarts the fade.
            local glowHost = CreateFrame("Frame", nil, ctl)
            glowHost:SetPoint("TOPLEFT", ctl, "TOPLEFT", -10, 6)
            glowHost:SetPoint("BOTTOMRIGHT", ctl, "BOTTOMRIGHT", 8, -6)
            local PlayGlow = EllesmereUI.MakeSettingGlow({ color = EllesmereUI.PANEL_ACCENT })
            EllesmereUI._FlashWindowScale = function()
                ScaleCtlRefresh()
                PlayGlow(glowHost)
            end
            EllesmereUI.RegPanelAccent({ type = "callback", fn = function() refresh() end })
            -- Any scale change (this slider, Reset) lands here once its glide ends.
            if not EllesmereUI._onScaleChanged then EllesmereUI._onScaleChanged = {} end
            EllesmereUI._onScaleChanged[#EllesmereUI._onScaleChanged + 1] = function()
                if not EllesmereUI._sliderDragging then ScaleCtlRefresh() end
            end
        end
        local function ScaleCtlOnShow()
            if scaleCtl then ScaleCtlRefresh() else BuildScaleControl() end
        end
        EllesmereUI:RegisterOnShow(ScaleCtlOnShow)
        if EllesmereUI._mainFrame and EllesmereUI._mainFrame:IsShown() then ScaleCtlOnShow() end

        -- "Special thanks to: <donor>" right-aligned under the header's close X,
        -- re-rolled on every panel open (weighted by _PickLegendsThanks); a click
        -- opens the EUI Legends tab of Global Settings. Built on the first open.
        local thanksBtn
        local function RollThanks()
            local ca = EllesmereUI._clickArea
            if not ca then return end
            local name = EllesmereUI._PickLegendsThanks()
            if not name then
                if thanksBtn then thanksBtn:Hide() end
                return
            end
            if not thanksBtn then
                thanksBtn = CreateFrame("Button", nil, ca)
                thanksBtn:SetFrameLevel(ca:GetFrameLevel() + 20)
                thanksBtn:SetHeight(20)
                -- Right edge on the painted close box's, just below it.
                thanksBtn:SetPoint("TOPRIGHT", ca, "TOPRIGHT", -12, -54)
                local nameFs = EllesmereUI.MakeFont(thanksBtn, 13, nil, 1, 1, 1, 0.9)
                nameFs:SetPoint("RIGHT", thanksBtn, "RIGHT", 0, 0)
                local prefixFs = EllesmereUI.MakeFont(thanksBtn, 13, nil, 1, 1, 1, 0.45)
                prefixFs:SetPoint("RIGHT", nameFs, "LEFT", -4, 0)
                prefixFs:SetText(EllesmereUI.L("Special thanks to:"))
                thanksBtn._nameFs, thanksBtn._prefixFs = nameFs, prefixFs
                EllesmereUI.RegPanelAccent({ type = "callback", obj = nameFs,
                    fn = function(r, g, b) nameFs:SetTextColor(r, g, b, 0.9) end })
                thanksBtn:SetScript("OnEnter", function(self)
                    self._prefixFs:SetAlpha(0.75)
                    self._nameFs:SetAlpha(1)
                    EllesmereUI.ShowWidgetTooltip(self, EllesmereUI.L("View EUI Legends"))
                end)
                thanksBtn:SetScript("OnLeave", function(self)
                    self._prefixFs:SetAlpha(0.45)
                    self._nameFs:SetAlpha(0.9)
                    EllesmereUI.HideWidgetTooltip()
                end)
                thanksBtn:SetScript("OnClick", function()
                    EllesmereUI.HideWidgetTooltip()
                    EllesmereUI:_SelectModulePage(GLOBAL_KEY, PAGE_LEGENDS)
                end)
            end
            local EG = EllesmereUI.PANEL_ACCENT
            thanksBtn._nameFs:SetTextColor(EG.r, EG.g, EG.b, 0.9)
            thanksBtn._nameFs:SetText(name)
            thanksBtn:SetWidth(thanksBtn._nameFs:GetStringWidth() + 4 + thanksBtn._prefixFs:GetStringWidth())
            thanksBtn:Show()
        end
        EllesmereUI:RegisterOnShow(RollThanks)
        if EllesmereUI._mainFrame and EllesmereUI._mainFrame:IsShown() then RollThanks() end
    end

    -- Clean up profiles root when panel closes
    EllesmereUI:RegisterOnHide(function()
        CleanupProfilesRoot()
    end)

    -- Clean up profiles root when switching to any module other than Profiles
    if EllesmereUI.SelectModule then
        hooksecurefunc(EllesmereUI, "SelectModule", function(_, folderName)
            if folderName ~= PROFILES_KEY then
                CleanupProfilesRoot()
            end
        end)
    end

    -- HideAllChildren (every page switch) hides the profiles root too.
    EllesmereUI._AddScrollRootHider(CleanupProfilesRoot)
end)
-- LoadOnDemand: this addon loads after PLAYER_LOGIN, so the event above will never fire; run the init now.
if IsLoggedIn() then initFrame:GetScript("OnEvent")(initFrame) end
